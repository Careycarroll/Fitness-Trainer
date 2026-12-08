package com.careycarroll.fitnesstrainer.ui.secondary

import com.careycarroll.fitnesstrainer.data.DataRepository
import com.careycarroll.fitnesstrainer.data.SharedBackupPayload
import com.careycarroll.fitnesstrainer.data.SharedBodyMetric
import com.careycarroll.fitnesstrainer.data.SharedCompletedSetSummary
import com.careycarroll.fitnesstrainer.data.SharedEquipmentProfile
import com.careycarroll.fitnesstrainer.data.SharedMealLog
import com.careycarroll.fitnesstrainer.data.SharedSession
import com.careycarroll.fitnesstrainer.data.SharedTemplate
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.engine.EquipmentProfileDef
import com.careycarroll.fitnesstrainer.engine.VolumeLandmarkDef
import com.careycarroll.fitnesstrainer.domain.PlannerDefaultsState
import com.careycarroll.fitnesstrainer.domain.TrainingDefaultsState
import com.careycarroll.fitnesstrainer.domain.nowEpochMillis
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.ui.theme.AppAccentColor
import com.careycarroll.fitnesstrainer.ui.theme.AppColorTheme
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlin.random.Random

@Serializable
enum class SharedTrendTimeframe(val label: String, val days: Int?) {
    W1("1W", 7),
    M1("1M", 30),
    M3("3M", 90),
    M6("6M", 180),
    Y1("1Y", 365),
    ALL("All", null)
}

@Serializable
enum class SharedTrendCardType { TRAINING, MUSCLE, MEASUREMENT, EXERCISE }

@Serializable
data class SharedTrendCardConfig(
    val id: String,
    val type: SharedTrendCardType,
    val exerciseId: String = "barbell-back-squat",
    val muscle: String = "all",
    val metric: String = "e1rm",
    val chartStyle: String = "auto",
    val overlayMetric: String? = null
)

@Serializable
data class SharedCustomTrendPreset(
    val id: String,
    val name: String,
    val cards: List<SharedTrendCardConfig>
)

@Serializable
data class SharedKnownMaxEntry(
    val exerciseId: String,
    val exerciseName: String,
    val valueLb: Double,
    val updatedAt: String = "",
    val atReps: Int = 1
)

@Serializable
data class SharedMuscleLandmark(
    val mv: Int = 4,
    val mev: Int = 6,
    val mav: Int = 14,
    val mrv: Int = 20
)

@Serializable
data class SharedMealPreset(
    val id: String,
    val name: String,
    val mealSlot: String = "meal",
    val calories: Int = 0,
    val proteinG: Int = 0,
    val carbsG: Int = 0,
    val fatG: Int = 0
)

@Serializable
data class SharedMacroTargets(
    val calories: Int = 2400,
    val proteinG: Int = 180,
    val carbsG: Int = 240,
    val fatG: Int = 75
)

private fun defaultSharedTrendCards(): List<SharedTrendCardConfig> = listOf(
    SharedTrendCardConfig(id = "tc_training", type = SharedTrendCardType.TRAINING, metric = "workouts"),
    SharedTrendCardConfig(id = "tc_muscle", type = SharedTrendCardType.MUSCLE, muscle = "all", metric = "sets"),
    SharedTrendCardConfig(id = "tc_bw", type = SharedTrendCardType.MEASUREMENT, metric = "weight"),
    SharedTrendCardConfig(id = "tc_ex_squat", type = SharedTrendCardType.EXERCISE, exerciseId = "barbell-back-squat", metric = "e1rm")
)

