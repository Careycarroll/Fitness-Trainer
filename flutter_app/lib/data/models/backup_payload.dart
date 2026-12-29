import 'dart:convert';

class BackupSession {
  final String id;
  final String date;
  final String? startedAt;
  final String? completedAt;
  final String title;
  final String source;
  final String status;
  final String? planId;
  final String? planSessionId;
  final String? templateId;
  final String? equipmentProfileId;
  final String? location;
  final double? sessionRpe;
  final double? bodyweightKg;
  final String? notes;
  final String updatedAt;
  final String? deviceId;

  const BackupSession({
    required this.id,
    required this.date,
    this.startedAt,
    this.completedAt,
    required this.title,
    this.source = 'custom',
    this.status = 'planned',
    this.planId,
    this.planSessionId,
    this.templateId,
    this.equipmentProfileId,
    this.location,
    this.sessionRpe,
    this.bodyweightKg,
    this.notes,
    this.updatedAt = '',
    this.deviceId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'startedAt': startedAt,
        'completedAt': completedAt,
        'title': title,
        'source': source,
        'status': status,
        'planId': planId,
        'planSessionId': planSessionId,
        'templateId': templateId,
        'equipmentProfileId': equipmentProfileId,
        'location': location,
        'sessionRpe': sessionRpe,
        'bodyweightKg': bodyweightKg,
        'notes': notes,
        'updatedAt': updatedAt,
        'deviceId': deviceId,
      };

  factory BackupSession.fromJson(Map<String, dynamic> j) => BackupSession(
        id: j['id'] as String,
        date: j['date'] as String,
        startedAt: j['startedAt'] as String?,
        completedAt: j['completedAt'] as String?,
        title: j['title'] as String,
        source: (j['source'] as String?) ?? 'custom',
        status: (j['status'] as String?) ?? 'planned',
        planId: j['planId'] as String?,
        planSessionId: j['planSessionId'] as String?,
        templateId: j['templateId'] as String?,
        equipmentProfileId: j['equipmentProfileId'] as String?,
        location: j['location'] as String?,
        sessionRpe: (j['sessionRpe'] as num?)?.toDouble(),
        bodyweightKg: (j['bodyweightKg'] as num?)?.toDouble(),
        notes: j['notes'] as String?,
        updatedAt: (j['updatedAt'] as String?) ?? '',
        deviceId: j['deviceId'] as String?,
      );
}

class BackupBlock {
  final String id;
  final String sessionId;
  final int orderIndex;
  final String blockType;
  final String? title;
  final int? timeCapSec;
  final int? roundsTarget;
  final int? roundsCompleted;
  final int? extraReps;
  final int? durationSec;
  final int? restBetweenRoundsSec;
  final String? notes;

  const BackupBlock({
    required this.id,
    required this.sessionId,
    required this.orderIndex,
    this.blockType = 'straight',
    this.title,
    this.timeCapSec,
    this.roundsTarget,
    this.roundsCompleted,
    this.extraReps,
    this.durationSec,
    this.restBetweenRoundsSec,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'orderIndex': orderIndex,
        'blockType': blockType,
        'title': title,
        'timeCapSec': timeCapSec,
        'roundsTarget': roundsTarget,
        'roundsCompleted': roundsCompleted,
        'extraReps': extraReps,
        'durationSec': durationSec,
        'restBetweenRoundsSec': restBetweenRoundsSec,
        'notes': notes,
      };

  factory BackupBlock.fromJson(Map<String, dynamic> j) => BackupBlock(
        id: j['id'] as String,
        sessionId: j['sessionId'] as String,
        orderIndex: (j['orderIndex'] as num).toInt(),
        blockType: (j['blockType'] as String?) ?? 'straight',
        title: j['title'] as String?,
        timeCapSec: (j['timeCapSec'] as num?)?.toInt(),
        roundsTarget: (j['roundsTarget'] as num?)?.toInt(),
        roundsCompleted: (j['roundsCompleted'] as num?)?.toInt(),
        extraReps: (j['extraReps'] as num?)?.toInt(),
        durationSec: (j['durationSec'] as num?)?.toInt(),
        restBetweenRoundsSec: (j['restBetweenRoundsSec'] as num?)?.toInt(),
        notes: j['notes'] as String?,
      );
}

class BackupSet {
  final String id;
  final String sessionId;
  final String blockId;
  final String exerciseId;
  final int orderIndex;
  final String setType;
  final double? weightKg;
  final int? reps;
  final int? durationSec;
  final double? distanceM;
  final double? rir;
  final int? restSec;
  final int isComplete;
  final String? completedAt;
  final int isPr;
  final String? parentSetId;
  final int? dropIndex;
  final String? notes;
  final String updatedAt;
  final String? deviceId;

