package com.careycarroll.fitnesstrainer

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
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
import com.careycarroll.fitnesstrainer.ui.home.LogViewMode
import com.careycarroll.fitnesstrainer.ui.logger.ExerciseSubTab
import com.careycarroll.fitnesstrainer.ui.logger.ExerciseTrackScreen
import com.careycarroll.fitnesstrainer.ui.logger.WorkoutLoggerViewModel
import com.careycarroll.fitnesstrainer.ui.logger.WorkoutOverviewScreen
import com.careycarroll.fitnesstrainer.ui.nav.AppDestination
import androidx.compose.foundation.isSystemInDarkTheme
import com.careycarroll.fitnesstrainer.ui.planner.PlannerScreen
import com.careycarroll.fitnesstrainer.ui.planner.PlannerViewModel
import com.careycarroll.fitnesstrainer.ui.planner.ProgramsLibraryScreen
import com.careycarroll.fitnesstrainer.ui.secondary.MealsScreen
import com.careycarroll.fitnesstrainer.ui.secondary.SecondaryViewModel
import com.careycarroll.fitnesstrainer.ui.secondary.SettingsScreen
import com.careycarroll.fitnesstrainer.ui.secondary.SettingsSection
import com.careycarroll.fitnesstrainer.ui.secondary.TemplatesScreen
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
    val themeColor by secondaryVm.themeColor.collectAsStateWithLifecycle()
    val accentColor by secondaryVm.accentColor.collectAsStateWithLifecycle()
    val customAccentHex by secondaryVm.customAccentHex.collectAsStateWithLifecycle()
    val uiScale by secondaryVm.uiScale.collectAsStateWithLifecycle()
    val useDarkTheme = when (themeMode) {
        "dark" -> true
        "light" -> false
        else -> isSystemInDarkTheme()
    }
    val curDensity = LocalDensity.current
    val scaledDensity = Density(curDensity.density, fontScale = curDensity.fontScale * (uiScale / 100f))

    CompositionLocalProvider(LocalDensity provides scaledDensity) {
        FitnessTrainerTheme(
            darkTheme = useDarkTheme,
            colorTheme = themeColor,
            accentColor = accentColor,
            customAccentHex = customAccentHex
        ) {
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
    val scope = rememberCoroutineScope()
    var currentDest by remember { mutableStateOf(AppDestination.LOG_HOME) }
    var planMenuExpanded by remember { mutableStateOf(false) }
    var showMoreNavSheet by remember { mutableStateOf(false) }
    var showRenameWorkoutSheet by remember { mutableStateOf(false) }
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
    val autoBackupFolderLauncher = androidx.activity.compose.rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocumentTree()
    ) { uri ->
        if (uri != null) secondaryVm.setAutoBackupFolder(uri)
    }

    val activeSessionId by loggerVm.sessionId.collectAsStateWithLifecycle()
    val session by loggerVm.session.collectAsStateWithLifecycle()
    val blocks by loggerVm.blocks.collectAsStateWithLifecycle()
    val sets by loggerVm.sets.collectAsStateWithLifecycle()
    val exerciseMap by loggerVm.exerciseMap.collectAsStateWithLifecycle()
    val activeExercise by loggerVm.activeExercise.collectAsStateWithLifecycle()
    val editOrder by loggerVm.editOrder.collectAsStateWithLifecycle()
    val subTab by loggerVm.subTab.collectAsStateWithLifecycle()
    val restState by RestTimerService.state.collectAsStateWithLifecycle()
    val logViewMode by homeVm.viewMode.collectAsStateWithLifecycle()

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
    val hideTopBar = inExerciseLog ||
        currentDest == AppDestination.SETTINGS ||
        currentDest == AppDestination.PLANNER ||
        currentDest == AppDestination.WOD

    BackHandler(
        enabled = showMoreNavSheet ||
            activeExercise != null ||
            activeSessionId != null ||
            currentDest != AppDestination.LOG_HOME
    ) {
        when {
            showMoreNavSheet -> showMoreNavSheet = false
            activeExercise != null -> loggerVm.backToOverview()
            activeSessionId != null -> loggerVm.closeSession()
            else -> currentDest = AppDestination.LOG_HOME
        }
    }

    Scaffold(
        topBar = {
            if (!hideTopBar) {
                Surface(
                    color = activeGroupColor?.copy(alpha = 0.14f) ?: MaterialTheme.colorScheme.surface,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .statusBarsPadding()
                            .height(44.dp)
                            .padding(horizontal = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = topTitle,
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier
                                .weight(1f)
                                .padding(horizontal = 6.dp)
                        )
                        if (activeSessionId != null) {
                            if (editOrder) {
                                IconButton(
                                    onClick = { showRenameWorkoutSheet = true },
                                    modifier = Modifier.size(36.dp)
                                ) {
                                    Icon(Icons.Default.Edit, contentDescription = "Rename workout")
                                }
                            }
                        } else if (currentDest == AppDestination.LOG_HOME) {
                            val nextMode = if (logViewMode == LogViewMode.CALENDAR) LogViewMode.LIST else LogViewMode.CALENDAR
                            IconButton(
                                onClick = { homeVm.setViewMode(nextMode) },
                                modifier = Modifier.size(36.dp)
                            ) {
                                Icon(
                                    imageVector = if (logViewMode == LogViewMode.CALENDAR) {
                                        Icons.AutoMirrored.Filled.List
                                    } else {
                                        Icons.Default.DateRange
                                    },
                                    contentDescription = if (logViewMode == LogViewMode.CALENDAR) {
                                        "Switch to List view"
                                    } else {
                                        "Switch to Calendar view"
                                    }
                                )
                            }
                        }
                    }
                }
            }
        },
        bottomBar = {
            if (activeSessionId == null) {
                val isMoreDest = currentDest == AppDestination.SETTINGS ||
                    currentDest == AppDestination.TEMPLATES ||
                    currentDest == AppDestination.MEALS
                val isPlanDest = currentDest == AppDestination.PLANNER ||
                    currentDest == AppDestination.PROGRAMS ||
                    currentDest == AppDestination.WOD
                NavigationBar {
                    NavigationBarItem(
                        selected = currentDest == AppDestination.TRENDS,
                        onClick = {
                            planMenuExpanded = false
                            currentDest = AppDestination.TRENDS
                        },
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
                        selected = currentDest == AppDestination.LOG_HOME,
                        onClick = {
                            planMenuExpanded = false
                            currentDest = AppDestination.LOG_HOME
                        },
                        icon = { Icon(Icons.Default.DateRange, contentDescription = "Log") },
                        label = { Text("Log") }
                    )
                    NavigationBarItem(
                        selected = currentDest == AppDestination.CATALOG,
                        onClick = {
                            planMenuExpanded = false
                            currentDest = AppDestination.CATALOG
                        },
                        icon = { Icon(Icons.Default.Search, contentDescription = "Catalog") },
                        label = { Text("Catalog") }
                    )
                    NavigationBarItem(
                        selected = isMoreDest,
                        onClick = {
                            planMenuExpanded = false
                            showMoreNavSheet = true
                        },
                        icon = { Icon(Icons.Default.Menu, contentDescription = "More") },
                        label = { Text("More") }
                    )
                }
            }
        }
    ) { innerPadding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = if (!hideTopBar) 8.dp else 0.dp)
                .imePadding()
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
                currentDest == AppDestination.PROGRAMS -> ProgramsLibraryScreen(
                    vm = plannerVm,
                    onOpenedProgram = { currentDest = AppDestination.PLANNER },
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
                currentDest == AppDestination.TEMPLATES -> TemplatesScreen(
                    vm = secondaryVm,
                    onStartTemplate = { tmplId ->
                        loggerVm.createSessionFromTemplate(tmplId, java.time.LocalDate.now().toString()) { id ->
                            loggerVm.openSession(id)
                        }
                    },
                    onEditExercises = { tmplId ->
                        loggerVm.openTemplateForEditing(tmplId)
                    },
                    modifier = Modifier.padding(innerPadding)
                )
                else -> SettingsScreen(
                    vm = secondaryVm,
                    onExportDb = { exportDbLauncher.launch("fitness-trainer-backup-${java.time.LocalDate.now()}.db") },
                    onImportDb = { importDbLauncher.launch(arrayOf("*/*")) },
                    onPickAutoBackupFolder = { autoBackupFolderLauncher.launch(null) },
                    onExportBackup = { exportLauncher.launch("fitness-trainer-backup-${java.time.LocalDate.now()}.json") },
                    onImportBackup = { importLauncher.launch(arrayOf("application/json")) },
                    modifier = Modifier.padding(innerPadding)
                )
            }
            if (planMenuExpanded) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.35f))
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
                    .padding(innerPadding)
                    .padding(start = 52.dp, bottom = 10.dp)
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    listOf(
                        AppDestination.PROGRAMS to "📚 Programs",
                        AppDestination.PLANNER to "🛠️ Planner",
                        AppDestination.WOD to "⚡ WOD"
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
    }

    if (showRenameWorkoutSheet && session != null) {
        var workoutTitle by remember(session!!.id, session!!.title) { mutableStateOf(session!!.title) }
        ModalBottomSheet(onDismissRequest = { showRenameWorkoutSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Rename Workout", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedTextField(
                    value = workoutTitle,
                    onValueChange = { workoutTitle = it },
                    label = { Text("Workout Name") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Button(
                    onClick = {
                        if (workoutTitle.isNotBlank()) {
                            loggerVm.updateSessionTitle(workoutTitle.trim())
                        }
                        showRenameWorkoutSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Name") }
            }
        }
    }

    if (showMoreNavSheet) {
        ModalBottomSheet(onDismissRequest = { showMoreNavSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("More", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                listOf(
                    AppDestination.SETTINGS to "👤 My Profile",
                    AppDestination.CATALOG to "📚 Exercise Catalog",
                    AppDestination.TEMPLATES to "📋 Saved Templates",
                    AppDestination.MEALS to "🥗 Meal Tracker"
                ).forEach { (dest, label) ->
                    OutlinedButton(
                        onClick = {
                            currentDest = dest
                            showMoreNavSheet = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(
                            text = if (currentDest == dest) "$label ✓" else label,
                            fontWeight = if (currentDest == dest) FontWeight.Bold else FontWeight.Medium
                        )
                    }
                }
            }
        }
    }
}
