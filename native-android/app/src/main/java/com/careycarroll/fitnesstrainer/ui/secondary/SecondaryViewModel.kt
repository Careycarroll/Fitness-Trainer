package com.careycarroll.fitnesstrainer.ui.secondary

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.data.db.BodyMetricEntity
import com.careycarroll.fitnesstrainer.data.db.CompletedSetSummary
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.data.db.MealLogEntity
import com.careycarroll.fitnesstrainer.data.db.MealPresetEntity
import com.careycarroll.fitnesstrainer.data.db.UserSettingEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutTemplateEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.logger.TemplateBlockSpec
import com.careycarroll.fitnesstrainer.ui.logger.TemplatePayload
import com.careycarroll.fitnesstrainer.ui.logger.TemplateSetSpec
import com.careycarroll.fitnesstrainer.ui.theme.AppAccentColor
import com.careycarroll.fitnesstrainer.ui.theme.AppColorTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.time.Instant
import java.time.LocalDate
import java.util.UUID

@Serializable
data class MuscleLandmark(val mv: Int = 4, val mev: Int = 6, val mav: Int = 14, val mrv: Int = 20)

@Serializable
data class LandmarksFile(val muscles: Map<String, MuscleLandmark> = emptyMap())

data class MuscleVolumeRow(
    val muscle: String,
    val sets: Int,
    val landmark: MuscleLandmark
)

data class TopLiftRow(
    val exerciseId: String,
    val exerciseName: String,
    val bestEst1RmKg: Double,
    val bestWeightKg: Double
)

@Serializable
enum class TrendCardType(val label: String, val icon: String) {
    EXERCISE("Exercise", "🏋️"),
    MUSCLE("Muscle", "💪"),
    TRAINING("Training", "🔥"),
    MEASUREMENT("Measurement", "⚖️")
}

enum class TrendTimeframe(val label: String, val days: Long?) {
    W1("1W", 7L),
    M1("1M", 30L),
    M3("3M", 90L),
    M6("6M", 180L),
    Y1("1Y", 365L),
    ALL("All", null)
}

@Serializable
data class TrendCardConfig(
    val id: String,
    val type: TrendCardType,
    val exerciseId: String = "back-squat",
    val muscle: String = "all",
    val metric: String = "e1rm",
    val chartStyle: String = "auto",
    val overlayMetric: String? = null
)

private fun defaultTrendCards(): List<TrendCardConfig> = listOf(
    TrendCardConfig(id = "tc_training", type = TrendCardType.TRAINING, metric = "workouts"),
    TrendCardConfig(id = "tc_muscle_rings", type = TrendCardType.MUSCLE, muscle = "all", metric = "sets"),
    TrendCardConfig(id = "tc_bw", type = TrendCardType.MEASUREMENT, metric = "weight"),
    TrendCardConfig(id = "tc_ex_squat", type = TrendCardType.EXERCISE, exerciseId = "back-squat", metric = "e1rm")
)

enum class TrendPreset(val label: String, val subtitle: String) {
    OVERVIEW("Overview", "Workouts, 7d muscle rings, bodyweight & squat e1RM"),
    STRENGTH("Strength (Big 4)", "Squat, Bench, Deadlift & Overhead Press e1RMs"),
    HYPERTROPHY("Hypertrophy & Volume", "7d muscle rings + Chest, Lats, Quads & Side Delts"),
    BODY("Body & Conditioning", "Bodyweight, Body Fat %, Workouts/wk & Total Volume")
}

@Serializable
data class CustomTrendPreset(
    val id: String,
    val name: String,
    val cards: List<TrendCardConfig>
)

enum class SettingsSection(val key: String, val label: String) {
    GYM("gym", "🏋️ Gym & Equipment"),
    DEFAULTS("defaults", "🎛️ Defaults & 1RM"),
    APP_SETTINGS("app_settings", "⚙️ App Settings")
}

@Serializable
data class AppBackupPayload(
    val version: Int = 1,
    val exportedAt: String,
    val templates: List<BackupTemplate> = emptyList(),
    val bodyMetrics: List<BackupBodyMetric> = emptyList(),
    val mealLogs: List<BackupMealLog> = emptyList(),
    val mealPresets: List<BackupMealPreset> = emptyList()
)

@Serializable
data class BackupTemplate(val id: String, val name: String, val category: String, val templateJson: String, val createdAt: String, val updatedAt: String)

@Serializable
data class BackupBodyMetric(val id: String, val date: String, val weightKg: Double?, val bodyFatPct: Double?, val notes: String?, val createdAt: String)

@Serializable
data class BackupMealLog(val id: String, val date: String, val mealSlot: String, val name: String, val calories: Int?, val proteinG: Double?, val carbsG: Double?, val fatG: Double?, val createdAt: String)

@Serializable
data class BackupMealPreset(val id: String, val name: String, val mealSlot: String, val calories: Int?, val proteinG: Double?, val carbsG: Double?, val fatG: Double?, val createdAt: String)

@Serializable
data class KnownMaxEntry(val exerciseId: String, val exerciseName: String, val e1rmLb: Double, val effectiveDate: String)

@Serializable
data class TrainingDefaultsState(
    val plateIncrement: Double = 5.0,
    val standardBarWeight: Double = 45.0,
    val ezBarWeight: Double = 25.0,
    val safetyBarWeight: Double = 65.0,
    val wodPrepSec: Int = 5,
    val dropSetPct: Int = 20,
    val avoidJoints: Set<String> = emptySet()
)

