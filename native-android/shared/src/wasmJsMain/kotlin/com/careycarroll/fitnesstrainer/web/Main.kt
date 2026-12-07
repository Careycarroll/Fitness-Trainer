package com.careycarroll.fitnesstrainer.web

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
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

private enum class WebDest(val title: String) {
    LOG_HOME("Workout Log"),
    PROGRAMS("Programs"),
    PLANNER("Program Planner"),
    WOD("Daily HIIT & WODs"),
    CATALOG("Exercise Catalog"),
    TRENDS("Trends")
}

@OptIn(ExperimentalComposeUiApi::class, ExperimentalMaterial3Api::class)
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
            val recentSessions by homeController.recentSessions.collectAsState()

            var currentDest by remember { mutableStateOf(WebDest.LOG_HOME) }
            var planMenuExpanded by remember { mutableStateOf(false) }
            var showMoreSheet by remember { mutableStateOf(false) }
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

            Box(modifier = Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
                Scaffold(
                    containerColor = MaterialTheme.colorScheme.background,
                    topBar = {
                        if (activeSessId == null) {
                            TopAppBar(
                                title = { Text(currentDest.title, fontWeight = FontWeight.Bold) },
                                colors = TopAppBarDefaults.topAppBarColors(
                                    containerColor = MaterialTheme.colorScheme.surface,
                                    titleContentColor = MaterialTheme.colorScheme.onSurface
                                )
                            )
                        }
                    },
                    bottomBar = {
                        if (activeSessId == null) {
                            val isPlanDest = currentDest == WebDest.PLANNER ||
                                currentDest == WebDest.PROGRAMS ||
                                currentDest == WebDest.WOD
                            NavigationBar {
                                NavigationBarItem(
                                    selected = currentDest == WebDest.TRENDS,
                                    onClick = { planMenuExpanded = false; currentDest = WebDest.TRENDS },
                                    icon = { Icon(Icons.Default.Star, contentDescription = "Trends") },
                                    label = { Text("Trends") }
                                )
                                NavigationBarItem(
                                    selected = isPlanDest || planMenuExpanded,
                                    onClick = { planMenuExpanded = !planMenuExpanded },
                                    icon = { Icon(Icons.Default.Build, contentDescription = "Plan") },
                                    label = { Text("Plan") }
                                )
                                NavigationBarItem(
                                    selected = currentDest == WebDest.LOG_HOME,
                                    onClick = { planMenuExpanded = false; currentDest = WebDest.LOG_HOME },
                                    icon = { Icon(Icons.Default.DateRange, contentDescription = "Log") },
                                    label = { Text("Log") }
                                )
                                NavigationBarItem(
                                    selected = currentDest == WebDest.CATALOG,
                                    onClick = { planMenuExpanded = false; currentDest = WebDest.CATALOG },
                                    icon = { Icon(Icons.Default.Search, contentDescription = "Catalog") },
                                    label = { Text("Catalog") }
                                )
                                NavigationBarItem(
                                    selected = false,
                                    onClick = { planMenuExpanded = false; showMoreSheet = true },
                                    icon = { Icon(Icons.Default.Menu, contentDescription = "More") },
                                    label = { Text("More") }
                                )
                            }
                        }
                    }
                ) { innerPadding ->
                    Box(
                        modifier = Modifier.fillMaxSize().padding(innerPadding),
                        contentAlignment = Alignment.TopCenter
                    ) {
                        Column(modifier = Modifier.widthIn(max = 680.dp).fillMaxSize()) {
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
                            } else when (currentDest) {
                                WebDest.LOG_HOME -> LogHomeContent(
                                    controller = homeController,
                                    templateItems = emptyList(),
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) },
                                    onCreateFromTemplate = { _, _, _ -> },
                                    onNavigatePlanner = { wod ->
                                        currentDest = if (wod) WebDest.WOD else WebDest.PLANNER
                                    }
                                )
                                WebDest.PROGRAMS -> ProgramsLibraryContent(
                                    defs = defs,
                                    currentProgram = program,
                                    onOpenStaticProgram = { id ->
                                        controller.loadStaticProgram(id)
                                        currentDest = WebDest.PLANNER
                                    },
                                    onOpenAssetProgram = { prog ->
                                        controller.loadAssetStaticProgram(prog)
                                        currentDest = WebDest.PLANNER
                                    }
                                )
                                WebDest.PLANNER -> PlannerContent(
                                    controller = controller,
                                    showWodMode = false,
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) }
                                )
                                WebDest.WOD -> PlannerContent(
                                    controller = controller,
                                    showWodMode = true,
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) }
                                )
                                WebDest.CATALOG -> {
                                    var q by remember { mutableStateOf("") }
                                    val list = remember(defs, q) {
                                        val t = q.trim().lowercase()
                                        (defs?.exercises ?: emptyList()).filter {
                                            t.isEmpty() || it.name.lowercase().contains(t) ||
                                                it.primaryMuscles.any { m -> m.lowercase().contains(t) }
                                        }.take(80)
                                    }
                                    Column(modifier = Modifier.fillMaxSize().padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                        OutlinedTextField(
                                            value = q,
                                            onValueChange = { q = it },
                                            placeholder = { Text("Search exercises or muscles…") },
                                            singleLine = true,
                                            shape = RoundedCornerShape(24.dp),
                                            modifier = Modifier.fillMaxWidth()
                                        )
                                        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                            items(list, key = { it.id }) { ex ->
                                                Card(
                                                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                                                ) {
                                                    Column(modifier = Modifier.fillMaxWidth().padding(12.dp)) {
                                                        Text(ex.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                                        Text(
                                                            "${ex.primaryMuscles.joinToString(", ")} · ${ex.trackingType}",
                                                            style = MaterialTheme.typography.bodySmall,
                                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                                        )
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                WebDest.TRENDS -> LazyColumn(
                                    modifier = Modifier.fillMaxSize().padding(12.dp),
                                    verticalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    item {
                                        Card(
                                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                                        ) {
                                            Column(modifier = Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                                Text("Workout Summary", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                                                Text(
                                                    "Total sessions: ${recentSessions.size} · Completed: ${recentSessions.count { it.status == "completed" }} · Planned: ${recentSessions.count { it.status == "planned" }}",
                                                    style = MaterialTheme.typography.bodySmall,
                                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if (planMenuExpanded) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(Color.Black.copy(alpha = 0.25f))
                            .clickable(
                                interactionSource = remember { MutableInteractionSource() },
                                indication = null
                            ) { planMenuExpanded = false }
                    )
                }
                AnimatedVisibility(
                    visible = planMenuExpanded,
                    enter = fadeIn() + expandVertically(expandFrom = Alignment.Bottom),
                    exit = fadeOut() + shrinkVertically(shrinkTowards = Alignment.Bottom),
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 52.dp, bottom = 90.dp)
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        listOf(
                            WebDest.PROGRAMS to "Programs",
                            WebDest.PLANNER to "Planner",
                            WebDest.WOD to "WOD"
                        ).forEach { (dest, label) ->
                            val active = currentDest == dest
                            Surface(
                                color = if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surface,
                                contentColor = if (active) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface,
                                shape = RoundedCornerShape(28.dp),
                                shadowElevation = 6.dp,
                                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                                modifier = Modifier.clickable {
                                    currentDest = dest
                                    planMenuExpanded = false
                                }
                            ) {
                                Text(
                                    text = label,
                                    style = MaterialTheme.typography.titleMedium,
                                    fontWeight = FontWeight.SemiBold,
                                    modifier = Modifier.padding(horizontal = 20.dp, vertical = 13.dp)
                                )
                            }
                        }
                    }
                }
            }

            if (showMoreSheet) {
                ModalBottomSheet(onDismissRequest = { showMoreSheet = false }) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text("More", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        OutlinedButton(
                            onClick = { audio.speakCue("Rest. Next: Back Squat", buzz = true) },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Test Web Voice & Beep") }
                    }
                }
            }
        }
    }
}
