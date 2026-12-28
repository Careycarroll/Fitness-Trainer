import 'package:drift/drift.dart';

class WorkoutSessions extends Table {
  TextColumn get id => text()();
  TextColumn get date => text()();
  TextColumn get startedAt => text().nullable()();
  TextColumn get completedAt => text().nullable()();
  TextColumn get title => text()();
  TextColumn get source => text().withDefault(const Constant('custom'))();
  TextColumn get status => text().withDefault(const Constant('planned'))();
  TextColumn get planId => text().nullable()();
  TextColumn get planSessionId => text().nullable()();
  TextColumn get templateId => text().nullable()();
  TextColumn get equipmentProfileId => text().nullable()();
  TextColumn get location => text().nullable()();
  RealColumn get sessionRpe => real().nullable()();
  RealColumn get bodyweightKg => real().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class WorkoutBlocks extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  IntColumn get orderIndex => integer()();
  TextColumn get blockType => text().withDefault(const Constant('straight'))();
  TextColumn get title => text().nullable()();
  IntColumn get timeCapSec => integer().nullable()();
  IntColumn get roundsTarget => integer().nullable()();
  IntColumn get roundsCompleted => integer().nullable()();
  IntColumn get extraReps => integer().nullable()();
  IntColumn get durationSec => integer().nullable()();
  IntColumn get restBetweenRoundsSec => integer().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LoggedSets extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  TextColumn get blockId => text()();
  TextColumn get exerciseId => text()();
  IntColumn get orderIndex => integer()();
  TextColumn get setType => text().withDefault(const Constant('working'))();
  RealColumn get weightKg => real().nullable()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSec => integer().nullable()();
  RealColumn get distanceM => real().nullable()();
  RealColumn get rir => real().nullable()();
  IntColumn get restSec => integer().nullable()();
  IntColumn get isComplete => integer().withDefault(const Constant(0))();
  TextColumn get completedAt => text().nullable()();
  IntColumn get isPr => integer().withDefault(const Constant(0))();
  TextColumn get parentSetId => text().nullable()();
  IntColumn get dropIndex => integer().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class EquipmentProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get availableJson => text().withDefault(const Constant('[]'))();
  BoolColumn get isCustom => boolean().withDefault(const Constant(true))();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  TextColumn get updatedAt => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class UserSettings extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class WorkoutTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get summary => text().withDefault(const Constant(''))();
  TextColumn get exerciseIdsJson => text().withDefault(const Constant('[]'))();
  TextColumn get rawTemplateJson => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class BodyMetrics extends Table {
  TextColumn get id => text()();
  TextColumn get date => text()();
  RealColumn get weightKg => real()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MealLogs extends Table {
  TextColumn get id => text()();
  TextColumn get date => text()();
  TextColumn get name => text()();
  TextColumn get mealSlot => text().withDefault(const Constant('meal'))();
  IntColumn get calories => integer().withDefault(const Constant(0))();
  IntColumn get proteinG => integer().withDefault(const Constant(0))();
  IntColumn get carbsG => integer().withDefault(const Constant(0))();
  IntColumn get fatG => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CustomExercises extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get primaryMuscle => text()();
  TextColumn get secondaryMusclesJson => text().withDefault(const Constant('[]'))();
  TextColumn get pattern => text().withDefault(const Constant('isolation'))();
  TextColumn get equipmentJson => text().withDefault(const Constant('["bodyweight"]'))();
  TextColumn get trackingType => text().withDefault(const Constant('weight_reps'))();
  IntColumn get repLow => integer().nullable()();
  IntColumn get repHigh => integer().nullable()();
  IntColumn get restSeconds => integer().withDefault(const Constant(90))();
  TextColumn get instructions => text().nullable()();
  TextColumn get createdAt => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
