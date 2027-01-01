import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../engine/plate_inventory.dart';
import '../engine/readiness_engine.dart';
import '../engine/reminder_schedule.dart';
import '../engine/workout_logic.dart';
import '../ui/theme/app_theme.dart';
import 'app_providers.dart';
import 'feature_providers.dart';

const List<String> kCanonicalJoints = [
  'shoulder',
  'elbow',
  'wrist',
  'lower_back',
  'hip',
  'knee',
  'ankle',
];

String _formatIsoDateLocal(DateTime dt) =>
    '${dt.year.toString().padLeft(4, '0')}-'
    '${dt.month.toString().padLeft(2, '0')}-'
    '${dt.day.toString().padLeft(2, '0')}';

/// Computes the active avoided joint set from permanent [avoidJoints] plus
/// non-expired [timedAvoidJoints] without allocating inside Riverpod `.select()`.
Set<String> computeEffectiveAvoidJoints(
  List<String> avoidJoints,
  Map<String, String> timedAvoidJoints, [
  DateTime? now,
]) {
  final today = _formatIsoDateLocal(now ?? DateTime.now());
  final active = <String>{...avoidJoints};
  for (final entry in timedAvoidJoints.entries) {
    if (entry.value.compareTo(today) >= 0) {
      active.add(entry.key);
    }
  }
  return active;
}

class AppPreferencesState {
  final String weightUnit;
  final String distanceUnit;
  final AppThemeMode themeMode;
  final AppColorTheme colorTheme;
  final AppAccentColor accentColor;
  final double uiScale;
  final int defaultRestSec;
  final double defaultRir;
  final List<String> avoidJoints;
  final Map<String, String> timedAvoidJoints;
  final double plateIncrementLb;
  final double plateIncrementKg;
  final double barWeightLb;
  final double barWeightKg;
  final int dropSetPct;
  final bool timerBuzzerEnabled;
  final bool timerVoiceEnabled;
  final bool timerNotificationsEnabled;
  final int wodPrepSec;
  final bool keepScreenOn;
  final bool hapticsEnabled;
  final bool volumeKeyCompleteEnabled;
  final bool promptReadinessOnStart;
  final bool showWallboardRirStrip;
  final bool rirAdaptiveRestEnabled;
  final bool gestureShortcutsEnabled;
  final int weeklyDaysTarget;
  final bool showCoachNotes;
  final bool macrosCardCollapsed;
  final AppLightTheme lightTheme;
  final bool autoSwitchThemeByGym;
  final bool colorblindStatusIconsEnabled;
  final bool timerVisualPulseEnabled;
  final bool appLockEnabled;
  final int appLockGraceSec;
  final bool intraSessionAutoregulationEnabled;
  final bool weeklyDigestNotificationsEnabled;
  final bool autoCompleteTimedSets;
  final bool workoutRemindersEnabled;
  final int preferredWorkoutHour;
  final int preferredWorkoutMinute;
  final int workoutLeadMinutes;
  final bool reminderSkipRestDays;
  final bool reminderSkipCompleted;
  final bool mealRemindersEnabled;
  final Map<String, MealSlotReminderConfig> mealSlotReminders;
  final bool weighInReminderEnabled;
  final int weighInHour;
  final int weighInMinute;
  final bool streakReminderEnabled;
  final bool hasPromptedNotifications;
  final bool setupChecklistDismissed;
  final List<String> setupChecklistCompletedIds;

  const AppPreferencesState({
    this.weightUnit = 'lb',
    this.distanceUnit = 'mi',
    this.themeMode = AppThemeMode.dark,
    this.colorTheme = AppColorTheme.slateBlue,
    this.accentColor = AppAccentColor.blue,
    this.uiScale = 1.0,
    this.defaultRestSec = 90,
    this.defaultRir = 2.0,
    this.avoidJoints = const [],
    this.timedAvoidJoints = const {},
    this.plateIncrementLb = 5.0,
    this.plateIncrementKg = 2.5,
    this.barWeightLb = 45.0,
    this.barWeightKg = 20.0,
    this.dropSetPct = 20,
    this.timerBuzzerEnabled = true,
    this.timerVoiceEnabled = true,
    this.timerNotificationsEnabled = true,
    this.wodPrepSec = 5,
    this.keepScreenOn = true,
    this.hapticsEnabled = true,
    this.volumeKeyCompleteEnabled = false,
    this.promptReadinessOnStart = true,
    this.showWallboardRirStrip = true,
    this.rirAdaptiveRestEnabled = true,
    this.gestureShortcutsEnabled = false,
    this.weeklyDaysTarget = 4,
    this.showCoachNotes = true,
    this.macrosCardCollapsed = false,
    this.lightTheme = AppLightTheme.standard,
    this.autoSwitchThemeByGym = false,
    this.colorblindStatusIconsEnabled = false,
    this.timerVisualPulseEnabled = true,
    this.appLockEnabled = false,
    this.appLockGraceSec = 60,
    this.intraSessionAutoregulationEnabled = false,
    this.weeklyDigestNotificationsEnabled = true,
    this.autoCompleteTimedSets = true,
    this.workoutRemindersEnabled = false,
    this.preferredWorkoutHour = 7,
    this.preferredWorkoutMinute = 0,
    this.workoutLeadMinutes = 30,
    this.reminderSkipRestDays = true,
    this.reminderSkipCompleted = true,
    this.mealRemindersEnabled = false,
    this.mealSlotReminders = kDefaultMealSlotReminders,
    this.weighInReminderEnabled = false,
    this.weighInHour = 7,
    this.weighInMinute = 30,
    this.streakReminderEnabled = false,
    this.hasPromptedNotifications = false,
    this.setupChecklistDismissed = false,
    this.setupChecklistCompletedIds = const [],
  });

