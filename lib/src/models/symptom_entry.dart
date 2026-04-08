class SymptomEntry {
  SymptomEntry({
    required this.id,
    required this.bodyArea,
    required this.symptom,
    required this.intensity,
    required this.startAt,
    required this.updatedAt,
    this.endAt,
    this.place,
    this.accompanyingSymptoms,
    this.notes = '',
  });

  final String id;
  final String bodyArea;
  final String symptom;
  final int intensity;
  final DateTime startAt;
  final DateTime? endAt;
  final DateTime updatedAt;
  final String? place;
  final String? accompanyingSymptoms;
  final String notes;

  bool get isOngoing => endAt == null;

  Duration? get duration => endAt?.difference(startAt);

  SymptomEntry copyWith({
    String? id,
    String? bodyArea,
    String? symptom,
    int? intensity,
    DateTime? startAt,
    DateTime? endAt,
    DateTime? updatedAt,
    String? place,
    String? accompanyingSymptoms,
    String? notes,
    bool clearEndAt = false,
    bool clearPlace = false,
    bool clearAccompanyingSymptoms = false,
  }) {
    return SymptomEntry(
      id: id ?? this.id,
      bodyArea: bodyArea ?? this.bodyArea,
      symptom: symptom ?? this.symptom,
      intensity: intensity ?? this.intensity,
      startAt: startAt ?? this.startAt,
      endAt: clearEndAt ? null : (endAt ?? this.endAt),
      updatedAt: updatedAt ?? this.updatedAt,
      place: clearPlace ? null : (place ?? this.place),
      accompanyingSymptoms: clearAccompanyingSymptoms
          ? null
          : (accompanyingSymptoms ?? this.accompanyingSymptoms),
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'bodyArea': bodyArea,
      'symptom': symptom,
      'intensity': intensity,
      'startAt': startAt.toIso8601String(),
      'endAt': endAt?.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'place': place,
      'accompanyingSymptoms': accompanyingSymptoms,
      'notes': notes,
    };
  }

  static SymptomEntry fromJson(Map<String, dynamic> json) {
    final intensity = _decodeIntensity(json);
    return SymptomEntry(
      id: json['id'] as String,
      bodyArea: (json['bodyArea'] as String?) ?? '',
      symptom: (json['symptom'] as String?) ?? '',
      intensity: intensity,
      startAt: DateTime.parse(json['startAt'] as String),
      endAt: json['endAt'] == null
          ? null
          : DateTime.parse(json['endAt'] as String),
      updatedAt: json['updatedAt'] == null
          ? DateTime.parse(json['startAt'] as String)
          : DateTime.parse(json['updatedAt'] as String),
      place: json['place'] as String?,
      accompanyingSymptoms: json['accompanyingSymptoms'] as String?,
      notes: (json['notes'] as String?) ?? '',
    );
  }

  static String createId() => DateTime.now().microsecondsSinceEpoch.toString();

  static int _decodeIntensity(Map<String, dynamic> json) {
    final rawIntensity = json['intensity'];
    if (rawIntensity is int) {
      return rawIntensity.clamp(1, 10);
    }

    final legacy = json['level'];
    if (legacy is String) {
      return switch (legacy) {
        'mild' => 2,
        'noticeable' => 4,
        'moderate' => 6,
        'strong' => 8,
        'severe' => 10,
        _ => 5,
      };
    }

    return 5;
  }
}
