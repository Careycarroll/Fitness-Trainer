package com.careycarroll.fitnesstrainer

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalNavigationDrawer
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.timer.RestTimerService
import com.careycarroll.fitnesstrainer.ui.catalog.CatalogScreen
import com.careycarroll.fitnesstrainer.ui.home.LogHomeScreen
import com.careycarroll.fitnesstrainer.ui.home.LogHomeViewModel
import com.careycarroll.fitnesstrainer.ui.logger.ExerciseSubTab
import com.careycarroll.fitnesstrainer.ui.logger.ExerciseTrackScreen
import com.careycarroll.fitnesstrainer.ui.logger.WorkoutLoggerViewModel
import com.careycarroll.fitnesstrainer.ui.logger.WorkoutOverviewScreen
import com.careycarroll.fitnesstrainer.ui.nav.AppDestination
import com.careycarroll.fitnesstrainer.ui.nav.AppDrawerContent
import androidx.compose.foundation.isSystemInDarkTheme
import com.careycarroll.fitnesstrainer.ui.planner.PlannerScreen
import com.careycarroll.fitnesstrainer.ui.planner.PlannerViewModel
import com.careycarroll.fitnesstrainer.ui.secondary.MealsScreen
import com.careycarroll.fitnesstrainer.ui.secondary.SecondaryViewModel
import com.careycarroll.fitnesstrainer.ui.secondary.SettingsScreen
import com.careycarroll.fitnesstrainer.ui.secondary.SettingsSection
import com.careycarroll.fitnesstrainer.ui.secondary.TrendsScreen
import com.careycarroll.fitnesstrainer.ui.theme.AppColors
import com.careycarroll.fitnesstrainer.ui.theme.FitnessTrainerTheme
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    private val notifPermLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { /* optional notification permission */ }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            notifPermLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
        setContent {
            FitnessTrainerTheme {
                FitnessTrainerApp()
            }
        }
    }
}

