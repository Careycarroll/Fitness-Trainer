package com.careycarroll.fitnesstrainer.data.db

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

data class CompletedSetSummary(
    val exerciseId: String,
    val date: String,
    val weightKg: Double?,
    val reps: Int?,
    val isPr: Int,
    val rir: Double? = null
)

@Dao
interface TrendsDao {
    @Query(
        """
        SELECT ls.exercise_id AS exerciseId, ws.date AS date, ls.weight_kg AS weightKg,
               ls.reps AS reps, ls.is_pr AS isPr, ls.rir AS rir
        FROM logged_sets ls
        JOIN workout_sessions ws ON ws.id = ls.session_id
        WHERE ls.is_complete = 1 AND ls.set_type != 'warmup'
        ORDER BY ws.date DESC
        """
    )
    fun observeCompletedSets(): Flow<List<CompletedSetSummary>>

    @Query("SELECT * FROM body_metrics ORDER BY date DESC, created_at DESC LIMIT 50")
    fun observeBodyMetrics(): Flow<List<BodyMetricEntity>>

    @Query("SELECT * FROM body_metrics ORDER BY date DESC, created_at DESC")
    suspend fun getAllBodyMetrics(): List<BodyMetricEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertBodyMetric(metric: BodyMetricEntity)

    @Query("DELETE FROM body_metrics WHERE id = :id")
    suspend fun deleteBodyMetric(id: String)
}

@Dao
interface MealDao {
    @Query("SELECT * FROM meal_logs WHERE date = :date ORDER BY created_at ASC")
    fun observeByDate(date: String): Flow<List<MealLogEntity>>

    @Query("SELECT * FROM meal_logs ORDER BY date DESC, created_at DESC")
    suspend fun getAllMeals(): List<MealLogEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertMeal(meal: MealLogEntity)

    @Query("DELETE FROM meal_logs WHERE id = :id")
    suspend fun deleteMeal(id: String)

    @Query("SELECT * FROM meal_presets ORDER BY name ASC")
    fun observePresets(): Flow<List<MealPresetEntity>>

    @Query("SELECT * FROM meal_presets ORDER BY name ASC")
    suspend fun getAllPresets(): List<MealPresetEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertPreset(preset: MealPresetEntity)

    @Query("DELETE FROM meal_presets WHERE id = :id")
    suspend fun deletePreset(id: String)
}
