package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Info
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.PrimaryTabRow
import androidx.compose.material3.RichTooltip
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TooltipBox
import androidx.compose.material3.TooltipDefaults
import androidx.compose.material3.rememberTooltipState
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.launch
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.window.Dialog
import com.careycarroll.fitnesstrainer.ui.theme.AppAccentColor
import com.careycarroll.fitnesstrainer.ui.theme.AppColorTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.logger.ExercisePickerDialog
import kotlinx.serialization.json.Json

private val equipmentCategories: List<Pair<String, Set<String>>> = listOf(
    "Small Weights & Bands" to setOf("dumbbell", "kettlebell", "bands", "med_ball", "sandbag"),
    "Bars & Plates" to setOf("barbell", "ez_bar", "safety_bar", "trap_bar", "swiss_bar", "landmine", "plate"),
    "Benches & Racks" to setOf("bench", "rack", "pullup_bar", "dip_bar", "back_extension_bench", "captains_chair", "platform", "slant_board", "nordic_bench", "ghd"),
    "Machines & Cables" to setOf(
        "cable", "lat_pulldown", "seated_row", "chest_supported_row", "chest_press_machine",
        "incline_press_machine", "shoulder_press_machine", "pec_deck", "lateral_raise_machine",
        "preacher_curl_machine", "triceps_extension_machine", "leg_press", "hack_squat",
        "belt_squat", "smith_machine", "leg_extension_machine", "leg_curl_machine",
        "hip_thrust_machine", "hip_abductor_machine", "calf_machine", "ab_crunch_machine",
        "pendulum_squat", "reverse_hyper", "t_bar_row"
    ),
    "Cardio & Conditioning" to setOf(
        "treadmill", "stationary_bike", "air_bike", "elliptical", "rower", "ski_erg",
        "stair_climber", "jump_rope", "battle_ropes", "sled", "heavy_bag"
    ),
    "Bodyweight & Accessories" to setOf(
        "bodyweight", "ab_wheel", "box", "dip_belt", "rings", "parallettes",
        "stability_ball", "suspension_trainer", "weight_vest", "ankle_straps",
        "wrist_roller", "foam_roller"
    )
)

