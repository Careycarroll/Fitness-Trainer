package com.careycarroll.fitnesstrainer.web

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.PrimaryScrollableTabRow
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.ComposeViewport
import com.careycarroll.fitnesstrainer.audio.WebAudioCuePlayer
import com.careycarroll.fitnesstrainer.data.WebLocalStorageRepository
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.ui.planner.ProgramsLibraryContent
import com.careycarroll.fitnesstrainer.ui.planner.SharedPlannerController
import com.careycarroll.fitnesstrainer.ui.theme.FitnessTrainerTheme
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.coroutines.suspendCoroutine
import kotlin.js.JsString

@JsFun("""(url, onOk, onErr) => {
    fetch(url).then(r => r.text()).then(t => onOk(t)).catch(e => onErr(String(e)));
}""")
private external fun jsFetchText(url: String, onOk: (JsString) -> Unit, onErr: (JsString) -> Unit)

private suspend fun fetchAsset(url: String): String = suspendCoroutine { cont ->
    jsFetchText(
        url = url,
        onOk = { txt -> cont.resume(txt.toString()) },
        onErr = { err -> cont.resumeWithException(RuntimeException(err.toString())) }
    )
}

@OptIn(ExperimentalComposeUiApi::class, ExperimentalMaterial3Api::class)
fun main() {
    val repo = WebLocalStorageRepository()
    val audio = WebAudioCuePlayer()

    ComposeViewport(viewportContainerId = "ComposeTarget") {
        FitnessTrainerTheme {
            val scope = rememberCoroutineScope()
            val controller = remember { SharedPlannerController(repo, scope) }
            val defs by controller.defs.collectAsState()
            val program by controller.program.collectAsState()
            val weekIdx by controller.selectedWeekIdx.collectAsState()
            val plannedSessions by repo.observeRecentSessions().collectAsState(initial = emptyList())
            var tab by remember { mutableStateOf(0) }
            var statusBanner by remember { mutableStateOf<String?>(null) }

            LaunchedEffect(Unit) {
                runCatching {
                    EngineDefs.loadFromJson(
                        exercisesJson = fetchAsset("data/exercises.seed.json"),
                        stylesJson = fetchAsset("data/styles.json"),
                        splitsJson = fetchAsset("data/splits.json"),
                        equipmentJson = fetchAsset("data/equipment.json"),
                        benchmarksJson = fetchAsset("data/benchmarks.json"),
                        landmarksJson = fetchAsset("data/landmarks.json"),
                        mobilityFlowsJson = fetchAsset("data/mobility-flows.json"),
                        staticProgramsJson = runCatching { fetchAsset("data/static_programs.json") }.getOrNull()
                    )
                }.onSuccess { loaded ->
                    controller.initWithDefs(loaded)
                }.onFailure { err ->
                    statusBanner = "Failed to load data: ${err.message}"
                }
            }

            Scaffold(
                containerColor = MaterialTheme.colorScheme.background,
                bottomBar = {
                    NavigationBar {
                        NavigationBarItem(
                            selected = tab == 0,
                            onClick = { tab = 0 },
                            icon = { Text("📚") },
                            label = { Text("Programs") }
                        )
                        NavigationBarItem(
                            selected = tab == 1,
                            onClick = { tab = 1 },
                            icon = { Text("🛠️") },
                            label = { Text("Planner") }
                        )
                        NavigationBarItem(
                            selected = tab == 2,
                            onClick = { tab = 2 },
                            icon = { Text("📅") },
                            label = { Text("Scheduled") }
                        )
                    }
                }
            ) { innerPadding ->
                Column(modifier = Modifier.fillMaxSize().padding(innerPadding)) {
                    statusBanner?.let { msg ->
                        Surface(
                            color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                text = msg,
                                color = MaterialTheme.colorScheme.primary,
                                style = MaterialTheme.typography.bodySmall,
                                modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp)
                            )
                        }
                    }

                    when (tab) {
                        0 -> ProgramsLibraryContent(
                            defs = defs,
                            currentProgram = program,
                            onOpenStaticProgram = { id ->
                                controller.loadStaticProgram(id)
                                tab = 1
                            },
                            onOpenAssetProgram = { prog ->
                                controller.loadAssetStaticProgram(prog)
                                tab = 1
                            }
                        )
                        1 -> {
                            val prog = program
                            val weeks = prog?.weeks.orEmpty()
                            val activeWeek = weeks.getOrNull(weekIdx) ?: weeks.firstOrNull()
                            LazyColumn(
                                modifier = Modifier.fillMaxSize().padding(12.dp),
                                verticalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                item {
                                    Card(
                                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                                    ) {
                                        Row(
                                            modifier = Modifier.fillMaxWidth().padding(12.dp),
                                            horizontalArrangement = Arrangement.SpaceBetween,
                                            verticalAlignment = Alignment.CenterVertically
                                        ) {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(prog?.styleName ?: "Loading…", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                                                Text("${weeks.size} weeks · ${prog?.splitName ?: ""}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                            }
                                            Button(
                                                onClick = {
                                                    controller.scheduleProgram(todayIsoDate(), replaceFuturePlanned = true) { count ->
                                                        statusBanner = "Scheduled $count workouts starting ${todayIsoDate()}"
                                                        tab = 2
                                                    }
                                                },
                                                enabled = weeks.isNotEmpty()
                                            ) {
                                                Text("📅 Schedule")
                                            }
                                        }
                                    }
                                }
                                if (weeks.isNotEmpty()) {
                                    item {
                                        PrimaryScrollableTabRow(
                                            selectedTabIndex = weekIdx.coerceIn(0, weeks.lastIndex),
                                            edgePadding = 0.dp
                                        ) {
                                            weeks.forEachIndexed { idx, w ->
                                                Tab(
                                                    selected = idx == weekIdx,
                                                    onClick = { controller.selectWeek(idx) },
                                                    text = { Text(if (w.isDeload) "W${w.week} (Deload)" else "Week ${w.week}", maxLines = 1) }
                                                )
                                            }
                                        }
                                    }
                                }
                                if (activeWeek != null) {
                                    items(activeWeek.sessions) { sess ->
                                        Card(
                                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                                        ) {
                                            Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                                Text(sess.dayLabel, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                                sess.blocks.flatMap { it.items }.forEach { item ->
                                                    val tgt = item.durationSec?.let { "${it}s" } ?: "${item.reps ?: 8} reps"
                                                    Text("• ${item.exerciseName}: ${item.setCount} × $tgt", style = MaterialTheme.typography.bodySmall)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        else -> LazyColumn(
                            modifier = Modifier.fillMaxSize().padding(12.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            item {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text("Scheduled (${plannedSessions.size})", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                                    OutlinedButton(onClick = { audio.speakCue("Rest. Next: Back Squat", buzz = true) }) {
                                        Text("Test Voice")
                                    }
                                }
                            }
                            items(plannedSessions, key = { it.id }) { sess ->
                                Card(
                                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth().padding(12.dp),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Column {
                                            Text(sess.title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                            Text("${sess.date} · ${sess.status}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
