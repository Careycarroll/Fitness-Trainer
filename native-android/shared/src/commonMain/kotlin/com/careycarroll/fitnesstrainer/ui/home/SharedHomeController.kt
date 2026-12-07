package com.careycarroll.fitnesstrainer.ui.home

import com.careycarroll.fitnesstrainer.data.DataRepository
import com.careycarroll.fitnesstrainer.data.SharedSession
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.nowEpochMillis
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlin.random.Random

enum class SharedLogViewMode { CALENDAR, LIST }

@OptIn(ExperimentalCoroutinesApi::class)
class SharedHomeController(
    private val repo: DataRepository,
    private val scope: CoroutineScope
) {
    private val initToday = todayIsoDate()
    private val initYm = DateHelper.yearMonthOf(initToday)

    private val _currentYearMonth = MutableStateFlow(initYm)
    val currentYearMonth: StateFlow<Pair<Int, Int>> = _currentYearMonth.asStateFlow()

    private val _selectedDate = MutableStateFlow(initToday)
    val selectedDate: StateFlow<String> = _selectedDate.asStateFlow()

    private val _viewMode = MutableStateFlow(SharedLogViewMode.CALENDAR)
    val viewMode: StateFlow<SharedLogViewMode> = _viewMode.asStateFlow()

    val inProgressSession: StateFlow<SharedSession?> =
        repo.observeInProgressSession()
            .stateIn(scope, SharingStarted.WhileSubscribed(5000), null)

    val monthSessions: StateFlow<List<SharedSession>> =
        _currentYearMonth.flatMapLatest { (y, m) ->
            val start = DateHelper.formatDate(y, m, 1)
            val end = DateHelper.formatDate(y, m, DateHelper.daysInMonth(y, m))
            repo.observeSessionsInRange(start, end)
        }.stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    val recentSessions: StateFlow<List<SharedSession>> =
        repo.observeRecentSessions()
            .stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    fun prevMonth() {
        val (y, m) = _currentYearMonth.value
        _currentYearMonth.value = DateHelper.addMonths(y, m, -1)
    }

    fun nextMonth() {
        val (y, m) = _currentYearMonth.value
        _currentYearMonth.value = DateHelper.addMonths(y, m, 1)
    }

    fun goToday() {
        val today = todayIsoDate()
        _currentYearMonth.value = DateHelper.yearMonthOf(today)
        _selectedDate.value = today
    }

    fun selectDate(isoDate: String) {
        _selectedDate.value = isoDate
        _currentYearMonth.value = DateHelper.yearMonthOf(isoDate)
    }

    fun setViewMode(mode: SharedLogViewMode) {
        _viewMode.value = mode
    }

    fun createFreestyleWorkout(isoDate: String, onCreated: (String) -> Unit) {
        scope.launch {
            val id = "sess_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}"
            repo.upsertSession(
                SharedSession(
                    id = id,
                    date = isoDate,
                    title = "Freestyle Workout",
                    source = "custom",
                    status = "planned"
                )
            )
            onCreated(id)
        }
    }

    fun deleteSession(sessionId: String) {
        scope.launch { repo.deleteSession(sessionId) }
    }

    fun rescheduleSession(sessionId: String, newIsoDate: String) {
        scope.launch {
            repo.rescheduleSession(sessionId, newIsoDate)
            selectDate(newIsoDate)
        }
    }

    fun clearPlannedSessions() {
        scope.launch { repo.deleteAllPlannedSessions() }
    }

    fun clearPlannedByPlan(planId: String) {
        scope.launch { repo.deletePlannedSessionsByPlan(planId) }
    }
}