  AppPreferencesState copyWith({
    String? weightUnit,
    String? distanceUnit,
    AppThemeMode? themeMode,
    AppColorTheme? colorTheme,
    AppAccentColor? accentColor,
    double? uiScale,
    int? defaultRestSec,
    double? defaultRir,
    List<String>? avoidJoints,
    Map<String, String>? timedAvoidJoints,
    double? plateIncrementLb,
    double? plateIncrementKg,
    double? barWeightLb,
    double? barWeightKg,
    int? dropSetPct,
    bool? timerBuzzerEnabled,
    bool? timerVoiceEnabled,
    bool? timerNotificationsEnabled,
    int? wodPrepSec,
    bool? keepScreenOn,
    bool? hapticsEnabled,
    bool? volumeKeyCompleteEnabled,
    bool? promptReadinessOnStart,
    bool? showWallboardRirStrip,
    bool? rirAdaptiveRestEnabled,
    bool? gestureShortcutsEnabled,
    int? weeklyDaysTarget,
    bool? showCoachNotes,
    bool? macrosCardCollapsed,
    AppLightTheme? lightTheme,
    bool? autoSwitchThemeByGym,
    bool? colorblindStatusIconsEnabled,
    bool? timerVisualPulseEnabled,
    bool? appLockEnabled,
    int? appLockGraceSec,
    bool? intraSessionAutoregulationEnabled,
    bool? weeklyDigestNotificationsEnabled,
    bool? autoCompleteTimedSets,
    bool? workoutRemindersEnabled,
    int? preferredWorkoutHour,
    int? preferredWorkoutMinute,
    int? workoutLeadMinutes,
    bool? reminderSkipRestDays,
    bool? reminderSkipCompleted,
    bool? mealRemindersEnabled,
    Map<String, MealSlotReminderConfig>? mealSlotReminders,
    bool? weighInReminderEnabled,
    int? weighInHour,
    int? weighInMinute,
    bool? streakReminderEnabled,
    bool? hasPromptedNotifications,
    bool? setupChecklistDismissed,
    List<String>? setupChecklistCompletedIds,
  }) =>
      AppPreferencesState(
        weightUnit: weightUnit ?? this.weightUnit,
        distanceUnit: distanceUnit ?? this.distanceUnit,
        themeMode: themeMode ?? this.themeMode,
        colorTheme: colorTheme ?? this.colorTheme,
        accentColor: accentColor ?? this.accentColor,
        uiScale: uiScale ?? this.uiScale,
        defaultRestSec: defaultRestSec ?? this.defaultRestSec,
        defaultRir: defaultRir ?? this.defaultRir,
        avoidJoints: avoidJoints ?? this.avoidJoints,
        timedAvoidJoints: timedAvoidJoints ?? this.timedAvoidJoints,
        plateIncrementLb: plateIncrementLb ?? this.plateIncrementLb,
        plateIncrementKg: plateIncrementKg ?? this.plateIncrementKg,
        barWeightLb: barWeightLb ?? this.barWeightLb,
        barWeightKg: barWeightKg ?? this.barWeightKg,
        dropSetPct: dropSetPct ?? this.dropSetPct,
        timerBuzzerEnabled: timerBuzzerEnabled ?? this.timerBuzzerEnabled,
        timerVoiceEnabled: timerVoiceEnabled ?? this.timerVoiceEnabled,
        timerNotificationsEnabled:
            timerNotificationsEnabled ?? this.timerNotificationsEnabled,
        wodPrepSec: wodPrepSec ?? this.wodPrepSec,
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        volumeKeyCompleteEnabled:
            volumeKeyCompleteEnabled ?? this.volumeKeyCompleteEnabled,
        promptReadinessOnStart:
            promptReadinessOnStart ?? this.promptReadinessOnStart,
        showWallboardRirStrip:
            showWallboardRirStrip ?? this.showWallboardRirStrip,
        rirAdaptiveRestEnabled:
            rirAdaptiveRestEnabled ?? this.rirAdaptiveRestEnabled,
        gestureShortcutsEnabled:
            gestureShortcutsEnabled ?? this.gestureShortcutsEnabled,
        weeklyDaysTarget: weeklyDaysTarget ?? this.weeklyDaysTarget,
        showCoachNotes: showCoachNotes ?? this.showCoachNotes,
        macrosCardCollapsed: macrosCardCollapsed ?? this.macrosCardCollapsed,
        lightTheme: lightTheme ?? this.lightTheme,
        autoSwitchThemeByGym: autoSwitchThemeByGym ?? this.autoSwitchThemeByGym,
        colorblindStatusIconsEnabled:
            colorblindStatusIconsEnabled ?? this.colorblindStatusIconsEnabled,
        timerVisualPulseEnabled:
            timerVisualPulseEnabled ?? this.timerVisualPulseEnabled,
        appLockEnabled: appLockEnabled ?? this.appLockEnabled,
        appLockGraceSec: appLockGraceSec ?? this.appLockGraceSec,
        intraSessionAutoregulationEnabled:
            intraSessionAutoregulationEnabled ??
                this.intraSessionAutoregulationEnabled,
        weeklyDigestNotificationsEnabled:
            weeklyDigestNotificationsEnabled ??
                this.weeklyDigestNotificationsEnabled,
        autoCompleteTimedSets:
            autoCompleteTimedSets ?? this.autoCompleteTimedSets,
        workoutRemindersEnabled:
            workoutRemindersEnabled ?? this.workoutRemindersEnabled,
        preferredWorkoutHour: preferredWorkoutHour ?? this.preferredWorkoutHour,
        preferredWorkoutMinute:
            preferredWorkoutMinute ?? this.preferredWorkoutMinute,
        workoutLeadMinutes: workoutLeadMinutes ?? this.workoutLeadMinutes,
        reminderSkipRestDays: reminderSkipRestDays ?? this.reminderSkipRestDays,
        reminderSkipCompleted:
            reminderSkipCompleted ?? this.reminderSkipCompleted,
        mealRemindersEnabled: mealRemindersEnabled ?? this.mealRemindersEnabled,
        mealSlotReminders: mealSlotReminders ?? this.mealSlotReminders,
        weighInReminderEnabled:
            weighInReminderEnabled ?? this.weighInReminderEnabled,
        weighInHour: weighInHour ?? this.weighInHour,
        weighInMinute: weighInMinute ?? this.weighInMinute,
        streakReminderEnabled:
            streakReminderEnabled ?? this.streakReminderEnabled,
        hasPromptedNotifications:
            hasPromptedNotifications ?? this.hasPromptedNotifications,
        setupChecklistDismissed:
            setupChecklistDismissed ?? this.setupChecklistDismissed,
        setupChecklistCompletedIds:
            setupChecklistCompletedIds ?? this.setupChecklistCompletedIds,
      );

