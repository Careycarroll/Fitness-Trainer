package com.careycarroll.fitnesstrainer.apple

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.audio.AppleAudioCuePlayer
import com.careycarroll.fitnesstrainer.data.AppleUserDefaultsRepository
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
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import platform.Foundation.NSBundle
import platform.Foundation.NSString
import platform.Foundation.NSUTF8StringEncoding
import platform.Foundation.stringWithContentsOfFile

private enum class AppleDest(val title: String) {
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

@OptIn(ExperimentalForeignApi::class)
private fun readBundleJson(name: String): String? {
    val path = NSBundle.mainBundle.pathForResource(name, ofType = "json", inDirectory = "data")
        ?: NSBundle.mainBundle.pathForResource(name, ofType = "json")
        ?: return null
    return NSString.stringWithContentsOfFile(path, encoding = NSUTF8StringEncoding, error = null)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AppleAppRoot(initialDefs: EngineDefs? = null) {
    val repo = remember { AppleUserDefaultsRepository() }
    val audio = remember { AppleAudioCuePlayer() }
    val scope = rememberCoroutineScope()

    val controller = remember {
        SharedPlannerController(repo, scope).apply {
            if (initialDefs != null) initWithDefs(initialDefs)
        }
    }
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
    var currentDest by remember { mutableStateOf(AppleDest.LOG_HOME) }
    var planMenuExpanded by remember { mutableStateOf(false) }
    var showMoreSheet by remember { mutableStateOf(false) }

    LaunchedEffect(mergedExercises) {
        if (mergedExercises.isNotEmpty()) {
            loggerController.setExercisesCatalog(mergedExercises)
        }
    }

    LaunchedEffect(initialDefs) {
        if (initialDefs == null && defs == null) {
            val exercisesJson = readBundleJson("exercises.seed") ?: return@LaunchedEffect
            val stylesJson = readBundleJson("styles") ?: return@LaunchedEffect
            val splitsJson = readBundleJson("splits") ?: return@LaunchedEffect
            val equipmentJson = readBundleJson("equipment") ?: return@LaunchedEffect
            val benchmarksJson = readBundleJson("benchmarks") ?: return@LaunchedEffect
            val landmarksJson = readBundleJson("landmarks") ?: return@LaunchedEffect
            val mobilityJson = readBundleJson("mobility-flows") ?: return@LaunchedEffect
            val staticJson = readBundleJson("static_programs")
            runCatching {
                EngineDefs.loadFromJson(
                    exercisesJson = exercisesJson,
                    stylesJson = stylesJson,
                    splitsJson = splitsJson,
                    equipmentJson = equipmentJson,
                    benchmarksJson = benchmarksJson,
                    landmarksJson = landmarksJson,
                    mobilityFlowsJson = mobilityJson,
                    staticProgramsJson = staticJson
                )
            }.onSuccess { loaded ->
                controller.initWithDefs(loaded)
                loggerController.setExercisesCatalog(loaded.exercises)
                secondaryController.setEquipmentCatalog(loaded.equipmentProfiles)
                secondaryController.setLandmarksCatalog(loaded.landmarks)
            }
        } else if (initialDefs != null) {
            loggerController.setExercisesCatalog(initialDefs.exercises)
            secondaryController.setEquipmentCatalog(initialDefs.equipmentProfiles)
            secondaryController.setLandmarksCatalog(initialDefs.landmarks)
        }
        readBundleJson("instructions")?.let { raw ->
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
                            val planSelected = currentDest == AppleDest.PLANNER || currentDest == AppleDest.PROGRAMS || currentDest == AppleDest.WOD
                            val moreSelected = currentDest == AppleDest.SETTINGS || currentDest == AppleDest.TEMPLATES || currentDest == AppleDest.MEALS || currentDest == AppleDest.GUIDE
                            NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
                                NavigationBarItem(
                                    selected = currentDest == AppleDest.TRENDS,
                                    onClick = { currentDest = AppleDest.TRENDS },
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
                                        DropdownMenuItem(text = { Text("Program Builder") }, onClick = { currentDest = AppleDest.PLANNER; planMenuExpanded = false })
                                        DropdownMenuItem(text = { Text("Programs Library") }, onClick = { currentDest = AppleDest.PROGRAMS; planMenuExpanded = false })
                                        DropdownMenuItem(text = { Text("Daily HIIT & WODs") }, onClick = { currentDest = AppleDest.WOD; planMenuExpanded = false })
                                    }
                                }
                                NavigationBarItem(
                                    selected = currentDest == AppleDest.LOG_HOME,
                                    onClick = { currentDest = AppleDest.LOG_HOME },
                                    icon = { Icon(Icons.Default.DateRange, contentDescription = "Log") },
                                    label = { Text("Log") }
                                )
                                NavigationBarItem(
                                    selected = currentDest == AppleDest.CATALOG,
                                    onClick = { currentDest = AppleDest.CATALOG },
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
                                .widthIn(max = if (currentDest == AppleDest.LOG_HOME && activeSessId == null) 1120.dp else 680.dp)
                                .fillMaxSize()
                        ) {
                            if (activeSessId != null) {
                                SharedWorkoutLoggerContent(
                                    controller = loggerController,
                                    onClose = { loggerController.closeSession() },
                                    modifier = Modifier.weight(1f)
                                )
                            } else when (currentDest) {
                                AppleDest.LOG_HOME -> LogHomeContent(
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
                                        currentDest = if (wod) AppleDest.WOD else AppleDest.PLANNER
                                    }
                                )
                                AppleDest.PROGRAMS -> ProgramsLibraryContent(
                                    defs = defs,
                                    currentProgram = program,
                                    onOpenStaticProgram = { id ->
                                        controller.loadStaticProgram(id)
                                        currentDest = AppleDest.PLANNER
                                    },
                                    onOpenAssetProgram = { prog ->
                                        controller.loadAssetStaticProgram(prog)
                                        currentDest = AppleDest.PLANNER
                                    }
                                )
                                AppleDest.PLANNER -> PlannerContent(
                                    controller = controller,
                                    showWodMode = false,
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) }
                                )
                                AppleDest.WOD -> PlannerContent(
                                    controller = controller,
                                    showWodMode = true,
                                    onOpenSession = { sessId -> loggerController.openSession(sessId) }
                                )
                                AppleDest.CATALOG -> SharedCatalogContent(
                                    controller = secondaryController,
                                    baseExercises = defs?.exercises ?: emptyList(),
                                    instructionsById = instructionsById
                                )
                                AppleDest.TRENDS -> SharedTrendsContent(
                                    controller = secondaryController,
                                    defs = defs
                                )
                                AppleDest.SETTINGS -> SharedSettingsContent(
                                    controller = secondaryController,
                                    audio = audio
                                )
                                AppleDest.TEMPLATES -> SharedTemplatesContent(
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
                                AppleDest.MEALS -> SharedMealsContent(controller = secondaryController)
                                AppleDest.GUIDE -> SharedGuideContent()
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
                                AppleDest.SETTINGS to "Settings",
                                AppleDest.TEMPLATES to "Saved Templates",
                                AppleDest.MEALS to "Meals & Calories",
                                AppleDest.GUIDE to "Training Guide"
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