@Composable
fun FitnessTrainerApp(
    homeVm: LogHomeViewModel = viewModel(),
    loggerVm: WorkoutLoggerViewModel = viewModel(),
    plannerVm: PlannerViewModel = viewModel(),
    secondaryVm: SecondaryViewModel = viewModel()
) {
    val context = LocalContext.current
    val themeMode by secondaryVm.themeMode.collectAsStateWithLifecycle()
    val uiScale by secondaryVm.uiScale.collectAsStateWithLifecycle()
    val useDarkTheme = when (themeMode) {
        "dark" -> true
        "light" -> false
        else -> isSystemInDarkTheme()
    }
    val curDensity = LocalDensity.current
    val scaledDensity = Density(curDensity.density, fontScale = curDensity.fontScale * (uiScale / 100f))

    CompositionLocalProvider(LocalDensity provides scaledDensity) {
        FitnessTrainerTheme(darkTheme = useDarkTheme) {
            FitnessTrainerAppContent(homeVm, loggerVm, plannerVm, secondaryVm, context)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun FitnessTrainerAppContent(
    homeVm: LogHomeViewModel,
    loggerVm: WorkoutLoggerViewModel,
    plannerVm: PlannerViewModel,
    secondaryVm: SecondaryViewModel,
    context: android.content.Context
) {
    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()
    var currentDest by remember { mutableStateOf(AppDestination.LOG_HOME) }
    val settingsSection by secondaryVm.settingsSection.collectAsStateWithLifecycle()

    val exportLauncher = androidx.activity.compose.rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) {
            scope.launch {
                val payload = secondaryVm.buildBackupJson()
                context.contentResolver.openOutputStream(uri)?.bufferedWriter()?.use { it.write(payload) }
                secondaryVm.setBackupStatus("Backup exported.")
            }
        }
    }
    val importLauncher = androidx.activity.compose.rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            val raw = context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
            if (raw != null) secondaryVm.importBackupJson(raw)
        }
    }
    val exportDbLauncher = androidx.activity.compose.rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/octet-stream")
    ) { uri ->
        if (uri != null) secondaryVm.exportSqliteDb(uri)
    }
    val importDbLauncher = androidx.activity.compose.rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) secondaryVm.importSqliteDb(uri)
    }

    val activeSessionId by loggerVm.sessionId.collectAsStateWithLifecycle()
    val session by loggerVm.session.collectAsStateWithLifecycle()
    val blocks by loggerVm.blocks.collectAsStateWithLifecycle()
    val sets by loggerVm.sets.collectAsStateWithLifecycle()
    val exerciseMap by loggerVm.exerciseMap.collectAsStateWithLifecycle()
    val activeExercise by loggerVm.activeExercise.collectAsStateWithLifecycle()
    val subTab by loggerVm.subTab.collectAsStateWithLifecycle()
    val restState by RestTimerService.state.collectAsStateWithLifecycle()

    var timerDrawerOpen by remember { mutableStateOf(false) }
    var showMoreModal by remember { mutableStateOf(false) }

    val activeGroupColor = remember(activeExercise, blocks, sets) {
        val ae = activeExercise ?: return@remember null
        var ssIdx = 0
        for (b in blocks) {
            val exCount = sets.filter { it.blockId == b.id }.map { it.exerciseId }.distinct().size
            val grouped = WorkoutLogic.isGroupedBlockType(b.blockType) && exCount > 1
            if (b.id == ae.blockId) {
                return@remember if (grouped) AppColors.GroupPaletteDark[ssIdx % AppColors.GroupPaletteDark.size] else null
            }
            if (grouped) ssIdx++
        }
        null
    }

    val topTitle = when {
        activeSessionId != null && activeExercise != null ->
            exerciseMap[activeExercise!!.exerciseId]?.name ?: activeExercise!!.exerciseId
        activeSessionId != null -> session?.title ?: "Active Workout"
        currentDest == AppDestination.SETTINGS && settingsSection == SettingsSection.APP_SETTINGS -> "App Settings"
        else -> currentDest.title
    }

    val inExerciseLog = activeSessionId != null && activeExercise != null
    val edgeThresholdPx = with(LocalDensity.current) { 48.dp.toPx() }
    val openThresholdPx = with(LocalDensity.current) { 64.dp.toPx() }
    var dragStartX by remember { mutableFloatStateOf(-1f) }
    var dragTotalX by remember { mutableFloatStateOf(0f) }

    BackHandler(
        enabled = drawerState.isOpen ||
            activeExercise != null ||
            activeSessionId != null ||
            currentDest != AppDestination.LOG_HOME
    ) {
        when {
            drawerState.isOpen -> scope.launch { drawerState.close() }
            activeExercise != null -> loggerVm.backToOverview()
            activeSessionId != null -> loggerVm.closeSession()
            currentDest == AppDestination.SETTINGS && settingsSection == SettingsSection.APP_SETTINGS ->
                secondaryVm.setSettingsSection(SettingsSection.GYM)
            else -> currentDest = AppDestination.LOG_HOME
        }
    }

    ModalNavigationDrawer(
        drawerState = drawerState,
        gesturesEnabled = drawerState.isOpen,
        drawerContent = {
            AppDrawerContent(
                current = currentDest,
                inWorkout = activeSessionId != null,
                inExercise = activeExercise != null,
                settingsSection = settingsSection,
                blocks = blocks,
                sets = sets,
                exerciseMap = exerciseMap,
                activeExercise = activeExercise,
                onSelectDestination = { dest ->
                    loggerVm.closeSession()
                    if (dest == AppDestination.SETTINGS && settingsSection == SettingsSection.APP_SETTINGS) {
                        secondaryVm.setSettingsSection(SettingsSection.GYM)
                    }
                    currentDest = dest
                    scope.launch { drawerState.close() }
                },
                onSelectSettingsSection = { sec ->
                    secondaryVm.setSettingsSection(sec)
                    scope.launch { drawerState.close() }
                },
                onSelectExercise = { bId, eId ->
                    loggerVm.selectExercise(bId, eId)
                    scope.launch { drawerState.close() }
                },
                onBackToWorkout = {
                    loggerVm.backToOverview()
                    scope.launch { drawerState.close() }
                },
                onGoHome = {
                    loggerVm.closeSession()
                    currentDest = AppDestination.LOG_HOME
                    scope.launch { drawerState.close() }
                }
            )
        }
    ) {
        Scaffold(
            topBar = {
                if (!inExerciseLog) {
                    Column {
                        TopAppBar(
                        title = {
                            Text(
                                text = topTitle,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        },
                        navigationIcon = {
                            IconButton(onClick = { scope.launch { drawerState.open() } }) {
                                Icon(Icons.Default.Menu, contentDescription = "Open menu")
                            }
                        },
                        actions = {
                            if (activeSessionId != null && activeExercise != null) {
                                if (timerDrawerOpen || restState.active) {
                                    Surface(
                                        color = MaterialTheme.colorScheme.surfaceVariant,
                                        shape = RoundedCornerShape(16.dp),
                                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                                    ) {
                                        Row(
                                            verticalAlignment = Alignment.CenterVertically,
                                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp)
                                        ) {
                                            Text(
                                                text = if (restState.active) WorkoutLogic.formatClock(restState.remainingSec) else "Rest 60s",
                                                style = MaterialTheme.typography.labelMedium,
                                                fontWeight = FontWeight.Bold
                                            )
                                            if (restState.active) {
                                                TextButton(
                                                    onClick = { RestTimerService.adjust(context, 15) },
                                                    contentPadding = PaddingValues(horizontal = 4.dp)
                                                ) { Text("+15s") }
                                                TextButton(
                                                    onClick = { RestTimerService.skip(context) },
                                                    contentPadding = PaddingValues(horizontal = 4.dp)
                                                ) { Text("Skip") }
                                            } else {
                                                TextButton(
                                                    onClick = { RestTimerService.start(context, 60, "Rest") },
                                                    contentPadding = PaddingValues(horizontal = 4.dp)
                                                ) { Text("▶") }
                                            }
                                        }
                                    }
                                }
                                IconButton(onClick = { timerDrawerOpen = !timerDrawerOpen }) {
                                    Text("⏱️")
                                }
                                IconButton(
                                    onClick = {
                                        val next = if (subTab == ExerciseSubTab.HISTORY) ExerciseSubTab.TRACK else ExerciseSubTab.HISTORY
                                        loggerVm.setSubTab(next)
                                    }
                                ) {
                                    Text("📈")
                                }
                                IconButton(onClick = { showMoreModal = true }) {
                                    Text("⋮", fontWeight = FontWeight.Bold)
                                }
                            } else if (activeSessionId != null) {
                                OutlinedButton(
                                    onClick = { loggerVm.closeSession() },
                                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                                    modifier = Modifier.padding(end = 8.dp)
                                ) {
                                    Text("← Log")
                                }
                            } else {
                                IconButton(
                                    onClick = {
                                        secondaryVm.setSettingsSection(SettingsSection.APP_SETTINGS)
                                        currentDest = AppDestination.SETTINGS
                                    }
                                ) {
                                    Icon(Icons.Default.Settings, contentDescription = "App Settings")
                                }
                            }
                        },
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = activeGroupColor?.copy(alpha = 0.14f) ?: MaterialTheme.colorScheme.surface
                        )
                    )
                    }
                }
            }
        ) { innerPadding ->
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .pointerInput(drawerState.isOpen) {
                        detectHorizontalDragGestures(
                            onDragStart = { offset ->
                                dragStartX = offset.x
                                dragTotalX = 0f
                            },
                            onDragEnd = {
                                dragStartX = -1f
                                dragTotalX = 0f
                            },
                            onDragCancel = {
                                dragStartX = -1f
                                dragTotalX = 0f
                            },
                            onHorizontalDrag = { _, dragAmount ->
                                if (!drawerState.isOpen && dragStartX > edgeThresholdPx) {
                                    dragTotalX += dragAmount
                                    if (dragTotalX > openThresholdPx) {
                                        dragStartX = -1f
                                        dragTotalX = 0f
                                        scope.launch { drawerState.open() }
                                    }
                                }
                            }
                        )
                    }
            ) {
            when {
                inExerciseLog -> ExerciseTrackScreen(
                    vm = loggerVm,
                    restState = restState,
                    timerDrawerOpen = timerDrawerOpen,
                    onToggleTimerDrawer = { timerDrawerOpen = !timerDrawerOpen },
                    onOpenMoreModal = { showMoreModal = true },
                    showMoreModal = showMoreModal,
                    onDismissMoreModal = { showMoreModal = false },
                    modifier = Modifier.padding(innerPadding)
                )
                activeSessionId != null -> WorkoutOverviewScreen(
                    vm = loggerVm,
                    modifier = Modifier.padding(innerPadding)
                )
                currentDest == AppDestination.LOG_HOME -> LogHomeScreen(
                    vm = homeVm,
                    onOpenSession = { id -> loggerVm.openSession(id) },
                    onCreateFromTemplate = { tmplId, date, cb ->
                        loggerVm.createSessionFromTemplate(tmplId, date, cb)
                    },
                    onNavigatePlanner = { wod ->
                        currentDest = if (wod) AppDestination.WOD else AppDestination.PLANNER
                    },
                    modifier = Modifier.padding(innerPadding)
                )
                currentDest == AppDestination.PLANNER -> PlannerScreen(
                    vm = plannerVm,
                    showWodMode = false,
                    onOpenSession = { id -> loggerVm.openSession(id) },
                    modifier = Modifier.padding(innerPadding)
                )
                currentDest == AppDestination.WOD -> PlannerScreen(
                    vm = plannerVm,
                    showWodMode = true,
                    onOpenSession = { id -> loggerVm.openSession(id) },
                    modifier = Modifier.padding(innerPadding)
                )
                currentDest == AppDestination.TRENDS -> TrendsScreen(
                    vm = secondaryVm,
                    modifier = Modifier.padding(innerPadding)
                )
                currentDest == AppDestination.MEALS -> MealsScreen(
                    vm = secondaryVm,
                    modifier = Modifier.padding(innerPadding)
                )
                currentDest == AppDestination.CATALOG -> CatalogScreen(
                    homeVm = homeVm,
                    secondaryVm = secondaryVm,
                    modifier = Modifier.padding(innerPadding)
                )
                else -> SettingsScreen(
                    vm = secondaryVm,
                    onExportDb = { exportDbLauncher.launch("fitness-trainer-backup.db") },
                    onImportDb = { importDbLauncher.launch(arrayOf("*/*")) },
                    onExportBackup = { exportLauncher.launch("fitness-trainer-backup.json") },
                    onImportBackup = { importLauncher.launch(arrayOf("application/json")) },
                    modifier = Modifier.padding(innerPadding)
                )
            }
            }
        }
    }
}
