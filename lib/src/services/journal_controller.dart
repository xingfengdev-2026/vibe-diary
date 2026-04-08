import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/intensity.dart';
import '../models/journal_event.dart';
import '../models/journal_snapshot.dart';
import '../models/symptom_entry.dart';
import '../models/sync_config.dart';
import '../utils/formatters.dart';
import 'journal_store.dart';
import 'secret_store.dart';
import 'sync_service.dart';

class EntryDayGroup {
  const EntryDayGroup({
    required this.day,
    required this.entries,
  });

  final DateTime day;
  final List<SymptomEntry> entries;
}

enum SuggestionField {
  bodyArea,
  symptom,
  place,
  accompanyingSymptoms,
  notes;
}

class JournalController extends ChangeNotifier {
  JournalController({
    required JournalStore store,
    required SecretStore secretStore,
    required SyncService syncService,
    Random? random,
  })  : _store = store,
        _secretStore = secretStore,
        _syncService = syncService,
        _random = random ?? Random.secure();

  final JournalStore _store;
  final SecretStore _secretStore;
  final SyncService _syncService;
  final Random _random;

  bool _isLoading = true;
  bool _isSyncing = false;
  bool _hasSecrets = false;
  String? _errorMessage;
  JournalSnapshot _snapshot = JournalSnapshot.empty;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  bool get hasSecrets => _hasSecrets;
  String? get errorMessage => _errorMessage;
  SyncConfig? get syncConfig => _snapshot.syncConfig;
  DateTime? get lastSyncedAt => _snapshot.lastSyncedAt;
  List<SymptomEntry> get entries => List.unmodifiable(_snapshot.entries);
  int get pendingEventCount => _snapshot.pendingEvents.length;
  bool get hasSyncConfigured => syncConfig != null;
  bool get isSyncReady => hasSyncConfigured && _hasSecrets;

  int get todayCount {
    final today = startOfDay(DateTime.now());
    return entries.where((entry) => startOfDay(entry.startAt) == today).length;
  }

  Duration get todayTotalDuration {
    final today = startOfDay(DateTime.now());
    return entries
        .where((entry) => startOfDay(entry.startAt) == today)
        .fold(Duration.zero, (total, entry) {
      final duration = entry.duration;
      return duration == null ? total : total + duration;
    });
  }

  String get hottestBodyArea {
    if (entries.isEmpty) {
      return '暂无';
    }

    final counts = <String, int>{};
    for (final entry in entries.take(30)) {
      counts.update(entry.bodyArea, (value) => value + 1, ifAbsent: () => 1);
    }
    final sorted = counts.entries.toList()
      ..sort((left, right) {
        final diff = right.value.compareTo(left.value);
        return diff != 0 ? diff : left.key.compareTo(right.key);
      });
    return sorted.first.key;
  }

  int get highestRecentIntensity {
    if (entries.isEmpty) {
      return minIntensity;
    }
    return entries.take(10).fold<int>(
          minIntensity,
          (current, entry) => entry.intensity > current ? entry.intensity : current,
        );
  }

  SymptomEntry? get latestEntry => entries.isEmpty ? null : entries.first;

  List<EntryDayGroup> get dayGroups {
    final groups = <DateTime, List<SymptomEntry>>{};
    for (final entry in entries) {
      final day = startOfDay(entry.startAt);
      groups.putIfAbsent(day, () => <SymptomEntry>[]).add(entry);
    }
    final sortedDays = groups.keys.toList()
      ..sort((left, right) => right.compareTo(left));
    return sortedDays
        .map(
          (day) => EntryDayGroup(
            day: day,
            entries: List.unmodifiable(groups[day]!),
          ),
        )
        .toList(growable: false);
  }

  SymptomEntry? findById(String id) {
    for (final entry in entries) {
      if (entry.id == id) {
        return entry;
      }
    }
    return null;
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      _snapshot = await _store.loadSnapshot();
      if (_snapshot.deviceId.trim().isEmpty) {
        _snapshot = _snapshot.copyWith(deviceId: _createDeviceId());
        await _persistSnapshot();
      }
      _hasSecrets = (await _secretStore.loadSecrets())?.isComplete ?? false;

      if (isSyncReady) {
        try {
          await syncNow();
        } catch (_) {
          // Keep local data available even when auto-sync fails.
        }
      }
    } catch (error) {
      _errorMessage = '读取本地记录失败：$error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveEntry(SymptomEntry entry) async {
    final stampedEntry = entry.copyWith(updatedAt: DateTime.now());
    final nextEntries = List<SymptomEntry>.from(entries);
    final index = nextEntries.indexWhere((item) => item.id == stampedEntry.id);
    if (index == -1) {
      nextEntries.add(stampedEntry);
    } else {
      nextEntries[index] = stampedEntry;
    }
    nextEntries.sort((left, right) => right.startAt.compareTo(left.startAt));

    final event = JournalEvent(
      id: JournalEvent.createId(_snapshot.deviceId),
      type: JournalEventType.upsertEntry,
      entryId: stampedEntry.id,
      deviceId: _snapshot.deviceId,
      createdAt: stampedEntry.updatedAt,
      entry: stampedEntry,
    );

    _snapshot = _snapshot.copyWith(
      entries: nextEntries,
      pendingEvents: [..._snapshot.pendingEvents, event],
    );
    await _persistSnapshot();
    notifyListeners();

    await _syncIfPossible();
  }

