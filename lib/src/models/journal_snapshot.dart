import 'journal_event.dart';
import 'symptom_entry.dart';
import 'sync_config.dart';

class JournalSnapshot {
  const JournalSnapshot({
    required this.entries,
    required this.pendingEvents,
    required this.deviceId,
    this.syncConfig,
    this.lastSyncedAt,
  });

  final List<SymptomEntry> entries;
  final List<JournalEvent> pendingEvents;
  final String deviceId;
  final SyncConfig? syncConfig;
  final DateTime? lastSyncedAt;

  static const empty = JournalSnapshot(
    entries: <SymptomEntry>[],
    pendingEvents: <JournalEvent>[],
    deviceId: '',
  );

  JournalSnapshot copyWith({
    List<SymptomEntry>? entries,
    List<JournalEvent>? pendingEvents,
    String? deviceId,
    SyncConfig? syncConfig,
    DateTime? lastSyncedAt,
    bool clearSyncConfig = false,
    bool clearLastSyncedAt = false,
  }) {
    return JournalSnapshot(
      entries: entries ?? this.entries,
      pendingEvents: pendingEvents ?? this.pendingEvents,
      deviceId: deviceId ?? this.deviceId,
      syncConfig: clearSyncConfig ? null : (syncConfig ?? this.syncConfig),
      lastSyncedAt:
          clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'entries': entries.map((entry) => entry.toJson()).toList(),
      'pendingEvents': pendingEvents.map((event) => event.toJson()).toList(),
      'deviceId': deviceId,
      'syncConfig': syncConfig?.toJson(),
      'lastSyncedAt': lastSyncedAt?.toIso8601String(),
    };
  }

  static JournalSnapshot fromJson(Map<String, dynamic> json) {
    return JournalSnapshot(
      entries: ((json['entries'] as List<dynamic>?) ?? const <dynamic>[])
          .map((item) => SymptomEntry.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      pendingEvents:
          ((json['pendingEvents'] as List<dynamic>?) ?? const <dynamic>[])
              .map((item) => JournalEvent.fromJson(item as Map<String, dynamic>))
              .toList(growable: false),
      deviceId: (json['deviceId'] as String?) ?? '',
      syncConfig: json['syncConfig'] == null
          ? null
          : SyncConfig.fromJson(json['syncConfig'] as Map<String, dynamic>),
      lastSyncedAt: json['lastSyncedAt'] == null
          ? null
          : DateTime.parse(json['lastSyncedAt'] as String),
    );
  }
}
