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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.WorkoutTemplateEntity

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TemplatesScreen(
    vm: SecondaryViewModel,
    onStartTemplate: (String) -> Unit,
    onEditExercises: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val templates by vm.templates.collectAsStateWithLifecycle()
    var editingTemplate by remember { mutableStateOf<WorkoutTemplateEntity?>(null) }
    var showPrescribedSheet by remember { mutableStateOf(false) }

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "templates_header") {
            Row(
                modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text("${templates.size} saved templates", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                OutlinedButton(onClick = { showPrescribedSheet = true }) {
                    Text("📋 Prescribed Packs")
                }
            }
        }
        if (templates.isEmpty()) {
            item(key = "empty_templates") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(
                            text = "No saved workout templates yet. Save any workout from Workout Overview using 💾 Save, or load a prescribed starter pack.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Button(onClick = { showPrescribedSheet = true }) {
                            Text("📋 Load Prescribed Templates")
                        }
                    }
                }
            }
        } else {
            items(templates, key = { it.id }) { tmpl ->
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(12.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                            Text(tmpl.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Text(
                                tmpl.category,
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Button(onClick = { onStartTemplate(tmpl.id) }) {
                                Text("▶ Start")
                            }
                            IconButton(onClick = { editingTemplate = tmpl }) {
                                Icon(Icons.Default.Edit, contentDescription = "Edit template")
                            }
                            IconButton(onClick = { vm.deleteTemplate(tmpl.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete template")
                            }
                        }
                    }
                }
            }
        }

        item { Spacer(modifier = Modifier.height(24.dp)) }
    }

    editingTemplate?.let { tmpl ->
        var nameText by remember(tmpl.id) { mutableStateOf(tmpl.name) }
        var catText by remember(tmpl.id) { mutableStateOf(tmpl.category) }
        ModalBottomSheet(onDismissRequest = { editingTemplate = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Edit Template", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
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
                OutlinedButton(
                    onClick = {
                        editingTemplate = null
                        onEditExercises(tmpl.id)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("🏋️ Edit Exercises & Grouping") }
                Button(
                    onClick = {
                        vm.updateTemplateMeta(tmpl, nameText, catText)
                        editingTemplate = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Name & Category") }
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
                    Triple("all", "⭐ Load All Starter Packs (10)", "Push/Pull/Legs, Upper/Lower, Full Body A/B & Core"),
                    Triple("ppl", "🏋️ Push / Pull / Legs (3)", "Classic 3-day hypertrophy & strength rotation"),
                    Triple("upper_lower", "⚖️ Upper / Lower (4)", "Strength (A) + Hypertrophy (B) 4-day split"),
                    Triple("full_body", "🔥 Full Body Classic + Core (3)", "Squat/Bench/Row, Deadlift/OHP/Pull-Up & Core")
                ).forEach { (packId, title, desc) ->
                    OutlinedButton(
                        onClick = {
                            vm.loadPrescribedTemplatePack(packId)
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
