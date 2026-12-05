package com.careycarroll.fitnesstrainer.ui.home

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.AssistChip
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.WorkoutSessionEntity
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneOffset
import java.time.format.TextStyle
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LogHomeScreen(
    vm: LogHomeViewModel,
    onOpenSession: (String) -> Unit,
    onCreateFromTemplate: (String, String, (String) -> Unit) -> Unit,
    onNavigatePlanner: (Boolean) -> Unit = {},
    modifier: Modifier = Modifier
) {
    val inProgress by vm.inProgressSession.collectAsStateWithLifecycle()
    val currentMonth by vm.currentMonth.collectAsStateWithLifecycle()
    val selectedDate by vm.selectedDate.collectAsStateWithLifecycle()
    val viewMode by vm.viewMode.collectAsStateWithLifecycle()
    val monthSessions by vm.monthSessions.collectAsStateWithLifecycle()
    val recentSessions by vm.recentSessions.collectAsStateWithLifecycle()
    val templates by vm.templates.collectAsStateWithLifecycle()

    var showAddSheet by remember { mutableStateOf(false) }
    var showTemplatePicker by remember { mutableStateOf(false) }
    var showDatePicker by remember { mutableStateOf(false) }
    var rescheduleTarget by remember { mutableStateOf<WorkoutSessionEntity?>(null) }
    var showClearPlannedConfirm by remember { mutableStateOf(false) }
    val plannedSessions = remember(monthSessions, recentSessions) {
        (monthSessions + recentSessions).distinctBy { it.id }.filter { it.status == "planned" }
    }
    val hasPlannedWorkouts = plannedSessions.isNotEmpty()
    val plannedByProgram = remember(plannedSessions) {
        plannedSessions.mapNotNull { s -> s.planId?.let { it to s } }
            .groupBy({ it.first }, { it.second })
    }

    val sessionsByDate = remember(monthSessions) {
        monthSessions.groupBy { it.date }
    }
    val selectedDaySessions = sessionsByDate[selectedDate.toString()].orEmpty()

    Box(modifier = modifier.fillMaxSize()) {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
        if (inProgress != null) {
            item(key = "resume_banner") {
                val active = inProgress!!
                Card(
                    colors = CardDefaults.cardColors(
                        containerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)
                    ),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.5f)),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "In Progress · ${active.title}",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Text(
                                text = active.date,
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        Button(onClick = { onOpenSession(active.id) }) {
                            Icon(Icons.Default.PlayArrow, contentDescription = null, modifier = Modifier.size(16.dp))
                            Text(" Resume")
                        }
                    }
                }
            }
        }

        if (viewMode == LogViewMode.CALENDAR) {
            item(key = "toolbar") {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Surface(
                        color = MaterialTheme.colorScheme.surface,
                        shape = RoundedCornerShape(12.dp),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                        modifier = Modifier
                            .weight(1f)
                            .clickable { showDatePicker = true }
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Default.DateRange,
                                contentDescription = "Pick date",
                                tint = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.size(18.dp)
                            )
                            Text(
                                text = "${currentMonth.month.getDisplayName(TextStyle.FULL, Locale.getDefault())} ${currentMonth.year}",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.weight(1f)
                            )
                            Text(
                                text = selectedDate.toString(),
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                    OutlinedButton(onClick = vm::goToday) {
                        Text("Today")
                    }
                }
            }
        }

        if (viewMode == LogViewMode.CALENDAR) {
            item(key = "calendar_grid") {
                CalendarMonthCard(
                    month = currentMonth,
                    selectedDate = selectedDate,
                    sessionsByDate = sessionsByDate,
                    onSelectDate = vm::selectDate,
                    onPrevMonth = vm::prevMonth,
                    onNextMonth = vm::nextMonth
                )
            }

            item(key = "day_header") {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = selectedDate.toString(),
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                        if (hasPlannedWorkouts) {
                            TextButton(onClick = { showClearPlannedConfirm = true }) {
                                Text("Clear Planned", color = MaterialTheme.colorScheme.error)
                            }
                        }
                        TextButton(onClick = { showAddSheet = true }) {
                            Text("+ Add for Day")
                        }
                    }
                }
            }

            if (selectedDaySessions.isEmpty()) {
                item(key = "empty_day") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Text(
                            text = "No workouts logged for $selectedDate.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(16.dp)
                        )
                    }
                }
            } else {
                items(selectedDaySessions, key = { it.id }) { sess ->
                    SessionCard(
                        session = sess,
                        onOpen = { onOpenSession(sess.id) },
                        onReschedule = { rescheduleTarget = sess },
                        onDelete = { vm.deleteSession(sess.id) }
                    )
                }
            }
        } else {
            if (recentSessions.isEmpty()) {
                item(key = "empty_list") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                    ) {
                        Text(
                            text = "No workouts yet. Tap + Workout to log your first session.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(16.dp)
                        )
                    }
                }
            } else {
                items(recentSessions, key = { it.id }) { sess ->
                    SessionCard(
                        session = sess,
                        onOpen = { onOpenSession(sess.id) },
                        onReschedule = { rescheduleTarget = sess },
                        onDelete = { vm.deleteSession(sess.id) }
                    )
                }
            }
        }

        item { Spacer(modifier = Modifier.height(76.dp)) }
        }

        FloatingActionButton(
            onClick = { showAddSheet = true },
            containerColor = MaterialTheme.colorScheme.primary,
            contentColor = MaterialTheme.colorScheme.onPrimary,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(16.dp)
        ) {
            Icon(Icons.Default.Add, contentDescription = "Add Workout")
        }
    }

    if (showDatePicker) {
        val initMillis = remember(selectedDate) {
            selectedDate.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
        }
        val datePickerState = rememberDatePickerState(initialSelectedDateMillis = initMillis)
        DatePickerDialog(
            onDismissRequest = { showDatePicker = false },
            confirmButton = {
                TextButton(
                    onClick = {
                        datePickerState.selectedDateMillis?.let { ms ->
                            val picked = Instant.ofEpochMilli(ms).atZone(ZoneOffset.UTC).toLocalDate()
                            vm.selectDate(picked)
                        }
                        showDatePicker = false
                    }
                ) { Text("OK") }
            },
            dismissButton = {
                TextButton(onClick = { showDatePicker = false }) { Text("Cancel") }
            }
        ) {
            DatePicker(state = datePickerState)
        }
    }

    if (showClearPlannedConfirm) {
        if (plannedByProgram.isEmpty()) {
            AlertDialog(
                onDismissRequest = { showClearPlannedConfirm = false },
                title = { Text("Clear Planned Workouts?") },
                text = { Text("This removes all scheduled (unstarted) planned workouts from your calendar. Completed and in-progress workouts are kept.") },
                confirmButton = {
                    TextButton(
                        onClick = {
                            vm.clearPlannedSessions()
                            showClearPlannedConfirm = false
                        }
                    ) { Text("Clear All", color = MaterialTheme.colorScheme.error) }
                },
                dismissButton = {
                    TextButton(onClick = { showClearPlannedConfirm = false }) { Text("Cancel") }
                }
            )
        } else {
            ModalBottomSheet(onDismissRequest = { showClearPlannedConfirm = false }) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 18.dp)
                        .padding(bottom = 28.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Text("Clear Planned Workouts", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text(
                        "Remove a specific scheduled program or clear all unstarted planned workouts. Completed and in-progress workouts are kept.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    plannedByProgram.forEach { (pid, list) ->
                        val parts = pid.split("|")
                        val progName = parts.getOrNull(1)?.takeIf { it.isNotBlank() } ?: pid
                        val startStr = parts.getOrNull(2)?.let { " · starts $it" } ?: ""
                        Card(
                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 10.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                    Text(progName, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                    Text(
                                        "${list.size} planned workouts$startStr",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                OutlinedButton(
                                    onClick = {
                                        vm.clearPlannedByPlan(pid)
                                        if (plannedByProgram.size <= 1 && plannedSessions.size == list.size) {
                                            showClearPlannedConfirm = false
                                        }
                                    }
                                ) {
                                    Text("Remove", color = MaterialTheme.colorScheme.error)
                                }
                            }
                        }
                    }
                    OutlinedButton(
                        onClick = {
                            vm.clearPlannedSessions()
                            showClearPlannedConfirm = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text("Clear All Planned (${plannedSessions.size})", color = MaterialTheme.colorScheme.error)
                    }
                }
            }
        }
    }

    if (rescheduleTarget != null) {
        val target = rescheduleTarget!!
        val initialDate = remember(target.id, target.date) {
            runCatching { LocalDate.parse(target.date) }.getOrElse { LocalDate.now() }
        }
        val initMillis = remember(initialDate) {
            initialDate.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
        }
        val reschedulePickerState = rememberDatePickerState(initialSelectedDateMillis = initMillis)
        DatePickerDialog(
            onDismissRequest = { rescheduleTarget = null },
            confirmButton = {
                TextButton(
                    onClick = {
                        reschedulePickerState.selectedDateMillis?.let { ms ->
                            val picked = Instant.ofEpochMilli(ms).atZone(ZoneOffset.UTC).toLocalDate()
                            vm.rescheduleSession(target.id, picked)
                        }
                        rescheduleTarget = null
                    }
                ) { Text("Reschedule") }
            },
            dismissButton = {
                TextButton(onClick = { rescheduleTarget = null }) { Text("Cancel") }
            }
        ) {
            DatePicker(state = reschedulePickerState)
        }
    }

    if (showAddSheet) {
        ModalBottomSheet(onDismissRequest = { showAddSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text(
                    text = "Add Workout · $selectedDate",
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold
                )
                Button(
                    onClick = {
                        showAddSheet = false
                        vm.createFreestyleWorkout(selectedDate, onOpenSession)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("⚡ Quick Freestyle Workout")
                }
                OutlinedButton(
                    onClick = {
                        showAddSheet = false
                        showTemplatePicker = true
                    },
                    enabled = templates.isNotEmpty(),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(
                        if (templates.isEmpty()) "📋 Saved Templates (None yet)"
                        else "📋 From Saved Template (${templates.size})"
                    )
                }
                OutlinedButton(
                    onClick = {
                        showAddSheet = false
                        onNavigatePlanner(true)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("⏱️ Daily HIIT & WODs")
                }
                OutlinedButton(
                    onClick = {
                        showAddSheet = false
                        onNavigatePlanner(false)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("🏋️ Program Builder")
                }
                Spacer(modifier = Modifier.height(16.dp))
            }
        }
    }

    if (showTemplatePicker) {
        ModalBottomSheet(onDismissRequest = { showTemplatePicker = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    TextButton(
                        onClick = {
                            showTemplatePicker = false
                            showAddSheet = true
                        }
                    ) { Text("← Back") }
                    Text("📋 Saved Templates", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { showTemplatePicker = false }) { Text("Done") }
                }
                templates.forEach { tmpl ->
                    OutlinedButton(
                        onClick = {
                            showTemplatePicker = false
                            onCreateFromTemplate(tmpl.id, selectedDate.toString(), onOpenSession)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier.padding(vertical = 2.dp)
                        ) {
                            Text(tmpl.name, fontWeight = FontWeight.SemiBold)
                            Text(
                                tmpl.category,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CalendarMonthCard(
    month: YearMonth,
    selectedDate: LocalDate,
    sessionsByDate: Map<String, List<WorkoutSessionEntity>>,
    onSelectDate: (LocalDate) -> Unit,
    onPrevMonth: () -> Unit,
    onNextMonth: () -> Unit
) {
    val today = LocalDate.now()
    val firstDay = month.atDay(1)
    val startOffset = firstDay.dayOfWeek.value % 7 // Sunday = 0
    val daysInMonth = month.lengthOfMonth()
    val totalCells = ((startOffset + daysInMonth + 6) / 7) * 7
    val swipeThresholdPx = with(LocalDensity.current) { 48.dp.toPx() }
    var dragTotal by remember(month) { mutableFloatStateOf(0f) }

    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier.pointerInput(month) {
            detectHorizontalDragGestures(
                onDragStart = { dragTotal = 0f },
                onDragEnd = {
                    if (dragTotal <= -swipeThresholdPx) {
                        onNextMonth()
                    } else if (dragTotal >= swipeThresholdPx) {
                        onPrevMonth()
                    }
                    dragTotal = 0f
                },
                onDragCancel = { dragTotal = 0f },
                onHorizontalDrag = { change, dragAmount ->
                    change.consume()
                    dragTotal += dragAmount
                }
            )
        }
    ) {
        Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(modifier = Modifier.fillMaxWidth()) {
                listOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat").forEach { d ->
                    Text(
                        text = d,
                        modifier = Modifier.weight(1f),
                        textAlign = TextAlign.Center,
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
            for (rowStart in 0 until totalCells step 7) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    for (col in 0..6) {
                        val cellIdx = rowStart + col
                        val dayNum = cellIdx - startOffset + 1
                        if (dayNum < 1 || dayNum > daysInMonth) {
                            Spacer(modifier = Modifier.weight(1f).aspectRatio(1f))
                        } else {
                            val date = month.atDay(dayNum)
                            val count = sessionsByDate[date.toString()]?.size ?: 0
                            val isSelected = date == selectedDate
                            val isToday = date == today
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .aspectRatio(1f)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(
                                        when {
                                            isSelected -> MaterialTheme.colorScheme.primary.copy(alpha = 0.22f)
                                            else -> MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.55f)
                                        }
                                    )
                                    .border(
                                        width = if (isSelected || isToday) 1.5.dp else 0.5.dp,
                                        color = when {
                                            isSelected -> MaterialTheme.colorScheme.primary
                                            isToday -> MaterialTheme.colorScheme.primary.copy(alpha = 0.6f)
                                            else -> MaterialTheme.colorScheme.outline
                                        },
                                        shape = RoundedCornerShape(8.dp)
                                    )
                                    .clickable { onSelectDate(date) },
                                contentAlignment = Alignment.Center
                            ) {
                                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                    Text(
                                        text = dayNum.toString(),
                                        style = MaterialTheme.typography.bodySmall,
                                        fontWeight = if (isToday || isSelected) FontWeight.Bold else FontWeight.Normal
                                    )
                                    if (count > 0) {
                                        Box(
                                            modifier = Modifier
                                                .size(6.dp)
                                                .clip(CircleShape)
                                                .background(MaterialTheme.colorScheme.primary)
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
}

@Composable
private fun SessionCard(
    session: WorkoutSessionEntity,
    onOpen: () -> Unit,
    onReschedule: () -> Unit,
    onDelete: () -> Unit
) {
    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onOpen)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    text = session.title,
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.Bold
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = session.date,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Surface(
                        color = MaterialTheme.colorScheme.surfaceVariant,
                        shape = RoundedCornerShape(6.dp)
                    ) {
                        Text(
                            text = session.status,
                            style = MaterialTheme.typography.labelSmall,
                            modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                        )
                    }
                }
            }
            if (session.status != "completed") {
                TextButton(onClick = onReschedule) {
                    Text("Reschedule")
                }
            }
            IconButton(onClick = onDelete) {
                Icon(
                    Icons.Default.Delete,
                    contentDescription = "Delete workout",
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}
