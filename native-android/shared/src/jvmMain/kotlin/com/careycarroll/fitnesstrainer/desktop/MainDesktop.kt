package com.careycarroll.fitnesstrainer.desktop

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import androidx.compose.ui.window.rememberWindowState
import com.careycarroll.fitnesstrainer.audio.JvmAudioCuePlayer
import com.careycarroll.fitnesstrainer.data.JvmFileRepository
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.GeneratedBlock
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import com.careycarroll.fitnesstrainer.engine.GeneratedSetSpec
import com.careycarroll.fitnesstrainer.ui.catalog.SharedCatalogContent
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
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.awt.FileDialog
import java.awt.Frame
import java.io.File

private enum class DesktopDest(val title: String) {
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

private fun readResourceText(path: String): String? {
    val stream = Thread.currentThread().contextClassLoader?.getResourceAsStream(path)
        ?: object {}.javaClass.classLoader?.getResourceAsStream(path)
        ?: return null
    return stream.bufferedReader(Charsets.UTF_8).use { it.readText() }
}

private fun saveJsonWithDialog(defaultName: String, content: String): String? {
    val dialog = FileDialog(null as Frame?, "Export Fitness-Trainer Backup", FileDialog.SAVE)
    dialog.file = defaultName
    dialog.isVisible = true
    val dir = dialog.directory ?: return null
    val file = dialog.file ?: return null
    val target = File(dir, file)
    target.writeText(content)
    return target.absolutePath
}

private fun openJsonWithDialog(): String? {
    val dialog = FileDialog(null as Frame?, "Import Fitness-Trainer Backup", FileDialog.LOAD)
    dialog.isVisible = true
    val dir = dialog.directory ?: return null
    val file = dialog.file ?: return null
    return File(dir, file).readText()
}

fun main() = application {
    val windowState = rememberWindowState(size = DpSize(440.dp, 880.dp))
    Window(
        onCloseRequest = ::exitApplication,
        state = windowState,
        title = "Fitness-Trainer (macOS Dev)"
    ) {
        DesktopAppRoot()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DesktopAppRoot() {
    val repo = remember { JvmFileRepository() }
    val audio = remember { JvmAudioCuePlayer() }
    val scope = rememberCoroutineScope()

    val controller = remember { SharedPlannerController(repo, scope) }
    val homeController = remember { SharedHomeController(repo, scope) }
    val loggerController = remember { SharedLoggerController(repo, audio, scope) }
    val secondaryController = remember { SharedSecondaryController(repo, scope) }

    val themeColor by secondaryController.themeColor.collectAsState()
    val accentColor by secondaryController.accentColor.collectAsState()
    val uiScale by secondaryController.uiScale.collectAsState()
    val activeSessId by loggerController.sessionId.collectAsState()
    val defs by controller.defs.collectAsState()
    val program by controller.program.collectAsState()
    val templates by secondaryController.templates.collectAsState()
    val customExercises by secondaryController.customExercises.collectAsState()
    val mergedExercises = remember(defs, customExercises) {
        (customExercises + (defs?.exercises ?: emptyList())).distinctBy { it.id }
    }
    var instructionsById by remember { mutableStateOf<Map<String, List<String>>>(emptyMap()) }
    var currentDest by remember { mutableStateOf(DesktopDest.LOG_HOME) }
    var planMenuExpanded by remember { mutableStateOf(false) }
    var showMoreSheet by remember { mutableStateOf(false) }
    var statusBanner by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(mergedExercises) {
        if (mergedExercises.isNotEmpty()) {
            loggerController.setExercisesCatalog(mergedExercises)
        }
    }

    LaunchedEffect(Unit) {
        runCatching {
            EngineDefs.loadFromJson(
                exercisesJson = readResourceText("data/exercises.seed.json")
                    ?: error("Missing data/exercises.seed.json on classpath"),
                stylesJson = readResourceText("data/styles.json")
                    ?: error("Missing data/styles.json"),
                splitsJson = readResourceText("data/splits.json")
                    ?: error("Missing data/splits.json"),
                equipmentJson = readResourceText("data/equipment.json")
                    ?: error("Missing data/equipment.json"),
                benchmarksJson = readResourceText("data/benchmarks.json")
                    ?: error("Missing data/benchmarks.json"),
                landmarksJson = readResourceText("data/landmarks.json")
                    ?: error("Missing data/landmarks.json"),
                mobilityFlowsJson = readResourceText("data/mobility-flows.json")
                    ?: error("Missing data/mobility-flows.json"),
                staticProgramsJson = readResourceText("data/static_programs.json")
            )
        }.onSuccess { loaded ->
            controller.initWithDefs(loaded)
            loggerController.setExercisesCatalog(loaded.exercises)
            secondaryController.setEquipmentCatalog(loaded.equipmentProfiles)
            secondaryController.setLandmarksCatalog(loaded.landmarks)
        }.onFailure { err ->
            statusBanner = "Failed to load catalog: ${err.message}"
        }

        readResourceText("data/instructions.json")?.let { raw ->
            runCatching {
                val rootObj = Json.parseToJsonElement(raw).jsonObject
                val entriesObj = rootObj["instructions"]?.jsonObject ?: rootObj
                entriesObj.mapValues { (_, v) ->
                    v.jsonObject["steps"]?.jsonArray?.map { it.jsonPrimitive.content } ?: emptyList()
                }
            }.getOrNull()?.let { instructionsById = it }
        }
    }

    val baseDensity = LocalDensity.current
    CompositionLocalProvider(
        LocalDensity provides Density(
            density = baseDensity.density * (uiScale / 100f),
            fontScale = baseDensity.fontScale
        )
    ) {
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
                            val planSelected = currentDest == DesktopDest.PLANNER ||
                                currentDest == DesktopDest.PROGRAMS ||
                                currentDest == DesktopDest.WOD
                            val moreSelected = currentDest == DesktopDest.SETTINGS ||
                                currentDest == DesktopDest.TEMPLATES ||
                                currentDest == DesktopDest.MEALS ||
                                currentDest == DesktopDest.GUIDE
                            NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
                                NavigationBarItem(
                                    selected = currentDest == DesktopDest.TRENDS,
                                    onClick = { currentDest = DesktopDest.TRENDS },
                                    icon = { Icon(Icons.Default.Star, contentDescription = "Trends") },
                                    label = { Text("Trends") }
                                )
                                Box(modifier = Modifier.weight(1f)) {
                                    this@NavigationBar.NavigationBarItem(
                                        selected = planSelected,
                                        onClick = { planMenuExpanded = true },
                                        icon = { Icon(Icons.Default.Build, contentDescription = "Plan") },
                                        label = { Text("Plan") }
                                    )
                                    DropdownMenu(expanded = planMenuExpanded, onDismissRequest = { planMenuExpanded = false }) {
                                        DropdownMenuItem(text = { Text("Program Builder") }, onClick = { currentDest = DesktopDest.PLANNER; planMenuExpanded = false })
                                        DropdownMenuItem(text = { Text("Programs Library") }, onClick = { currentDest = DesktopDest.PROGRAMS; planMenuExpanded = false })
                                        DropdownMenuItem(text = { Text("Daily HIIT & WODs") }, onClick = { currentDest = DesktopDest.WOD; planMenuExpanded = false })
                                    }
                                }
                                NavigationBarItem(
                                    selected = currentDest == DesktopDest.LOG_HOME,
                                    onClick = { currentDest = DesktopDest.LOG_HOME },
                                    icon = { Icon(Icons.Default.DateRange, contentDescription = "Log") },
                                    label = { Text("Log") }
                                )
                                NavigationBarItem(
                                    selected = currentDest == DesktopDest.CATALOG,
                                    onClick = { currentDest = DesktopDest.CATALOG },
                                    icon = { Icon(Icons.Default.Search, contentDescription = "Catalog") },
                                    label = { Text("Catalog") }
                                )
                                NavigationBarItem(
                                    selected = moreSelected,
                                    onClick = { showMoreSheet = true },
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
                                .widthIn(max = if (currentDest == DesktopDest.LOG_HOME && activeSessId == null) 1120.dp else 680.dp)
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
                                DesktopDest.LOG_HOME -> LogHomeContent(
                                    controller = homeController,
                                    templateItems = templates.map { it.id to it.name },
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) },
                                    onCreateFromTemplate = { tmplId, date, cb ->
                                        val tmpl = templates.find { it.id == tmplId } ?: return@LogHomeContent
                                        val exMap = mergedExercises.associateBy { it.id }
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
                                        currentDest = if (wod) DesktopDest.WOD else DesktopDest.PLANNER
                                    }
                                )
                                DesktopDest.PROGRAMS -> ProgramsLibraryContent(
                                    defs = defs,
                                    currentProgram = program,
                                    onOpenStaticProgram = { id ->
                                        controller.loadStaticProgram(id)
                                        currentDest = DesktopDest.PLANNER
                                    },
                                    onOpenAssetProgram = { prog ->
                                        controller.loadAssetStaticProgram(prog)
                                        currentDest = DesktopDest.PLANNER
                                    }
                                )
                                DesktopDest.PLANNER -> PlannerContent(
                                    controller = controller,
                                    showWodMode = false,
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) }
                                )
                                DesktopDest.WOD -> PlannerContent(
                                    controller = controller,
                                    showWodMode = true,
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) }
                                )
                                DesktopDest.CATALOG -> SharedCatalogContent(
                                    controller = secondaryController,
                                    baseExercises = defs?.exercises ?: emptyList(),
                                    instructionsById = instructionsById
                                )
                                DesktopDest.TRENDS -> SharedTrendsContent(
                                    controller = secondaryController,
                                    defs = defs
                                )
                                DesktopDest.SETTINGS -> SharedSettingsContent(
                                    controller = secondaryController,
                                    audio = audio,
                                    onExportBackupJson = { text ->
                                        runCatching { saveJsonWithDialog("fitness-trainer-backup.json", text) }
                                            .onSuccess { path ->
                                                if (path != null) secondaryController.setBackupStatus("Exported backup to $path")
                                            }
                                            .onFailure { err ->
                                                secondaryController.setBackupStatus("Export failed: ${err.message}")
                                            }
                                    },
                                    onImportBackupJson = { onRaw ->
                                        runCatching { openJsonWithDialog() }
                                            .onSuccess { raw -> if (raw != null) onRaw(raw) }
                                            .onFailure { err ->
                                                secondaryController.setBackupStatus("Import failed: ${err.message}")
                                            }
                                    }
                                )
                                DesktopDest.TEMPLATES -> SharedTemplatesContent(
                                    controller = secondaryController,
                                    exercises = mergedExercises,
                                    onStartTemplate = { name, exIds ->
                                        val exMap = mergedExercises.associateBy { it.id }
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
                                DesktopDest.MEALS -> SharedMealsContent(controller = secondaryController)
                                DesktopDest.GUIDE -> SharedGuideContent()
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
                            HorizontalDivider()
                            listOf(
                                DesktopDest.SETTINGS to "Settings",
                                DesktopDest.TEMPLATES to "Saved Templates",
                                DesktopDest.MEALS to "Meals & Calories",
                                DesktopDest.GUIDE to "Training Guide"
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
}
