package com.careycarroll.fitnesstrainer.ui.planner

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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.GeneratedProgram
import com.careycarroll.fitnesstrainer.engine.StaticProgramDef

@Composable
fun ProgramsLibraryContent(
    defs: EngineDefs?,
    currentProgram: GeneratedProgram?,
    onOpenStaticProgram: (String) -> Unit,
    onOpenAssetProgram: (StaticProgramDef) -> Unit,
    modifier: Modifier = Modifier
) {
    var query by remember { mutableStateOf("") }
    var activeCategory by remember { mutableStateOf("All") }

    if (defs == null) {
        Column(modifier = modifier.fillMaxSize().padding(16.dp)) {
            Text("Loading programs…", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        return
    }

    val builtinClassics = remember {
        listOf(
            Triple("5x5_linear", "5×5 Linear Strength", "Classic · 3d/wk · 4 wks · Squat/Bench/Row & Deadlift"),
            Triple("upper_lower", "Upper / Lower Classic", "Classic · 4d/wk · 4 wks · Strength + Hypertrophy"),
            Triple("ppl_6d", "Push / Pull / Legs (6d)", "Classic · 6d/wk · 4 wks · 2× Frequency Rotation"),
            Triple("531_bbb", "5/3/1 + BBB", "Classic · 4d/wk · 4 wks · Main Lift + 5×10 Supplemental")
        )
    }
    val q = query.trim().lowercase()

    val filteredBuiltins = remember(builtinClassics, q, activeCategory) {
        if (activeCategory !in listOf("All", "Classic")) emptyList()
        else builtinClassics.filter { (_, name, desc) ->
            q.isEmpty() || name.lowercase().contains(q) || desc.lowercase().contains(q)
        }
    }

    val filteredAssets = remember(defs.staticPrograms, q, activeCategory) {
        defs.staticPrograms.filter { prog ->
            val catOk = activeCategory == "All" || prog.category.equals(activeCategory, ignoreCase = true)
            val qOk = q.isEmpty() ||
                prog.name.lowercase().contains(q) ||
                prog.summary.lowercase().contains(q) ||
                prog.category.lowercase().contains(q)
            catOk && qOk
        }
    }

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "programs_search") {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                placeholder = { Text("Search programs (Stoppani, GZCLP, PHUL…)") },
                singleLine = true,
                shape = RoundedCornerShape(24.dp),
                modifier = Modifier.fillMaxWidth().padding(top = 4.dp)
            )
        }
        item(key = "programs_cats") {
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                listOf("All", "Classic", "Jim Stoppani").forEach { cat ->
                    FilterChip(
                        selected = activeCategory == cat,
                        onClick = { activeCategory = cat },
                        label = { Text(cat) }
                    )
                }
            }
        }
        items(filteredBuiltins, key = { "builtin_${it.first}" }) { (id, name, desc) ->
            val isActive = currentProgram?.styleName?.contains(name.substringBefore(" (")) == true
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, if (isActive) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(12.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f).padding(end = 8.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        Text(desc, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Button(onClick = { onOpenStaticProgram(id) }) {
                        Text(if (isActive) "Active" else "Open")
                    }
                }
            }
        }
        items(filteredAssets, key = { it.id }) { prog ->
            val isActive = currentProgram?.styleId == prog.id
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, if (isActive) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(12.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f).padding(end = 8.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(prog.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        Text(
                            "${prog.category} · ${prog.summary}",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    Button(onClick = { onOpenAssetProgram(prog) }) {
                        Text(if (isActive) "Active" else "Open")
                    }
                }
            }
        }
        item { Spacer(modifier = Modifier.height(76.dp)) }
    }
}
