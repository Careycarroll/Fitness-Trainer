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
import com.careycarroll.fitnesstrainer.engine.GeneratedBlock
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import com.careycarroll.fitnesstrainer.engine.GeneratedSetSpec
import com.careycarroll.fitnesstrainer.ui.home.LogHomeContent
import com.careycarroll.fitnesstrainer.ui.home.SharedHomeController
import com.careycarroll.fitnesstrainer.ui.logger.SharedLoggerController
import com.careycarroll.fitnesstrainer.ui.logger.SharedWorkoutLoggerContent
import com.careycarroll.fitnesstrainer.ui.planner.PlannerContent
import com.careycarroll.fitnesstrainer.ui.planner.ProgramsLibraryContent
import com.careycarroll.fitnesstrainer.ui.planner.SharedPlannerController
import com.careycarroll.fitnesstrainer.ui.secondary.SharedGuideContent
import com.careycarroll.fitnesstrainer.ui.secondary.SharedMealsContent
import com.careycarroll.fitnesstrainer.ui.secondary.SharedSecondaryController
import com.careycarroll.fitnesstrainer.ui.secondary.SharedSettingsContent
import com.careycarroll.fitnesstrainer.ui.secondary.SharedTemplatesContent
import com.careycarroll.fitnesstrainer.ui.secondary.SharedTrendsContent
import com.careycarroll.fitnesstrainer.ui.theme.FitnessTrainerTheme
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.coroutines.suspendCoroutine
import kotlin.js.JsString
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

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
    TRENDS("Trends"),
    SETTINGS("Settings"),
    TEMPLATES("Saved Templates"),
    MEALS("Meals & Calories"),
    GUIDE("Training Guide")
}

@JsFun("""(filename, content) => {
  const blob = new Blob([content], { type: 'application/json' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}""")
private external fun jsDownloadJson(filename: String, content: String)

@JsFun("""(onLoaded) => {
  const input = document.createElement('input');
  input.type = 'file';
  input.accept = '.json,application/json';
  input.onchange = () => {
    const file = input.files && input.files[0];
    if (!file) return;
    file.text().then((text) => onLoaded(text));
  };
  input.click();
}""")
private external fun jsPickJsonFile(onLoaded: (JsString) -> Unit)

