import 'symptom_entry.dart';

enum JournalEventType {
  upsertEntry,
  deleteEntry;
}

class JournalEvent {
  const JournalEvent({
    required this.id,
    required this.type,
    required this.entryId,
    required this.deviceId,
    required this.createdAt,
    this.entry,
  });

  final String id;
  final JournalEventType type;
  final String entryId;
  final String deviceId;
  final DateTime createdAt;
  final SymptomEntry? entry;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'type': type.name,
      'entryId': entryId,
      'deviceId': deviceId,
      'createdAt': createdAt.toIso8601String(),
      'entry': entry?.toJson(),
    };
  }

  static JournalEvent fromJson(Map<String, dynamic> json) {
    return JournalEvent(
      id: json['id'] as String,
      type: JournalEventType.values.byName(json['type'] as String),
      entryId: json['entryId'] as String,
      deviceId: json['deviceId'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      entry: json['entry'] == null
          ? null
          : SymptomEntry.fromJson(json['entry'] as Map<String, dynamic>),
    );
  }

  static String createId(String deviceId) {
    final micros = DateTime.now().microsecondsSinceEpoch;
    return '$deviceId-$micros';
  }
}
