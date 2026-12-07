package com.careycarroll.fitnesstrainer.web

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.ComposeViewport
import com.careycarroll.fitnesstrainer.audio.WebAudioCuePlayer
import com.careycarroll.fitnesstrainer.data.WebLocalStorageRepository
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.ui.home.LogHomeContent
import com.careycarroll.fitnesstrainer.ui.home.SharedHomeController
import com.careycarroll.fitnesstrainer.ui.logger.SharedLoggerController
import com.careycarroll.fitnesstrainer.ui.logger.SharedWorkoutLoggerContent
import com.careycarroll.fitnesstrainer.ui.planner.PlannerContent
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

@OptIn(ExperimentalComposeUiApi::class)
fun main() {
    val repo = WebLocalStorageRepository()
    val audio = WebAudioCuePlayer()

    ComposeViewport(viewportContainerId = "ComposeTarget") {
        FitnessTrainerTheme {
            val scope = rememberCoroutineScope()
            val controller = remember { SharedPlannerController(repo, scope) }
            val homeController = remember { SharedHomeController(repo, scope) }
            val loggerController = remember { SharedLoggerController(repo, audio, scope) }
            val activeSessId by loggerController.sessionId.collectAsState()
            val defs by controller.defs.collectAsState()
            val program by controller.program.collectAsState()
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
                    loggerController.setExercisesCatalog(loaded.exercises)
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
                            icon = { Text("⚡") },
                            label = { Text("WOD") }
                        )
                        NavigationBarItem(
                            selected = tab == 3,
                            onClick = { tab = 3 },
                            icon = { Text("📅") },
                            label = { Text("Home") }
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

                    if (activeSessId != null) {
                        SharedWorkoutLoggerContent(
                            controller = loggerController,
                            onClose = { loggerController.closeSession() },
                            modifier = Modifier.weight(1f)
                        )
                    } else when (tab) {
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
                        1 -> PlannerContent(
                            controller = controller,
                            showWodMode = false,
                            onOpenSession = { sessId -> loggerController.openSession(sessId) }
                        )
                        2 -> PlannerContent(
                            controller = controller,
                            showWodMode = true,
                            onOpenSession = { sessId -> loggerController.openSession(sessId) }
                        )
                        else -> LogHomeContent(
                            controller = homeController,
                            templateItems = emptyList(),
                            onOpenSession = { sessId -> loggerController.openSession(sessId) },
                            onCreateFromTemplate = { _, _, _ -> },
                            onNavigatePlanner = { wod -> tab = if (wod) 2 else 1 }
                        )
                    }
                }
            }
        }
    }
}
