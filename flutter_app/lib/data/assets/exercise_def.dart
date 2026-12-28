class ExerciseDef {
  final String id;
  final String name;
  final String pattern;
  final String? loadType;
  final List<String> equipment;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final int fatigueCost;
  final int skill;
  final int defaultRIR;
  final int restSeconds;
  final bool warmupRequired;
  final bool unilateral;
  final bool selectable;
  final bool isCompound;
  final String trackingType;
  final String scoring;
  final String? exerciseFamily;
  final List<String> jointLoad;
  final int? repLow;
  final int? repHigh;
  final String? sourceFile;
  final String? position;

  const ExerciseDef({
    required this.id,
    required this.name,
    this.pattern = 'isolation',
    this.loadType,
    this.equipment = const [],
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
    this.fatigueCost = 2,
    this.skill = 2,
    this.defaultRIR = 2,
    this.restSeconds = 90,
    this.warmupRequired = false,
    this.unilateral = false,
    this.selectable = true,
    this.isCompound = false,
    this.trackingType = 'weight_reps',
    this.scoring = 'load',
    this.exerciseFamily,
    this.jointLoad = const [],
    this.repLow,
    this.repHigh,
    this.sourceFile,
    this.position,
  });

  factory ExerciseDef.fromJson(Map<String, dynamic> j) => ExerciseDef(
        id: j['id'] as String,
        name: j['name'] as String,
        pattern: (j['pattern'] as String?) ?? 'isolation',
        loadType: j['loadType'] as String?,
        equipment: _strList(j['equipment']),
        primaryMuscles: _strList(j['primaryMuscles']),
        secondaryMuscles: _strList(j['secondaryMuscles']),
        fatigueCost: (j['fatigueCost'] as num?)?.toInt() ?? 2,
        skill: (j['skill'] as num?)?.toInt() ?? 2,
        defaultRIR: (j['defaultRIR'] as num?)?.toInt() ?? 2,
        restSeconds: (j['restSeconds'] as num?)?.toInt() ?? 90,
        warmupRequired: (j['warmupRequired'] as bool?) ?? false,
        unilateral: (j['unilateral'] as bool?) ?? false,
        selectable: (j['selectable'] as bool?) ?? true,
        isCompound: (j['isCompound'] as bool?) ?? false,
        trackingType: (j['trackingType'] as String?) ?? 'weight_reps',
        scoring: (j['scoring'] as String?) ?? 'load',
        exerciseFamily: j['exerciseFamily'] as String?,
        jointLoad: _strList(j['jointLoad']),
        repLow: (j['repLow'] as num?)?.toInt(),
        repHigh: (j['repHigh'] as num?)?.toInt(),
        sourceFile: j['sourceFile'] as String?,
        position: j['position'] as String?,
      );

  static List<String> _strList(dynamic v) =>
      (v as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
}