@Serializable
data class PlannerDefaultsState(
    val styleId: String = "hypertrophy",
    val splitId: String? = null,
    val daysPerWeek: Int = 4,
    val availableDays: List<String> = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun"),
    val blockWeeks: Int = 4,
    val skillLevel: Int = 2
)

@OptIn(ExperimentalCoroutinesApi::class)
class SecondaryViewModel(application: Application) : AndroidViewModel(application) {
    private val db = AppDatabase.getInstance(application)
    private val trendsDao = db.trendsDao()
    private val mealDao = db.mealDao()
    private val exerciseDao = db.exerciseDao()
    private val templateDao = db.templateDao()
    private val profileDao = db.profileDao()
    private val settingsDao = db.settingsDao()
    private val json = Json { ignoreUnknownKeys = true; prettyPrint = true }

    private val _landmarks = MutableStateFlow<Map<String, MuscleLandmark>>(emptyMap())
    private val _landmarkOverrides = MutableStateFlow<Map<String, MuscleLandmark>>(emptyMap())
    val landmarks: StateFlow<Map<String, MuscleLandmark>> = combine(_landmarks, _landmarkOverrides) { base, ov ->
        base + ov
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyMap())

    private val _knownMaxes = MutableStateFlow<List<KnownMaxEntry>>(emptyList())
    val knownMaxes: StateFlow<List<KnownMaxEntry>> = _knownMaxes.asStateFlow()

    private val _trainingDefaults = MutableStateFlow(TrainingDefaultsState())
    val trainingDefaults: StateFlow<TrainingDefaultsState> = _trainingDefaults.asStateFlow()

    private val _plannerDefaults = MutableStateFlow(PlannerDefaultsState())
    val plannerDefaults: StateFlow<PlannerDefaultsState> = _plannerDefaults.asStateFlow()

    private val _availableStyles = MutableStateFlow<List<Pair<String, String>>>(emptyList())
    val availableStyles: StateFlow<List<Pair<String, String>>> = _availableStyles.asStateFlow()

    private val _availableSplits = MutableStateFlow<List<Pair<String, String>>>(emptyList())
    val availableSplits: StateFlow<List<Pair<String, String>>> = _availableSplits.asStateFlow()

    private val _equipmentTokens = MutableStateFlow<List<String>>(emptyList())
    val equipmentTokens: StateFlow<List<String>> = _equipmentTokens.asStateFlow()

    val equipmentProfiles = profileDao.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    private val _mealDate = MutableStateFlow(LocalDate.now())
    val mealDate: StateFlow<LocalDate> = _mealDate.asStateFlow()

    private val _settingsSection = MutableStateFlow(SettingsSection.GYM)
    val settingsSection: StateFlow<SettingsSection> = _settingsSection.asStateFlow()

    private val _themeMode = MutableStateFlow("system")
    val themeMode: StateFlow<String> = _themeMode.asStateFlow()

    private val _themeColor = MutableStateFlow(AppColorTheme.SLATE_BLUE)
    val themeColor: StateFlow<AppColorTheme> = _themeColor.asStateFlow()

    private val _accentColor = MutableStateFlow(AppAccentColor.BLUE)
    val accentColor: StateFlow<AppAccentColor> = _accentColor.asStateFlow()

    private val _customAccentHex = MutableStateFlow("#EF4444")
    val customAccentHex: StateFlow<String> = _customAccentHex.asStateFlow()

    private val _uiScale = MutableStateFlow(100)
    val uiScale: StateFlow<Int> = _uiScale.asStateFlow()

    private val _unit = MutableStateFlow("lb")
    val unit: StateFlow<String> = _unit.asStateFlow()

    private val _distanceUnit = MutableStateFlow("mi")
    val distanceUnit: StateFlow<String> = _distanceUnit.asStateFlow()

    private val _backupStatus = MutableStateFlow<String?>(null)
    val backupStatus: StateFlow<String?> = _backupStatus.asStateFlow()

    private val _autoBackupEnabled = MutableStateFlow(false)
    val autoBackupEnabled: StateFlow<Boolean> = _autoBackupEnabled.asStateFlow()

    private val _autoBackupFolderUri = MutableStateFlow<String?>(null)
    val autoBackupFolderUri: StateFlow<String?> = _autoBackupFolderUri.asStateFlow()

    private val _trendAddByChart = MutableStateFlow(false)
    val trendAddByChart: StateFlow<Boolean> = _trendAddByChart.asStateFlow()

    private val _trendTimeframe = MutableStateFlow(TrendTimeframe.M1)
    val trendTimeframe: StateFlow<TrendTimeframe> = _trendTimeframe.asStateFlow()

    private val _trendCards = MutableStateFlow(defaultTrendCards())
    val trendCards: StateFlow<List<TrendCardConfig>> = _trendCards.asStateFlow()

    private val _customTrendPresets = MutableStateFlow<List<CustomTrendPreset>>(emptyList())
    val customTrendPresets: StateFlow<List<CustomTrendPreset>> = _customTrendPresets.asStateFlow()

