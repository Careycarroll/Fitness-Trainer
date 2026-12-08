package com.careycarroll.fitnesstrainer.data.db

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Upsert
import kotlinx.coroutines.flow.Flow

@Dao
interface ExerciseDao {
    @Query("SELECT COUNT(*) FROM exercises WHERE is_custom = 0")
    suspend fun countShipped(): Int

    @Query("SELECT * FROM exercises WHERE archived = 0 ORDER BY name ASC")
    fun observeAll(): Flow<List<ExerciseEntity>>

    @Query("SELECT * FROM exercises WHERE id = :id LIMIT 1")
    suspend fun getById(id: String): ExerciseEntity?

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun insertAllIgnore(items: List<ExerciseEntity>)

    @Query("SELECT * FROM exercises WHERE is_custom = 1 AND archived = 0")
    suspend fun getCustomExercises(): List<ExerciseEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertAll(items: List<ExerciseEntity>)

    @Query(
        """
        UPDATE exercises SET
          name = :name,
          tracking_type = :trackingType,
          scoring = :scoring,
          pattern = :pattern,
          primary_muscles = :primaryMuscles,
          secondary_muscles = :secondaryMuscles,
          equipment = :equipment,
          unilateral = :unilateral,
          default_rest_sec = :defaultRestSec,
          warmup_required = :warmupRequired
        WHERE id = :id AND is_custom = 0
        """
    )
    suspend fun updateShippedMetadata(
        id: String,
        name: String,
        trackingType: String,
        scoring: String,
        pattern: String?,
        primaryMuscles: String,
        secondaryMuscles: String,
        equipment: String,
        unilateral: Int,
        defaultRestSec: Int,
        warmupRequired: Int
    )
}

@Dao
interface WorkoutDao {
    @Query("SELECT * FROM workout_sessions WHERE date >= :startDate AND date <= :endDate ORDER BY date ASC, started_at ASC")
    fun observeSessionsInRange(startDate: String, endDate: String): Flow<List<WorkoutSessionEntity>>

    @Query("SELECT * FROM workout_sessions ORDER BY date DESC, started_at DESC LIMIT 100")
    fun observeRecentSessions(): Flow<List<WorkoutSessionEntity>>

    @Query("SELECT * FROM workout_sessions WHERE status = 'in_progress' ORDER BY started_at DESC LIMIT 1")
    fun observeInProgressSession(): Flow<WorkoutSessionEntity?>

    @Query("SELECT * FROM workout_sessions ORDER BY date DESC, started_at DESC")
    suspend fun getAllSessions(): List<WorkoutSessionEntity>

    @Upsert
    suspend fun upsertSession(session: WorkoutSessionEntity)

    @Query("DELETE FROM workout_sessions WHERE id = :sessionId")
    suspend fun deleteSession(sessionId: String)

    @Query("UPDATE workout_sessions SET date = :newDate WHERE id = :sessionId AND status != 'completed'")
    suspend fun rescheduleSession(sessionId: String, newDate: String)

    @Query("DELETE FROM workout_sessions WHERE status = 'planned'")
    suspend fun deleteAllPlannedSessions()

    @Query("DELETE FROM workout_sessions WHERE status = 'planned' AND plan_id = :planId")
    suspend fun deletePlannedSessionsByPlan(planId: String)
}

@Dao
interface TemplateDao {
    @Query("SELECT * FROM workout_templates ORDER BY last_used_at DESC, name ASC")
    fun observeAll(): Flow<List<WorkoutTemplateEntity>>

    @Query("SELECT * FROM workout_templates ORDER BY last_used_at DESC, name ASC")
    suspend fun getAll(): List<WorkoutTemplateEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(template: WorkoutTemplateEntity)
}

@Dao
interface ProfileDao {
    @Query("SELECT COUNT(*) FROM equipment_profiles")
    suspend fun count(): Int

    @Query("SELECT * FROM equipment_profiles ORDER BY is_active DESC, name ASC")
    fun observeAll(): Flow<List<EquipmentProfileEntity>>

    @Query("SELECT * FROM equipment_profiles ORDER BY is_active DESC, name ASC")
    suspend fun getAll(): List<EquipmentProfileEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(profile: EquipmentProfileEntity)

    @Query("UPDATE equipment_profiles SET is_active = CASE WHEN id = :id THEN 1 ELSE 0 END")
    suspend fun setActive(id: String)

    @Query("DELETE FROM equipment_profiles WHERE id = :id")
    suspend fun delete(id: String)
}

@Dao
interface SettingsDao {
    @Query("SELECT value_json FROM user_settings WHERE key = :key LIMIT 1")
    suspend fun get(key: String): String?

    @Query("SELECT value_json FROM user_settings WHERE key = :key LIMIT 1")
    fun observe(key: String): Flow<String?>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun set(setting: UserSettingEntity)

    @Query("SELECT * FROM user_settings")
    suspend fun getAll(): List<UserSettingEntity>
}
