import 'package:diary/src/models/journal_event.dart';
import 'package:diary/src/models/journal_snapshot.dart';
import 'package:diary/src/models/symptom_entry.dart';
import 'package:diary/src/models/sync_config.dart';
import 'package:diary/src/services/journal_store.dart';
import 'package:diary/src/services/secret_store.dart';
import 'package:diary/src/services/sync_service.dart';

class MemoryJournalStore implements JournalStore {
  MemoryJournalStore([JournalSnapshot? seed])
      : _snapshot = seed ??
            const JournalSnapshot(
              entries: <SymptomEntry>[],
              pendingEvents: <JournalEvent>[],
              deviceId: 'test-device',
            );

  JournalSnapshot _snapshot;

  @override
  Future<JournalSnapshot> loadSnapshot() async {
    return _snapshot;
  }

  @override
  Future<void> saveSnapshot(JournalSnapshot snapshot) async {
    _snapshot = snapshot;
  }
}

class MemorySecretStore implements SecretStore {
  SyncSecrets? _secrets;

  @override
  Future<void> clear() async {
    _secrets = null;
  }

  @override
  Future<SyncSecrets?> loadSecrets() async {
    return _secrets;
  }

  @override
  Future<void> savePassphrase(String passphrase) async {
    if (_secrets == null) {
      return;
    }
    _secrets = SyncSecrets(
      serverPassword: _secrets!.serverPassword,
      passphrase: passphrase,
    );
  }

  @override
  Future<void> saveSecrets({
    String? serverPassword,
    String? passphrase,
  }) async {
    _secrets = SyncSecrets(
      serverPassword: serverPassword ?? _secrets?.serverPassword ?? '',
      passphrase: passphrase ?? _secrets?.passphrase ?? '',
    );
  }
}

class StubSyncService implements SyncService {
  @override
  Future<void> rotatePassphrase({
    required SyncConfig config,
    required String serverPassword,
    required String currentPassphrase,
    required String newPassphrase,
  }) async {}

  @override
  Future<SyncRunResult> synchronize({
    required SyncConfig config,
    required SyncSecrets secrets,
    required List<JournalEvent> pendingEvents,
    required List<SymptomEntry> currentEntries,
  }) async {
    final uploadedEntries = currentEntries.toList();
    for (final event in pendingEvents) {
      if (event.type == JournalEventType.upsertEntry && event.entry != null) {
        final index =
            uploadedEntries.indexWhere((item) => item.id == event.entryId);
        if (index == -1) {
          uploadedEntries.add(event.entry!);
        } else {
          uploadedEntries[index] = event.entry!;
        }
      }
      if (event.type == JournalEventType.deleteEntry) {
        uploadedEntries.removeWhere((item) => item.id == event.entryId);
      }
    }
    uploadedEntries.sort((left, right) => right.startAt.compareTo(left.startAt));

    return SyncRunResult(
      entries: uploadedEntries,
      syncedAt: DateTime(2026, 3, 27, 12),
    );
  }
}