  const BackupSet({
    required this.id,
    required this.sessionId,
    required this.blockId,
    required this.exerciseId,
    required this.orderIndex,
    this.setType = 'working',
    this.weightKg,
    this.reps,
    this.durationSec,
    this.distanceM,
    this.rir,
    this.restSec,
    this.isComplete = 0,
    this.completedAt,
    this.isPr = 0,
    this.parentSetId,
    this.dropIndex,
    this.notes,
    this.updatedAt = '',
    this.deviceId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'blockId': blockId,
        'exerciseId': exerciseId,
        'orderIndex': orderIndex,
        'setType': setType,
        'weightKg': weightKg,
        'reps': reps,
        'durationSec': durationSec,
        'distanceM': distanceM,
        'rir': rir,
        'restSec': restSec,
        'isComplete': isComplete,
        'completedAt': completedAt,
        'isPr': isPr,
        'parentSetId': parentSetId,
        'dropIndex': dropIndex,
        'notes': notes,
        'updatedAt': updatedAt,
        'deviceId': deviceId,
      };

  factory BackupSet.fromJson(Map<String, dynamic> j) => BackupSet(
        id: j['id'] as String,
        sessionId: j['sessionId'] as String,
        blockId: j['blockId'] as String,
        exerciseId: j['exerciseId'] as String,
        orderIndex: (j['orderIndex'] as num).toInt(),
        setType: (j['setType'] as String?) ?? 'working',
        weightKg: (j['weightKg'] as num?)?.toDouble(),
        reps: (j['reps'] as num?)?.toInt(),
        durationSec: (j['durationSec'] as num?)?.toInt(),
        distanceM: (j['distanceM'] as num?)?.toDouble(),
        rir: (j['rir'] as num?)?.toDouble(),
        restSec: (j['restSec'] as num?)?.toInt(),
        isComplete: (j['isComplete'] as num?)?.toInt() ?? 0,
        completedAt: j['completedAt'] as String?,
        isPr: (j['isPr'] as num?)?.toInt() ?? 0,
        parentSetId: j['parentSetId'] as String?,
        dropIndex: (j['dropIndex'] as num?)?.toInt(),
        notes: j['notes'] as String?,
        updatedAt: (j['updatedAt'] as String?) ?? '',
        deviceId: j['deviceId'] as String?,
      );
}

class BackupProfile {
  final String id;
  final String name;
  final List<String> available;
  final bool isCustom;
  final bool isActive;
  final String updatedAt;

