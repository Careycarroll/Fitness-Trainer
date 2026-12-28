import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../ui/theme/app_theme.dart';
import 'app_providers.dart';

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
      );

  Map<String, dynamic> toPrefsJson() => {
        'weightUnit': weightUnit,
        'distanceUnit': distanceUnit,
        'themeMode': themeMode.id,
        'colorTheme': colorTheme.id,
        'accentColor': accentColor.id,
        'uiScale': uiScale,
      };

  Map<String, dynamic> toTrainingDefaultsJson() => {
        'defaultRestSec': defaultRestSec,
        'defaultRir': defaultRir,
        'avoidJoints': avoidJoints,
      };
}

class AppPreferencesNotifier extends StateNotifier<AppPreferencesState> {
  AppPreferencesNotifier(this._repo) : super(const AppPreferencesState()) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final prefsRaw = await _repo.getSetting('app_preferences');
    final trainRaw = await _repo.getSetting('training_defaults');
    var next = state;
    if (prefsRaw != null) {
      try {
        final j = jsonDecode(prefsRaw) as Map<String, dynamic>;
        next = next.copyWith(
          weightUnit: (j['weightUnit'] as String?) ?? next.weightUnit,
          distanceUnit: (j['distanceUnit'] as String?) ?? next.distanceUnit,
          themeMode: AppThemeMode.fromId(j['themeMode'] as String?),
          colorTheme: AppColorTheme.fromId(j['colorTheme'] as String?),
          accentColor: AppAccentColor.fromId(j['accentColor'] as String?),
          uiScale: (j['uiScale'] as num?)?.toDouble() ?? next.uiScale,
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
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesNotifier, AppPreferencesState>((ref) {
  return AppPreferencesNotifier(ref.watch(dataRepositoryProvider));
});