  ReminderPreferences get reminderPrefs => ReminderPreferences(
        workoutRemindersEnabled: workoutRemindersEnabled,
        preferredWorkoutHour: preferredWorkoutHour,
        preferredWorkoutMinute: preferredWorkoutMinute,
        workoutLeadMinutes: workoutLeadMinutes,
        skipRestDays: reminderSkipRestDays,
        skipCompletedWorkout: reminderSkipCompleted,
        mealRemindersEnabled: mealRemindersEnabled,
        mealSlots: mealSlotReminders,
        weighInReminderEnabled: weighInReminderEnabled,
        weighInHour: weighInHour,
        weighInMinute: weighInMinute,
        streakReminderEnabled: streakReminderEnabled,
      );

  Set<String> effectiveAvoidJointsAt([DateTime? now]) =>
      computeEffectiveAvoidJoints(avoidJoints, timedAvoidJoints, now);

  Set<String> get effectiveAvoidJoints => effectiveAvoidJointsAt();

  Map<String, dynamic> toPrefsJson() => {
        'weightUnit': weightUnit,
        'distanceUnit': distanceUnit,
        'themeMode': themeMode.id,
        'colorTheme': colorTheme.id,
        'accentColor': accentColor.id,
        'uiScale': uiScale,
        'timedAvoidJoints': timedAvoidJoints,
        'gestureShortcutsEnabled': gestureShortcutsEnabled,
        'weeklyDaysTarget': weeklyDaysTarget,
        'showCoachNotes': showCoachNotes,
        'macrosCardCollapsed': macrosCardCollapsed,
        'lightTheme': lightTheme.id,
        'autoSwitchThemeByGym': autoSwitchThemeByGym,
        'colorblindStatusIconsEnabled': colorblindStatusIconsEnabled,
        'appLockEnabled': appLockEnabled,
        'appLockGraceSec': appLockGraceSec,
        'weeklyDigestNotificationsEnabled': weeklyDigestNotificationsEnabled,
        'workoutRemindersEnabled': workoutRemindersEnabled,
        'preferredWorkoutHour': preferredWorkoutHour,
        'preferredWorkoutMinute': preferredWorkoutMinute,
        'workoutLeadMinutes': workoutLeadMinutes,
        'reminderSkipRestDays': reminderSkipRestDays,
        'reminderSkipCompleted': reminderSkipCompleted,
        'mealRemindersEnabled': mealRemindersEnabled,
        'mealSlotReminders': mealSlotReminders.map((k, v) => MapEntry(k, v.toJson())),
        'weighInReminderEnabled': weighInReminderEnabled,
        'weighInHour': weighInHour,
        'weighInMinute': weighInMinute,
        'streakReminderEnabled': streakReminderEnabled,
        'hasPromptedNotifications': hasPromptedNotifications,
        'setupChecklistDismissed': setupChecklistDismissed,
        'setupChecklistCompletedIds': setupChecklistCompletedIds,
      };

  Map<String, dynamic> toTrainingDefaultsJson() => {
        'defaultRestSec': defaultRestSec,
        'defaultRir': defaultRir,
        'avoidJoints': avoidJoints,
        'plateIncrementLb': plateIncrementLb,
        'plateIncrementKg': plateIncrementKg,
        'barWeightLb': barWeightLb,
        'barWeightKg': barWeightKg,
        'dropSetPct': dropSetPct,
        'timerBuzzerEnabled': timerBuzzerEnabled,
        'timerVoiceEnabled': timerVoiceEnabled,
        'timerNotificationsEnabled': timerNotificationsEnabled,
        'wodPrepSec': wodPrepSec,
        'keepScreenOn': keepScreenOn,
        'hapticsEnabled': hapticsEnabled,
        'volumeKeyCompleteEnabled': volumeKeyCompleteEnabled,
        'promptReadinessOnStart': promptReadinessOnStart,
        'showWallboardRirStrip': showWallboardRirStrip,
        'rirAdaptiveRestEnabled': rirAdaptiveRestEnabled,
        'timerVisualPulseEnabled': timerVisualPulseEnabled,
        'intraSessionAutoregulationEnabled': intraSessionAutoregulationEnabled,
        'autoCompleteTimedSets': autoCompleteTimedSets,
      };
}

class AppPreferencesNotifier extends StateNotifier<AppPreferencesState> {
  AppPreferencesNotifier(this._repo) : super(const AppPreferencesState()) {
    _ready = _load();
  }

  final DataRepository _repo;
  late final Future<void> _ready;

