package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
    "Bars & Plates" to setOf("barbell", "ez_bar", "safety_bar", "trap_bar", "landmine", "plate"),
    "Benches & Racks" to setOf("bench", "rack", "pullup_bar", "dip_bar", "back_extension_bench", "captains_chair", "platform", "slant_board"),
    "Machines & Cables" to setOf(
        "cable", "lat_pulldown", "seated_row", "chest_supported_row", "chest_press_machine",
        "incline_press_machine", "shoulder_press_machine", "pec_deck", "lateral_raise_machine",
        "preacher_curl_machine", "triceps_extension_machine", "leg_press", "hack_squat",
        "belt_squat", "smith_machine", "leg_extension_machine", "leg_curl_machine",
        "hip_thrust_machine", "hip_abductor_machine", "calf_machine", "ab_crunch_machine"
    ),
    "Cardio & Conditioning" to setOf(
        "treadmill", "stationary_bike", "air_bike", "elliptical", "rower", "ski_erg",
        "stair_climber", "jump_rope", "battle_ropes", "sled", "heavy_bag"
    ),
    "Bodyweight & Accessories" to setOf(
        "bodyweight", "ab_wheel", "box", "dip_belt", "rings", "stability_ball", "suspension_trainer"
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

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SettingsScreen(
    vm: SecondaryViewModel,
    onExportDb: () -> Unit,
    onImportDb: () -> Unit,
    onExportBackup: () -> Unit,
    onImportBackup: () -> Unit,
    modifier: Modifier = Modifier
) {
    val section by vm.settingsSection.collectAsStateWithLifecycle()
    val themeMode by vm.themeMode.collectAsStateWithLifecycle()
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

    var showEquipTokens by remember { mutableStateOf(false) }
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

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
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

            item(key = "settings_tabs") {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    listOf(SettingsSection.GYM, SettingsSection.DEFAULTS).forEach { sec ->
                        FilterChip(
                            selected = section == sec,
                            onClick = { vm.setSettingsSection(sec) },
                            label = { Text(sec.label, maxLines = 1) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
            }
        }

        when (section) {
            SettingsSection.GYM -> {
                item(key = "profiles_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Equipment Profiles", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Row(
                                modifier = Modifier.horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                profiles.forEach { pf ->
                                    FilterChip(
                                        selected = pf.id == activeProfile?.id,
                                        onClick = { vm.selectActiveProfile(pf.id) },
                                        label = { Text(pf.name) }
                                    )
                                }
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                OutlinedTextField(
                                    value = newProfileName,
                                    onValueChange = { newProfileName = it },
                                    placeholder = { Text("New profile name…") },
                                    singleLine = true,
                                    modifier = Modifier.weight(1f)
                                )
                                OutlinedButton(onClick = {
                                    if (newProfileName.isNotBlank()) {
                                        vm.createProfile(newProfileName)
                                        newProfileName = ""
                                    }
                                }) { Text("+ Create") }
                            }
                            if (activeProfile != null) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        "${activeTokens.size} of ${allTokens.size} equipment selected",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                    TextButton(onClick = { showEquipTokens = !showEquipTokens }) {
                                        Text(if (showEquipTokens) "Hide Equipment" else "Edit Equipment")
                                    }
                                }
                                if (showEquipTokens) {
                                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                        OutlinedButton(onClick = { vm.saveProfileTokens(activeProfile.id, activeProfile.name, allTokens.toSet()) }) {
                                            Text("Select All")
                                        }
                                        OutlinedButton(onClick = { vm.saveProfileTokens(activeProfile.id, activeProfile.name, emptySet()) }) {
                                            Text("Clear All")
                                        }
                                    }
                                    val groupedTokens = remember(allTokens) { groupEquipmentTokens(allTokens) }
                                    groupedTokens.forEach { (category, tokens) ->
                                        Text(
                                            category,
                                            style = MaterialTheme.typography.labelMedium,
                                            fontWeight = FontWeight.SemiBold,
                                            color = MaterialTheme.colorScheme.primary,
                                            modifier = Modifier.padding(top = 6.dp)
                                        )
                                        FlowRow(
                                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                                            verticalArrangement = Arrangement.spacedBy(4.dp)
                                        ) {
                                            tokens.forEach { tok ->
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
                        }
                    }
                }
            }

            SettingsSection.DEFAULTS -> {
                item(key = "defaults_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Training & Bar Defaults", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Text("Plate Increment ($unit)", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(
                                modifier = Modifier.horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                listOf(10.0, 5.0, 2.5, 1.0, 0.5).forEach { inc ->
                                    FilterChip(
                                        selected = defaults.plateIncrement == inc,
                                        onClick = { vm.updateTrainingDefaults { it.copy(plateIncrement = inc) } },
                                        label = { Text(WorkoutLogic.formatNum(inc)) }
                                    )
                                }
                            }

                            Text("Drop-Set Weight Drop %", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                listOf(15, 20, 25, 30).forEach { pct ->
                                    FilterChip(
                                        selected = defaults.dropSetPct == pct,
                                        onClick = { vm.updateTrainingDefaults { it.copy(dropSetPct = pct) } },
                                        label = { Text("-$pct%") }
                                    )
                                }
                            }

                            Text("WOD Prep Countdown", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                listOf(0, 5, 10).forEach { sec ->
                                    FilterChip(
                                        selected = defaults.wodPrepSec == sec,
                                        onClick = { vm.updateTrainingDefaults { it.copy(wodPrepSec = sec) } },
                                        label = { Text("${sec}s") }
                                    )
                                }
                            }

                            Text("Joint / Injury Exclusions", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            FlowRow(
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp)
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
                        }
                    }
                }

                item(key = "planner_defaults_card") {
                    val curStyleName = availableStyles.find { it.first == plannerDefaults.styleId }?.second ?: plannerDefaults.styleId
                    val curSplitName = plannerDefaults.splitId?.let { id -> availableSplits.find { it.first == id }?.second } ?: "Auto (match sessions/week)"
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Planner Defaults", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Box {
                                OutlinedButton(onClick = { pStyleMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Default Style: $curStyleName", maxLines = 1)
                                }
                                DropdownMenu(expanded = pStyleMenuOpen, onDismissRequest = { pStyleMenuOpen = false }) {
                                    availableStyles.forEach { (id, name) ->
                                        DropdownMenuItem(text = { Text(name) }, onClick = {
                                            pStyleMenuOpen = false
                                            vm.updatePlannerDefaults { it.copy(styleId = id) }
                                        })
                                    }
                                }
                            }
                            Box {
                                OutlinedButton(onClick = { pSplitMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Default Split: $curSplitName", maxLines = 1)
                                }
                                DropdownMenu(expanded = pSplitMenuOpen, onDismissRequest = { pSplitMenuOpen = false }) {
                                    DropdownMenuItem(text = { Text("Auto (match sessions/week)") }, onClick = {
                                        pSplitMenuOpen = false
                                        vm.updatePlannerDefaults { it.copy(splitId = null) }
                                    })
                                    availableSplits.forEach { (id, name) ->
                                        DropdownMenuItem(text = { Text(name) }, onClick = {
                                            pSplitMenuOpen = false
                                            vm.updatePlannerDefaults { it.copy(splitId = id) }
                                        })
                                    }
                                }
                            }
                            Text("Default Sessions / Week", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                (1..7).forEach { d ->
                                    FilterChip(selected = plannerDefaults.daysPerWeek == d, onClick = { vm.updatePlannerDefaults { it.copy(daysPerWeek = d) } }, label = { Text("$d") })
                                }
                            }
                            Text("Default Block Weeks", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                listOf(1, 2, 3, 4, 6, 8, 12).forEach { w ->
                                    FilterChip(selected = plannerDefaults.blockWeeks == w, onClick = { vm.updatePlannerDefaults { it.copy(blockWeeks = w) } }, label = { Text("${w}w") })
                                }
                            }
                            Text("Default Experience Level", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                (1..5).forEach { lvl ->
                                    FilterChip(selected = plannerDefaults.skillLevel == lvl, onClick = { vm.updatePlannerDefaults { it.copy(skillLevel = lvl) } }, label = { Text("$lvl") })
                                }
                            }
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
                item(key = "back_to_profile") {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        TextButton(onClick = { vm.setSettingsSection(SettingsSection.GYM) }) {
                            Text("← My Profile")
                        }
                        Text(
                            "Preferences & Database",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
                item(key = "units_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Units", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Text("Weight Unit", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                FilterChip(selected = unit == "lb", onClick = { vm.setUnit("lb") }, label = { Text("Pounds (lb)") })
                                FilterChip(selected = unit == "kg", onClick = { vm.setUnit("kg") }, label = { Text("Kilograms (kg)") })
                            }
                            Text("Distance Unit", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                FilterChip(selected = distanceUnit == "mi", onClick = { vm.setDistanceUnit("mi") }, label = { Text("Miles (mi)") })
                                FilterChip(selected = distanceUnit == "km", onClick = { vm.setDistanceUnit("km") }, label = { Text("Kilometers (km)") })
                            }
                        }
                    }
                }

                item(key = "theme_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Color Theme", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                FilterChip(selected = themeMode == "system", onClick = { vm.setThemeMode("system") }, label = { Text("System") })
                                FilterChip(selected = themeMode == "dark", onClick = { vm.setThemeMode("dark") }, label = { Text("Dark") })
                                FilterChip(selected = themeMode == "light", onClick = { vm.setThemeMode("light") }, label = { Text("Light") })
                            }
                            Text("UI & Font Scale", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Row(
                                modifier = Modifier.horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                listOf(100, 115, 130, 150).forEach { pct ->
                                    FilterChip(
                                        selected = uiScale == pct,
                                        onClick = { vm.setUiScale(pct) },
                                        label = { Text("$pct%") }
                                    )
                                }
                            }
                            Text(
                                "Sample: Barbell Back Squat · 3 × 8 @ 225 $unit · 1.0 $distanceUnit",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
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
                            Text("SQLite Database (.db)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Text(
                                "Import your .db backup from the web PWA to restore all past workouts, sets, PRs, custom exercises, and templates.",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(onClick = onImportDb) { Text("Restore .db") }
                                OutlinedButton(onClick = onExportDb) { Text("Export .db") }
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
                            Text("JSON Backup", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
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
                item(key = "tmpl_hdr") {
                    Text("Saved Workout Templates (${templates.size})", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                }
                items(templates, key = { it.id }) { tmpl ->
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(12.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(tmpl.name, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Bold)
                                Text(tmpl.category, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            TextButton(onClick = { vm.deleteTemplate(tmpl.id) }) { Text("Delete") }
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