  Future<void> deleteEntry(String id) async {
    final existing = findById(id);
    if (existing == null) {
      return;
    }

    final event = JournalEvent(
      id: JournalEvent.createId(_snapshot.deviceId),
      type: JournalEventType.deleteEntry,
      entryId: id,
      deviceId: _snapshot.deviceId,
      createdAt: DateTime.now(),
    );

    final nextEntries = entries.where((entry) => entry.id != id).toList();
    _snapshot = _snapshot.copyWith(
      entries: nextEntries,
      pendingEvents: [..._snapshot.pendingEvents, event],
    );
    await _persistSnapshot();
    notifyListeners();

    await _syncIfPossible();
  }

  Future<void> saveSyncSettings({
    required SyncConfig config,
    String? serverPassword,
    String? passphrase,
  }) async {
    _errorMessage = null;
    final existingSecrets = await _secretStore.loadSecrets();
    final nextServerPassword = (serverPassword ?? '').trim();
    final nextPassphrase = (passphrase ?? '').trim();

    if (existingSecrets == null &&
        (nextServerPassword.isEmpty || nextPassphrase.isEmpty)) {
      throw Exception('首次配置同步时，需要填写服务器密码和加密密码。');
    }

    await _secretStore.saveSecrets(
      serverPassword:
          nextServerPassword.isEmpty ? null : nextServerPassword,
      passphrase: nextPassphrase.isEmpty ? null : nextPassphrase,
    );
    _hasSecrets = true;
    _snapshot = _snapshot.copyWith(syncConfig: config);
    await _persistSnapshot();
    notifyListeners();

    await syncNow();
  }

  Future<void> rotatePassphrase({
    required String currentPassphrase,
    required String newPassphrase,
  }) async {
    final config = syncConfig;
    if (config == null) {
      throw Exception('还没有配置同步服务器。');
    }
    final secrets = await _secretStore.loadSecrets();
    if (secrets == null) {
      throw Exception('本地没有同步密码。');
    }

    _isSyncing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _syncService.rotatePassphrase(
        config: config,
        serverPassword: secrets.serverPassword,
        currentPassphrase: currentPassphrase,
        newPassphrase: newPassphrase,
      );
      await _secretStore.savePassphrase(newPassphrase.trim());
      _hasSecrets = true;
    } catch (error) {
      _errorMessage = '修改加密密码失败：$error';
      rethrow;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> syncNow() async {
    final config = syncConfig;
    if (config == null) {
      throw Exception('还没有配置同步仓库。');
    }

    final secrets = await _secretStore.loadSecrets();
    if (secrets == null || !secrets.isComplete) {
      throw Exception('缺少服务器密码或加密密码。');
    }

    _isSyncing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _syncService.synchronize(
        config: config,
        secrets: secrets,
        pendingEvents: _snapshot.pendingEvents,
        currentEntries: _snapshot.entries,
      );
      _snapshot = _snapshot.copyWith(
        entries: result.entries,
        pendingEvents: const [],
        lastSyncedAt: result.syncedAt,
      );
      await _persistSnapshot();
    } catch (error) {
      _errorMessage = '同步失败：$error';
      rethrow;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  List<String> suggestionsFor(
    SuggestionField field, {
    int limit = 8,
  }) {
    final counts = <String, int>{};

    for (final entry in entries) {
      switch (field) {
        case SuggestionField.bodyArea:
          _addSuggestion(counts, entry.bodyArea);
          break;
        case SuggestionField.symptom:
          _addSuggestion(counts, entry.symptom);
          break;
        case SuggestionField.place:
          _addSuggestion(counts, entry.place);
          break;
        case SuggestionField.accompanyingSymptoms:
          for (final value in _splitValues(entry.accompanyingSymptoms)) {
            _addSuggestion(counts, value);
          }
          break;
        case SuggestionField.notes:
          _addSuggestion(counts, entry.notes);
          break;
      }
    }

    final values = counts.entries.toList()
      ..sort((left, right) {
        final diff = right.value.compareTo(left.value);
        return diff != 0 ? diff : left.key.compareTo(right.key);
      });
    return values.take(limit).map((item) => item.key).toList(growable: false);
  }

  Future<void> _syncIfPossible() async {
    if (!isSyncReady) {
      return;
    }
    try {
      await syncNow();
    } catch (_) {
      // Keep local pending queue for next attempt.
    }
  }

  Future<void> _persistSnapshot() async {
    await _store.saveSnapshot(_snapshot);
  }

  void _addSuggestion(Map<String, int> counts, String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) {
      return;
    }
    counts.update(value, (current) => current + 1, ifAbsent: () => 1);
  }

  Iterable<String> _splitValues(String? raw) sync* {
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    final parts = raw.split(RegExp(r'[,，、;；\n]'));
    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty) {
        yield trimmed;
      }
    }
  }

  String _createDeviceId() {
    final timestamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final salt = (_random.nextInt(1 << 20)).toRadixString(36);
    return 'device-$timestamp-$salt';
  }
}
