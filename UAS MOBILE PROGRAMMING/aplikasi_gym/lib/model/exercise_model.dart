class ExerciseModel {
  final String exerciseId;
  final String name;
  final String gifUrl;
  final List<String> bodyParts;
  final String muscle;
  final List<String> targetMuscles;
  final List<String> secondaryMuscles;
  final String equipment;
  final List<String> equipments;
  final String difficulty;
  final String instructions;
  final List<String> instructionsList;
  final String type;
  final String safetyInfo;
  final List<String> images;

  const ExerciseModel({
    this.exerciseId = '',
    required this.name,
    this.gifUrl = '',
    this.bodyParts = const [],
    this.muscle = 'General',
    this.targetMuscles = const [],
    this.secondaryMuscles = const [],
    this.equipment = 'Not provided',
    this.equipments = const [],
    this.difficulty = 'Unknown',
    this.instructions = '',
    this.instructionsList = const [],
    this.type = '',
    this.safetyInfo = '',
    this.images = const [],
  });

  static bool _isNetworkImage(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((item) => item?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      if (raw.contains(',')) {
        return raw
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return [raw.trim()];
    }
    return const [];
  }

  static List<String> parseInstructions(dynamic value) {
    if (value is String) {
      return value
          .split(RegExp(r'[\r\n]+'))
          .map(
            (s) => s
                .replaceFirst(
                  RegExp(
                    r'^\s*(?:Step\s*:?\s*\d+[:.)]?|\d+[.)])\s*',
                    caseSensitive: false,
                  ),
                  '',
                )
                .trim(),
          )
          .where((s) => s.isNotEmpty && s != 'No instructions provided.')
          .toList();
    }
    if (value is List) return value.expand(parseInstructions).toList();
    if (value is Map) {
      return parseInstructions(
        value['instructions'] ??
            value['steps'] ??
            value['description'] ??
            value['text'],
      );
    }
    return [];
  }

  factory ExerciseModel.fromJson(Map<String, dynamic> json) {
    String text(String key, String fallback) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty
          ? value.trim()
          : fallback;
    }

    final exerciseId = text('exerciseId', text('id', ''));
    final name = text('name', 'Unknown Exercise');
    final gifUrl = text('gifUrl', '');

    final bodyParts = _parseStringList(json['bodyParts']);
    final rawEquipments = json['equipments'];
    final equipments = rawEquipments is List
        ? rawEquipments
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : const <String>[];

    final legacyEquipment = text('equipment', '');
    final equipmentText = equipments.isNotEmpty
        ? equipments.join(', ')
        : (legacyEquipment.isNotEmpty ? legacyEquipment : 'Not provided');

    final rawTargetMuscles = json['targetMuscles'];
    final targetMuscles = rawTargetMuscles is List
        ? rawTargetMuscles
              .whereType<String>()
              .map((m) => m.trim())
              .where((m) => m.isNotEmpty)
              .toList()
        : const <String>[];

    final secondaryMuscles = _parseStringList(json['secondaryMuscles']);
    final instructionsList = parseInstructions(
      json['instructions'] ?? json['instructionsList'],
    );

    final muscleText = targetMuscles.isNotEmpty
        ? targetMuscles.join(', ')
        : text('muscle', 'General');

    final instructionsText = instructionsList.isNotEmpty
        ? instructionsList.join('\n')
        : '';

    List<String> imagesList = const [];
    if (_isNetworkImage(gifUrl)) {
      imagesList = [gifUrl];
    } else if (json['images'] is List) {
      imagesList = (json['images'] as List)
          .whereType<String>()
          .map((s) => s.trim())
          .where(_isNetworkImage)
          .toList();
    }

    return ExerciseModel(
      exerciseId: exerciseId,
      name: name,
      gifUrl: gifUrl,
      bodyParts: bodyParts,
      muscle: muscleText,
      targetMuscles: targetMuscles,
      secondaryMuscles: secondaryMuscles,
      equipment: equipmentText,
      equipments: equipments,
      difficulty: text('difficulty', 'Unknown'),
      instructions: instructionsText,
      instructionsList: instructionsList,
      type: text('type', ''),
      safetyInfo: text('safety_info', text('safetyInfo', '')),
      images: imagesList,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  Map<String, dynamic> toMap() => {
    'exerciseId': exerciseId,
    'id': exerciseId,
    'name': name,
    'gifUrl': gifUrl,
    'bodyParts': bodyParts,
    'equipments': equipments,
    'equipment': equipment,
    'targetMuscles': targetMuscles,
    'muscle': muscle,
    'secondaryMuscles': secondaryMuscles,
    'instructions': instructionsList.isNotEmpty
        ? instructionsList
        : [instructions],
    'instructionsList': instructionsList,
    'difficulty': difficulty,
    'type': type,
    'safety_info': safetyInfo,
    'images': images,
  };

  String get formattedName {
    if (name.isEmpty) return 'Unknown Exercise';
    return name
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? ''
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  String get primaryTarget {
    if (targetMuscles.isNotEmpty) {
      final t = targetMuscles.first;
      return t.isEmpty ? 'General' : '${t[0].toUpperCase()}${t.substring(1)}';
    }
    return muscle;
  }

  String get primaryBodyPart {
    if (bodyParts.isNotEmpty) {
      final b = bodyParts.first;
      return b.isEmpty ? 'All Body' : '${b[0].toUpperCase()}${b.substring(1)}';
    }
    return 'All Body';
  }
}