  const BackupProfile({
    required this.id,
    required this.name,
    required this.available,
    this.isCustom = true,
    this.isActive = false,
    this.updatedAt = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'available': available,
        'isCustom': isCustom,
        'isActive': isActive,
        'updatedAt': updatedAt,
      };

  factory BackupProfile.fromJson(Map<String, dynamic> j) => BackupProfile(
        id: j['id'] as String,
        name: j['name'] as String,
        available: (j['available'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        isCustom: (j['isCustom'] as bool?) ?? true,
        isActive: (j['isActive'] as bool?) ?? false,
        updatedAt: (j['updatedAt'] as String?) ?? '',
      );
}

class BackupTemplate {
  final String id;
  final String name;
  final String summary;
  final List<String> exerciseIds;
  final String? rawTemplateJson;

  const BackupTemplate({
    required this.id,
    required this.name,
    this.summary = '',
    this.exerciseIds = const [],
    this.rawTemplateJson,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'summary': summary,
        'exerciseIds': exerciseIds,
        'rawTemplateJson': rawTemplateJson,
      };

  factory BackupTemplate.fromJson(Map<String, dynamic> j) => BackupTemplate(
        id: j['id'] as String,
        name: j['name'] as String,
        summary: (j['summary'] as String?) ?? '',
        exerciseIds: (j['exerciseIds'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        rawTemplateJson: j['rawTemplateJson'] as String?,
      );
}

class BackupBodyMetric {
  final String id;
  final String date;
  final double weightKg;
  final String updatedAt;
  final String? deviceId;

  const BackupBodyMetric({
    required this.id,
    required this.date,
    required this.weightKg,
    this.updatedAt = '',
    this.deviceId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'weightKg': weightKg,
        'updatedAt': updatedAt,
        'deviceId': deviceId,
      };

  factory BackupBodyMetric.fromJson(Map<String, dynamic> j) => BackupBodyMetric(
        id: j['id'] as String,
        date: j['date'] as String,
        weightKg: (j['weightKg'] as num).toDouble(),
        updatedAt: (j['updatedAt'] as String?) ?? '',
        deviceId: j['deviceId'] as String?,
      );
}

class BackupMeal {
  final String id;
  final String date;
  final String name;
  final String mealSlot;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String updatedAt;
  final String? deviceId;

  const BackupMeal({
    required this.id,
    required this.date,
    required this.name,
    this.mealSlot = 'meal',
    this.calories = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
    this.updatedAt = '',
    this.deviceId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'name': name,
        'mealSlot': mealSlot,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'updatedAt': updatedAt,
        'deviceId': deviceId,
      };

  factory BackupMeal.fromJson(Map<String, dynamic> j) => BackupMeal(
        id: j['id'] as String,
        date: j['date'] as String,
        name: j['name'] as String,
        mealSlot: (j['mealSlot'] as String?) ?? 'meal',
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        proteinG: (j['proteinG'] as num?)?.toInt() ?? 0,
        carbsG: (j['carbsG'] as num?)?.toInt() ?? 0,
        fatG: (j['fatG'] as num?)?.toInt() ?? 0,
        updatedAt: (j['updatedAt'] as String?) ?? '',
        deviceId: j['deviceId'] as String?,
      );
}

class BackupCustomExercise {
  final String id;
  final String name;
  final String primaryMuscle;
  final List<String> secondaryMuscles;
  final String pattern;
  final List<String> equipment;
  final String trackingType;
  final int? repLow;
  final int? repHigh;
  final int restSeconds;
  final String? instructions;
  final String createdAt;
  final int fatigueCost;
  final String loadType;
  final bool isCompound;
  final List<String> jointLoad;

  const BackupCustomExercise({
    required this.id,
    required this.name,
    required this.primaryMuscle,
    this.secondaryMuscles = const [],
    this.pattern = 'isolation',
    this.equipment = const ['bodyweight'],
    this.trackingType = 'weight_reps',
    this.repLow,
    this.repHigh,
    this.restSeconds = 90,
    this.instructions,
    this.createdAt = '',
    this.fatigueCost = 2,
    this.loadType = 'external',
    this.isCompound = false,
    this.jointLoad = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'primaryMuscle': primaryMuscle,
        'secondaryMuscles': secondaryMuscles,
        'pattern': pattern,
        'equipment': equipment,
        'trackingType': trackingType,
        'repLow': repLow,
        'repHigh': repHigh,
        'restSeconds': restSeconds,
        'instructions': instructions,
        'createdAt': createdAt,
        'fatigueCost': fatigueCost,
        'loadType': loadType,
        'isCompound': isCompound,
        'jointLoad': jointLoad,
      };

  factory BackupCustomExercise.fromJson(Map<String, dynamic> j) => BackupCustomExercise(
        id: j['id'] as String,
        name: j['name'] as String,
        primaryMuscle: (j['primaryMuscle'] as String?) ?? 'chest',
        secondaryMuscles: (j['secondaryMuscles'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        pattern: (j['pattern'] as String?) ?? 'isolation',
        equipment: (j['equipment'] as List<dynamic>? ?? const ['bodyweight'])
            .map((e) => e.toString())
            .toList(),
        trackingType: (j['trackingType'] as String?) ?? 'weight_reps',
        repLow: (j['repLow'] as num?)?.toInt(),
        repHigh: (j['repHigh'] as num?)?.toInt(),
        restSeconds: (j['restSeconds'] as num?)?.toInt() ?? 90,
        instructions: j['instructions'] as String?,
        createdAt: (j['createdAt'] as String?) ?? '',
        fatigueCost: (j['fatigueCost'] as num?)?.toInt() ?? 2,
        loadType: (j['loadType'] as String?) ?? 'external',
        isCompound: (j['isCompound'] as bool?) ?? false,
        jointLoad: (j['jointLoad'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class BackupExerciseGymSetup {
  final String exerciseId;
  final String equipmentProfileId;
  final String setupNote;
  final String updatedAt;

  const BackupExerciseGymSetup({
    required this.exerciseId,
    required this.equipmentProfileId,
    required this.setupNote,
    this.updatedAt = '',
  });

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'equipmentProfileId': equipmentProfileId,
        'setupNote': setupNote,
        'updatedAt': updatedAt,
      };

  factory BackupExerciseGymSetup.fromJson(Map<String, dynamic> j) =>
      BackupExerciseGymSetup(
        exerciseId: j['exerciseId'] as String,
        equipmentProfileId: j['equipmentProfileId'] as String,
        setupNote: (j['setupNote'] as String?) ?? '',
        updatedAt: (j['updatedAt'] as String?) ?? '',
      );
}

class BackupPayload {
  final int version;
  final String exportedAt;
  final String? deviceId;
  final Map<String, String> tombstones;
  final List<BackupSession> sessions;
  final List<BackupBlock> blocks;
  final List<BackupSet> sets;
  final List<BackupProfile> profiles;
  final Map<String, String> settings;
  final List<BackupTemplate> templates;
  final List<BackupBodyMetric> bodyMetrics;
  final List<BackupMeal> meals;
  final List<BackupCustomExercise> customExercises;
  final List<BackupExerciseGymSetup> exerciseGymSetups;

  const BackupPayload({
    this.version = 3,
    required this.exportedAt,
    this.deviceId,
    this.tombstones = const {},
    this.sessions = const [],
    this.blocks = const [],
    this.sets = const [],
    this.profiles = const [],
    this.settings = const {},
    this.templates = const [],
    this.bodyMetrics = const [],
    this.meals = const [],
    this.customExercises = const [],
    this.exerciseGymSetups = const [],
  });

  BackupPayload copyWith({
    int? version,
    String? exportedAt,
    String? deviceId,
    Map<String, String>? tombstones,
    List<BackupSession>? sessions,
    List<BackupBlock>? blocks,
    List<BackupSet>? sets,
    List<BackupProfile>? profiles,
    Map<String, String>? settings,
    List<BackupTemplate>? templates,
    List<BackupBodyMetric>? bodyMetrics,
    List<BackupMeal>? meals,
    List<BackupCustomExercise>? customExercises,
    List<BackupExerciseGymSetup>? exerciseGymSetups,
  }) =>
      BackupPayload(
        version: version ?? this.version,
        exportedAt: exportedAt ?? this.exportedAt,
        deviceId: deviceId ?? this.deviceId,
        tombstones: tombstones ?? this.tombstones,
        sessions: sessions ?? this.sessions,
        blocks: blocks ?? this.blocks,
        sets: sets ?? this.sets,
        profiles: profiles ?? this.profiles,
        settings: settings ?? this.settings,
        templates: templates ?? this.templates,
        bodyMetrics: bodyMetrics ?? this.bodyMetrics,
        meals: meals ?? this.meals,
        customExercises: customExercises ?? this.customExercises,
        exerciseGymSetups: exerciseGymSetups ?? this.exerciseGymSetups,
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'exportedAt': exportedAt,
        'deviceId': deviceId,
        'tombstones': tombstones,
        'sessions': sessions.map((e) => e.toJson()).toList(),
        'blocks': blocks.map((e) => e.toJson()).toList(),
        'sets': sets.map((e) => e.toJson()).toList(),
        'profiles': profiles.map((e) => e.toJson()).toList(),
        'settings': settings,
        'templates': templates.map((e) => e.toJson()).toList(),
        'bodyMetrics': bodyMetrics.map((e) => e.toJson()).toList(),
        'meals': meals.map((e) => e.toJson()).toList(),
        'customExercises': customExercises.map((e) => e.toJson()).toList(),
        'exerciseGymSetups': exerciseGymSetups.map((e) => e.toJson()).toList(),
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupPayload.fromJson(Map<String, dynamic> j) => BackupPayload(
        version: (j['version'] as num?)?.toInt() ?? 2,
        exportedAt: (j['exportedAt'] as String?) ?? '',
        deviceId: j['deviceId'] as String?,
        tombstones: (j['tombstones'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, v.toString())),
        sessions: (j['sessions'] as List<dynamic>? ?? [])
            .map((e) => BackupSession.fromJson(e as Map<String, dynamic>))
            .toList(),
        blocks: (j['blocks'] as List<dynamic>? ?? [])
            .map((e) => BackupBlock.fromJson(e as Map<String, dynamic>))
            .toList(),
        sets: (j['sets'] as List<dynamic>? ?? [])
            .map((e) => BackupSet.fromJson(e as Map<String, dynamic>))
            .toList(),
        profiles: (j['profiles'] as List<dynamic>? ?? [])
            .map((e) => BackupProfile.fromJson(e as Map<String, dynamic>))
            .toList(),
        settings: (j['settings'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, v.toString())),
        templates: (j['templates'] as List<dynamic>? ?? [])
            .map((e) => BackupTemplate.fromJson(e as Map<String, dynamic>))
            .toList(),
        bodyMetrics: (j['bodyMetrics'] as List<dynamic>? ?? [])
            .map((e) => BackupBodyMetric.fromJson(e as Map<String, dynamic>))
            .toList(),
        meals: (j['meals'] as List<dynamic>? ?? [])
            .map((e) => BackupMeal.fromJson(e as Map<String, dynamic>))
            .toList(),
        customExercises: (j['customExercises'] as List<dynamic>? ?? [])
            .map((e) => BackupCustomExercise.fromJson(e as Map<String, dynamic>))
            .toList(),
        exerciseGymSetups: (j['exerciseGymSetups'] as List<dynamic>? ?? const [])
            .map((e) => BackupExerciseGymSetup.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
