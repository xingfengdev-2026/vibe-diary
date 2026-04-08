import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/journal_snapshot.dart';
import '../models/symptom_entry.dart';

abstract class JournalStore {
  Future<JournalSnapshot> loadSnapshot();

  Future<void> saveSnapshot(JournalSnapshot snapshot);
}

class LocalJournalStore implements JournalStore {
  LocalJournalStore({Future<Directory> Function()? directoryResolver})
      : _directoryResolver = directoryResolver ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryResolver;

  @override
  Future<JournalSnapshot> loadSnapshot() async {
    final file = await _snapshotFile();
    if (await file.exists()) {
      final raw = await file.readAsString();
      if (raw.trim().isNotEmpty) {
        return JournalSnapshot.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      }
    }

    final legacyFile = await _legacyEntriesFile();
    if (await legacyFile.exists()) {
      final raw = await legacyFile.readAsString();
      if (raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final entries = ((decoded['entries'] as List<dynamic>?) ?? const [])
            .map((item) => SymptomEntry.fromJson(item as Map<String, dynamic>))
            .toList(growable: false);
        return JournalSnapshot(
          entries: entries,
          pendingEvents: const [],
          deviceId: '',
        );
      }
    }

    return JournalSnapshot.empty;
  }

  @override
  Future<void> saveSnapshot(JournalSnapshot snapshot) async {
    final file = await _snapshotFile();
    final payload = const JsonEncoder.withIndent('  ').convert(snapshot.toJson());
    await file.writeAsString(payload);
  }

  Future<File> _snapshotFile() async {
    final dataDirectory = await _dataDirectory();
    return File(
      '${dataDirectory.path}${Platform.pathSeparator}journal_snapshot.json',
    );
  }

  Future<File> _legacyEntriesFile() async {
    final dataDirectory = await _dataDirectory();
    return File(
      '${dataDirectory.path}${Platform.pathSeparator}symptom_entries.json',
    );
  }

  Future<Directory> _dataDirectory() async {
    final rootDirectory = await _directoryResolver();
    final dataDirectory = Directory(
      '${rootDirectory.path}${Platform.pathSeparator}data',
    );
    if (!await dataDirectory.exists()) {
      await dataDirectory.create(recursive: true);
    }
    return dataDirectory;
  }
}
