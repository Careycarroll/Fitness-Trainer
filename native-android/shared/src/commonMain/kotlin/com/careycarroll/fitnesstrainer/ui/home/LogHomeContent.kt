package com.careycarroll.fitnesstrainer.ui.home

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.data.SharedSession
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.todayIsoDate

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LogHomeContent(
    controller: SharedHomeController,
    templateItems: List<Pair<String, String>>,
    onOpenSession: (String) -> Unit,
    onCreateFromTemplate: (templateId: String, date: String, onCreated: (String) -> Unit) -> Unit,
    onNavigatePlanner: (wod: Boolean) -> Unit,
    modifier: Modifier = Modifier
) {
    val inProgress by controller.inProgressSession.collectAsState()
    val currentYm by controller.currentYearMonth.collectAsState()
    val selectedDate by controller.selectedDate.collectAsState()
    val viewMode by controller.viewMode.collectAsState()
    val monthSessions by controller.monthSessions.collectAsState()
    val recentSessions by controller.recentSessions.collectAsState()

    var showAddSheet by remember { mutableStateOf(false) }
    var showTemplatePicker by remember { mutableStateOf(false) }
    var showDatePicker by remember { mutableStateOf(false) }
    var rescheduleTarget by remember { mutableStateOf<SharedSession?>(null) }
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
    val selectedDaySessions = sessionsByDate[selectedDate].orEmpty()

    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val isWideCalendar = maxWidth >= 800.dp && viewMode == SharedLogViewMode.CALENDAR
        if (isWideCalendar) {
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                LazyColumn(
                    modifier = Modifier.weight(1f).fillMaxHeight(),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    if (inProgress != null) {
                        val active = inProgress!!
                        item(key = "in_progress_banner") {
                            Card(
                                colors = CardDefaults.cardColors(
                                    containerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.12f)
                                ),
                                border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary)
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
                                        text = "${DateHelper.monthName(currentYm.second)} ${currentYm.first}",
                                        style = MaterialTheme.typography.titleSmall,
                                        fontWeight = FontWeight.SemiBold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                            AssistChip(onClick = { controller.goToday() }, label = { Text("Today") })
                            FilterChip(
                                selected = false,
                                onClick = { controller.setViewMode(SharedLogViewMode.LIST) },
                                label = { Text("List") }
                            )
                        }
                    }
                    item(key = "calendar_grid") {
                        SharedCalendarMonthCard(
                            year = currentYm.first,
                            month = currentYm.second,
                            selectedDate = selectedDate,
                            sessionsByDate = sessionsByDate,
                            onPrevMonth = controller::prevMonth,
                            onNextMonth = controller::nextMonth,
                            onSelectDate = controller::selectDate
                        )
                    }
                    item { Spacer(modifier = Modifier.height(24.dp)) }
                }

                LazyColumn(
                    modifier = Modifier.weight(1f).fillMaxHeight(),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    item(key = "day_header") {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = selectedDate,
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
                            SharedSessionCard(
                                session = sess,
                                onOpen = { onOpenSession(sess.id) },
                                onReschedule = { rescheduleTarget = sess },
                                onDelete = { controller.deleteSession(sess.id) }
                            )
                        }
                    }
                    item { Spacer(modifier = Modifier.height(76.dp)) }
                }
            }
        } else {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            if (inProgress != null) {
                val active = inProgress!!
                item(key = "in_progress_banner") {
                    Card(
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.12f)
                        ),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary)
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

            if (viewMode == SharedLogViewMode.CALENDAR) {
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
                                    text = "${DateHelper.monthName(currentYm.second)} ${currentYm.first}",
                                    style = MaterialTheme.typography.titleSmall,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }

                        AssistChip(
                            onClick = { controller.goToday() },
                            label = { Text("Today") }
                        )

                        FilterChip(
                            selected = false,
                            onClick = { controller.setViewMode(SharedLogViewMode.LIST) },
                            label = { Text("List") }
                        )
                    }
                }

                item(key = "calendar_grid") {
                    SharedCalendarMonthCard(
                        year = currentYm.first,
                        month = currentYm.second,
                        selectedDate = selectedDate,
                        sessionsByDate = sessionsByDate,
                        onPrevMonth = controller::prevMonth,
                        onNextMonth = controller::nextMonth,
                        onSelectDate = controller::selectDate
                    )
                }

                item(key = "day_header") {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = selectedDate,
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
                        SharedSessionCard(
                            session = sess,
                            onOpen = { onOpenSession(sess.id) },
                            onReschedule = { rescheduleTarget = sess },
                            onDelete = { controller.deleteSession(sess.id) }
                        )
                    }
                }
            } else {
                item(key = "list_toolbar") {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("Recent Workouts", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        FilterChip(
                            selected = true,
                            onClick = { controller.setViewMode(SharedLogViewMode.CALENDAR) },
                            label = { Text("Calendar") }
                        )
                    }
                }
                if (recentSessions.isEmpty()) {
                    item(key = "empty_list") {
                        Card(
                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                        ) {
                            Text(
                                text = "No workouts yet. Tap + to log your first session.",
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.padding(16.dp)
                            )
                        }
                    }
                } else {
                    items(recentSessions, key = { it.id }) { sess ->
                        SharedSessionCard(
                            session = sess,
                            onOpen = { onOpenSession(sess.id) },
                            onReschedule = { rescheduleTarget = sess },
                            onDelete = { controller.deleteSession(sess.id) }
                        )
                    }
                }
            }

            item { Spacer(modifier = Modifier.height(76.dp)) }
        }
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
        SharedDatePickerSheet(
            title = "Jump to Date",
            initialDate = selectedDate,
            confirmLabel = "Go",
            onDismiss = { showDatePicker = false },
            onConfirm = { picked ->
                controller.selectDate(picked)
                showDatePicker = false
            }
        )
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
                            controller.clearPlannedSessions()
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
                                        controller.clearPlannedByPlan(pid)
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
                            controller.clearPlannedSessions()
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

    rescheduleTarget?.let { target ->
        SharedDatePickerSheet(
            title = "Reschedule · ${target.title}",
            initialDate = target.date,
            confirmLabel = "Reschedule",
            onDismiss = { rescheduleTarget = null },
            onConfirm = { picked ->
                controller.rescheduleSession(target.id, picked)
                rescheduleTarget = null
            }
        )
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
                        controller.createFreestyleWorkout(selectedDate, onOpenSession)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("Quick Freestyle Workout")
                }
                OutlinedButton(
                    onClick = {
                        showAddSheet = false
                        showTemplatePicker = true
                    },
                    enabled = templateItems.isNotEmpty(),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(if (templateItems.isEmpty()) "Saved Templates (None yet)" else "From Saved Template (${templateItems.size})")
                }
                OutlinedButton(
                    onClick = {
                        showAddSheet = false
                        onNavigatePlanner(false)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("Open Program Planner")
                }
                OutlinedButton(
                    onClick = {
                        showAddSheet = false
                        onNavigatePlanner(true)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("Daily HIIT & WODs")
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
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Choose Template · $selectedDate", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    items(templateItems, key = { it.first }) { (id, name) ->
                        OutlinedButton(
                            onClick = {
                                showTemplatePicker = false
                                onCreateFromTemplate(id, selectedDate, onOpenSession)
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(name)
                        }
                    }
                }
                Spacer(modifier = Modifier.height(16.dp))
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun SharedDatePickerSheet(
    title: String,
    initialDate: String,
    confirmLabel: String,
    onDismiss: () -> Unit,
    onConfirm: (String) -> Unit
) {
    val initYm = remember(initialDate) {
        runCatching { DateHelper.yearMonthOf(initialDate) }.getOrElse { DateHelper.yearMonthOf(todayIsoDate()) }
    }
    var viewYm by remember { mutableStateOf(initYm) }
    var pickedDate by remember { mutableStateOf(initialDate) }

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
                .padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            SharedCalendarMonthCard(
                year = viewYm.first,
                month = viewYm.second,
                selectedDate = pickedDate,
                sessionsByDate = emptyMap(),
                onPrevMonth = { viewYm = DateHelper.addMonths(viewYm.first, viewYm.second, -1) },
                onNextMonth = { viewYm = DateHelper.addMonths(viewYm.first, viewYm.second, 1) },
                onSelectDate = { pickedDate = it }
            )
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedButton(onClick = onDismiss, modifier = Modifier.weight(1f)) { Text("Cancel") }
                Button(onClick = { onConfirm(pickedDate) }, modifier = Modifier.weight(1f)) { Text(confirmLabel) }
            }
        }
    }
}

