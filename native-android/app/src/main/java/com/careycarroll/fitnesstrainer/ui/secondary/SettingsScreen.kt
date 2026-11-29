package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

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
    val templates by vm.templates.collectAsStateWithLifecycle()
    val backupStatus by vm.backupStatus.collectAsStateWithLifecycle()

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "settings_tabs") {
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                SettingsSection.entries.forEach { sec ->
                    FilterChip(
                        selected = section == sec,
                        onClick = { vm.setSettingsSection(sec) },
                        label = { Text(sec.label) }
                    )
                }
            }
        }

        when (section) {
            SettingsSection.GYM -> {
                item(key = "unit_card") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Display Weight Unit", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                FilterChip(selected = unit == "lb", onClick = { vm.setUnit("lb") }, label = { Text("Pounds (lb)") })
                                FilterChip(selected = unit == "kg", onClick = { vm.setUnit("kg") }, label = { Text("Kilograms (kg)") })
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

            SettingsSection.APPEARANCE -> {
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
                                "Sample: Barbell Back Squat · 3 sets × 8 reps @ 225 lb",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
            }

            SettingsSection.BACKUP -> {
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
            }
        }

        item { Spacer(modifier = Modifier.height(24.dp)) }
    }
}