    val bodyMetrics: StateFlow<List<BodyMetricEntity>> = trendsDao.observeBodyMetrics()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val mealsForDate: StateFlow<List<MealLogEntity>> = _mealDate.flatMapLatest { d ->
        mealDao.observeByDate(d.toString())
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val mealPresets: StateFlow<List<MealPresetEntity>> = mealDao.observePresets()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val templates: StateFlow<List<WorkoutTemplateEntity>> = templateDao.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    private val completedSets = trendsDao.observeCompletedSets()
    val allCompletedSets: StateFlow<List<CompletedSetSummary>> = completedSets
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())
    val workoutsCount: StateFlow<Int> = completedSets
        .map { list -> list.map { it.date }.distinct().size }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), 0)
    val latestBodyWeightKg: StateFlow<Double?> = bodyMetrics
        .map { list -> list.firstOrNull { it.weightKg != null }?.weightKg }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), null)
    val exercisesList: StateFlow<List<ExerciseEntity>> = exerciseDao.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val weeklyVolume: StateFlow<List<MuscleVolumeRow>> = combine(completedSets, exercisesList, landmarks) { sets, exs, lms ->
        val cutoff = LocalDate.now().minusDays(7).toString()
        val exMap = exs.associateBy { it.id }
        val counts = mutableMapOf<String, Int>()
        for (st in sets) {
            if (st.date < cutoff) continue
            val ex = exMap[st.exerciseId] ?: continue
            val prim = runCatching { json.parseToJsonElement(ex.primaryMuscles).jsonArray.map { it.jsonPrimitive.content } }
                .getOrDefault(emptyList())
            for (m in prim) counts[m] = (counts[m] ?: 0) + 1
        }
        lms.entries.map { (m, lm) -> MuscleVolumeRow(m, counts[m] ?: 0, lm) }
            .sortedByDescending { it.sets }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val topLifts: StateFlow<List<TopLiftRow>> = combine(completedSets, exercisesList) { sets, exs ->
        val exMap = exs.associateBy { it.id }
        val bestByEx = mutableMapOf<String, Pair<Double, Double>>()
        for (st in sets) {
            val w = st.weightKg ?: 0.0
            val r = st.reps ?: 0
            if (w <= 0.0) continue
            val e1rm = WorkoutLogic.estimate1RmKg(w, r)
            val prev = bestByEx[st.exerciseId] ?: (0.0 to 0.0)
            bestByEx[st.exerciseId] = maxOf(prev.first, e1rm) to maxOf(prev.second, w)
        }
        bestByEx.entries.map { (exId, pair) ->
            TopLiftRow(exId, exMap[exId]?.name ?: exId, pair.first, pair.second)
        }.sortedByDescending { it.bestEst1RmKg }.take(15)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    init {
        viewModelScope.launch {
            _landmarks.value = withContext(Dispatchers.IO) {
                runCatching {
                    val raw = getApplication<Application>().assets.open("data/landmarks.json").bufferedReader().use { it.readText() }
                    val obj = json.parseToJsonElement(raw).jsonObject
                    val target = obj["landmarks"]?.jsonObject ?: obj["muscles"]?.jsonObject ?: obj
                    target.mapValues { (_, v) -> json.decodeFromString<MuscleLandmark>(v.toString()) }
                }.getOrDefault(emptyMap())
            }
            _equipmentTokens.value = withContext(Dispatchers.IO) {
                runCatching {
                    val raw = getApplication<Application>().assets.open("data/equipment.json").bufferedReader().use { it.readText() }
                    val arr = json.parseToJsonElement(raw).jsonObject["profiles"]?.jsonArray
                    arr?.flatMap { p -> p.jsonObject["available"]?.jsonArray?.map { it.jsonPrimitive.content } ?: emptyList() }
                        ?.distinct()?.sorted() ?: emptyList()
                }.getOrDefault(emptyList())
            }
            settingsDao.get("theme_mode")?.let { _themeMode.value = it.trim('"') }
            settingsDao.get("theme_color")?.let { _themeColor.value = AppColorTheme.fromKey(it.trim('"')) }
            settingsDao.get("accent_color")?.let { _accentColor.value = AppAccentColor.fromKey(it.trim('"')) }
            settingsDao.get("custom_accent_hex")?.let { _customAccentHex.value = it.trim('"') }
            settingsDao.get("auto_backup_enabled")?.let { _autoBackupEnabled.value = it.trim('"') == "true" }
            settingsDao.get("auto_backup_folder_uri")?.let { raw ->
                val clean = raw.trim('"')
                if (clean.isNotEmpty()) _autoBackupFolderUri.value = clean
            }
            settingsDao.get("ui_scale")?.toIntOrNull()?.let { _uiScale.value = it }
            settingsDao.get("display_unit")?.let { _unit.value = it.trim('"') }
            settingsDao.get("distance_unit")?.let { _distanceUnit.value = it.trim('"') }
            settingsDao.get("volume_landmarks")?.let { raw ->
                runCatching { _landmarkOverrides.value = json.decodeFromString(raw) }
            }
            settingsDao.get("exercise_maxes")?.let { raw ->
                runCatching { _knownMaxes.value = json.decodeFromString(raw) }
            }
            settingsDao.get("training_defaults")?.let { raw ->
                runCatching { _trainingDefaults.value = json.decodeFromString(raw) }
            }
            settingsDao.get("planner_defaults")?.let { raw ->
                runCatching { _plannerDefaults.value = json.decodeFromString(raw) }
            }
            settingsDao.get("trend_cards")?.let { raw ->
                runCatching {
                    val decoded = json.decodeFromString<List<TrendCardConfig>>(raw)
                    if (decoded.isNotEmpty()) _trendCards.value = decoded
                }
            }
            settingsDao.get("custom_trend_presets")?.let { raw ->
                runCatching { _customTrendPresets.value = json.decodeFromString(raw) }
            }
            settingsDao.get("trend_add_mode")?.let { raw ->
                _trendAddByChart.value = (raw == "chart")
            }
            _availableStyles.value = withContext(Dispatchers.IO) {
                runCatching {
                    val raw = getApplication<Application>().assets.open("data/styles.json").bufferedReader().use { it.readText() }
                    json.parseToJsonElement(raw).jsonObject["styles"]?.jsonArray?.map {
                        it.jsonObject["id"]!!.jsonPrimitive.content to it.jsonObject["name"]!!.jsonPrimitive.content
                    } ?: emptyList()
                }.getOrDefault(emptyList())
            }
            _availableSplits.value = withContext(Dispatchers.IO) {
                runCatching {
                    val raw = getApplication<Application>().assets.open("data/splits.json").bufferedReader().use { it.readText() }
                    json.parseToJsonElement(raw).jsonObject["splits"]?.jsonArray?.map {
                        it.jsonObject["id"]!!.jsonPrimitive.content to it.jsonObject["name"]!!.jsonPrimitive.content
                    } ?: emptyList()
                }.getOrDefault(emptyList())
            }
        }
    }

    fun updatePlannerDefaults(transform: (PlannerDefaultsState) -> PlannerDefaultsState) {
        val next = transform(_plannerDefaults.value)
        _plannerDefaults.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("planner_defaults", json.encodeToString(next))) }
    }

    fun selectActiveProfile(id: String) {
        viewModelScope.launch { profileDao.setActive(id) }
    }

    fun saveProfileTokens(profileId: String, name: String, tokens: Set<String>) {
        viewModelScope.launch {
            profileDao.upsert(
                com.careycarroll.fitnesstrainer.data.db.EquipmentProfileEntity(
                    id = profileId,
                    name = name.trim().ifEmpty { "Custom Gym" },
                    tokensJson = json.encodeToString(tokens.sorted()),
                    isCustom = 1,
                    isActive = 1,
                    updatedAt = Instant.now().toString()
                )
            )
            profileDao.setActive(profileId)
        }
    }

    fun createProfile(name: String) {
        val id = "prof_${UUID.randomUUID()}"
        saveProfileTokens(id, name, setOf("barbell", "rack", "bench", "dumbbell", "bodyweight"))
    }

    fun saveKnownMax(exercise: ExerciseEntity, valueLb: Double) {
        if (valueLb <= 0.0) return
        val next = (_knownMaxes.value.filterNot { it.exerciseId == exercise.id } +
            KnownMaxEntry(exercise.id, exercise.name, valueLb, LocalDate.now().toString()))
            .sortedBy { it.exerciseName }
        _knownMaxes.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("exercise_maxes", json.encodeToString(next))) }
    }

    fun deleteKnownMax(exerciseId: String) {
        val next = _knownMaxes.value.filterNot { it.exerciseId == exerciseId }
        _knownMaxes.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("exercise_maxes", json.encodeToString(next))) }
    }

    fun saveLandmark(muscle: String, lm: MuscleLandmark) {
        val next = _landmarkOverrides.value + (muscle to lm)
        _landmarkOverrides.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("volume_landmarks", json.encodeToString(next))) }
    }

    fun resetLandmark(muscle: String) {
        val next = _landmarkOverrides.value - muscle
        _landmarkOverrides.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("volume_landmarks", json.encodeToString(next))) }
    }

    fun updateTrainingDefaults(transform: (TrainingDefaultsState) -> TrainingDefaultsState) {
        val next = transform(_trainingDefaults.value)
        _trainingDefaults.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("training_defaults", json.encodeToString(next))) }
    }

    fun setSettingsSection(section: SettingsSection) {
        _settingsSection.value = section
    }

    fun setThemeMode(mode: String) {
        _themeMode.value = mode
        viewModelScope.launch { settingsDao.set(UserSettingEntity("theme_mode", "\"$mode\"")) }
    }

    fun setThemeColor(color: AppColorTheme) {
        _themeColor.value = color
        viewModelScope.launch { settingsDao.set(UserSettingEntity("theme_color", "\"${color.key}\"")) }
    }

    fun setAccentColor(accent: AppAccentColor) {
        _accentColor.value = accent
        viewModelScope.launch { settingsDao.set(UserSettingEntity("accent_color", "\"${accent.key}\"")) }
    }

    fun setCustomAccentHex(hex: String) {
        val normalized = if (hex.startsWith("#")) hex.uppercase() else "#${hex.uppercase()}"
        _customAccentHex.value = normalized
        _accentColor.value = AppAccentColor.CUSTOM
        viewModelScope.launch {
            settingsDao.set(UserSettingEntity("custom_accent_hex", "\"$normalized\""))
            settingsDao.set(UserSettingEntity("accent_color", "\"${AppAccentColor.CUSTOM.key}\""))
        }
    }

    fun setUiScale(scalePct: Int) {
        _uiScale.value = scalePct
        viewModelScope.launch { settingsDao.set(UserSettingEntity("ui_scale", scalePct.toString())) }
    }

    fun setUnit(unit: String) {
        _unit.value = unit
        viewModelScope.launch { settingsDao.set(UserSettingEntity("display_unit", "\"$unit\"")) }
    }

    fun setDistanceUnit(unit: String) {
        _distanceUnit.value = unit
        viewModelScope.launch { settingsDao.set(UserSettingEntity("distance_unit", "\"$unit\"")) }
    }

    fun setTrendTimeframe(tf: TrendTimeframe) {
        _trendTimeframe.value = tf
    }

    fun applyTrendPreset(preset: TrendPreset) {
        val cards = when (preset) {
            TrendPreset.OVERVIEW -> defaultTrendCards()
            TrendPreset.STRENGTH -> listOf(
                TrendCardConfig(id = "tc_str_squat", type = TrendCardType.EXERCISE, exerciseId = "back-squat", metric = "e1rm"),
                TrendCardConfig(id = "tc_str_bench", type = TrendCardType.EXERCISE, exerciseId = "barbell-bench-press", metric = "e1rm"),
                TrendCardConfig(id = "tc_str_dead", type = TrendCardType.EXERCISE, exerciseId = "conventional-deadlift", metric = "e1rm"),
                TrendCardConfig(id = "tc_str_ohp", type = TrendCardType.EXERCISE, exerciseId = "overhead-press", metric = "e1rm")
            )
            TrendPreset.HYPERTROPHY -> listOf(
                TrendCardConfig(id = "tc_hyp_rings", type = TrendCardType.MUSCLE, muscle = "all", metric = "sets"),
                TrendCardConfig(id = "tc_hyp_chest", type = TrendCardType.MUSCLE, muscle = "chest", metric = "sets"),
                TrendCardConfig(id = "tc_hyp_lats", type = TrendCardType.MUSCLE, muscle = "lats", metric = "sets"),
                TrendCardConfig(id = "tc_hyp_quads", type = TrendCardType.MUSCLE, muscle = "quads", metric = "sets"),
                TrendCardConfig(id = "tc_hyp_delts", type = TrendCardType.MUSCLE, muscle = "side_delts", metric = "sets")
            )
            TrendPreset.BODY -> listOf(
                TrendCardConfig(id = "tc_body_wt", type = TrendCardType.MEASUREMENT, metric = "weight"),
                TrendCardConfig(id = "tc_body_bf", type = TrendCardType.MEASUREMENT, metric = "body_fat"),
                TrendCardConfig(id = "tc_body_wk", type = TrendCardType.TRAINING, metric = "workouts"),
                TrendCardConfig(id = "tc_body_vol", type = TrendCardType.TRAINING, metric = "volume")
            )
        }
        persistTrendCards(cards)
    }

    fun saveCurrentAsTrendPreset(name: String) {
        val clean = name.trim().ifEmpty { return }
        val next = _customTrendPresets.value + CustomTrendPreset(
            id = "tp_${UUID.randomUUID()}",
            name = clean,
            cards = _trendCards.value
        )
        _customTrendPresets.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("custom_trend_presets", json.encodeToString(next))) }
    }

    fun applyCustomTrendPreset(preset: CustomTrendPreset) {
        persistTrendCards(preset.cards)
    }

    fun deleteCustomTrendPreset(id: String) {
        val next = _customTrendPresets.value.filterNot { it.id == id }
        _customTrendPresets.value = next
        viewModelScope.launch { settingsDao.set(UserSettingEntity("custom_trend_presets", json.encodeToString(next))) }
    }

    private fun persistTrendCards(list: List<TrendCardConfig>) {
        _trendCards.value = list
        viewModelScope.launch { settingsDao.set(UserSettingEntity("trend_cards", json.encodeToString(list))) }
    }

    fun setTrendAddByChart(byChart: Boolean) {
        _trendAddByChart.value = byChart
        viewModelScope.launch { settingsDao.set(UserSettingEntity("trend_add_mode", if (byChart) "chart" else "data")) }
    }

    fun addTrendCard(
        type: TrendCardType,
        chartStyle: String = "auto",
        metric: String? = null,
        muscle: String? = null
    ) {
        val id = "tc_${UUID.randomUUID()}"
        val defaultEx = topLifts.value.firstOrNull()?.exerciseId ?: "back-squat"
        val card = when (type) {
            TrendCardType.EXERCISE -> TrendCardConfig(
                id = id,
                type = type,
                exerciseId = defaultEx,
                metric = metric ?: "e1rm",
                chartStyle = chartStyle
            )
            TrendCardType.MUSCLE -> TrendCardConfig(
                id = id,
                type = type,
                muscle = muscle ?: "chest",
                metric = metric ?: "sets",
                chartStyle = chartStyle
            )
            TrendCardType.TRAINING -> TrendCardConfig(
                id = id,
                type = type,
                metric = metric ?: "workouts",
                chartStyle = chartStyle
            )
            TrendCardType.MEASUREMENT -> TrendCardConfig(
                id = id,
                type = type,
                metric = metric ?: "weight",
                chartStyle = chartStyle
            )
        }
        persistTrendCards(_trendCards.value + card)
    }

    fun updateTrendCard(updated: TrendCardConfig) {
        persistTrendCards(_trendCards.value.map { if (it.id == updated.id) updated else it })
    }

    fun removeTrendCard(id: String) {
        persistTrendCards(_trendCards.value.filterNot { it.id == id })
    }

    fun logBodyMetric(displayWeight: Double?, bodyFatPct: Double?) {
        val kg = displayWeight?.let { WorkoutLogic.displayToKg(it, _unit.value) }
        if (kg == null && bodyFatPct == null) return
        viewModelScope.launch {
            trendsDao.upsertBodyMetric(
                BodyMetricEntity(
                    id = "bm_${UUID.randomUUID()}",
                    date = LocalDate.now().toString(),
                    weightKg = kg,
                    bodyFatPct = bodyFatPct,
                    createdAt = Instant.now().toString()
                )
            )
        }
    }

    fun logBodyWeight(displayWeight: Double) = logBodyMetric(displayWeight, null)

    fun shiftMealDate(days: Long) {
        _mealDate.value = _mealDate.value.plusDays(days)
    }

    fun setMealDate(date: java.time.LocalDate) {
        _mealDate.value = date
    }

    fun addMeal(name: String, slot: String, calories: Int?, protein: Double?, carbs: Double?, fat: Double?, savePreset: Boolean) {
        val cleanName = name.trim().ifEmpty { return }
        val now = Instant.now().toString()
        val dateStr = _mealDate.value.toString()
        viewModelScope.launch {
            mealDao.upsertMeal(
                MealLogEntity(
                    id = "meal_${UUID.randomUUID()}",
                    date = dateStr,
                    mealSlot = slot,
                    name = cleanName,
                    calories = calories,
                    proteinG = protein,
                    carbsG = carbs,
                    fatG = fat,
                    createdAt = now
                )
            )
            if (savePreset) {
                mealDao.upsertPreset(
                    MealPresetEntity(
                        id = "mp_${UUID.randomUUID()}",
                        name = cleanName,
                        mealSlot = slot,
                        calories = calories,
                        proteinG = protein,
                        carbsG = carbs,
                        fatG = fat,
                        createdAt = now
                    )
                )
            }
        }
    }

    fun logPreset(preset: MealPresetEntity) {
        viewModelScope.launch {
            mealDao.upsertMeal(
                MealLogEntity(
                    id = "meal_${UUID.randomUUID()}",
                    date = _mealDate.value.toString(),
                    mealSlot = preset.mealSlot,
                    name = preset.name,
                    calories = preset.calories,
                    proteinG = preset.proteinG,
                    carbsG = preset.carbsG,
                    fatG = preset.fatG,
                    createdAt = Instant.now().toString()
                )
            )
        }
    }

    fun deleteMeal(id: String) {
        viewModelScope.launch { mealDao.deleteMeal(id) }
    }

    fun updateTemplateMeta(tmpl: WorkoutTemplateEntity, name: String, category: String) {
        val cleanName = name.trim().ifEmpty { return }
        val cleanCat = category.trim().ifEmpty { "custom" }
        viewModelScope.launch {
            templateDao.upsert(
                tmpl.copy(
                    name = cleanName,
                    category = cleanCat,
                    updatedAt = Instant.now().toString()
                )
            )
        }
    }

    fun deleteTemplate(id: String) {
        viewModelScope.launch {
            withContext(Dispatchers.IO) {
                db.openHelper.writableDatabase.execSQL("DELETE FROM workout_templates WHERE id = ?", arrayOf(id))
            }
        }
    }

    fun loadPrescribedTemplatePack(packId: String) {
        fun sets(exId: String, count: Int, reps: Int?, durSec: Int? = null, restSec: Int = 90): List<TemplateSetSpec> =
            List(count) { TemplateSetSpec(exerciseId = exId, reps = reps, durationSec = durSec, restSec = restSec) }

        fun singleBlock(title: String, exId: String, count: Int, reps: Int?, durSec: Int? = null, restSec: Int = 90) =
            TemplateBlockSpec(blockType = "straight", title = title, exercises = sets(exId, count, reps, durSec, restSec))

        val ppl = listOf(
            Triple("prescribed_ppl_push", "Push Day (PPL)", "Prescribed · PPL") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Barbell Bench Press", "barbell-bench-press", 4, 6, restSec = 150),
                    singleBlock("Incline Dumbbell Press", "incline-dumbbell-press", 3, 10, restSec = 90),
                    singleBlock("Overhead Press", "overhead-press", 3, 8, restSec = 120),
                    singleBlock("Lateral Raise", "dumbbell-lateral-raise", 3, 15, restSec = 60),
                    singleBlock("Triceps Pushdown", "cable-triceps-pushdown", 3, 12, restSec = 60)
                )
            ),
            Triple("prescribed_ppl_pull", "Pull Day (PPL)", "Prescribed · PPL") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Pull-Up", "pull-up", 3, 8, restSec = 120),
                    singleBlock("Barbell Row", "barbell-row", 4, 8, restSec = 120),
                    singleBlock("Lat Pulldown", "lat-pulldown", 3, 10, restSec = 90),
                    singleBlock("Seated Cable Row", "seated-cable-row", 3, 12, restSec = 90),
                    singleBlock("Face Pull", "face-pull", 3, 15, restSec = 60),
                    singleBlock("Barbell Curl", "barbell-curl", 3, 10, restSec = 60)
                )
            ),
            Triple("prescribed_ppl_legs", "Leg Day (PPL)", "Prescribed · PPL") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Back Squat", "back-squat", 4, 6, restSec = 180),
                    singleBlock("Romanian Deadlift", "romanian-deadlift", 3, 8, restSec = 120),
                    singleBlock("Leg Press", "leg-press", 3, 12, restSec = 90),
                    singleBlock("Standing Calf Raise", "standing-calf-raise", 4, 15, restSec = 60),
                    singleBlock("Hanging Leg Raise", "hanging-leg-raise", 3, 12, restSec = 60)
                )
            )
        )

        val upperLower = listOf(
            Triple("prescribed_ul_upper_a", "Upper A (Strength)", "Prescribed · Upper/Lower") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Barbell Bench Press", "barbell-bench-press", 4, 5, restSec = 150),
                    singleBlock("Barbell Row", "barbell-row", 4, 5, restSec = 150),
                    singleBlock("Overhead Press", "overhead-press", 3, 6, restSec = 120),
                    singleBlock("Pull-Up", "pull-up", 3, 8, restSec = 90),
                    singleBlock("Barbell Curl", "barbell-curl", 2, 10, restSec = 60),
                    singleBlock("Triceps Pushdown", "cable-triceps-pushdown", 2, 10, restSec = 60)
                )
            ),
            Triple("prescribed_ul_lower_a", "Lower A (Squat)", "Prescribed · Upper/Lower") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Back Squat", "back-squat", 4, 5, restSec = 180),
                    singleBlock("Romanian Deadlift", "romanian-deadlift", 3, 8, restSec = 120),
                    singleBlock("Leg Press", "leg-press", 3, 10, restSec = 90),
                    singleBlock("Standing Calf Raise", "standing-calf-raise", 4, 12, restSec = 60),
                    singleBlock("Plank", "plank", 3, null, durSec = 45, restSec = 60)
                )
            ),
            Triple("prescribed_ul_upper_b", "Upper B (Hypertrophy)", "Prescribed · Upper/Lower") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Incline Dumbbell Press", "incline-dumbbell-press", 4, 10, restSec = 90),
                    singleBlock("Seated Cable Row", "seated-cable-row", 4, 10, restSec = 90),
                    singleBlock("Lateral Raise", "dumbbell-lateral-raise", 3, 15, restSec = 60),
                    singleBlock("Lat Pulldown", "lat-pulldown", 3, 12, restSec = 90),
                    singleBlock("Face Pull", "face-pull", 3, 15, restSec = 60),
                    singleBlock("Dumbbell Curl", "dumbbell-curl", 3, 12, restSec = 60)
                )
            ),
            Triple("prescribed_ul_lower_b", "Lower B (Deadlift)", "Prescribed · Upper/Lower") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Conventional Deadlift", "conventional-deadlift", 3, 5, restSec = 180),
                    singleBlock("Front Squat", "front-squat", 3, 8, restSec = 120),
                    singleBlock("Leg Press", "leg-press", 3, 12, restSec = 90),
                    singleBlock("Standing Calf Raise", "standing-calf-raise", 4, 15, restSec = 60),
                    singleBlock("Hanging Leg Raise", "hanging-leg-raise", 3, 12, restSec = 60)
                )
            )
        )

        val fullBody = listOf(
            Triple("prescribed_fb_a", "Full Body A", "Prescribed · Full Body") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Back Squat", "back-squat", 3, 5, restSec = 180),
                    singleBlock("Barbell Bench Press", "barbell-bench-press", 3, 5, restSec = 150),
                    singleBlock("Barbell Row", "barbell-row", 3, 8, restSec = 120),
                    singleBlock("Lateral Raise", "dumbbell-lateral-raise", 3, 12, restSec = 60),
                    singleBlock("Plank", "plank", 3, null, durSec = 45, restSec = 60)
                )
            ),
            Triple("prescribed_fb_b", "Full Body B", "Prescribed · Full Body") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Conventional Deadlift", "conventional-deadlift", 3, 5, restSec = 180),
                    singleBlock("Overhead Press", "overhead-press", 3, 5, restSec = 150),
                    singleBlock("Pull-Up", "pull-up", 3, 8, restSec = 120),
                    singleBlock("Dumbbell Curl", "dumbbell-curl", 3, 10, restSec = 60),
                    singleBlock("Triceps Pushdown", "cable-triceps-pushdown", 3, 10, restSec = 60)
                )
            ),
            Triple("prescribed_core_cond", "Core & Posture", "Prescribed · Core") to TemplatePayload(
                blocks = listOf(
                    singleBlock("Hanging Leg Raise", "hanging-leg-raise", 4, 12, restSec = 60),
                    singleBlock("Plank", "plank", 4, null, durSec = 45, restSec = 60),
                    singleBlock("Face Pull", "face-pull", 3, 15, restSec = 60)
                )
            ),
            Triple("prescribed_barbell_complex", "Barbell Giant-Set Complex", "Prescribed · Complex") to TemplatePayload(
                blocks = listOf(
                    TemplateBlockSpec(
                        blockType = "circuit",
                        title = "135 lb Barbell Giant Set",
                        exercises = sets("overhead-press", 5, 6, restSec = 0) +
                            sets("conventional-deadlift", 5, 6, restSec = 0) +
                            sets("barbell-row", 5, 6, restSec = 0) +
                            sets("back-squat", 5, 6, restSec = 0) +
                            sets("push-up", 5, 10, restSec = 120)
                    )
                )
            )
        )

        val selected = when (packId) {
            "ppl" -> ppl
            "upper_lower" -> upperLower
            "full_body" -> fullBody
            else -> ppl + upperLower + fullBody
        }

        viewModelScope.launch {
            val now = Instant.now().toString()
            selected.forEach { (meta, payload) ->
                val (id, name, cat) = meta
                templateDao.upsert(
                    WorkoutTemplateEntity(
                        id = id,
                        name = name,
                        category = cat,
                        source = "prescribed",
                        templateJson = json.encodeToString(payload),
                        lastUsedAt = null,
                        createdAt = now,
                        updatedAt = now
                    )
                )
            }
        }
    }

    suspend fun buildBackupJson(): String = withContext(Dispatchers.IO) {
        val tmpls = templates.value.map { BackupTemplate(it.id, it.name, it.category, it.templateJson, it.createdAt, it.updatedAt) }
        val bms = bodyMetrics.value.map { BackupBodyMetric(it.id, it.date, it.weightKg, it.bodyFatPct, it.notes, it.createdAt) }
        val presets = mealPresets.value.map { BackupMealPreset(it.id, it.name, it.mealSlot, it.calories, it.proteinG, it.carbsG, it.fatG, it.createdAt) }
        val payload = AppBackupPayload(
            exportedAt = Instant.now().toString(),
            templates = tmpls,
            bodyMetrics = bms,
            mealPresets = presets
        )
        json.encodeToString(payload)
    }

    fun importBackupJson(raw: String) {
        viewModelScope.launch {
            runCatching {
                val payload = json.decodeFromString<AppBackupPayload>(raw)
                payload.templates.forEach {
                    templateDao.upsert(WorkoutTemplateEntity(it.id, it.name, it.category, "user", it.templateJson, null, it.createdAt, it.updatedAt))
                }
                payload.bodyMetrics.forEach {
                    trendsDao.upsertBodyMetric(BodyMetricEntity(it.id, it.date, it.weightKg, it.bodyFatPct, it.notes, it.createdAt))
                }
                payload.mealPresets.forEach {
                    mealDao.upsertPreset(MealPresetEntity(it.id, it.name, it.mealSlot, it.calories, it.proteinG, it.carbsG, it.fatG, null, it.createdAt))
                }
                _backupStatus.value = "Imported ${payload.templates.size} templates, ${payload.bodyMetrics.size} body metrics, ${payload.mealPresets.size} meal presets."
            }.onFailure { err ->
                _backupStatus.value = "Import failed: ${err.message}"
            }
        }
    }

    fun setBackupStatus(msg: String) {
        _backupStatus.value = msg
    }

    fun exportSqliteDb(uri: android.net.Uri) {
        viewModelScope.launch {
            runCatching {
                com.careycarroll.fitnesstrainer.data.db.SqliteBackupHelper.exportDbToUri(getApplication(), uri, db)
                _backupStatus.value = "Exported SQLite database (.db)."
            }.onFailure { err ->
                _backupStatus.value = "DB export failed: ${err.message}"
            }
        }
    }

    fun setAutoBackupEnabled(enabled: Boolean) {
        _autoBackupEnabled.value = enabled
        viewModelScope.launch {
            settingsDao.set(UserSettingEntity("auto_backup_enabled", if (enabled) "true" else "false"))
        }
    }

    fun setAutoBackupFolder(uri: android.net.Uri) {
        val app = getApplication<Application>()
        val flags = android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION or
            android.content.Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        runCatching { app.contentResolver.takePersistableUriPermission(uri, flags) }
        val uriStr = uri.toString()
        _autoBackupFolderUri.value = uriStr
        _autoBackupEnabled.value = true
        viewModelScope.launch {
            settingsDao.set(UserSettingEntity("auto_backup_folder_uri", "\"$uriStr\""))
            settingsDao.set(UserSettingEntity("auto_backup_enabled", "true"))
            runCatching {
                com.careycarroll.fitnesstrainer.data.db.SqliteBackupHelper.exportDbToTreeUri(app, uri, db)
                _backupStatus.value = "Auto-backup folder set and initial .db exported."
            }.onFailure { err ->
                _backupStatus.value = "Folder set, but export failed: ${err.message}"
            }
        }
    }

    fun runAutoBackupNow() {
        val uriStr = _autoBackupFolderUri.value ?: return
        viewModelScope.launch {
            runCatching {
                com.careycarroll.fitnesstrainer.data.db.SqliteBackupHelper.exportDbToTreeUri(
                    getApplication(),
                    android.net.Uri.parse(uriStr),
                    db
                )
                _backupStatus.value = "Backed up .db to folder."
            }.onFailure { err ->
                _backupStatus.value = "Folder backup failed: ${err.message}"
            }
        }
    }

    fun importSqliteDb(uri: android.net.Uri) {
        viewModelScope.launch {
            runCatching {
                val res = com.careycarroll.fitnesstrainer.data.db.SqliteBackupHelper.importDbFromUri(getApplication(), uri, db)
                _backupStatus.value = "Imported ${res.sessions} workouts, ${res.sets} sets, ${res.templates} templates, ${res.customExercises} custom exercises."
            }.onFailure { err ->
                _backupStatus.value = "DB restore failed: ${err.message}"
            }
        }
    }
}