@Composable
private fun SharedCalendarMonthCard(
    year: Int,
    month: Int,
    selectedDate: String,
    sessionsByDate: Map<String, List<SharedSession>>,
    onPrevMonth: () -> Unit,
    onNextMonth: () -> Unit,
    onSelectDate: (String) -> Unit
) {
    val today = remember { todayIsoDate() }
    val daysInMonth = DateHelper.daysInMonth(year, month)
    val startOffset = DateHelper.firstDayOffsetSundayZero(year, month)
    val totalCells = ((startOffset + daysInMonth + 6) / 7) * 7

    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                TextButton(onClick = onPrevMonth) { Text("‹ Prev") }
                Text(
                    text = "${DateHelper.monthName(month)} $year",
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold
                )
                TextButton(onClick = onNextMonth) { Text("Next ›") }
            }

            Row(modifier = Modifier.fillMaxWidth()) {
                listOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat").forEach { dow ->
                    Text(
                        text = dow,
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.weight(1f)
                    )
                }
            }

            for (row in 0 until (totalCells / 7)) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    for (col in 0 until 7) {
                        val cellIdx = row * 7 + col
                        val dayNum = cellIdx - startOffset + 1
                        if (dayNum !in 1..daysInMonth) {
                            Spacer(modifier = Modifier.weight(1f).aspectRatio(1f))
                        } else {
                            val cellDate = DateHelper.formatDate(year, month, dayNum)
                            val isSelected = cellDate == selectedDate
                            val isToday = cellDate == today
                            val count = sessionsByDate[cellDate]?.size ?: 0
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .weight(1f)
                                    .aspectRatio(1f)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(
                                        when {
                                            isSelected -> MaterialTheme.colorScheme.primary
                                            count > 0 -> MaterialTheme.colorScheme.surfaceVariant
                                            else -> MaterialTheme.colorScheme.surface
                                        }
                                    )
                                    .then(
                                        if (isToday && !isSelected) {
                                            Modifier.border(1.dp, MaterialTheme.colorScheme.primary, RoundedCornerShape(8.dp))
                                        } else Modifier
                                    )
                                    .clickable { onSelectDate(cellDate) }
                            ) {
                                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                    Text(
                                        text = "$dayNum",
                                        style = MaterialTheme.typography.bodyMedium,
                                        fontWeight = if (isSelected || isToday) FontWeight.Bold else FontWeight.Normal,
                                        color = if (isSelected) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface
                                    )
                                    if (count > 0) {
                                        Box(
                                            modifier = Modifier
                                                .size(5.dp)
                                                .clip(CircleShape)
                                                .background(if (isSelected) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.primary)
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
private fun SharedSessionCard(
    session: SharedSession,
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
