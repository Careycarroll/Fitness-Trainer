package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import kotlinx.coroutines.launch
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.audio.AudioCuePlayer
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.ui.theme.AppAccentColor
import com.careycarroll.fitnesstrainer.ui.theme.AppColorTheme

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
fun SharedSettingsContent(
    controller: SharedSecondaryController,
    audio: AudioCuePlayer,
    modifier: Modifier = Modifier,
    onExportBackupJson: ((String) -> Unit)? = null,
    onImportBackupJson: (((String) -> Unit) -> Unit)? = null,
    autoBackupSupported: Boolean = false,
    autoBackupFolderLabel: String? = null,
    autoBackupEnabled: Boolean = false,
    onPickAutoBackupFolder: (() -> Unit)? = null,
    onToggleAutoBackup: ((Boolean) -> Unit)? = null,
    onRunAutoBackupNow: (() -> Unit)? = null
) {
    val scope = rememberCoroutineScope()
    val themeColor by controller.themeColor.collectAsState()
    val accentColor by controller.accentColor.collectAsState()
    val unit by controller.unit.collectAsState()
    val distanceUnit by controller.distanceUnit.collectAsState()
    val uiScale by controller.uiScale.collectAsState()
    val defaults by controller.trainingDefaults.collectAsState()
    val plannerDefaults by controller.plannerDefaults.collectAsState()
    val profiles by controller.equipmentProfiles.collectAsState()
    val allTokens by controller.equipmentTokens.collectAsState()
    val backupStatus by controller.backupStatus.collectAsState()
    val activeProfile = profiles.firstOrNull { it.isActive } ?: profiles.firstOrNull()
    val activeTokens = remember(activeProfile?.available) {
        activeProfile?.available?.toSet() ?: emptySet()
    }
    var showWorkoutDaysSheet by remember { mutableStateOf(false) }
    var showProfileSheet by remember { mutableStateOf(false) }
    var activeEquipCategory by remember { mutableStateOf<String?>(null) }
    var newProfileName by remember { mutableStateOf("") }

    LazyColumn(
        modifier = modifier.fillMaxSize().padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Appearance & Units", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    HorizontalDivider()
                    Text("Background Theme", style = MaterialTheme.typography.labelLarge)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        AppColorTheme.entries.forEach { th ->
                            FilterChip(
                                selected = themeColor == th,
                                onClick = { controller.setThemeColor(th) },
                                label = { Text(th.label) }
                            )
                        }
                    }
                    Text("Accent Color", style = MaterialTheme.typography.labelLarge)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        AppAccentColor.entries.filter { it != AppAccentColor.CUSTOM }.forEach { ac ->
                            FilterChip(
                                selected = accentColor == ac,
                                onClick = { controller.setAccentColor(ac) },
                                leadingIcon = {
                                    Box(modifier = Modifier.size(12.dp).clip(CircleShape).background(ac.primary))
                                },
                                label = { Text(ac.label) }
                            )
                        }
                    }
                    Text("Weight Unit", style = MaterialTheme.typography.labelLarge)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("lb", "kg").forEach { u ->
                            FilterChip(
                                selected = unit == u,
                                onClick = { controller.setUnit(u) },
                                label = { Text(u.uppercase()) }
                            )
                        }
                    }
                    Text("Distance Unit", style = MaterialTheme.typography.labelLarge)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("mi", "km").forEach { du ->
                            FilterChip(
                                selected = distanceUnit == du,
                                onClick = { controller.setDistanceUnit(du) },
                                label = { Text(du.uppercase()) }
                            )
                        }
                    }
                    Text("UI Scale ($uiScale%)", style = MaterialTheme.typography.labelLarge)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf(85, 100, 115, 125).forEach { s ->
                            FilterChip(
                                selected = uiScale == s,
                                onClick = { controller.setUiScale(s) },
                                label = { Text("$s%") }
                            )
                        }
                    }
                }
            }
        }

        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Training & Audio Defaults", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    HorizontalDivider()
                    Text("WOD Prep Countdown: ${defaults.wodPrepSec}s", style = MaterialTheme.typography.labelLarge)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf(0, 3, 5, 10).forEach { s ->
                            FilterChip(
                                selected = defaults.wodPrepSec == s,
                                onClick = { controller.updateTrainingDefaults { it.copy(wodPrepSec = s) } },
                                label = { Text(if (s == 0) "Off" else "${s}s") }
                            )
                        }
                    }
                    SettingSwitchRow(
                        title = "Voice Cues (TTS)",
                        subtitle = "Speak countdowns and rest-complete cues",
                        checked = defaults.voiceCuesEnabled,
                        onCheckedChange = { on -> controller.updateTrainingDefaults { it.copy(voiceCuesEnabled = on) } }
                    )
                    SettingSwitchRow(
                        title = "Timer Buzzer",
                        subtitle = "Play tone when rest or round completes",
                        checked = defaults.buzzerEnabled,
                        onCheckedChange = { on -> controller.updateTrainingDefaults { it.copy(buzzerEnabled = on) } }
                    )
                    SettingSwitchRow(
                        title = "Force Audio Over DND",
                        subtitle = "Use Alarm stream on supported devices",
                        checked = defaults.overrideDndAudio,
                        onCheckedChange = { on -> controller.updateTrainingDefaults { it.copy(overrideDndAudio = on) } }
                    )
                    OutlinedButton(
                        onClick = { audio.speakCue("Rest. Next: Back Squat", buzz = true) },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("Test Voice & Beep") }
                }
            }
        }

        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Planner Defaults", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    HorizontalDivider()
                    Text("Sessions / Week: ${plannerDefaults.daysPerWeek}", style = MaterialTheme.typography.labelLarge)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        (1..7).forEach { d ->
                            FilterChip(
                                selected = plannerDefaults.daysPerWeek == d,
                                onClick = { controller.updatePlannerDefaults { it.copy(daysPerWeek = d) } },
                                label = { Text("${d}d") }
                            )
                        }
                    }
                    val daysSummary = if (plannerDefaults.availableDays.size >= 7) {
                        "All 7 days"
                    } else {
                        plannerDefaults.availableDays.joinToString(", ") { it.replaceFirstChar { c -> c.uppercase() } }
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth().clickable { showWorkoutDaysSheet = true }.padding(vertical = 6.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column {
                            Text("Workout Days", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                            Text("Days of the week you train", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text(daysSummary, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
                    }
                    Text(
                        "Lift Variance: ${plannerDefaults.liftVariance}%",
                        style = MaterialTheme.typography.labelLarge
                    )
                    Slider(
                        value = plannerDefaults.liftVariance.toFloat(),
                        onValueChange = { v -> controller.updatePlannerDefaults { it.copy(liftVariance = v.toInt()) } },
                        valueRange = 0f..100f
                    )
                }
            }
        }

        item {
            val groupedTokens = remember(allTokens) { groupEquipmentTokens(allTokens) }
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("Gym & Equipment", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    HorizontalDivider()
                    Row(
                        modifier = Modifier.fillMaxWidth().clickable { showProfileSheet = true }.padding(vertical = 6.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                            Text("Active Gym", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                            Text(
                                "${activeTokens.size} of ${allTokens.size} equipment selected",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        Text(activeProfile?.name ?: "None", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
                    }
                    if (activeProfile != null && groupedTokens.isNotEmpty()) {
                        HorizontalDivider()
                        groupedTokens.forEach { (category, tokens) ->
                            val selectedCount = tokens.count { it in activeTokens }
                            Row(
                                modifier = Modifier.fillMaxWidth().clickable { activeEquipCategory = category }.padding(vertical = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text(category, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text("${tokens.size} items", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Text("$selectedCount / ${tokens.size}", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                }
            }
        }

        item {
            VolumeLandmarksEditorCard(controller = controller)
        }

        if (onExportBackupJson != null || onImportBackupJson != null || autoBackupSupported) {
            item {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text("Data & Backup", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        HorizontalDivider()
                        Text(
                            "Browser Storage: All data is saved automatically in this browser's localStorage (stays on this browser/device).",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Text(
                            when {
                                !autoBackupSupported -> "Folder Auto-Backup: Unavailable in this browser (use Export JSON for file backups)."
                                autoBackupEnabled && autoBackupFolderLabel != null ->
                                    "Folder Auto-Backup: ON — writing $autoBackupFolderLabel/fitness-trainer-backup.json after each completed workout (toggle off below)."
                                autoBackupFolderLabel != null ->
                                    "Folder Auto-Backup: OFF (folder '$autoBackupFolderLabel' selected — toggle on below)."
                                else -> "Folder Auto-Backup: OFF — choose a local folder below to save fitness-trainer-backup.json automatically."
                            },
                            style = MaterialTheme.typography.bodySmall,
                            fontWeight = if (autoBackupEnabled && autoBackupFolderLabel != null) FontWeight.SemiBold else FontWeight.Normal,
                            color = if (autoBackupEnabled && autoBackupFolderLabel != null) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                            if (onExportBackupJson != null) {
                                Button(
                                    onClick = {
                                        scope.launch {
                                            val raw = controller.buildBackupJson()
                                            onExportBackupJson(raw)
                                        }
                                    },
                                    modifier = Modifier.weight(1f)
                                ) { Text("Export JSON") }
                            }
                            if (onImportBackupJson != null) {
                                OutlinedButton(
                                    onClick = {
                                        onImportBackupJson { raw ->
                                            controller.importBackupJson(raw)
                                        }
                                    },
                                    modifier = Modifier.weight(1f)
                                ) { Text("Import JSON") }
                            }
                        }
                        if (autoBackupSupported) {
                            HorizontalDivider()
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable(enabled = onPickAutoBackupFolder != null) { onPickAutoBackupFolder?.invoke() }
                                    .padding(vertical = 4.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text("Auto-Backup Folder", style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text(
                                        if (autoBackupFolderLabel != null) "Stored at $autoBackupFolderLabel/fitness-trainer-backup.json (updates after each workout)"
                                        else "Tap to choose a local folder (Chrome / Edge) to store fitness-trainer-backup.json",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                Text(
                                    autoBackupFolderLabel ?: "Choose",
                                    style = MaterialTheme.typography.labelLarge,
                                    color = MaterialTheme.colorScheme.primary
                                )
                            }
                            if (onToggleAutoBackup != null) {
                                SettingSwitchRow(
                                    title = "Auto-Backup After Workouts",
                                    subtitle = "Automatically update backup file when a workout finishes",
                                    checked = autoBackupEnabled,
                                    onCheckedChange = onToggleAutoBackup
                                )
                            }
                            if (autoBackupFolderLabel != null && onRunAutoBackupNow != null) {
                                OutlinedButton(
                                    onClick = onRunAutoBackupNow,
                                    modifier = Modifier.fillMaxWidth()
                                ) { Text("Backup Now to Folder") }
                            }
                        }
                        if (!backupStatus.isNullOrBlank()) {
                            Text(
                                backupStatus!!,
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.primary
                            )
                        }
                    }
                }
            }
        }

        item { Spacer(Modifier.height(24.dp)) }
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
                    val selected = pf.id == activeProfile?.id
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                controller.selectActiveProfile(pf.id)
                                showProfileSheet = false
                            }
                            .padding(vertical = 10.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            pf.name,
                            style = MaterialTheme.typography.bodyMedium,
                            fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
                            color = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface
                        )
                        if (selected) {
                            Icon(Icons.Filled.Check, contentDescription = "Selected", tint = MaterialTheme.colorScheme.primary)
                        }
                    }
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
                                controller.createProfile(newProfileName)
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
                            controller.saveProfileTokens(activeProfile.id, activeProfile.name, activeTokens + catTokens)
                        }) { Text("All") }
                        TextButton(onClick = {
                            controller.saveProfileTokens(activeProfile.id, activeProfile.name, activeTokens - catTokens.toSet())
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
                                controller.saveProfileTokens(activeProfile.id, activeProfile.name, next)
                            },
                            label = { Text(tok.replace('_', ' ')) }
                        )
                    }
                }
            }
        }
    }

    if (showWorkoutDaysSheet) {
        val orderedDays = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun")
        ModalBottomSheet(onDismissRequest = { showWorkoutDaysSheet = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Workout Days", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    orderedDays.forEach { d ->
                        val active = d in plannerDefaults.availableDays
                        FilterChip(
                            selected = active,
                            onClick = {
                                controller.updatePlannerDefaults { pd ->
                                    val next = if (active && pd.availableDays.size > 1) pd.availableDays - d
                                    else if (!active) orderedDays.filter { it == d || it in pd.availableDays }
                                    else pd.availableDays
                                    pd.copy(availableDays = next)
                                }
                            },
                            label = { Text(d.replaceFirstChar { it.uppercase() }) }
                        )
                    }
                }
                Button(onClick = { showWorkoutDaysSheet = false }, modifier = Modifier.fillMaxWidth()) { Text("Done") }
            }
        }
    }
}

@Composable
fun VolumeLandmarksEditorCard(
    controller: SharedSecondaryController,
    modifier: Modifier = Modifier
) {
    val baseLandmarks by controller.baseLandmarks.collectAsState()
    val overrides by controller.landmarkOverrides.collectAsState()
    val muscles = remember(baseLandmarks, overrides) {
        (baseLandmarks.keys + overrides.keys).distinct().sorted()
    }
    if (muscles.isEmpty()) return
    var selectedMuscle by remember(muscles) { mutableStateOf(muscles.first()) }
    var muscleMenuOpen by remember { mutableStateOf(false) }

    val ov = overrides[selectedMuscle]
    val defLm = baseLandmarks[selectedMuscle]
    val curLm = ov ?: SharedMuscleLandmark(
        mv = defLm?.mv ?: 4,
        mev = defLm?.mev ?: 6,
        mav = defLm?.mav ?: 14,
        mrv = defLm?.mrv ?: 20
    )
    var mv by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mv.toString()) }
    var mev by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mev.toString()) }
    var mav by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mav.toString()) }
    var mrv by remember(selectedMuscle, curLm) { mutableStateOf(curLm.mrv.toString()) }

    Card(
        modifier = modifier,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Volume Landmarks (Weekly Sets)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
            Box {
                OutlinedButton(onClick = { muscleMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                    Text("Muscle: ${selectedMuscle.replace('_', ' ').replaceFirstChar { it.uppercase() }}")
                }
                DropdownMenu(expanded = muscleMenuOpen, onDismissRequest = { muscleMenuOpen = false }) {
                    muscles.forEach { m ->
                        DropdownMenuItem(
                            text = { Text(m.replace('_', ' ').replaceFirstChar { it.uppercase() }) },
                            onClick = {
                                selectedMuscle = m
                                muscleMenuOpen = false
                            }
                        )
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                OutlinedTextField(
                    value = mv,
                    onValueChange = { mv = it.filter { c -> c.isDigit() } },
                    label = { Text("MV") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                OutlinedTextField(
                    value = mev,
                    onValueChange = { mev = it.filter { c -> c.isDigit() } },
                    label = { Text("MEV") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                OutlinedTextField(
                    value = mav,
                    onValueChange = { mav = it.filter { c -> c.isDigit() } },
                    label = { Text("MAV") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                OutlinedTextField(
                    value = mrv,
                    onValueChange = { mrv = it.filter { c -> c.isDigit() } },
                    label = { Text("MRV") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = {
                    controller.saveLandmarkOverride(
                        selectedMuscle,
                        SharedMuscleLandmark(
                            mv = mv.toIntOrNull() ?: curLm.mv,
                            mev = mev.toIntOrNull() ?: curLm.mev,
                            mav = mav.toIntOrNull() ?: curLm.mav,
                            mrv = mrv.toIntOrNull() ?: curLm.mrv
                        )
                    )
                }) { Text("Save") }
                OutlinedButton(onClick = { controller.resetLandmarkOverride(selectedMuscle) }) { Text("Reset") }
            }
        }
    }
}

@Composable
private fun SettingSwitchRow(title: String, subtitle: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
            Text(title, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
            Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SharedTemplatesContent(
    controller: SharedSecondaryController,
    exercises: List<EngineExerciseDef>,
    onStartTemplate: (name: String, exerciseIds: List<String>) -> Unit,
    modifier: Modifier = Modifier
) {
    val templates by controller.templates.collectAsState()
    val exById = remember(exercises) { exercises.associateBy { it.id } }
    var newName by remember { mutableStateOf("") }
    var editingTemplateId by remember { mutableStateOf<String?>(null) }
    var showPrescribedSheet by remember { mutableStateOf(false) }

    LazyColumn(
        modifier = modifier.fillMaxSize().padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text("${templates.size} saved templates", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                OutlinedButton(onClick = { showPrescribedSheet = true }) {
                    Text("Prescribed Packs")
                }
            }
        }
        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Quick Template Builder", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    OutlinedTextField(
                        value = newName,
                        onValueChange = { newName = it },
                        label = { Text("Template Name") },
                        placeholder = { Text("e.g. Upper Strength") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Button(
                        onClick = {
                            val starter = listOf("barbell-bench-press", "barbell-row", "overhead-press", "lat-pulldown")
                                .filter { id -> exercises.any { it.id == id } }
                                .ifEmpty { exercises.take(4).map { it.id } }
                            controller.saveTemplate(newName.ifBlank { "Upper Starter" }, starter)
                            newName = ""
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("+ Save Starter Template") }
                }
            }
        }
        if (templates.isEmpty()) {
            item {
                Text("No saved templates yet. Load a prescribed pack or create one above.", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(8.dp))
            }
        } else {
            items(templates, key = { it.id }) { tmpl ->
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(12.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                            Text(tmpl.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Text(tmpl.summary, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Button(onClick = { onStartTemplate(tmpl.name, tmpl.exerciseIds) }) { Text("Start") }
                            IconButton(onClick = { editingTemplateId = tmpl.id }) {
                                Icon(Icons.Default.Edit, contentDescription = "Edit template")
                            }
                            IconButton(onClick = { controller.deleteTemplate(tmpl.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete")
                            }
                        }
                    }
                }
            }
        }
    }

    val editingTemplate = templates.firstOrNull { it.id == editingTemplateId }
    if (editingTemplate != null) {
        var nameText by remember(editingTemplate.id) { mutableStateOf(editingTemplate.name) }
        val initialCat = remember(editingTemplate.id) {
            editingTemplate.summary.substringAfter("· ", "custom").trim().ifEmpty { "custom" }
        }
        var catText by remember(editingTemplate.id) { mutableStateOf(initialCat) }
        var editExIds by remember(editingTemplate.id) { mutableStateOf(editingTemplate.exerciseIds) }
        var showAddEx by remember(editingTemplate.id) { mutableStateOf(false) }
        var exQuery by remember(editingTemplate.id) { mutableStateOf("") }

        ModalBottomSheet(onDismissRequest = { editingTemplateId = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Edit Template", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { editingTemplateId = null }) { Text("Cancel") }
                }
                OutlinedTextField(
                    value = nameText,
                    onValueChange = { nameText = it },
                    label = { Text("Template Name") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = catText,
                    onValueChange = { catText = it },
                    label = { Text("Category") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    listOf("custom", "strength", "hypertrophy", "conditioning", "mobility").forEach { cat ->
                        FilterChip(
                            selected = catText.equals(cat, ignoreCase = true),
                            onClick = { catText = cat },
                            label = { Text(cat.replaceFirstChar { it.uppercase() }) }
                        )
                    }
                }
                HorizontalDivider()
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Exercises (${editExIds.size})", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { showAddEx = !showAddEx }) {
                        Text(if (showAddEx) "Hide Picker" else "+ Add Exercise")
                    }
                }
                if (showAddEx) {
                    OutlinedTextField(
                        value = exQuery,
                        onValueChange = { exQuery = it },
                        placeholder = { Text("Search exercises…") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    val filtered = remember(exercises, exQuery) {
                        val q = exQuery.trim().lowercase()
                        exercises.filter { q.isEmpty() || it.name.lowercase().contains(q) }.take(20)
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        filtered.forEach { ex ->
                            OutlinedButton(
                                onClick = {
                                    editExIds = editExIds + ex.id
                                    showAddEx = false
                                    exQuery = ""
                                },
                                modifier = Modifier.fillMaxWidth()
                            ) { Text(ex.name) }
                        }
                    }
                }
                editExIds.forEachIndexed { idx, exId ->
                    val exName = exById[exId]?.name ?: exId
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            "${idx + 1}. $exName",
                            style = MaterialTheme.typography.bodyMedium,
                            modifier = Modifier.weight(1f)
                        )
                        Row {
                            TextButton(
                                onClick = {
                                    if (idx > 0) {
                                        val m = editExIds.toMutableList()
                                        val tmp = m[idx - 1]
                                        m[idx - 1] = m[idx]
                                        m[idx] = tmp
                                        editExIds = m
                                    }
                                },
                                enabled = idx > 0
                            ) { Text("Up") }
                            TextButton(
                                onClick = {
                                    if (idx < editExIds.lastIndex) {
                                        val m = editExIds.toMutableList()
                                        val tmp = m[idx + 1]
                                        m[idx + 1] = m[idx]
                                        m[idx] = tmp
                                        editExIds = m
                                    }
                                },
                                enabled = idx < editExIds.lastIndex
                            ) { Text("Dn") }
                            IconButton(
                                onClick = {
                                    editExIds = editExIds.filterIndexed { i, _ -> i != idx }
                                }
                            ) { Icon(Icons.Default.Delete, contentDescription = "Remove") }
                        }
                    }
                }
                Button(
                    onClick = {
                        controller.updateTemplate(editingTemplate.id, nameText, catText, editExIds)
                        editingTemplateId = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Template") }
            }
        }
    }

    if (showPrescribedSheet) {
        ModalBottomSheet(onDismissRequest = { showPrescribedSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Prescribed Workout Packs", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { showPrescribedSheet = false }) { Text("Close") }
                }
                listOf(
                    Triple("all", "Load All Starter Packs (10)", "Push/Pull/Legs, Upper/Lower, Full Body & Core"),
                    Triple("ppl", "Push / Pull / Legs (3)", "Classic 3-day hypertrophy & strength rotation"),
                    Triple("upper_lower", "Upper / Lower (4)", "Strength (A) + Hypertrophy (B) 4-day split"),
                    Triple("full_body", "Full Body Classic + Core (3)", "Squat/Bench/Row, Deadlift/OHP/Pull-Up & Core")
                ).forEach { (packId, title, desc) ->
                    OutlinedButton(
                        onClick = {
                            controller.loadPrescribedTemplatePack(packId, exercises)
                            showPrescribedSheet = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            Text(title, fontWeight = FontWeight.SemiBold)
                            Text(desc, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun SharedMealsContent(
    controller: SharedSecondaryController,
    modifier: Modifier = Modifier
) {
    val meals by controller.meals.collectAsState()
    val presets by controller.mealPresets.collectAsState()
    val targets by controller.macroTargets.collectAsState()
    val today = remember { todayIsoDate() }
    val todayMeals = remember(meals, today) { meals.filter { it.date == today } }
    var name by remember { mutableStateOf("") }
    var slot by remember { mutableStateOf("meal") }
    var calText by remember { mutableStateOf("") }
    var protText by remember { mutableStateOf("") }
    var carbText by remember { mutableStateOf("") }
    var fatText by remember { mutableStateOf("") }
    var saveAsPreset by remember { mutableStateOf(false) }
    var showTargetsSheet by remember { mutableStateOf(false) }

    val totalCal = todayMeals.sumOf { it.calories }
    val totalP = todayMeals.sumOf { it.proteinG }
    val totalC = todayMeals.sumOf { it.carbsG }
    val totalF = todayMeals.sumOf { it.fatG }

    LazyColumn(
        modifier = modifier.fillMaxSize().padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Text("Today ($today)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        TextButton(onClick = { showTargetsSheet = true }) { Text("Edit Targets") }
                    }
                    Text(
                        "$totalCal / ${targets.calories} kcal",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.Bold
                    )
                    LinearProgressIndicator(
                        progress = { (totalCal.toFloat() / targets.calories.coerceAtLeast(1)).coerceIn(0f, 1f) },
                        modifier = Modifier.fillMaxWidth().height(6.dp)
                    )
                    Text(
                        "P ${totalP}/${targets.proteinG}g · C ${totalC}/${targets.carbsG}g · F ${totalF}/${targets.fatG}g",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    HorizontalDivider()
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("breakfast", "lunch", "dinner", "snack").forEach { s ->
                            FilterChip(selected = slot == s, onClick = { slot = s }, label = { Text(s.replaceFirstChar { it.uppercase() }) })
                        }
                    }
                    OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("Meal") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedTextField(
                            value = calText,
                            onValueChange = { calText = it.filter { c -> c.isDigit() } },
                            label = { Text("kcal") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = protText,
                            onValueChange = { protText = it.filter { c -> c.isDigit() } },
                            label = { Text("P (g)") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = carbText,
                            onValueChange = { carbText = it.filter { c -> c.isDigit() } },
                            label = { Text("C (g)") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = fatText,
                            onValueChange = { fatText = it.filter { c -> c.isDigit() } },
                            label = { Text("F (g)") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.clickable { saveAsPreset = !saveAsPreset }) {
                        Checkbox(checked = saveAsPreset, onCheckedChange = { saveAsPreset = it })
                        Text("Save as Preset", style = MaterialTheme.typography.bodySmall)
                    }
                    Button(
                        onClick = {
                            val cal = calText.toIntOrNull() ?: 0
                            val p = protText.toIntOrNull() ?: 0
                            val c = carbText.toIntOrNull() ?: 0
                            val f = fatText.toIntOrNull() ?: 0
                            val cleanName = name.ifBlank { "Meal" }
                            controller.addMeal(cleanName, cal, p, c, f, slot)
                            if (saveAsPreset) controller.addMealPreset(cleanName, cal, p, c, f, slot)
                            name = ""; calText = ""; protText = ""; carbText = ""; fatText = ""; saveAsPreset = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("+ Log Meal") }
                }
            }
        }
        if (presets.isNotEmpty()) {
            item {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Saved Meal Presets", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        presets.forEach { pr ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(pr.name, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                                    Text("${pr.calories} kcal · P ${pr.proteinG}g · C ${pr.carbsG}g · F ${pr.fatG}g", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    TextButton(onClick = { controller.addMeal(pr.name, pr.calories, pr.proteinG, pr.carbsG, pr.fatG, pr.mealSlot) }) { Text("+ Log") }
                                    IconButton(onClick = { controller.deleteMealPreset(pr.id) }) { Icon(Icons.Default.Delete, contentDescription = "Delete preset") }
                                }
                            }
                        }
                    }
                }
            }
        }
        items(todayMeals, key = { it.id }) { m ->
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Row(modifier = Modifier.fillMaxWidth().padding(12.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Column {
                        Text("${m.name} (${m.mealSlot})", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        Text("${m.calories} kcal · P ${m.proteinG}g · C ${m.carbsG}g · F ${m.fatG}g", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    IconButton(onClick = { controller.deleteMeal(m.id) }) {
                        Icon(Icons.Default.Delete, contentDescription = "Delete meal")
                    }
                }
            }
        }
    }

    if (showTargetsSheet) {
        var cStr by remember { mutableStateOf(targets.calories.toString()) }
        var pStr by remember { mutableStateOf(targets.proteinG.toString()) }
        var carbStr by remember { mutableStateOf(targets.carbsG.toString()) }
        var fStr by remember { mutableStateOf(targets.fatG.toString()) }
        ModalBottomSheet(onDismissRequest = { showTargetsSheet = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Daily Macro Targets", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = cStr, onValueChange = { cStr = it.filter { ch -> ch.isDigit() } }, label = { Text("Calories") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                    OutlinedTextField(value = pStr, onValueChange = { pStr = it.filter { ch -> ch.isDigit() } }, label = { Text("Protein (g)") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = carbStr, onValueChange = { carbStr = it.filter { ch -> ch.isDigit() } }, label = { Text("Carbs (g)") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                    OutlinedTextField(value = fStr, onValueChange = { fStr = it.filter { ch -> ch.isDigit() } }, label = { Text("Fat (g)") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(1f))
                }
                Button(
                    onClick = {
                        controller.updateMacroTargets(
                            SharedMacroTargets(
                                calories = cStr.toIntOrNull()?.coerceAtLeast(500) ?: targets.calories,
                                proteinG = pStr.toIntOrNull()?.coerceAtLeast(20) ?: targets.proteinG,
                                carbsG = carbStr.toIntOrNull()?.coerceAtLeast(0) ?: targets.carbsG,
                                fatG = fStr.toIntOrNull()?.coerceAtLeast(0) ?: targets.fatG
                            )
                        )
                        showTargetsSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Targets") }
            }
        }
    }
}

@Composable
fun SharedGuideContent(modifier: Modifier = Modifier) {
    val sections = remember {
        listOf(
            "Movement Patterns" to "Sessions balance Squat, Hinge, Horizontal Push/Pull, Vertical Push/Pull, Carry, Core, and Isolation movements so volume stays symmetrical.",
            "RIR (Reps in Reserve)" to "0 RIR = muscular failure; 1–2 RIR = hard productive working sets; 3–4 RIR = technique or deload work.",
            "Volume Landmarks (MEV / MAV / MRV)" to "MEV is minimum effective weekly sets, MAV is the productive growth zone, and MRV is maximum recoverable volume before fatigue accumulates.",
            "Local-First Storage" to "All workouts, plans, settings, and meal logs stay locally on your device (Room SQLite on Android, localStorage on Web, UserDefaults on Apple)."
        )
    }
    LazyColumn(
        modifier = modifier.fillMaxSize().padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        items(sections) { (title, body) ->
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                    Text(body, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}