private fun groupEquipmentTokens(tokens: List<String>): List<Pair<String, List<String>>> {
    val grouped = mutableListOf<Pair<String, List<String>>>()
    val assigned = mutableSetOf<String>()
    for ((title, set) in equipmentCategories) {
        val matches = tokens.filter { it in set }
        if (matches.isNotEmpty()) {
            grouped.add(title to matches)
            assigned.addAll(matches)
        }
    }
    val remaining = tokens.filter { it !in assigned }
    if (remaining.isNotEmpty()) grouped.add("Other" to remaining)
    return grouped
}

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    vm: SecondaryViewModel,
    onExportDb: () -> Unit,
    onImportDb: () -> Unit,
    onPickAutoBackupFolder: () -> Unit,
    onExportBackup: () -> Unit,
    onImportBackup: () -> Unit,
    modifier: Modifier = Modifier
) {
    val section by vm.settingsSection.collectAsStateWithLifecycle()
    val themeMode by vm.themeMode.collectAsStateWithLifecycle()
    val themeColor by vm.themeColor.collectAsStateWithLifecycle()
    val accentColor by vm.accentColor.collectAsStateWithLifecycle()
    val customAccentHex by vm.customAccentHex.collectAsStateWithLifecycle()
    val uiScale by vm.uiScale.collectAsStateWithLifecycle()
    val unit by vm.unit.collectAsStateWithLifecycle()
    val distanceUnit by vm.distanceUnit.collectAsStateWithLifecycle()
    val workoutsCount by vm.workoutsCount.collectAsStateWithLifecycle()
    val latestBodyWeightKg by vm.latestBodyWeightKg.collectAsStateWithLifecycle()
    val templates by vm.templates.collectAsStateWithLifecycle()
    val profiles by vm.equipmentProfiles.collectAsStateWithLifecycle()
    val allTokens by vm.equipmentTokens.collectAsStateWithLifecycle()
    val knownMaxes by vm.knownMaxes.collectAsStateWithLifecycle()
    val landmarks by vm.landmarks.collectAsStateWithLifecycle()
    val defaults by vm.trainingDefaults.collectAsStateWithLifecycle()
    val plannerDefaults by vm.plannerDefaults.collectAsStateWithLifecycle()
    val availableStyles by vm.availableStyles.collectAsStateWithLifecycle()
    val availableSplits by vm.availableSplits.collectAsStateWithLifecycle()
    val exercises by vm.exercisesList.collectAsStateWithLifecycle()
    val backupStatus by vm.backupStatus.collectAsStateWithLifecycle()
    val autoBackupEnabled by vm.autoBackupEnabled.collectAsStateWithLifecycle()
    val autoBackupFolderUri by vm.autoBackupFolderUri.collectAsStateWithLifecycle()

    var showProfileSheet by remember { mutableStateOf(false) }
    var activeEquipCategory by remember { mutableStateOf<String?>(null) }
    var showColorDialog by remember { mutableStateOf(false) }
    var showAccentDialog by remember { mutableStateOf(false) }
    var activeDefaultsSheet by remember { mutableStateOf<String?>(null) }
    var activePrefSheet by remember { mutableStateOf<String?>(null) }
    var showMaxPicker by remember { mutableStateOf(false) }
    var pendingMaxEx by remember { mutableStateOf<com.careycarroll.fitnesstrainer.data.db.ExerciseEntity?>(null) }
    var newProfileName by remember { mutableStateOf("") }
    var maxValueText by remember { mutableStateOf("") }
    var selectedMuscle by remember { mutableStateOf("chest") }
    var muscleMenuOpen by remember { mutableStateOf(false) }
    var pStyleMenuOpen by remember { mutableStateOf(false) }
    var pSplitMenuOpen by remember { mutableStateOf(false) }

    val activeProfile = profiles.firstOrNull { it.isActive == 1 } ?: profiles.firstOrNull()
    val activeTokens = remember(activeProfile?.tokensJson) {
        runCatching { Json.decodeFromString<List<String>>(activeProfile?.tokensJson ?: "[]").toSet() }
            .getOrDefault(emptySet())
    }

    val tabSections = listOf(
        SettingsSection.GYM to "Gym & Equipment",
        SettingsSection.DEFAULTS to "Defaults & 1RM",
        SettingsSection.APP_SETTINGS to "App Preferences"
    )
    val selectedTabIndex = tabSections.indexOfFirst { it.first == section }.coerceAtLeast(0)

    Column(modifier = modifier.fillMaxSize()) {
        PrimaryTabRow(selectedTabIndex = selectedTabIndex) {
            tabSections.forEachIndexed { idx, (sec, label) ->
                Tab(
                    selected = selectedTabIndex == idx,
                    onClick = { vm.setSettingsSection(sec) },
                    text = { Text(label, maxLines = 1, overflow = TextOverflow.Ellipsis) }
                )
            }
        }

        LazyColumn(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(horizontal = 12.dp),
            contentPadding = PaddingValues(top = 10.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
        if (section != SettingsSection.APP_SETTINGS) {
            item(key = "profile_header") {
                val bwDisp = latestBodyWeightKg?.let { "${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(it, unit))} $unit" } ?: "—"
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text("My Profile", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                            Text(
                                "${unit.uppercase()} · ${distanceUnit.uppercase()}",
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.primary
                            )
                        }
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text("Workouts: $workoutsCount", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Text("Bodyweight: $bwDisp", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Text("1RMs: ${knownMaxes.size}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text(
                            "Active Gym: ${activeProfile?.name ?: "None"} (${activeTokens.size} items)",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
        }

        when (section) {
            SettingsSection.GYM -> {
                item(key = "profiles_card") {
                    val groupedTokens = remember(allTokens) { groupEquipmentTokens(allTokens) }
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                "Equipment Profiles",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(bottom = 4.dp)
                            )
                            HorizontalDivider()
                            HybridSettingRow(
                                title = "Active Gym",
                                subtitle = "${activeTokens.size} of ${allTokens.size} equipment selected",
                                valueLabel = activeProfile?.name ?: "None",
                                onClick = { showProfileSheet = true }
                            )
                            if (activeProfile != null) {
                                HorizontalDivider()
                                groupedTokens.forEach { (category, tokens) ->
                                    val selectedCount = tokens.count { it in activeTokens }
                                    HybridSettingRow(
                                        title = category,
                                        subtitle = "${tokens.size} items",
                                        valueLabel = "$selectedCount / ${tokens.size}",
                                        onClick = { activeEquipCategory = category }
                                    )
                                }
                            }
                        }
                    }
                }
            }

            SettingsSection.DEFAULTS -> {
                item(key = "defaults_card") {
                    val jointsSummary = if (defaults.avoidJoints.isEmpty()) {
                        "None"
                    } else if (defaults.avoidJoints.size == 1) {
                        defaults.avoidJoints.first().replace('_', ' ')
                    } else {
                        "${defaults.avoidJoints.size} selected"
                    }
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                "Training & Bar Defaults",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(bottom = 4.dp)
                            )
                            HorizontalDivider()
                            HybridSettingRow(
                                title = "Plate Increment",
                                subtitle = "Rounding step ($unit)",
                                valueLabel = "${WorkoutLogic.formatNum(defaults.plateIncrement)} $unit",
                                onClick = { activeDefaultsSheet = "plate" }
                            )
                            HybridSettingRow(
                                title = "Drop-Set Reduction",
                                subtitle = "Weight drop per step",
                                valueLabel = "-${defaults.dropSetPct}%",
                                onClick = { activeDefaultsSheet = "drop" }
                            )
                            HybridSettingRow(
                                title = "WOD Prep Countdown",
                                subtitle = "Countdown before work starts",
                                valueLabel = "${defaults.wodPrepSec}s",
                                onClick = { activeDefaultsSheet = "wod" }
                            )
                            HybridSettingRow(
                                title = "Joint Exclusions",
                                subtitle = "Avoid flagged movements",
                                valueLabel = jointsSummary,
                                onClick = { activeDefaultsSheet = "joints" }
                            )
                            HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text("Voice Cues (TTS)", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text("Speak countdowns and rest-complete cues", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Switch(
                                    checked = defaults.voiceCuesEnabled,
                                    onCheckedChange = { on -> vm.updateTrainingDefaults { it.copy(voiceCuesEnabled = on) } }
                                )
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text("Timer Buzzer", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text("Play tone when rest or round completes", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Switch(
                                    checked = defaults.buzzerEnabled,
                                    onCheckedChange = { on -> vm.updateTrainingDefaults { it.copy(buzzerEnabled = on) } }
                                )
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text("Force Audio Over DND", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text("Use Alarm stream so voice & buzzer bypass Do Not Disturb", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Switch(
                                    checked = defaults.overrideDndAudio,
                                    onCheckedChange = { on -> vm.updateTrainingDefaults { it.copy(overrideDndAudio = on) } }
                                )
                            }
                        }
                    }
                }

                item(key = "planner_defaults_card") {
                    val curStyleName = availableStyles.find { it.first == plannerDefaults.styleId }?.second ?: plannerDefaults.styleId
                    val curSplitName = plannerDefaults.splitId?.let { id -> availableSplits.find { it.first == id }?.second } ?: "Auto"
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                "Planner Defaults",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(bottom = 4.dp)
                            )
                            HorizontalDivider()
                            HybridSettingRow(
                                title = "Training Style",
                                subtitle = "Preset for new blocks",
                                valueLabel = curStyleName,
                                onClick = { activeDefaultsSheet = "style" }
                            )
                            HybridSettingRow(
                                title = "Weekly Split",
                                subtitle = "Matches sessions per week",
                                valueLabel = curSplitName,
                                onClick = { activeDefaultsSheet = "split" }
                            )
                            HybridSettingRow(
                                title = "Sessions / Week",
                                subtitle = "Default weekly frequency",
                                valueLabel = "${plannerDefaults.daysPerWeek} days",
                                onClick = { activeDefaultsSheet = "days" }
                            )
                            val workoutDaysLabel = if (plannerDefaults.availableDays.size >= 7) {
                                "All 7 days"
                            } else {
                                plannerDefaults.availableDays.joinToString(", ") {
                                    it.take(3).replaceFirstChar { c -> c.uppercase() }
                                }
                            }
                            HybridSettingRow(
                                title = "Workout Days",
                                subtitle = "Days of the week you train",
                                valueLabel = workoutDaysLabel,
                                onClick = { activeDefaultsSheet = "workout_days" }
                            )
                            HybridSettingRow(
                                title = "Block Length",
                                subtitle = "Default mesocycle weeks",
                                valueLabel = "${plannerDefaults.blockWeeks}w",
                                onClick = { activeDefaultsSheet = "weeks" }
                            )
                            HybridSettingRow(
                                title = "Experience Level",
                                subtitle = "Volume & complexity tier",
                                valueLabel = "Lv ${plannerDefaults.skillLevel}",
                                onClick = { activeDefaultsSheet = "skill" }
                            )
                        }
                    }
                }

                item(key = "maxes_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("Known 1RM Maxes", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                OutlinedButton(onClick = { showMaxPicker = true }) { Text("+ Add 1RM") }
                            }
                            if (knownMaxes.isEmpty()) {
                                Text("No 1RM maxes saved yet.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            } else {
                                knownMaxes.forEach { m ->
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text("${m.exerciseName}: ${WorkoutLogic.formatNum(m.e1rmLb)} lb", style = MaterialTheme.typography.bodySmall)
                                        TextButton(onClick = { vm.deleteKnownMax(m.exerciseId) }) { Text("✕") }
                                    }
                                }
                            }
                        }
                    }
                }

                item(key = "landmarks_card") {
                    val muscles = landmarks.keys.sorted()
                    val curLm = landmarks[selectedMuscle] ?: MuscleLandmark()
                    var mv by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mv.toString()) }
                    var mev by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mev.toString()) }
                    var mav by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mav.toString()) }
                    var mrv by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mrv.toString()) }

                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Volume Landmarks (Weekly Sets)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Box {
                                OutlinedButton(onClick = { muscleMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Muscle: ${selectedMuscle.replaceFirstChar { it.uppercase() }}")
                                }
                                DropdownMenu(expanded = muscleMenuOpen, onDismissRequest = { muscleMenuOpen = false }) {
                                    muscles.forEach { m ->
                                        DropdownMenuItem(
                                            text = { Text(m.replaceFirstChar { it.uppercase() }) },
                                            onClick = {
                                                selectedMuscle = m
                                                muscleMenuOpen = false
                                            }
                                        )
                                    }
                                }
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                OutlinedTextField(value = mv, onValueChange = { mv = it }, label = { Text("MV") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                                OutlinedTextField(value = mev, onValueChange = { mev = it }, label = { Text("MEV") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                                OutlinedTextField(value = mav, onValueChange = { mav = it }, label = { Text("MAV") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                                OutlinedTextField(value = mrv, onValueChange = { mrv = it }, label = { Text("MRV") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(onClick = {
                                    vm.saveLandmark(
                                        selectedMuscle,
                                        MuscleLandmark(
                                            mv.toIntOrNull() ?: curLm.mv,
                                            mev.toIntOrNull() ?: curLm.mev,
                                            mav.toIntOrNull() ?: curLm.mav,
                                            mrv.toIntOrNull() ?: curLm.mrv
                                        )
                                    )
                                }) { Text("Save") }
                                OutlinedButton(onClick = { vm.resetLandmark(selectedMuscle) }) { Text("Reset") }
                            }
                        }
                    }
                }

            }

            SettingsSection.APP_SETTINGS -> {
                item(key = "units_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                "Units & Appearance",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(bottom = 4.dp)
                            )
                            HorizontalDivider()
                            HybridSettingRow(
                                title = "Weight Unit",
                                subtitle = "Logger, plates & 1RM",
                                valueLabel = if (unit == "kg") "Kilograms (kg)" else "Pounds (lb)",
                                onClick = { activePrefSheet = "weight_unit" }
                            )
                            HybridSettingRow(
                                title = "Distance Unit",
                                subtitle = "Conditioning & cardio",
                                valueLabel = if (distanceUnit == "km") "Kilometers (km)" else "Miles (mi)",
                                onClick = { activePrefSheet = "distance_unit" }
                            )
                            HybridSettingRow(
                                title = "Theme Mode",
                                subtitle = "System, Dark, or Light",
                                valueLabel = themeMode.replaceFirstChar { it.uppercase() },
                                onClick = { activePrefSheet = "theme_mode" }
                            )
                            HybridSettingRow(
                                title = "Color",
                                subtitle = "Background & surface palette",
                                valueLabel = themeColor.label,
                                onClick = { showColorDialog = true }
                            )
                            HybridSettingRow(
                                title = "Accent",
                                subtitle = "Buttons, chips & highlights",
                                valueLabel = if (accentColor == AppAccentColor.CUSTOM) customAccentHex else accentColor.label,
                                onClick = { showAccentDialog = true }
                            )
                            HybridSettingRow(
                                title = "UI & Font Scale",
                                subtitle = "Sample: 3 × 8 @ 225 $unit",
                                valueLabel = "$uiScale%",
                                onClick = { activePrefSheet = "ui_scale" }
                            )
                        }
                    }
                }

                item(key = "db_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("SQLite Database (.db)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                InfoTooltipIcon(
                                    title = "Full Database Backup (.db)",
                                    body = "Includes all workouts, sets, PRs, templates, custom exercises, body metrics, settings, and equipment profiles."
                                )
                            }
                            Text(
                                "Import your .db backup from the web PWA to restore all past workouts, sets, PRs, custom exercises, and templates.",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(onClick = onImportDb) { Text("Restore .db") }
                                OutlinedButton(onClick = onExportDb) { Text("Export .db") }
                            }
                            HorizontalDivider()
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text("Auto-backup on workout finish", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text(
                                        if (autoBackupFolderUri != null) "Folder configured" else "Choose a folder to enable",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                Switch(
                                    checked = autoBackupEnabled && autoBackupFolderUri != null,
                                    onCheckedChange = { checked ->
                                        if (checked && autoBackupFolderUri == null) {
                                            onPickAutoBackupFolder()
                                        } else {
                                            vm.setAutoBackupEnabled(checked)
                                        }
                                    }
                                )
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                OutlinedButton(onClick = onPickAutoBackupFolder) {
                                    Text(if (autoBackupFolderUri == null) "Choose Folder" else "Change Folder")
                                }
                                if (autoBackupFolderUri != null) {
                                    OutlinedButton(onClick = vm::runAutoBackupNow) {
                                        Text("Back Up Now")
                                    }
                                }
                            }
                        }
                    }
                }
                item(key = "backup_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("JSON Backup", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                InfoTooltipIcon(
                                    title = "Full Cross-Platform Backup (.json)",
                                    body = "Exports/imports workouts, sets, equipment profiles, and settings (v2 JSON) compatible with the Web app."
                                )
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                OutlinedButton(onClick = onExportBackup) { Text("Export JSON") }
                                OutlinedButton(onClick = onImportBackup) { Text("Import JSON") }
                            }
                            if (!backupStatus.isNullOrBlank()) {
                                Text(backupStatus!!, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                }
            }
        }

        item { Spacer(modifier = Modifier.height(24.dp)) }
    }

    if (showMaxPicker) {
        ExercisePickerDialog(
            title = "Add Known 1RM",
            exercises = exercises,
            onDismiss = { showMaxPicker = false },
            onPick = { ex, _ ->
                showMaxPicker = false
                maxValueText = ""
                pendingMaxEx = ex
            }
        )
    }

    pendingMaxEx?.let { ex ->
        androidx.compose.ui.window.Dialog(onDismissRequest = { pendingMaxEx = null }) {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Known 1RM · ${ex.name}", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    OutlinedTextField(
                        value = maxValueText,
                        onValueChange = { maxValueText = it },
                        label = { Text("One-rep max (lb)") },
                        placeholder = { Text("225") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                        TextButton(onClick = { pendingMaxEx = null }) { Text("Cancel") }
                        Button(onClick = {
                            val v = maxValueText.toDoubleOrNull() ?: 0.0
                            if (v > 0) vm.saveKnownMax(ex, v)
                            pendingMaxEx = null
                        }) { Text("Save") }
                    }
                }
            }
        }
        }
    }

    if (showProfileSheet) {
        ModalBottomSheet(onDismissRequest = { showProfileSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Equipment Profiles", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                HorizontalDivider()
                profiles.forEach { pf ->
                    SheetOptionRow(
                        label = pf.name,
                        selected = pf.id == activeProfile?.id,
                        onClick = {
                            vm.selectActiveProfile(pf.id)
                            showProfileSheet = false
                        }
                    )
                }
                HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    OutlinedTextField(
                        value = newProfileName,
                        onValueChange = { newProfileName = it },
                        placeholder = { Text("New profile name…") },
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    Button(
                        onClick = {
                            if (newProfileName.isNotBlank()) {
                                vm.createProfile(newProfileName)
                                newProfileName = ""
                                showProfileSheet = false
                            }
                        }
                    ) { Text("Create") }
                }
            }
        }
    }

    if (activeEquipCategory != null && activeProfile != null) {
        val groupedTokens = remember(allTokens) { groupEquipmentTokens(allTokens) }
        val catTokens = groupedTokens.firstOrNull { it.first == activeEquipCategory }?.second.orEmpty()
        ModalBottomSheet(onDismissRequest = { activeEquipCategory = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(activeEquipCategory!!, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Row {
                        TextButton(onClick = {
                            vm.saveProfileTokens(activeProfile.id, activeProfile.name, activeTokens + catTokens)
                        }) { Text("All") }
                        TextButton(onClick = {
                            vm.saveProfileTokens(activeProfile.id, activeProfile.name, activeTokens - catTokens.toSet())
                        }) { Text("Clear") }
                        TextButton(onClick = { activeEquipCategory = null }) { Text("Done") }
                    }
                }
                HorizontalDivider()
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    catTokens.forEach { tok ->
                        val has = tok in activeTokens
                        FilterChip(
                            selected = has,
                            onClick = {
                                val next = if (has) activeTokens - tok else activeTokens + tok
                                vm.saveProfileTokens(activeProfile.id, activeProfile.name, next)
                            },
                            label = { Text(tok.replace('_', ' ')) }
                        )
                    }
                }
            }
        }
    }

    if (activeDefaultsSheet != null) {
        ModalBottomSheet(onDismissRequest = { activeDefaultsSheet = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                val sheetTitle = when (activeDefaultsSheet) {
                    "plate" -> "Plate Increment ($unit)"
                    "drop" -> "Drop-Set Reduction"
                    "wod" -> "WOD Prep Countdown"
                    "joints" -> "Joint / Injury Exclusions"
                    "style" -> "Default Training Style"
                    "split" -> "Default Weekly Split"
                    "days" -> "Default Sessions / Week"
                    "workout_days" -> "Workout Days"
                    "weeks" -> "Default Block Length"
                    else -> "Default Experience Level"
                }
                Text(sheetTitle, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                HorizontalDivider()

                when (activeDefaultsSheet) {
                    "plate" -> listOf(10.0, 5.0, 2.5, 1.0, 0.5).forEach { inc ->
                        SheetOptionRow(
                            label = "${WorkoutLogic.formatNum(inc)} $unit",
                            selected = defaults.plateIncrement == inc,
                            onClick = {
                                vm.updateTrainingDefaults { it.copy(plateIncrement = inc) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                    "drop" -> listOf(15, 20, 25, 30).forEach { pct ->
                        SheetOptionRow(
                            label = "-$pct%",
                            selected = defaults.dropSetPct == pct,
                            onClick = {
                                vm.updateTrainingDefaults { it.copy(dropSetPct = pct) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                    "wod" -> listOf(0, 5, 10).forEach { sec ->
                        SheetOptionRow(
                            label = "${sec}s",
                            selected = defaults.wodPrepSec == sec,
                            onClick = {
                                vm.updateTrainingDefaults { it.copy(wodPrepSec = sec) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                    "joints" -> {
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            listOf("shoulder", "lower_back", "knee", "elbow", "wrist", "hip", "ankle", "neck").forEach { j ->
                                val active = j in defaults.avoidJoints
                                FilterChip(
                                    selected = active,
                                    onClick = {
                                        vm.updateTrainingDefaults { d ->
                                            val next = if (active) d.avoidJoints - j else d.avoidJoints + j
                                            d.copy(avoidJoints = next)
                                        }
                                    },
                                    label = { Text(j.replace('_', ' ')) }
                                )
                            }
                        }
                        Button(
                            onClick = { activeDefaultsSheet = null },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Done") }
                    }
                    "style" -> availableStyles.forEach { (id, name) ->
                        SheetOptionRow(
                            label = name,
                            selected = plannerDefaults.styleId == id,
                            onClick = {
                                vm.updatePlannerDefaults { it.copy(styleId = id) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                    "split" -> {
                        SheetOptionRow(
                            label = "Auto (match sessions/week)",
                            selected = plannerDefaults.splitId == null,
                            onClick = {
                                vm.updatePlannerDefaults { it.copy(splitId = null) }
                                activeDefaultsSheet = null
                            }
                        )
                        availableSplits.forEach { (id, name) ->
                            SheetOptionRow(
                                label = name,
                                selected = plannerDefaults.splitId == id,
                                onClick = {
                                    vm.updatePlannerDefaults { it.copy(splitId = id) }
                                    activeDefaultsSheet = null
                                }
                            )
                        }
                    }
                    "days" -> (1..7).forEach { d ->
                        SheetOptionRow(
                            label = "$d days / week",
                            selected = plannerDefaults.daysPerWeek == d,
                            onClick = {
                                vm.updatePlannerDefaults { it.copy(daysPerWeek = d) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                    "workout_days" -> {
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            val orderedDays = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun")
                            orderedDays.forEach { d ->
                                val active = d in plannerDefaults.availableDays
                                FilterChip(
                                    selected = active,
                                    onClick = {
                                        vm.updatePlannerDefaults { pd ->
                                            val next = if (active && pd.availableDays.size > 1) {
                                                pd.availableDays - d
                                            } else if (!active) {
                                                orderedDays.filter { it == d || it in pd.availableDays }
                                            } else {
                                                pd.availableDays
                                            }
                                            pd.copy(availableDays = next)
                                        }
                                    },
                                    label = { Text(d.replaceFirstChar { it.uppercase() }) }
                                )
                            }
                        }
                        Button(
                            onClick = { activeDefaultsSheet = null },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Done") }
                    }
                    "weeks" -> listOf(1, 2, 3, 4, 6, 8, 12).forEach { w ->
                        SheetOptionRow(
                            label = "$w weeks",
                            selected = plannerDefaults.blockWeeks == w,
                            onClick = {
                                vm.updatePlannerDefaults { it.copy(blockWeeks = w) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                    "skill" -> (1..5).forEach { lvl ->
                        SheetOptionRow(
                            label = "Level $lvl",
                            selected = plannerDefaults.skillLevel == lvl,
                            onClick = {
                                vm.updatePlannerDefaults { it.copy(skillLevel = lvl) }
                                activeDefaultsSheet = null
                            }
                        )
                    }
                }
            }
        }
    }

    if (activePrefSheet != null) {
        ModalBottomSheet(onDismissRequest = { activePrefSheet = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                val prefTitle = when (activePrefSheet) {
                    "weight_unit" -> "Weight Unit"
                    "distance_unit" -> "Distance Unit"
                    "theme_mode" -> "Theme Mode"
                    else -> "UI & Font Scale"
                }
                Text(prefTitle, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                HorizontalDivider()
                when (activePrefSheet) {
                    "weight_unit" -> listOf("lb" to "Pounds (lb)", "kg" to "Kilograms (kg)").forEach { (k, lbl) ->
                        SheetOptionRow(
                            label = lbl,
                            selected = unit == k,
                            onClick = {
                                vm.setUnit(k)
                                activePrefSheet = null
                            }
                        )
                    }
                    "distance_unit" -> listOf("mi" to "Miles (mi)", "km" to "Kilometers (km)").forEach { (k, lbl) ->
                        SheetOptionRow(
                            label = lbl,
                            selected = distanceUnit == k,
                            onClick = {
                                vm.setDistanceUnit(k)
                                activePrefSheet = null
                            }
                        )
                    }
                    "theme_mode" -> listOf("system" to "System", "dark" to "Dark", "light" to "Light").forEach { (k, lbl) ->
                        SheetOptionRow(
                            label = lbl,
                            selected = themeMode == k,
                            onClick = {
                                vm.setThemeMode(k)
                                activePrefSheet = null
                            }
                        )
                    }
                    "ui_scale" -> listOf(100, 115, 130, 150).forEach { pct ->
                        SheetOptionRow(
                            label = "$pct%",
                            selected = uiScale == pct,
                            onClick = {
                                vm.setUiScale(pct)
                                activePrefSheet = null
                            }
                        )
                    }
                }
            }
        }
    }

    if (showColorDialog) {
        Dialog(onDismissRequest = { showColorDialog = false }) {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("Theme Color", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        TextButton(onClick = { showColorDialog = false }) { Text("Done") }
                    }
                    AppColorTheme.entries.forEach { option ->
                        val isSelected = option == themeColor
                        val s = option.withAccent(accentColor, customAccentHex)
                        Surface(
                            color = s.background,
                            shape = RoundedCornerShape(12.dp),
                            border = BorderStroke(
                                width = if (isSelected) 2.dp else 1.dp,
                                color = if (isSelected) s.primary else s.outline
                            ),
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    vm.setThemeColor(option)
                                    if (themeMode == "light") vm.setThemeMode("dark")
                                    showColorDialog = false
                                }
                        ) {
                            Column(
                                modifier = Modifier.padding(10.dp),
                                verticalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(16.dp)
                                                .clip(CircleShape)
                                                .background(s.primary)
                                        )
                                        Text(
                                            text = if (isSelected) "${option.label} ✓" else option.label,
                                            color = s.onBackground,
                                            style = MaterialTheme.typography.titleSmall,
                                            fontWeight = FontWeight.Bold
                                        )
                                    }
                                    Surface(
                                        color = s.primary,
                                        shape = RoundedCornerShape(6.dp)
                                    ) {
                                        Text(
                                            "Start",
                                            color = s.onPrimary,
                                            style = MaterialTheme.typography.labelSmall,
                                            fontWeight = FontWeight.Bold,
                                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp)
                                        )
                                    }
                                }
                                Surface(
                                    color = s.surface,
                                    shape = RoundedCornerShape(8.dp),
                                    border = BorderStroke(1.dp, s.outline),
                                    modifier = Modifier.fillMaxWidth()
                                ) {
                                    Row(
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text("Barbell Bench Press", color = s.onSurface, style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
                                        Text("3 × 8", color = s.onSurfaceVariant, style = MaterialTheme.typography.labelSmall)
                                    }
                                }
                                Text(option.subtitle, color = s.onSurfaceVariant, style = MaterialTheme.typography.labelSmall)
                            }
                        }
                    }
                }
            }
        }
    }

    if (showAccentDialog) {
        var hexInput by remember(customAccentHex) { mutableStateOf(customAccentHex) }
        val initColor = AppAccentColor.parseHexOrNull(hexInput) ?: Color(0xFFEF4444)
        val initHsv = remember(customAccentHex) {
            FloatArray(3).also { android.graphics.Color.colorToHSV(initColor.toArgb(), it) }
        }
        var hue by remember { mutableStateOf(initHsv[0]) }
        var sat by remember { mutableStateOf(initHsv[1]) }
        var value by remember { mutableStateOf(initHsv[2]) }
        val customColor = Color.hsv(hue, sat, value)

        Dialog(onDismissRequest = { showAccentDialog = false }) {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(
                    modifier = Modifier
                        .padding(14.dp)
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("Accent Color", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        TextButton(onClick = { showAccentDialog = false }) { Text("Done") }
                    }
                    AppAccentColor.entries.filter { it != AppAccentColor.CUSTOM }.forEach { option ->
                        val isSelected = option == accentColor
                        val s = themeColor.withAccent(option)
                        Surface(
                            color = s.background,
                            shape = RoundedCornerShape(12.dp),
                            border = BorderStroke(
                                width = if (isSelected) 2.dp else 1.dp,
                                color = if (isSelected) option.primary else s.outline
                            ),
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    vm.setAccentColor(option)
                                    showAccentDialog = false
                                }
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 12.dp, vertical = 9.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(18.dp)
                                            .clip(CircleShape)
                                            .background(option.primary)
                                    )
                                    Text(
                                        text = if (isSelected) "${option.label} ✓" else option.label,
                                        color = option.primary,
                                        style = MaterialTheme.typography.titleSmall,
                                        fontWeight = FontWeight.Bold
                                    )
                                }
                                Surface(
                                    color = option.primary,
                                    shape = RoundedCornerShape(6.dp)
                                ) {
                                    Text(
                                        "Sample",
                                        color = option.onPrimary,
                                        style = MaterialTheme.typography.labelSmall,
                                        fontWeight = FontWeight.Bold,
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp)
                                    )
                                }
                            }
                        }
                    }

                    val isCustomSelected = accentColor == AppAccentColor.CUSTOM
                    val customPreviewHex = String.format("#%06X", 0xFFFFFF and customColor.toArgb())
                    val (_, customOnPrimary) = AppAccentColor.resolve(AppAccentColor.CUSTOM, customPreviewHex)
                    Surface(
                        color = themeColor.scheme.background,
                        shape = RoundedCornerShape(12.dp),
                        border = BorderStroke(
                            width = if (isCustomSelected) 2.dp else 1.dp,
                            color = if (isCustomSelected) customColor else themeColor.scheme.outline
                        ),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            modifier = Modifier.padding(12.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(18.dp)
                                            .clip(CircleShape)
                                            .background(customColor)
                                    )
                                    Text(
                                        text = if (isCustomSelected) "Custom ✓" else "Custom",
                                        color = customColor,
                                        style = MaterialTheme.typography.titleSmall,
                                        fontWeight = FontWeight.Bold
                                    )
                                }
                                Surface(color = customColor, shape = RoundedCornerShape(6.dp)) {
                                    Text(
                                        "Sample",
                                        color = customOnPrimary,
                                        style = MaterialTheme.typography.labelSmall,
                                        fontWeight = FontWeight.Bold,
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp)
                                    )
                                }
                            }
                            Text("Hue", style = MaterialTheme.typography.labelSmall, color = themeColor.scheme.onSurfaceVariant)
                            Slider(
                                value = hue,
                                onValueChange = {
                                    hue = it
                                    val c = Color.hsv(hue, sat, value)
                                    hexInput = String.format("#%06X", 0xFFFFFF and c.toArgb())
                                },
                                valueRange = 0f..360f
                            )
                            Text("Saturation", style = MaterialTheme.typography.labelSmall, color = themeColor.scheme.onSurfaceVariant)
                            Slider(
                                value = sat,
                                onValueChange = {
                                    sat = it
                                    val c = Color.hsv(hue, sat, value)
                                    hexInput = String.format("#%06X", 0xFFFFFF and c.toArgb())
                                },
                                valueRange = 0f..1f
                            )
                            Text("Brightness", style = MaterialTheme.typography.labelSmall, color = themeColor.scheme.onSurfaceVariant)
                            Slider(
                                value = value,
                                onValueChange = {
                                    value = it
                                    val c = Color.hsv(hue, sat, value)
                                    hexInput = String.format("#%06X", 0xFFFFFF and c.toArgb())
                                },
                                valueRange = 0.2f..1f
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                OutlinedTextField(
                                    value = hexInput,
                                    onValueChange = { txt ->
                                        hexInput = txt
                                        AppAccentColor.parseHexOrNull(txt)?.let { parsed ->
                                            val hsv = FloatArray(3)
                                            android.graphics.Color.colorToHSV(parsed.toArgb(), hsv)
                                            hue = hsv[0]
                                            sat = hsv[1]
                                            value = hsv[2]
                                        }
                                    },
                                    label = { Text("Hex") },
                                    singleLine = true,
                                    modifier = Modifier.weight(1f)
                                )
                                Button(
                                    onClick = {
                                        val finalHex = if (AppAccentColor.parseHexOrNull(hexInput) != null) {
                                            hexInput
                                        } else {
                                            customPreviewHex
                                        }
                                        vm.setCustomAccentHex(finalHex)
                                        showAccentDialog = false
                                    }
                                ) {
                                    Text("Apply")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun HybridSettingRow(
    title: String,
    subtitle: String,
    valueLabel: String,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 4.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 10.dp)) {
            Text(title, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
            Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Surface(
            color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
            shape = RoundedCornerShape(8.dp),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary)
        ) {
            Text(
                text = valueLabel,
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.labelMedium,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp)
            )
        }
    }
}

@Composable
private fun SheetOptionRow(
    label: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    Surface(
        color = if (selected) MaterialTheme.colorScheme.primary.copy(alpha = 0.14f) else MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(10.dp),
        border = BorderStroke(1.dp, if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline),
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = label,
                color = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium
            )
            if (selected) {
                Text(
                    text = "✓",
                    color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.bodyMedium,
                    fontWeight = FontWeight.Bold
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun InfoTooltipIcon(
    title: String,
    body: String
) {
    val tooltipState = rememberTooltipState(isPersistent = true)
    val scope = rememberCoroutineScope()
    TooltipBox(
        positionProvider = TooltipDefaults.rememberRichTooltipPositionProvider(),
        tooltip = {
            RichTooltip(
                title = { Text(title, fontWeight = FontWeight.Bold) }
            ) {
                Text(body)
            }
        },
        state = tooltipState
    ) {
        IconButton(onClick = { scope.launch { tooltipState.show() } }) {
            Icon(
                imageVector = Icons.Default.Info,
                contentDescription = title,
                tint = MaterialTheme.colorScheme.primary
            )
        }
    }
}