  /// Resolves once persisted preferences have loaded from SQLite.
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final prefsRaw = await _repo.getSetting('app_preferences');
    final trainRaw = await _repo.getSetting('training_defaults');
    if (!mounted) return;
    var next = state;
    if (prefsRaw != null) {
      try {
        final j = jsonDecode(prefsRaw) as Map<String, dynamic>;
        final today = _formatIsoDateLocal(DateTime.now());
        final rawTimed = j['timedAvoidJoints'] as Map<String, dynamic>?;
        final activeTimed = <String, String>{};
        if (rawTimed != null) {
          for (final entry in rawTimed.entries) {
            final exp = entry.value.toString();
            if (exp.compareTo(today) >= 0) {
              activeTimed[entry.key] = exp;
            }
          }
        }
        next = next.copyWith(
          weightUnit: (j['weightUnit'] as String?) ?? next.weightUnit,
          distanceUnit: (j['distanceUnit'] as String?) ?? next.distanceUnit,
          themeMode: AppThemeMode.fromId(j['themeMode'] as String?),
          colorTheme: AppColorTheme.fromId(j['colorTheme'] as String?),
          accentColor: AppAccentColor.fromId(j['accentColor'] as String?),
          uiScale: (j['uiScale'] as num?)?.toDouble() ?? next.uiScale,
          timedAvoidJoints: activeTimed,
          gestureShortcutsEnabled:
              (j['gestureShortcutsEnabled'] as bool?) ?? next.gestureShortcutsEnabled,
          weeklyDaysTarget:
              ((j['weeklyDaysTarget'] as num?)?.toInt() ?? next.weeklyDaysTarget).clamp(1, 7),
          showCoachNotes: (j['showCoachNotes'] as bool?) ?? next.showCoachNotes,
          macrosCardCollapsed:
              (j['macrosCardCollapsed'] as bool?) ?? next.macrosCardCollapsed,
          lightTheme: AppLightTheme.fromId(j['lightTheme'] as String?),
          autoSwitchThemeByGym:
              (j['autoSwitchThemeByGym'] as bool?) ?? next.autoSwitchThemeByGym,
          colorblindStatusIconsEnabled:
              (j['colorblindStatusIconsEnabled'] as bool?) ??
                  next.colorblindStatusIconsEnabled,
          appLockEnabled: (j['appLockEnabled'] as bool?) ?? next.appLockEnabled,
          appLockGraceSec: (j['appLockGraceSec'] as num?)?.toInt() ??
              next.appLockGraceSec,
          weeklyDigestNotificationsEnabled:
              (j['weeklyDigestNotificationsEnabled'] as bool?) ??
                  next.weeklyDigestNotificationsEnabled,
          workoutRemindersEnabled:
              (j['workoutRemindersEnabled'] as bool?) ??
                  next.workoutRemindersEnabled,
          preferredWorkoutHour:
              ((j['preferredWorkoutHour'] as num?)?.toInt() ??
                      next.preferredWorkoutHour)
                  .clamp(0, 23),
          preferredWorkoutMinute:
              ((j['preferredWorkoutMinute'] as num?)?.toInt() ??
                      next.preferredWorkoutMinute)
                  .clamp(0, 59),
          workoutLeadMinutes:
              ((j['workoutLeadMinutes'] as num?)?.toInt() ??
                      next.workoutLeadMinutes)
                  .clamp(0, 120),
          reminderSkipRestDays:
              (j['reminderSkipRestDays'] as bool?) ?? next.reminderSkipRestDays,
          reminderSkipCompleted:
              (j['reminderSkipCompleted'] as bool?) ??
                  next.reminderSkipCompleted,
          mealRemindersEnabled:
              (j['mealRemindersEnabled'] as bool?) ?? next.mealRemindersEnabled,
          mealSlotReminders: () {
            final rawSlots = j['mealSlotReminders'] as Map<String, dynamic>?;
            if (rawSlots == null) return next.mealSlotReminders;
            return <String, MealSlotReminderConfig>{
              for (final slot in kReminderMealSlots)
                slot: rawSlots[slot] is Map<String, dynamic>
                    ? MealSlotReminderConfig.fromJson(
                        rawSlots[slot] as Map<String, dynamic>,
                        fallback: kDefaultMealSlotReminders[slot]!,
                      )
                    : kDefaultMealSlotReminders[slot]!,
            };
          }(),
          weighInReminderEnabled:
              (j['weighInReminderEnabled'] as bool?) ??
                  next.weighInReminderEnabled,
          weighInHour:
              ((j['weighInHour'] as num?)?.toInt() ?? next.weighInHour)
                  .clamp(0, 23),
          weighInMinute:
              ((j['weighInMinute'] as num?)?.toInt() ?? next.weighInMinute)
                  .clamp(0, 59),
          streakReminderEnabled:
              (j['streakReminderEnabled'] as bool?) ??
                  next.streakReminderEnabled,
          hasPromptedNotifications:
              (j['hasPromptedNotifications'] as bool?) ??
                  next.hasPromptedNotifications,
          setupChecklistDismissed:
              (j['setupChecklistDismissed'] as bool?) ??
                  next.setupChecklistDismissed,
          setupChecklistCompletedIds:
              (j['setupChecklistCompletedIds'] as List<dynamic>?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  next.setupChecklistCompletedIds,
        );
      } catch (_) {}
    }
    if (trainRaw != null) {
      try {
        final j = jsonDecode(trainRaw) as Map<String, dynamic>;
        next = next.copyWith(
          defaultRestSec: (j['defaultRestSec'] as num?)?.toInt() ?? next.defaultRestSec,
          defaultRir: (j['defaultRir'] as num?)?.toDouble() ?? next.defaultRir,
          avoidJoints: (j['avoidJoints'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
          plateIncrementLb: (j['plateIncrementLb'] as num?)?.toDouble() ?? next.plateIncrementLb,
          plateIncrementKg: (j['plateIncrementKg'] as num?)?.toDouble() ?? next.plateIncrementKg,
          barWeightLb: (j['barWeightLb'] as num?)?.toDouble() ?? next.barWeightLb,
          barWeightKg: (j['barWeightKg'] as num?)?.toDouble() ?? next.barWeightKg,
          dropSetPct: (j['dropSetPct'] as num?)?.toInt() ?? next.dropSetPct,
          timerBuzzerEnabled: (j['timerBuzzerEnabled'] as bool?) ?? next.timerBuzzerEnabled,
          timerVoiceEnabled: (j['timerVoiceEnabled'] as bool?) ?? next.timerVoiceEnabled,
          timerNotificationsEnabled:
              (j['timerNotificationsEnabled'] as bool?) ?? next.timerNotificationsEnabled,
          wodPrepSec: (j['wodPrepSec'] as num?)?.toInt() ?? next.wodPrepSec,
          keepScreenOn: (j['keepScreenOn'] as bool?) ?? next.keepScreenOn,
          hapticsEnabled: (j['hapticsEnabled'] as bool?) ?? next.hapticsEnabled,
          volumeKeyCompleteEnabled:
              (j['volumeKeyCompleteEnabled'] as bool?) ?? next.volumeKeyCompleteEnabled,
          promptReadinessOnStart:
              (j['promptReadinessOnStart'] as bool?) ?? next.promptReadinessOnStart,
          showWallboardRirStrip:
              (j['showWallboardRirStrip'] as bool?) ?? next.showWallboardRirStrip,
          rirAdaptiveRestEnabled:
              (j['rirAdaptiveRestEnabled'] as bool?) ?? next.rirAdaptiveRestEnabled,
          timerVisualPulseEnabled:
              (j['timerVisualPulseEnabled'] as bool?) ?? next.timerVisualPulseEnabled,
          intraSessionAutoregulationEnabled:
              (j['intraSessionAutoregulationEnabled'] as bool?) ??
                  next.intraSessionAutoregulationEnabled,
          autoCompleteTimedSets:
              (j['autoCompleteTimedSets'] as bool?) ??
                  next.autoCompleteTimedSets,
        );
      } catch (_) {}
    }
    if (mounted) state = next;
  }

  Future<void> _savePrefs() =>
      _repo.setSetting('app_preferences', jsonEncode(state.toPrefsJson()));

  Future<void> _saveTrainingDefaults() => _repo.setSetting(
        'training_defaults',
        jsonEncode(state.toTrainingDefaultsJson()),
      );

  Future<void> setWeightUnit(String unit) async {
    state = state.copyWith(weightUnit: unit);
    await _savePrefs();
  }

  Future<void> setDistanceUnit(String unit) async {
    state = state.copyWith(distanceUnit: unit);
    await _savePrefs();
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _savePrefs();
  }

  Future<void> setColorTheme(AppColorTheme theme) async {
    state = state.copyWith(colorTheme: theme);
    await _savePrefs();
  }

  Future<void> setAccentColor(AppAccentColor accent) async {
    state = state.copyWith(accentColor: accent);
    await _savePrefs();
  }

  Future<void> setUiScale(double scale) async {
    state = state.copyWith(uiScale: scale);
    await _savePrefs();
  }

  Future<void> setDefaultRestSec(int seconds) async {
    state = state.copyWith(defaultRestSec: seconds.clamp(15, 600));
    await _saveTrainingDefaults();
  }

  Future<void> setDefaultRir(double rir) async {
    state = state.copyWith(defaultRir: rir.clamp(0.0, 5.0));
    await _saveTrainingDefaults();
  }

  Future<void> toggleAvoidJoint(String joint) async {
    final next = List<String>.from(state.avoidJoints);
    if (next.contains(joint)) {
      next.remove(joint);
    } else {
      next.add(joint);
    }
    state = state.copyWith(avoidJoints: next);
    await _saveTrainingDefaults();
  }

  Future<void> flagJointTwinge(String joint, {int? days, DateTime? now}) async {
    if (days == null) {
      final nextPerm = List<String>.from(state.avoidJoints);
      if (!nextPerm.contains(joint)) nextPerm.add(joint);
      final nextTimed = Map<String, String>.from(state.timedAvoidJoints)
        ..remove(joint);
      state = state.copyWith(avoidJoints: nextPerm, timedAvoidJoints: nextTimed);
      await _saveTrainingDefaults();
      await _savePrefs();
      return;
    }
    final expiry = _formatIsoDateLocal(
      (now ?? DateTime.now()).add(Duration(days: days)),
    );
    final nextTimed = Map<String, String>.from(state.timedAvoidJoints)
      ..[joint] = expiry;
    state = state.copyWith(timedAvoidJoints: nextTimed);
    await _savePrefs();
  }

  Future<void> clearJointTwinge(String joint, {bool alsoPermanent = false}) async {
    final nextTimed = Map<String, String>.from(state.timedAvoidJoints)
      ..remove(joint);
    if (alsoPermanent) {
      final nextPerm = List<String>.from(state.avoidJoints)..remove(joint);
      state = state.copyWith(avoidJoints: nextPerm, timedAvoidJoints: nextTimed);
      await _saveTrainingDefaults();
    } else {
      state = state.copyWith(timedAvoidJoints: nextTimed);
    }
    await _savePrefs();
  }

  Future<void> setPlateIncrementLb(double v) async {
    state = state.copyWith(plateIncrementLb: v);
    await _saveTrainingDefaults();
  }

  Future<void> setPlateIncrementKg(double v) async {
    state = state.copyWith(plateIncrementKg: v);
    await _saveTrainingDefaults();
  }

  Future<void> setBarWeightLb(double v) async {
    state = state.copyWith(barWeightLb: v);
    await _saveTrainingDefaults();
  }

  Future<void> setBarWeightKg(double v) async {
    state = state.copyWith(barWeightKg: v);
    await _saveTrainingDefaults();
  }

  Future<void> setDropSetPct(int pct) async {
    state = state.copyWith(dropSetPct: pct);
    await _saveTrainingDefaults();
  }

  Future<void> setTimerBuzzerEnabled(bool enabled) async {
    state = state.copyWith(timerBuzzerEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setTimerVoiceEnabled(bool enabled) async {
    state = state.copyWith(timerVoiceEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setTimerNotificationsEnabled(bool enabled) async {
    state = state.copyWith(timerNotificationsEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setWodPrepSec(int seconds) async {
    state = state.copyWith(wodPrepSec: seconds.clamp(0, 30));
    await _saveTrainingDefaults();
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    state = state.copyWith(keepScreenOn: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    state = state.copyWith(hapticsEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setVolumeKeyCompleteEnabled(bool enabled) async {
    state = state.copyWith(volumeKeyCompleteEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setPromptReadinessOnStart(bool enabled) async {
    state = state.copyWith(promptReadinessOnStart: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setShowWallboardRirStrip(bool enabled) async {
    state = state.copyWith(showWallboardRirStrip: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setRirAdaptiveRestEnabled(bool enabled) async {
    state = state.copyWith(rirAdaptiveRestEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setGestureShortcutsEnabled(bool enabled) async {
    state = state.copyWith(gestureShortcutsEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setWeeklyDaysTarget(int target) async {
    state = state.copyWith(weeklyDaysTarget: target.clamp(1, 7));
    await _savePrefs();
  }

  Future<void> setShowCoachNotes(bool enabled) async {
    state = state.copyWith(showCoachNotes: enabled);
    await _savePrefs();
  }

  Future<void> setMacrosCardCollapsed(bool collapsed) async {
    state = state.copyWith(macrosCardCollapsed: collapsed);
    await _savePrefs();
  }

  Future<void> setLightTheme(AppLightTheme theme) async {
    state = state.copyWith(lightTheme: theme);
    await _savePrefs();
  }

  Future<void> setAutoSwitchThemeByGym(bool enabled) async {
    state = state.copyWith(autoSwitchThemeByGym: enabled);
    await _savePrefs();
  }

  Future<void> setColorblindStatusIconsEnabled(bool enabled) async {
    state = state.copyWith(colorblindStatusIconsEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setTimerVisualPulseEnabled(bool enabled) async {
    state = state.copyWith(timerVisualPulseEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    state = state.copyWith(appLockEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setAppLockGraceSec(int seconds) async {
    state = state.copyWith(appLockGraceSec: seconds);
    await _savePrefs();
  }

  Future<void> setIntraSessionAutoregulationEnabled(bool enabled) async {
    state = state.copyWith(intraSessionAutoregulationEnabled: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setWeeklyDigestNotificationsEnabled(bool enabled) async {
    state = state.copyWith(weeklyDigestNotificationsEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setAutoCompleteTimedSets(bool enabled) async {
    state = state.copyWith(autoCompleteTimedSets: enabled);
    await _saveTrainingDefaults();
  }

  Future<void> setWorkoutRemindersEnabled(bool enabled) async {
    state = state.copyWith(workoutRemindersEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setPreferredWorkoutTime(int hour, int minute) async {
    state = state.copyWith(
      preferredWorkoutHour: hour.clamp(0, 23),
      preferredWorkoutMinute: minute.clamp(0, 59),
    );
    await _savePrefs();
  }

  Future<void> setWorkoutLeadMinutes(int minutes) async {
    state = state.copyWith(workoutLeadMinutes: minutes.clamp(0, 120));
    await _savePrefs();
  }

  Future<void> setReminderSkipRestDays(bool skip) async {
    state = state.copyWith(reminderSkipRestDays: skip);
    await _savePrefs();
  }

  Future<void> setReminderSkipCompleted(bool skip) async {
    state = state.copyWith(reminderSkipCompleted: skip);
    await _savePrefs();
  }

  Future<void> setMealRemindersEnabled(bool enabled) async {
    state = state.copyWith(mealRemindersEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setMealSlotReminder(
    String slot, {
    bool? enabled,
    int? hour,
    int? minute,
  }) async {
    final current = state.mealSlotReminders[slot] ??
        kDefaultMealSlotReminders[slot] ??
        const MealSlotReminderConfig(enabled: false, hour: 12, minute: 0);
    final updated = Map<String, MealSlotReminderConfig>.from(state.mealSlotReminders)
      ..[slot] = current.copyWith(
        enabled: enabled,
        hour: hour?.clamp(0, 23),
        minute: minute?.clamp(0, 59),
      );
    state = state.copyWith(mealSlotReminders: updated);
    await _savePrefs();
  }

  Future<void> setWeighInReminderEnabled(bool enabled) async {
    state = state.copyWith(weighInReminderEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setWeighInTime(int hour, int minute) async {
    state = state.copyWith(
      weighInHour: hour.clamp(0, 23),
      weighInMinute: minute.clamp(0, 59),
    );
    await _savePrefs();
  }

  Future<void> setStreakReminderEnabled(bool enabled) async {
    state = state.copyWith(streakReminderEnabled: enabled);
    await _savePrefs();
  }

  Future<void> markNotificationsPrompted() async {
    if (state.hasPromptedNotifications) return;
    state = state.copyWith(hasPromptedNotifications: true);
    await _savePrefs();
  }

  Future<void> setSetupChecklistDismissed(bool dismissed) async {
    state = state.copyWith(setupChecklistDismissed: dismissed);
    await _savePrefs();
  }

  Future<void> toggleSetupChecklistItem(String itemId) async {
    final next = List<String>.from(state.setupChecklistCompletedIds);
    if (next.contains(itemId)) {
      next.remove(itemId);
    } else {
      next.add(itemId);
    }
    state = state.copyWith(setupChecklistCompletedIds: next);
    await _savePrefs();
  }
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesNotifier, AppPreferencesState>((ref) {
  return AppPreferencesNotifier(ref.watch(dataRepositoryProvider));
});

// ---- Planner Defaults (user_settings key: 'planner_defaults') ----

class PlannerDefaultsState {
  final String styleId;
  final String? splitId;
  final int daysPerWeek;
  final List<int> availableDays;
  final int blockWeeks;
  final int skillLevel;

  const PlannerDefaultsState({
    this.styleId = 'hypertrophy',
    this.splitId,
    this.daysPerWeek = 4,
    this.availableDays = const [1, 2, 3, 4, 5, 6, 7],
    this.blockWeeks = 4,
    this.skillLevel = 2,
  });

  PlannerDefaultsState copyWith({
    String? styleId,
    String? splitId,
    bool clearSplit = false,
    int? daysPerWeek,
    List<int>? availableDays,
    int? blockWeeks,
    int? skillLevel,
  }) =>
      PlannerDefaultsState(
        styleId: styleId ?? this.styleId,
        splitId: clearSplit ? null : (splitId ?? this.splitId),
        daysPerWeek: daysPerWeek ?? this.daysPerWeek,
        availableDays: availableDays ?? this.availableDays,
        blockWeeks: blockWeeks ?? this.blockWeeks,
        skillLevel: skillLevel ?? this.skillLevel,
      );

  Map<String, dynamic> toJson() => {
        'styleId': styleId,
        'splitId': splitId,
        'daysPerWeek': daysPerWeek,
        'availableDays': availableDays,
        'blockWeeks': blockWeeks,
        'skillLevel': skillLevel,
      };

  factory PlannerDefaultsState.fromJson(Map<String, dynamic> j) => PlannerDefaultsState(
        styleId: (j['styleId'] as String?) ?? 'hypertrophy',
        splitId: j['splitId'] as String?,
        daysPerWeek: (j['daysPerWeek'] as num?)?.toInt() ?? 4,
        availableDays: (j['availableDays'] as List<dynamic>?)
                ?.whereType<num>()
                .map((e) => e.toInt())
                .toList() ??
            const [1, 2, 3, 4, 5, 6, 7],
        blockWeeks: (j['blockWeeks'] as num?)?.toInt() ?? 4,
        skillLevel: (j['skillLevel'] as num?)?.toInt() ?? 2,
      );
}

class PlannerDefaultsNotifier extends StateNotifier<PlannerDefaultsState> {
  PlannerDefaultsNotifier(this._repo) : super(const PlannerDefaultsState()) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting('planner_defaults');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) state = PlannerDefaultsState.fromJson(j);
    } catch (_) {}
  }

  Future<void> update(PlannerDefaultsState next) async {
    state = next;
    await _repo.setSetting('planner_defaults', jsonEncode(next.toJson()));
  }
}

final plannerDefaultsProvider =
    StateNotifierProvider<PlannerDefaultsNotifier, PlannerDefaultsState>((ref) {
  return PlannerDefaultsNotifier(ref.watch(dataRepositoryProvider));
});

// ---- Known 1RM Maxes (user_settings key: 'known_1rms') ----

class KnownMaxesNotifier extends StateNotifier<Map<String, double>> {
  KnownMaxesNotifier(this._repo) : super(const {}) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting('known_1rms');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = j.map((k, v) => MapEntry(k, (v as num).toDouble()));
      }
    } catch (_) {}
  }

  Future<void> setKnownMax(String exerciseId, double weightKg) async {
    final next = Map<String, double>.from(state)..[exerciseId] = weightKg;
    state = next;
    await _save();
  }

  Future<void> deleteKnownMax(String exerciseId) async {
    final next = Map<String, double>.from(state)..remove(exerciseId);
    state = next;
    await _save();
  }

  Future<int> syncFromHistory(List<CompletedSetWithDate> sets) async {
    final next = Map<String, double>.from(state);
    var updated = 0;
    for (final entry in sets) {
      final wt = entry.set.weightKg ?? 0.0;
      final reps = entry.set.reps ?? 0;
      if (wt <= 0 || reps <= 0 || entry.set.setType == 'warmup') continue;
      final est = WorkoutLogic.estimate1RmKg(wt, reps, rir: entry.set.rir);
      if (est > (next[entry.set.exerciseId] ?? 0.0)) {
        next[entry.set.exerciseId] = est;
        updated++;
      }
    }
    if (updated > 0) {
      state = next;
      await _save();
    }
    return updated;
  }

  Future<void> _save() => _repo.setSetting('known_1rms', jsonEncode(state));
}

final knownMaxesProvider =
    StateNotifierProvider<KnownMaxesNotifier, Map<String, double>>((ref) {
  return KnownMaxesNotifier(ref.watch(dataRepositoryProvider));
});

// ---- Volume Landmarks (user_settings key: 'volume_landmarks') ----

const List<String> kLandmarkMuscles = [
  'chest',
  'lats',
  'upper_back',
  'quads',
  'hamstrings',
  'glutes',
  'front_delts',
  'side_delts',
  'rear_delts',
  'biceps',
  'triceps',
  'calves',
  'abs',
];

class MuscleLandmark {
  final int mv;
  final int mev;
  final int mav;
  final int mrv;

  const MuscleLandmark({
    this.mv = 4,
    this.mev = 8,
    this.mav = 14,
    this.mrv = 20,
  });

  Map<String, dynamic> toJson() => {'mv': mv, 'mev': mev, 'mav': mav, 'mrv': mrv};

  factory MuscleLandmark.fromJson(Map<String, dynamic> j) => MuscleLandmark(
        mv: (j['mv'] as num?)?.toInt() ?? 4,
        mev: (j['mev'] as num?)?.toInt() ?? 8,
        mav: (j['mav'] as num?)?.toInt() ?? 14,
        mrv: (j['mrv'] as num?)?.toInt() ?? 20,
      );
}

class VolumeLandmarksNotifier extends StateNotifier<Map<String, MuscleLandmark>> {
  VolumeLandmarksNotifier(this._repo) : super(const {}) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting('volume_landmarks');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = j.map(
          (k, v) => MapEntry(k, MuscleLandmark.fromJson(v as Map<String, dynamic>)),
        );
      }
    } catch (_) {}
  }

  Future<void> saveLandmark(String muscle, MuscleLandmark lm) async {
    final next = Map<String, MuscleLandmark>.from(state)..[muscle] = lm;
    state = next;
    await _save();
  }

  Future<void> resetLandmark(String muscle) async {
    final next = Map<String, MuscleLandmark>.from(state)..remove(muscle);
    state = next;
    await _save();
  }

  Future<void> _save() => _repo.setSetting(
        'volume_landmarks',
        jsonEncode(state.map((k, v) => MapEntry(k, v.toJson()))),
      );
}

final volumeLandmarksProvider =
    StateNotifierProvider<VolumeLandmarksNotifier, Map<String, MuscleLandmark>>((ref) {
  return VolumeLandmarksNotifier(ref.watch(dataRepositoryProvider));
});

// ---- Per-Exercise Preferences (user_settings key: 'exercise_prefs') ----

class ExercisePref {
  final double? stepLb;
  final double? stepKg;
  final bool? countBoth;

  const ExercisePref({this.stepLb, this.stepKg, this.countBoth});

  bool get isEmpty => stepLb == null && stepKg == null && countBoth == null;
  double? stepForUnit(String unit) => unit == 'kg' ? stepKg : stepLb;

  Map<String, dynamic> toJson() => {
        if (stepLb != null) 'stepLb': stepLb,
        if (stepKg != null) 'stepKg': stepKg,
        if (countBoth != null) 'countBoth': countBoth,
      };

  factory ExercisePref.fromJson(Map<String, dynamic> j) => ExercisePref(
        stepLb: (j['stepLb'] as num?)?.toDouble(),
        stepKg: (j['stepKg'] as num?)?.toDouble(),
        countBoth: j['countBoth'] as bool?,
      );
}

class ExercisePrefsNotifier extends StateNotifier<Map<String, ExercisePref>> {
  ExercisePrefsNotifier(this._repo) : super(const {}) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting('exercise_prefs');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = j.map(
          (k, v) => MapEntry(k, ExercisePref.fromJson(v as Map<String, dynamic>)),
        );
      }
    } catch (_) {}
  }

  Future<void> setWeightStep(String exerciseId, String unit, double? step) async {
    final current = state[exerciseId] ?? const ExercisePref();
    final updated = ExercisePref(
      stepLb: unit == 'lb' ? step : current.stepLb,
      stepKg: unit == 'kg' ? step : current.stepKg,
      countBoth: current.countBoth,
    );
    final next = Map<String, ExercisePref>.from(state);
    if (updated.isEmpty) {
      next.remove(exerciseId);
    } else {
      next[exerciseId] = updated;
    }
    state = next;
    await _save();
  }

  Future<void> setCountBoth(String exerciseId, bool? countBoth) async {
    final current = state[exerciseId] ?? const ExercisePref();
    final updated = ExercisePref(
      stepLb: current.stepLb,
      stepKg: current.stepKg,
      countBoth: countBoth,
    );
    final next = Map<String, ExercisePref>.from(state);
    if (updated.isEmpty) {
      next.remove(exerciseId);
    } else {
      next[exerciseId] = updated;
    }
    state = next;
    await _save();
  }

  Future<void> _save() => _repo.setSetting(
        'exercise_prefs',
        jsonEncode(state.map((k, v) => MapEntry(k, v.toJson()))),
      );
}

final exercisePrefsProvider =
    StateNotifierProvider<ExercisePrefsNotifier, Map<String, ExercisePref>>((ref) {
  return ExercisePrefsNotifier(ref.watch(dataRepositoryProvider));
});

// ---- Pre-Workout Readiness Check-Ins (user_settings key: 'readiness_checkins') ----

class ReadinessNotifier extends StateNotifier<Map<String, ReadinessCheckIn>> {
  ReadinessNotifier(this._repo) : super(const {}) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting('readiness_checkins');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = j.map(
          (k, v) => MapEntry(k, ReadinessCheckIn.fromJson(v as Map<String, dynamic>)),
        );
      }
    } catch (_) {}
  }

  Future<void> saveCheckIn(ReadinessCheckIn entry) async {
    final next = Map<String, ReadinessCheckIn>.from(state)
      ..[entry.sessionId] = entry;
    state = next;
    await _save();
  }

  Future<void> deleteCheckIn(String sessionId) async {
    final next = Map<String, ReadinessCheckIn>.from(state)..remove(sessionId);
    state = next;
    await _save();
  }

  Future<void> _save() => _repo.setSetting(
        'readiness_checkins',
        jsonEncode(state.map((k, v) => MapEntry(k, v.toJson()))),
      );
}

final readinessProvider =
    StateNotifierProvider<ReadinessNotifier, Map<String, ReadinessCheckIn>>((ref) {
  return ReadinessNotifier(ref.watch(dataRepositoryProvider));
});

// ---- Per-Profile Plate Inventories (user_settings key: 'plate_inventories') ----

class PlateInventoriesNotifier extends StateNotifier<Map<String, GymPlateInventory>> {
  PlateInventoriesNotifier(this._repo) : super(const {}) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting('plate_inventories');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = j.map(
          (k, v) => MapEntry(k, GymPlateInventory.fromJson(v as Map<String, dynamic>)),
        );
      }
    } catch (_) {}
  }

  Future<void> saveInventory(String profileId, GymPlateInventory inv) async {
    final next = Map<String, GymPlateInventory>.from(state)..[profileId] = inv;
    state = next;
    await _save();
  }

  Future<void> resetInventory(String profileId) async {
    final next = Map<String, GymPlateInventory>.from(state)..remove(profileId);
    state = next;
    await _save();
  }

  Future<void> _save() => _repo.setSetting(
        'plate_inventories',
        jsonEncode(state.map((k, v) => MapEntry(k, v.toJson()))),
      );
}

final plateInventoriesProvider =
    StateNotifierProvider<PlateInventoriesNotifier, Map<String, GymPlateInventory>>((ref) {
  return PlateInventoriesNotifier(ref.watch(dataRepositoryProvider));
});

final activePlateInventoryProvider = Provider<GymPlateInventory>((ref) {
  final activeProfile = ref.watch(activeProfileProvider);
  final inventories = ref.watch(plateInventoriesProvider);
  final prefs = ref.watch(appPreferencesProvider);
  if (activeProfile != null && inventories.containsKey(activeProfile.id)) {
    return inventories[activeProfile.id]!;
  }
  return GymPlateInventory(
    isUnlimited: true,
    barWeightLb: prefs.barWeightLb,
    barWeightKg: prefs.barWeightKg,
  );
});

// ---- Per-Gym Theme Overrides (user_settings key: 'gym_theme_overrides') ----

class GymThemeOverridesNotifier extends StateNotifier<Map<String, GymThemePreset>> {
  GymThemeOverridesNotifier(this._repo) : super(const {}) {
    _load();
  }

  static const String storageKey = 'gym_theme_overrides';
  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = j.map(
          (k, v) => MapEntry(k, GymThemePreset.fromId(v.toString())),
        );
      }
    } catch (_) {}
  }

  Future<void> setPreset(String profileId, GymThemePreset preset) async {
    final next = Map<String, GymThemePreset>.from(state);
    if (preset == GymThemePreset.inherit) {
      next.remove(profileId);
    } else {
      next[profileId] = preset;
    }
    state = next;
    await _save();
  }

  Future<void> _save() => _repo.setSetting(
        storageKey,
        jsonEncode(state.map((k, v) => MapEntry(k, v.id))),
      );
}

final gymThemeOverridesProvider =
    StateNotifierProvider<GymThemeOverridesNotifier, Map<String, GymThemePreset>>((ref) {
  return GymThemeOverridesNotifier(ref.watch(dataRepositoryProvider));
});

typedef EffectiveThemeConfig = ({
  AppThemeMode themeMode,
  AppColorTheme darkPalette,
  AppLightTheme lightPalette,
  AppAccentColor accentColor,
});

final effectiveThemeProvider = Provider<EffectiveThemeConfig>((ref) {
  final prefs = ref.watch(appPreferencesProvider);
  final activeProfile = ref.watch(activeProfileProvider);
  final overrides = ref.watch(gymThemeOverridesProvider);
  if (prefs.autoSwitchThemeByGym && activeProfile != null) {
    final preset = overrides[activeProfile.id];
    if (preset != null && preset != GymThemePreset.inherit) {
      final resolved = preset.resolve(
        fallbackDark: prefs.colorTheme,
        fallbackLight: prefs.lightTheme,
      );
      return (
        themeMode: resolved.mode,
        darkPalette: resolved.darkPalette,
        lightPalette: resolved.lightPalette,
        accentColor: prefs.accentColor,
      );
    }
  }
  return (
    themeMode: prefs.themeMode,
    darkPalette: prefs.colorTheme,
    lightPalette: prefs.lightTheme,
    accentColor: prefs.accentColor,
  );
});