@OptIn(ExperimentalComposeUiApi::class, ExperimentalMaterial3Api::class)
fun main() {
    val repo = WebLocalStorageRepository()
    val audio = WebAudioCuePlayer()

    ComposeViewport(viewportContainerId = "ComposeTarget") {
        val scope = rememberCoroutineScope()
        val controller = remember { SharedPlannerController(repo, scope) }
        val homeController = remember { SharedHomeController(repo, scope) }
        val loggerController = remember { SharedLoggerController(repo, audio, scope) }
        val secondaryController = remember { SharedSecondaryController(repo, scope) }

        val themeColor by secondaryController.themeColor.collectAsState()
        val accentColor by secondaryController.accentColor.collectAsState()
        val activeSessId by loggerController.sessionId.collectAsState()
        val defs by controller.defs.collectAsState()
        val program by controller.program.collectAsState()
        val templates by secondaryController.templates.collectAsState()

        var currentDest by remember { mutableStateOf(WebDest.LOG_HOME) }
        var planMenuExpanded by remember { mutableStateOf(false) }
        var showMoreSheet by remember { mutableStateOf(false) }
        var statusBanner by remember { mutableStateOf<String?>(null) }

        val autoBackupSupported = remember { WebAutoBackup.isSupported() }
        var autoBackupFolderLabel by remember { mutableStateOf<String?>(null) }
        var autoBackupEnabled by remember { mutableStateOf(false) }
        val recentSessions by secondaryController.recentSessions.collectAsState()
        val completedSignature = remember(recentSessions) {
            recentSessions.filter { it.status == "completed" }.let { list ->
                "${list.size}:${list.firstOrNull()?.completedAt.orEmpty()}"
            }
        }
        var lastBackedUpSignature by remember { mutableStateOf<String?>(null) }

        LaunchedEffect(Unit) {
            if (autoBackupSupported) {
                autoBackupFolderLabel = WebAutoBackup.loadFolderName()
                autoBackupEnabled = repo.getSetting("web_auto_backup_enabled")?.trim('"') == "true"
            }
            lastBackedUpSignature = completedSignature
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
                secondaryController.setEquipmentCatalog(loaded.equipmentProfiles)
            }.onFailure { err ->
                statusBanner = "Failed to load data: ${err.message}"
            }
        }

        LaunchedEffect(completedSignature, autoBackupEnabled, autoBackupFolderLabel) {
            if (autoBackupSupported &&
                autoBackupEnabled &&
                autoBackupFolderLabel != null &&
                lastBackedUpSignature != null &&
                completedSignature != lastBackedUpSignature
            ) {
                lastBackedUpSignature = completedSignature
                runCatching {
                    val raw = secondaryController.buildBackupJson()
                    WebAutoBackup.writeBackup(raw, requestPermissionIfNeeded = false)
                }.onSuccess { folder ->
                    val msg = "Auto-backed up to $folder/${WebAutoBackup.DEFAULT_FILENAME}"
                    secondaryController.setBackupStatus(msg)
                    statusBanner = msg
                }.onFailure { err ->
                    val msg = "Auto-backup needs attention: ${err.message}"
                    secondaryController.setBackupStatus(msg)
                    statusBanner = msg
                }
            }
        }

        LaunchedEffect(statusBanner) {
            if (statusBanner != null) {
                delay(6000)
                statusBanner = null
            }
        }

        FitnessTrainerTheme(colorTheme = themeColor, accentColor = accentColor) {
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
                            val isMoreDest = currentDest == WebDest.SETTINGS ||
                                currentDest == WebDest.TEMPLATES ||
                                currentDest == WebDest.MEALS ||
                                currentDest == WebDest.GUIDE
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
                                    selected = isMoreDest,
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
                        Column(
                            modifier = Modifier
                                .widthIn(max = if (currentDest == WebDest.LOG_HOME && activeSessId == null) 1120.dp else 680.dp)
                                .fillMaxSize()
                        ) {
                            statusBanner?.let { msg ->
                                Surface(
                                    color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                                    modifier = Modifier.fillMaxWidth().clickable { statusBanner = null }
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
                                    templateItems = templates.map { it.id to it.name },
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) },
                                    onCreateFromTemplate = { tmplId, date, cb ->
                                        val tmpl = templates.find { it.id == tmplId } ?: return@LogHomeContent
                                        val exMap = defs?.exercises?.associateBy { it.id } ?: emptyMap()
                                        val genBlocks = tmpl.exerciseIds.map { eId ->
                                            val ex = exMap[eId]
                                            GeneratedBlock(
                                                blockType = "straight",
                                                title = ex?.name ?: eId,
                                                items = listOf(
                                                    GeneratedSetSpec(
                                                        exerciseId = eId,
                                                        exerciseName = ex?.name ?: eId,
                                                        trackingType = ex?.trackingType ?: "weight_reps",
                                                        setCount = 3,
                                                        reps = 10
                                                    )
                                                )
                                            )
                                        }
                                        controller.launchGeneratedSession(
                                            genSession = GeneratedSession(tmpl.name, genBlocks),
                                            title = tmpl.name,
                                            source = "template",
                                            isoDate = date,
                                            onOpened = cb
                                        )
                                    },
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
                                WebDest.TRENDS -> SharedTrendsContent(
                                    controller = secondaryController,
                                    defs = defs
                                )
                                WebDest.SETTINGS -> SharedSettingsContent(
                                    controller = secondaryController,
                                    audio = audio,
                                    onExportBackupJson = { text ->
                                        jsDownloadJson("fitness-trainer-backup.json", text)
                                    },
                                    onImportBackupJson = { onRaw ->
                                        jsPickJsonFile { raw -> onRaw(raw.toString()) }
                                    },
                                    autoBackupSupported = autoBackupSupported,
                                    autoBackupFolderLabel = autoBackupFolderLabel,
                                    autoBackupEnabled = autoBackupEnabled,
                                    onPickAutoBackupFolder = {
                                        scope.launch {
                                            runCatching {
                                                val name = WebAutoBackup.pickFolder()
                                                autoBackupFolderLabel = name
                                                autoBackupEnabled = true
                                                repo.setSetting("web_auto_backup_enabled", "true")
                                                val raw = secondaryController.buildBackupJson()
                                                WebAutoBackup.writeBackup(raw, requestPermissionIfNeeded = true)
                                                secondaryController.setBackupStatus("Auto-backup enabled: $name/${WebAutoBackup.DEFAULT_FILENAME}")
                                            }.onFailure { err ->
                                                secondaryController.setBackupStatus("Folder picker: ${err.message}")
                                            }
                                        }
                                    },
                                    onToggleAutoBackup = { enabled ->
                                        if (enabled && autoBackupFolderLabel == null) {
                                            scope.launch {
                                                runCatching {
                                                    val name = WebAutoBackup.pickFolder()
                                                    autoBackupFolderLabel = name
                                                    autoBackupEnabled = true
                                                    repo.setSetting("web_auto_backup_enabled", "true")
                                                    val raw = secondaryController.buildBackupJson()
                                                    WebAutoBackup.writeBackup(raw, requestPermissionIfNeeded = true)
                                                    secondaryController.setBackupStatus("Auto-backup enabled: $name/${WebAutoBackup.DEFAULT_FILENAME}")
                                                }.onFailure { err ->
                                                    autoBackupEnabled = false
                                                    secondaryController.setBackupStatus("Folder picker: ${err.message}")
                                                }
                                            }
                                        } else {
                                            autoBackupEnabled = enabled
                                            scope.launch { repo.setSetting("web_auto_backup_enabled", enabled.toString()) }
                                        }
                                    },
                                    onRunAutoBackupNow = {
                                        scope.launch {
                                            runCatching {
                                                val raw = secondaryController.buildBackupJson()
                                                val folder = WebAutoBackup.writeBackup(raw, requestPermissionIfNeeded = true)
                                                secondaryController.setBackupStatus("Saved $folder/${WebAutoBackup.DEFAULT_FILENAME}")
                                            }.onFailure { err ->
                                                secondaryController.setBackupStatus("Auto-backup: ${err.message}")
                                            }
                                        }
                                    }
                                )
                                WebDest.TEMPLATES -> SharedTemplatesContent(
                                    controller = secondaryController,
                                    exercises = defs?.exercises ?: emptyList(),
                                    onStartTemplate = { name, exIds ->
                                        val exMap = defs?.exercises?.associateBy { it.id } ?: emptyMap()
                                        val genBlocks = exIds.map { eId ->
                                            val ex = exMap[eId]
                                            GeneratedBlock(
                                                blockType = "straight",
                                                title = ex?.name ?: eId,
                                                items = listOf(
                                                    GeneratedSetSpec(
                                                        exerciseId = eId,
                                                        exerciseName = ex?.name ?: eId,
                                                        trackingType = ex?.trackingType ?: "weight_reps",
                                                        setCount = 3,
                                                        reps = 10
                                                    )
                                                )
                                            )
                                        }
                                        controller.launchGeneratedSession(
                                            genSession = GeneratedSession(name, genBlocks),
                                            title = name,
                                            source = "template",
                                            onOpened = { sessId -> loggerController.openSession(sessId) }
                                        )
                                    }
                                )
                                WebDest.MEALS -> SharedMealsContent(controller = secondaryController)
                                WebDest.GUIDE -> SharedGuideContent()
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
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text("More", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        listOf(
                            WebDest.SETTINGS to "Settings",
                            WebDest.TEMPLATES to "Saved Templates",
                            WebDest.MEALS to "Meals & Calories",
                            WebDest.GUIDE to "Training Guide & Glossary"
                        ).forEach { (dest, label) ->
                            OutlinedButton(
                                onClick = {
                                    currentDest = dest
                                    showMoreSheet = false
                                },
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text(
                                    text = if (currentDest == dest) "✓ $label" else label,
                                    fontWeight = if (currentDest == dest) FontWeight.Bold else FontWeight.Medium
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