class SharedSecondaryController(
    private val repo: DataRepository,
    private val scope: CoroutineScope
) {
    private val json = Json { ignoreUnknownKeys = true }

    private val _themeColor = MutableStateFlow(AppColorTheme.SLATE_BLUE)
    val themeColor: StateFlow<AppColorTheme> = _themeColor.asStateFlow()

    private val _accentColor = MutableStateFlow(AppAccentColor.BLUE)
    val accentColor: StateFlow<AppAccentColor> = _accentColor.asStateFlow()

    private val _unit = MutableStateFlow("lb")
    val unit: StateFlow<String> = _unit.asStateFlow()

    private val _distanceUnit = MutableStateFlow("mi")
    val distanceUnit: StateFlow<String> = _distanceUnit.asStateFlow()

    private val _uiScale = MutableStateFlow(100)
    val uiScale: StateFlow<Int> = _uiScale.asStateFlow()

    private val _mealPresets = MutableStateFlow<List<SharedMealPreset>>(emptyList())
    val mealPresets: StateFlow<List<SharedMealPreset>> = _mealPresets.asStateFlow()

    private val _macroTargets = MutableStateFlow(SharedMacroTargets())
    val macroTargets: StateFlow<SharedMacroTargets> = _macroTargets.asStateFlow()

    private val _trainingDefaults = MutableStateFlow(TrainingDefaultsState())
    val trainingDefaults: StateFlow<TrainingDefaultsState> = _trainingDefaults.asStateFlow()

    private val _plannerDefaults = MutableStateFlow(PlannerDefaultsState())
    val plannerDefaults: StateFlow<PlannerDefaultsState> = _plannerDefaults.asStateFlow()

    private val _meals = MutableStateFlow<List<SharedMealLog>>(emptyList())
    val meals: StateFlow<List<SharedMealLog>> = _meals.asStateFlow()

    private val _bodyMetrics = MutableStateFlow<List<SharedBodyMetric>>(emptyList())
    val bodyMetrics: StateFlow<List<SharedBodyMetric>> = _bodyMetrics.asStateFlow()

    private val _templates = MutableStateFlow<List<SharedTemplate>>(emptyList())
    val templates: StateFlow<List<SharedTemplate>> = _templates.asStateFlow()

    val completedSets: StateFlow<List<SharedCompletedSetSummary>> =
        repo.observeCompletedSets().stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    val recentSessions: StateFlow<List<SharedSession>> =
        repo.observeRecentSessions().stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    val equipmentProfiles: StateFlow<List<SharedEquipmentProfile>> =
        repo.observeProfiles().stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    private val _equipmentTokens = MutableStateFlow<List<String>>(emptyList())
    val equipmentTokens: StateFlow<List<String>> = _equipmentTokens.asStateFlow()

    private val _backupStatus = MutableStateFlow<String?>(null)
    val backupStatus: StateFlow<String?> = _backupStatus.asStateFlow()

    private val _customExercises = MutableStateFlow<List<EngineExerciseDef>>(emptyList())
    val customExercises: StateFlow<List<EngineExerciseDef>> = _customExercises.asStateFlow()

    private val _trendTimeframe = MutableStateFlow(SharedTrendTimeframe.M3)
    val trendTimeframe: StateFlow<SharedTrendTimeframe> = _trendTimeframe.asStateFlow()

    private val _trendCards = MutableStateFlow(defaultSharedTrendCards())
    val trendCards: StateFlow<List<SharedTrendCardConfig>> = _trendCards.asStateFlow()

    private val _customTrendPresets = MutableStateFlow<List<SharedCustomTrendPreset>>(emptyList())
    val customTrendPresets: StateFlow<List<SharedCustomTrendPreset>> = _customTrendPresets.asStateFlow()

    private val _landmarkOverrides = MutableStateFlow<Map<String, SharedMuscleLandmark>>(emptyMap())
    val landmarkOverrides: StateFlow<Map<String, SharedMuscleLandmark>> = _landmarkOverrides.asStateFlow()

    private val _baseLandmarks = MutableStateFlow<Map<String, VolumeLandmarkDef>>(emptyMap())
    val baseLandmarks: StateFlow<Map<String, VolumeLandmarkDef>> = _baseLandmarks.asStateFlow()

    private val _trendAddByChart = MutableStateFlow(false)
    val trendAddByChart: StateFlow<Boolean> = _trendAddByChart.asStateFlow()

    private val _knownMaxes = MutableStateFlow<List<SharedKnownMaxEntry>>(emptyList())
    val knownMaxes: StateFlow<List<SharedKnownMaxEntry>> = _knownMaxes.asStateFlow()

    init {
        scope.launch {
            loadSettingsFromRepo()
        }
        scope.launch {
            repo.observeSetting("shared_templates").collect { raw ->
                if (raw != null) {
                    runCatching { json.decodeFromString<List<SharedTemplate>>(raw) }.getOrNull()?.let {
                        _templates.value = it
                    }
                }
            }
        }
        scope.launch {
            repo.observeSetting("custom_exercises").collect { raw ->
                if (raw != null) {
                    runCatching { json.decodeFromString<List<EngineExerciseDef>>(raw) }.getOrNull()?.let {
                        _customExercises.value = it
                    }
                }
            }
        }
    }

    private suspend fun loadSettingsFromRepo() {
        repo.getSetting("theme_color")?.let { raw ->
            _themeColor.value = AppColorTheme.fromKey(raw.trim('"'))
        }
        repo.getSetting("accent_color")?.let { raw ->
            _accentColor.value = AppAccentColor.fromKey(raw.trim('"'))
        }
        (repo.getSetting("display_unit") ?: repo.getSetting("weight_unit"))?.let { raw ->
            val clean = raw.trim('"')
            if (clean == "lb" || clean == "kg") _unit.value = clean
        }
        repo.getSetting("distance_unit")?.let { raw ->
            val clean = raw.trim('"')
            if (clean == "mi" || clean == "km") _distanceUnit.value = clean
        }
        repo.getSetting("ui_scale")?.trim('"')?.toIntOrNull()?.let { s ->
            if (s in 75..150) _uiScale.value = s
        }
        repo.getSetting("shared_meal_presets")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedMealPreset>>(raw) }.getOrNull()?.let {
                _mealPresets.value = it
            }
        }
        repo.getSetting("shared_macro_targets")?.let { raw ->
            runCatching { json.decodeFromString<SharedMacroTargets>(raw) }.getOrNull()?.let {
                _macroTargets.value = it
            }
        }
        repo.getSetting("training_defaults")?.let { raw ->
            runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()?.let {
                _trainingDefaults.value = it
            }
        }
        repo.getSetting("planner_defaults")?.let { raw ->
            runCatching { json.decodeFromString<PlannerDefaultsState>(raw) }.getOrNull()?.let {
                _plannerDefaults.value = it
            }
        }
        repo.getSetting("shared_meals")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedMealLog>>(raw) }.getOrNull()?.let {
                _meals.value = it
            }
        }
        repo.getSetting("shared_body_metrics")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedBodyMetric>>(raw) }.getOrNull()?.let {
                _bodyMetrics.value = it
            }
        }
        repo.getSetting("shared_templates")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedTemplate>>(raw) }.getOrNull()?.let {
                _templates.value = it
            }
        }
        repo.getSetting("custom_exercises")?.let { raw ->
            runCatching { json.decodeFromString<List<EngineExerciseDef>>(raw) }.getOrNull()?.let {
                _customExercises.value = it
            }
        }
        repo.getSetting("trend_cards")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedTrendCardConfig>>(raw) }.getOrNull()?.let {
                if (it.isNotEmpty()) _trendCards.value = it
            }
        }
        repo.getSetting("trend_add_mode")?.let { raw ->
            _trendAddByChart.value = raw.trim('"') == "chart"
        }
        repo.getSetting("custom_trend_presets")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedCustomTrendPreset>>(raw) }.getOrNull()?.let {
                _customTrendPresets.value = it
            }
        }
        repo.getSetting("volume_landmarks")?.let { raw ->
            runCatching { json.decodeFromString<Map<String, SharedMuscleLandmark>>(raw) }.getOrNull()?.let {
                _landmarkOverrides.value = it
            }
        }
        repo.getSetting("exercise_maxes")?.let { raw ->
            runCatching { json.decodeFromString<List<SharedKnownMaxEntry>>(raw) }.getOrNull()?.let {
                _knownMaxes.value = it
            }
        }
    }

    fun setThemeColor(theme: AppColorTheme) {
        _themeColor.value = theme
        scope.launch { repo.setSetting("theme_color", theme.key) }
    }

    fun setAccentColor(accent: AppAccentColor) {
        _accentColor.value = accent
        scope.launch { repo.setSetting("accent_color", accent.key) }
    }

    fun setUnit(unit: String) {
        _unit.value = unit
        scope.launch { repo.setSetting("display_unit", unit) }
    }

    fun setDistanceUnit(unit: String) {
        _distanceUnit.value = unit
        scope.launch { repo.setSetting("distance_unit", unit) }
    }

    fun setUiScale(scale: Int) {
        val clamped = scale.coerceIn(75, 150)
        _uiScale.value = clamped
        scope.launch { repo.setSetting("ui_scale", clamped.toString()) }
    }

    fun addMealPreset(name: String, calories: Int, proteinG: Int, carbsG: Int, fatG: Int, slot: String = "meal") {
        val preset = SharedMealPreset(
            id = "mp_${nowEpochMillis()}_${Random.nextInt(1000, 9999)}",
            name = name.trim().ifBlank { "Preset" },
            mealSlot = slot,
            calories = calories.coerceAtLeast(0),
            proteinG = proteinG.coerceAtLeast(0),
            carbsG = carbsG.coerceAtLeast(0),
            fatG = fatG.coerceAtLeast(0)
        )
        val next = listOf(preset) + _mealPresets.value
        _mealPresets.value = next
        scope.launch { repo.setSetting("shared_meal_presets", json.encodeToString(next)) }
    }

    fun deleteMealPreset(id: String) {
        val next = _mealPresets.value.filterNot { it.id == id }
        _mealPresets.value = next
        scope.launch { repo.setSetting("shared_meal_presets", json.encodeToString(next)) }
    }

    fun updateMacroTargets(targets: SharedMacroTargets) {
        _macroTargets.value = targets
        scope.launch { repo.setSetting("shared_macro_targets", json.encodeToString(targets)) }
    }

    fun updateTrainingDefaults(transform: (TrainingDefaultsState) -> TrainingDefaultsState) {
        val next = transform(_trainingDefaults.value)
        _trainingDefaults.value = next
        scope.launch { repo.setSetting("training_defaults", json.encodeToString(next)) }
    }

    fun updatePlannerDefaults(transform: (PlannerDefaultsState) -> PlannerDefaultsState) {
        val next = transform(_plannerDefaults.value)
        _plannerDefaults.value = next
        scope.launch { repo.setSetting("planner_defaults", json.encodeToString(next)) }
    }

    fun setEquipmentCatalog(profiles: List<EquipmentProfileDef>) {
        _equipmentTokens.value = profiles.flatMap { it.available }.distinct().sorted()
        if (profiles.isNotEmpty()) {
            scope.launch {
                repo.seedDefaultProfilesIfEmpty(
                    profiles.mapIndexed { idx, p ->
                        SharedEquipmentProfile(
                            id = p.id,
                            name = p.name,
                            available = p.available,
                            isCustom = false,
                            isActive = idx == 0
                        )
                    }
                )
            }
        }
    }

    fun selectActiveProfile(id: String) {
        scope.launch { repo.setActiveProfile(id) }
    }

    fun saveProfileTokens(profileId: String, name: String, tokens: Set<String>) {
        scope.launch {
            repo.upsertProfile(
                SharedEquipmentProfile(
                    id = profileId,
                    name = name.trim().ifEmpty { "Custom Gym" },
                    available = tokens.sorted(),
                    isCustom = true,
                    isActive = true,
                    updatedAt = "${nowEpochMillis()}"
                )
            )
        }
    }

    fun createProfile(name: String) {
        val id = "prof_${nowEpochMillis()}_${Random.nextInt(1000, 9999)}"
        saveProfileTokens(id, name, setOf("barbell", "rack", "bench", "dumbbell", "bodyweight"))
    }

    fun addMeal(name: String, calories: Int, proteinG: Int, carbsG: Int, fatG: Int, slot: String = "meal") {
        val entry = SharedMealLog(
            id = "meal_${nowEpochMillis()}_${Random.nextInt(1000, 9999)}",
            date = todayIsoDate(),
            name = name.trim().ifBlank { "Meal" },
            mealSlot = slot,
            calories = calories.coerceAtLeast(0),
            proteinG = proteinG.coerceAtLeast(0),
            carbsG = carbsG.coerceAtLeast(0),
            fatG = fatG.coerceAtLeast(0)
        )
        val next = listOf(entry) + _meals.value
        _meals.value = next
        scope.launch { repo.setSetting("shared_meals", json.encodeToString(next)) }
    }

    fun deleteMeal(id: String) {
        val next = _meals.value.filterNot { it.id == id }
        _meals.value = next
        scope.launch { repo.setSetting("shared_meals", json.encodeToString(next)) }
    }

    fun logBodyWeight(weightDisplay: Double) {
        val kg = if (_unit.value == "kg") weightDisplay else weightDisplay * 0.45359237
        val entry = SharedBodyMetric(
            id = "bm_${nowEpochMillis()}_${Random.nextInt(1000, 9999)}",
            date = todayIsoDate(),
            weightKg = kg
        )
        val next = listOf(entry) + _bodyMetrics.value
        _bodyMetrics.value = next
        scope.launch { repo.setSetting("shared_body_metrics", json.encodeToString(next)) }
    }

    fun saveTemplate(name: String, exerciseIds: List<String>) {
        val tmpl = SharedTemplate(
            id = "tmpl_${nowEpochMillis()}_${Random.nextInt(1000, 9999)}",
            name = name.trim().ifBlank { "Custom Template" },
            summary = "${exerciseIds.size} exercises",
            exerciseIds = exerciseIds
        )
        val next = listOf(tmpl) + _templates.value
        _templates.value = next
        scope.launch { repo.setSetting("shared_templates", json.encodeToString(next)) }
    }

    fun deleteTemplate(id: String) {
        val next = _templates.value.filterNot { it.id == id }
        _templates.value = next
        scope.launch { repo.setSetting("shared_templates", json.encodeToString(next)) }
    }

    fun addCustomExercise(
        name: String,
        primaryMuscles: List<String>,
        equipment: List<String>,
        pattern: String,
        trackingType: String
    ) {
        val cleanName = name.trim().ifBlank { return }
        val slug = cleanName.lowercase().replace(Regex("[^a-z0-9]+"), "-").trim('-')
        val id = "custom:${slug.ifEmpty { nowEpochMillis().toString() }}"
        val ex = EngineExerciseDef(
            id = id,
            name = cleanName,
            pattern = pattern,
            equipment = equipment.ifEmpty { listOf("bodyweight") },
            primaryMuscles = primaryMuscles.ifEmpty { listOf("full_body") },
            trackingType = trackingType
        )
        val next = (_customExercises.value.filterNot { it.id == id } + ex).sortedBy { it.name.lowercase() }
        _customExercises.value = next
        scope.launch { repo.setSetting("custom_exercises", json.encodeToString(next)) }
    }

    fun deleteCustomExercise(id: String) {
        val next = _customExercises.value.filterNot { it.id == id }
        _customExercises.value = next
        scope.launch { repo.setSetting("custom_exercises", json.encodeToString(next)) }
    }

    fun setTrendTimeframe(tf: SharedTrendTimeframe) {
        _trendTimeframe.value = tf
    }

    fun addTrendCard(
        type: SharedTrendCardType,
        exerciseId: String = "barbell-back-squat",
        muscle: String = "all",
        metric: String = "e1rm",
        chartStyle: String = "auto"
    ) {
        val card = SharedTrendCardConfig(
            id = "tc_${nowEpochMillis()}_${Random.nextInt(100, 999)}",
            type = type,
            exerciseId = exerciseId,
            muscle = muscle,
            metric = metric,
            chartStyle = chartStyle
        )
        val next = _trendCards.value + card
        _trendCards.value = next
        scope.launch { repo.setSetting("trend_cards", json.encodeToString(next)) }
    }

    fun removeTrendCard(id: String) {
        val next = _trendCards.value.filterNot { it.id == id }
        _trendCards.value = next
        scope.launch { repo.setSetting("trend_cards", json.encodeToString(next)) }
    }

    fun setTrendAddByChart(byChart: Boolean) {
        _trendAddByChart.value = byChart
        scope.launch { repo.setSetting("trend_add_mode", if (byChart) "chart" else "data") }
    }

    fun updateTrendCard(id: String, transform: (SharedTrendCardConfig) -> SharedTrendCardConfig) {
        val next = _trendCards.value.map { if (it.id == id) transform(it) else it }
        _trendCards.value = next
        scope.launch { repo.setSetting("trend_cards", json.encodeToString(next)) }
    }

    fun updateTrendCardStyle(id: String, chartStyle: String) {
        val next = _trendCards.value.map { if (it.id == id) it.copy(chartStyle = chartStyle) else it }
        _trendCards.value = next
        scope.launch { repo.setSetting("trend_cards", json.encodeToString(next)) }
    }

    fun applyTrendPreset(cards: List<SharedTrendCardConfig>) {
        _trendCards.value = cards
        scope.launch { repo.setSetting("trend_cards", json.encodeToString(cards)) }
    }

    fun saveCustomTrendPreset(name: String) {
        val clean = name.trim().ifBlank { "Custom Layout" }
        val preset = SharedCustomTrendPreset(
            id = "tp_${nowEpochMillis()}",
            name = clean,
            cards = _trendCards.value
        )
        val next = _customTrendPresets.value + preset
        _customTrendPresets.value = next
        scope.launch { repo.setSetting("custom_trend_presets", json.encodeToString(next)) }
    }

    fun deleteCustomTrendPreset(id: String) {
        val next = _customTrendPresets.value.filterNot { it.id == id }
        _customTrendPresets.value = next
        scope.launch { repo.setSetting("custom_trend_presets", json.encodeToString(next)) }
    }

    fun setLandmarksCatalog(map: Map<String, VolumeLandmarkDef>) {
        _baseLandmarks.value = map
    }

    fun saveLandmarkOverride(muscle: String, landmark: SharedMuscleLandmark) {
        val next = _landmarkOverrides.value + (muscle to landmark)
        _landmarkOverrides.value = next
        scope.launch { repo.setSetting("volume_landmarks", json.encodeToString(next)) }
    }

    fun resetLandmarkOverride(muscle: String) {
        val next = _landmarkOverrides.value - muscle
        _landmarkOverrides.value = next
        scope.launch { repo.setSetting("volume_landmarks", json.encodeToString(next)) }
    }

    fun resetLandmarkOverrides() {
        _landmarkOverrides.value = emptyMap()
        scope.launch { repo.setSetting("volume_landmarks", "{}") }
    }

    fun saveKnownMax(exerciseId: String, exerciseName: String, valueLb: Double, atReps: Int = 1) {
        if (valueLb <= 0.0) return
        val next = (_knownMaxes.value.filterNot { it.exerciseId == exerciseId } +
            SharedKnownMaxEntry(exerciseId, exerciseName, valueLb, todayIsoDate(), atReps.coerceAtLeast(1)))
            .sortedBy { it.exerciseName }
        _knownMaxes.value = next
        scope.launch { repo.setSetting("exercise_maxes", json.encodeToString(next)) }
    }

    fun deleteKnownMax(exerciseId: String) {
        val next = _knownMaxes.value.filterNot { it.exerciseId == exerciseId }
        _knownMaxes.value = next
        scope.launch { repo.setSetting("exercise_maxes", json.encodeToString(next)) }
    }

    fun updateTemplate(id: String, name: String, category: String, exerciseIds: List<String>) {
        val cleanName = name.trim().ifBlank { "Custom Template" }
        val cleanCat = category.trim().ifBlank { "custom" }
        val next = _templates.value.map { t ->
            if (t.id == id) {
                t.copy(
                    name = cleanName,
                    summary = "${exerciseIds.size} exercises · $cleanCat",
                    exerciseIds = exerciseIds
                )
            } else {
                t
            }
        }
        _templates.value = next
        scope.launch { repo.setSetting("shared_templates", json.encodeToString(next)) }
    }

    fun loadPrescribedTemplatePack(packId: String, catalog: List<com.careycarroll.fitnesstrainer.engine.EngineExerciseDef>) {
        val validIds = catalog.map { it.id }.toSet()
        fun pick(vararg candidates: String): List<String> =
            candidates.filter { it in validIds }.ifEmpty { catalog.take(4).map { it.id } }

        val ppl = listOf(
            Triple("presc_push", "Push Day (PPL)", "hypertrophy") to pick("barbell_bench_press", "barbell-bench-press", "overhead_press", "overhead-press", "incline_dumbbell_press", "lateral_raise", "tricep_pushdown"),
            Triple("presc_pull", "Pull Day (PPL)", "hypertrophy") to pick("barbell_row", "barbell-row", "lat_pulldown", "lat-pulldown", "face_pull", "barbell_curl"),
            Triple("presc_legs", "Leg Day (PPL)", "hypertrophy") to pick("barbell_back_squat", "barbell-back-squat", "romanian_deadlift", "leg_press", "leg_curl", "standing_calf_raise")
        )
        val upperLower = listOf(
            Triple("presc_upper_a", "Upper A (Strength)", "strength") to pick("barbell_bench_press", "barbell-bench-press", "barbell_row", "barbell-row", "overhead_press", "overhead-press", "pull_up"),
            Triple("presc_lower_a", "Lower A (Strength)", "strength") to pick("barbell_back_squat", "barbell-back-squat", "romanian_deadlift", "leg_press", "hanging_leg_raise"),
            Triple("presc_upper_b", "Upper B (Hypertrophy)", "hypertrophy") to pick("incline_dumbbell_press", "lat_pulldown", "lat-pulldown", "lateral_raise", "dumbbell_curl", "tricep_pushdown"),
            Triple("presc_lower_b", "Lower B (Hypertrophy)", "hypertrophy") to pick("conventional_deadlift", "bulgarian_split_squat", "leg_extension", "leg_curl", "standing_calf_raise")
        )
        val fullBody = listOf(
            Triple("presc_fb_a", "Full Body A", "strength") to pick("barbell_back_squat", "barbell-back-squat", "barbell_bench_press", "barbell-bench-press", "barbell_row", "barbell-row"),
            Triple("presc_fb_b", "Full Body B", "strength") to pick("conventional_deadlift", "overhead_press", "overhead-press", "pull_up", "plank"),
            Triple("presc_core", "Core & Conditioning", "conditioning") to pick("hanging_leg_raise", "cable_crunch", "plank", "kettlebell_swing")
        )
        val selected = when (packId) {
            "ppl" -> ppl
            "upper_lower" -> upperLower
            "full_body" -> fullBody
            else -> ppl + upperLower + fullBody
        }
        val mapped = selected.map { (meta, exIds) ->
            SharedTemplate(
                id = meta.first,
                name = meta.second,
                summary = "${exIds.size} exercises · ${meta.third}",
                exerciseIds = exIds
            )
        }
        val newIds = mapped.map { it.id }.toSet()
        val next = _templates.value.filterNot { it.id in newIds } + mapped
        _templates.value = next
        scope.launch { repo.setSetting("shared_templates", json.encodeToString(next)) }
    }

    fun setBackupStatus(msg: String?) {
        _backupStatus.value = msg
    }

    suspend fun buildBackupJson(): String {
        val snapshot = repo.exportSnapshot()
        _backupStatus.value = "Exported ${snapshot.sessions.size} sessions, ${snapshot.sets.size} sets, ${snapshot.profiles.size} profiles."
        return json.encodeToString(snapshot)
    }

    fun importBackupJson(raw: String) {
        scope.launch {
            runCatching {
                val payload = json.decodeFromString<SharedBackupPayload>(raw)
                repo.importSnapshot(payload)
                loadSettingsFromRepo()
                _backupStatus.value = "Imported ${payload.sessions.size} sessions, ${payload.sets.size} sets, ${payload.profiles.size} profiles, ${payload.settings.size} settings."
            }.onFailure { err ->
                _backupStatus.value = "Import failed: ${err.message}"
            }
        }
    }
}
