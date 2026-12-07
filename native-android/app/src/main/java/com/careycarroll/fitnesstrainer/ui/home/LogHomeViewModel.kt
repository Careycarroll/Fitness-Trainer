package com.careycarroll.fitnesstrainer.ui.home

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.careycarroll.fitnesstrainer.data.db.AndroidRoomRepository
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutSessionEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutTemplateEntity
import com.careycarroll.fitnesstrainer.data.seed.CatalogSeeder
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth
import java.util.UUID

enum class LogViewMode { CALENDAR, LIST }

@OptIn(ExperimentalCoroutinesApi::class)
class LogHomeViewModel(application: Application) : AndroidViewModel(application) {
    private val db = AppDatabase.getInstance(application)
    private val workoutDao = db.workoutDao()
    private val templateDao = db.templateDao()
    private val exerciseDao = db.exerciseDao()
    val sharedController = SharedHomeController(AndroidRoomRepository(db), viewModelScope)

    private val _currentMonth = MutableStateFlow(YearMonth.now())
    val currentMonth: StateFlow<YearMonth> = _currentMonth.asStateFlow()

    private val _selectedDate = MutableStateFlow(LocalDate.now())
    val selectedDate: StateFlow<LocalDate> = _selectedDate.asStateFlow()

    private val _viewMode = MutableStateFlow(LogViewMode.CALENDAR)
    val viewMode: StateFlow<LogViewMode> = _viewMode.asStateFlow()

    private val _isSeeded = MutableStateFlow(false)
    val isSeeded: StateFlow<Boolean> = _isSeeded.asStateFlow()

    val inProgressSession: StateFlow<WorkoutSessionEntity?> = workoutDao.observeInProgressSession()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), null)

    val monthSessions: StateFlow<List<WorkoutSessionEntity>> = _currentMonth
        .flatMapLatest { ym ->
            val start = ym.atDay(1).toString()
            val end = ym.atEndOfMonth().toString()
            workoutDao.observeSessionsInRange(start, end)
        }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val recentSessions: StateFlow<List<WorkoutSessionEntity>> = workoutDao.observeRecentSessions()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val templates: StateFlow<List<WorkoutTemplateEntity>> = templateDao.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val exercises: StateFlow<List<ExerciseEntity>> = exerciseDao.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    init {
        viewModelScope.launch {
            CatalogSeeder.seedIfNeeded(getApplication(), db)
            _isSeeded.value = true
        }
    }

    fun prevMonth() {
        _currentMonth.value = _currentMonth.value.minusMonths(1)
    }

    fun nextMonth() {
        _currentMonth.value = _currentMonth.value.plusMonths(1)
    }

    fun goToday() {
        val today = LocalDate.now()
        _currentMonth.value = YearMonth.from(today)
        _selectedDate.value = today
    }

    fun selectDate(date: LocalDate) {
        _selectedDate.value = date
        _currentMonth.value = YearMonth.from(date)
    }

    fun setViewMode(mode: LogViewMode) {
        _viewMode.value = mode
        sharedController.setViewMode(
            if (mode == LogViewMode.CALENDAR) SharedLogViewMode.CALENDAR else SharedLogViewMode.LIST
        )
    }

    fun createFreestyleWorkout(date: LocalDate, onCreated: (String) -> Unit) {
        viewModelScope.launch {
            val id = "sess_${UUID.randomUUID()}"
            workoutDao.upsertSession(
                WorkoutSessionEntity(
                    id = id,
                    date = date.toString(),
                    title = "Freestyle Workout",
                    source = "custom",
                    status = "planned"
                )
            )
            onCreated(id)
        }
    }

    fun deleteSession(sessionId: String) {
        viewModelScope.launch {
            workoutDao.deleteSession(sessionId)
        }
    }

    fun rescheduleSession(sessionId: String, newDate: LocalDate) {
        viewModelScope.launch {
            workoutDao.rescheduleSession(sessionId, newDate.toString())
            _selectedDate.value = newDate
            _currentMonth.value = YearMonth.from(newDate)
        }
    }

    fun clearPlannedSessions() {
        viewModelScope.launch {
            workoutDao.deleteAllPlannedSessions()
        }
    }

    fun clearPlannedByPlan(planId: String) {
        viewModelScope.launch {
            workoutDao.deletePlannedSessionsByPlan(planId)
        }
    }
}
