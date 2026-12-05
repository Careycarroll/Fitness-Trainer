package com.careycarroll.fitnesstrainer.ui.nav

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalDrawerSheet
import androidx.compose.material3.NavigationDrawerItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutBlockEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.logger.ActiveExerciseKey
import com.careycarroll.fitnesstrainer.ui.secondary.SettingsSection
import com.careycarroll.fitnesstrainer.ui.theme.AppColors

enum class AppDestination(val title: String, val icon: String) {
    LOG_HOME("Workout Log", "📅"),
    PROGRAMS("Programs Library", "📚"),
    PLANNER("Program Builder", "🏋️"),
    WOD("Daily HIIT & WODs", "⏱️"),
    TRENDS("Trends & Analytics", "📈"),
    MEALS("Meal Tracker", "🥗"),
    CATALOG("Exercise Catalog", "📚"),
    TEMPLATES("Saved Templates", "📋"),
    SETTINGS("My Profile", "👤")
}

@Composable
fun AppDrawerContent(
    current: AppDestination,
    inWorkout: Boolean,
    inExercise: Boolean,
    settingsSection: SettingsSection,
    blocks: List<WorkoutBlockEntity>,
    sets: List<LoggedSetEntity>,
    exerciseMap: Map<String, ExerciseEntity>,
    activeExercise: ActiveExerciseKey?,
    onSelectDestination: (AppDestination) -> Unit,
    onSelectSettingsSection: (SettingsSection) -> Unit,
    onSelectExercise: (String, String) -> Unit,
    onBackToWorkout: () -> Unit,
    onGoHome: () -> Unit
) {
    ModalDrawerSheet(
        modifier = Modifier
            .width(290.dp)
            .fillMaxHeight(),
        drawerContainerColor = MaterialTheme.colorScheme.surface
    ) {
        Column(
            modifier = Modifier
                .fillMaxHeight()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text(
                text = if (inWorkout) "Workout Exercises" else if (current == AppDestination.SETTINGS) "My Profile" else "Menu",
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold
            )
            HorizontalDivider(color = MaterialTheme.colorScheme.outline)

            if (!inWorkout && current == AppDestination.SETTINGS) {
                SettingsSection.entries.forEach { sec ->
                    NavigationDrawerItem(
                        label = { Text(sec.label) },
                        selected = settingsSection == sec,
                        onClick = { onSelectSettingsSection(sec) }
                    )
                }
                Spacer(modifier = Modifier.weight(1f))
                HorizontalDivider(color = MaterialTheme.colorScheme.outline)
                NavigationDrawerItem(
                    label = { Text("🏠  Calendar / Home") },
                    selected = false,
                    onClick = onGoHome,
                    modifier = Modifier.fillMaxWidth()
                )
            } else if (inWorkout) {
                var ssIdx = 0
                LazyColumn(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    items(blocks, key = { it.id }) { blk ->
                        val blkSets = sets.filter { it.blockId == blk.id }
                        val exIds = blkSets.map { it.exerciseId }.distinct()
                        if (exIds.isEmpty()) return@items
                        val isGrouped = WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.size > 1
                        if (isGrouped) {
                            val color = AppColors.GroupPaletteDark[ssIdx++ % AppColors.GroupPaletteDark.size]
                            val grpTitle = blk.title ?: WorkoutLogic.blockLabel(blk.blockType)
                            Card(
                                colors = CardDefaults.cardColors(containerColor = color.copy(alpha = 0.08f)),
                                border = BorderStroke(1.dp, color.copy(alpha = 0.55f))
                            ) {
                                Column(modifier = Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Text(grpTitle, color = color, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
                                    exIds.forEach { exId ->
                                        DrawerExerciseItem(
                                            name = exerciseMap[exId]?.name ?: exId,
                                            exSets = blkSets.filter { it.exerciseId == exId },
                                            isActive = activeExercise?.blockId == blk.id && activeExercise.exerciseId == exId,
                                            onClick = { onSelectExercise(blk.id, exId) }
                                        )
                                    }
                                }
                            }
                        } else {
                            val exId = exIds.first()
                            DrawerExerciseItem(
                                name = exerciseMap[exId]?.name ?: exId,
                                exSets = blkSets.filter { it.exerciseId == exId },
                                isActive = activeExercise?.blockId == blk.id && activeExercise.exerciseId == exId,
                                onClick = { onSelectExercise(blk.id, exId) }
                            )
                        }
                    }
                }

                HorizontalDivider(color = MaterialTheme.colorScheme.outline)
                if (inExercise) {
                    OutlinedButton(onClick = onBackToWorkout, modifier = Modifier.fillMaxWidth()) {
                        Text("← Workout")
                    }
                }
                OutlinedButton(onClick = onGoHome, modifier = Modifier.fillMaxWidth()) {
                    Text("🏠 Calendar / Home")
                }
            } else {
                AppDestination.entries.forEach { dest ->
                    NavigationDrawerItem(
                        label = { Text("${dest.icon}  ${dest.title}") },
                        selected = current == dest,
                        onClick = { onSelectDestination(dest) }
                    )
                }
                Spacer(modifier = Modifier.weight(1f))
                HorizontalDivider(color = MaterialTheme.colorScheme.outline)
                NavigationDrawerItem(
                    label = { Text("🏠  Calendar / Home") },
                    selected = false,
                    onClick = onGoHome,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }
}

@Composable
private fun DrawerExerciseItem(
    name: String,
    exSets: List<LoggedSetEntity>,
    isActive: Boolean,
    onClick: () -> Unit
) {
    val done = exSets.count { it.isComplete == 1 }
    val total = exSets.size
    Surface(
        color = if (isActive) MaterialTheme.colorScheme.primary.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(8.dp),
        border = BorderStroke(1.dp, if (isActive) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline),
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 10.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = name,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f)
            )
            Text(
                text = "$done/$total${if (total > 0 && done == total) " ✓" else ""}",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
