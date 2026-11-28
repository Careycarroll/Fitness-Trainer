package com.careycarroll.fitnesstrainer.data.db

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(tableName = "schema_migrations")
data class SchemaMigrationEntity(
    @PrimaryKey val version: Int,
    val name: String,
    @ColumnInfo(name = "applied_at") val appliedAt: String
)

@Entity(tableName = "exercises")
data class ExerciseEntity(
    @PrimaryKey val id: String,
    val name: String,
    @ColumnInfo(name = "is_custom") val isCustom: Int = 0,
    @ColumnInfo(name = "tracking_type") val trackingType: String = "weight_reps",
    val scoring: String = "load",
    val pattern: String? = null,
    @ColumnInfo(name = "primary_muscles") val primaryMuscles: String = "[]",
    @ColumnInfo(name = "secondary_muscles") val secondaryMuscles: String = "[]",
    val equipment: String = "[]",
    val unilateral: Int = 0,
    @ColumnInfo(name = "default_rest_sec") val defaultRestSec: Int = 90,
    @ColumnInfo(name = "user_rest_sec") val userRestSec: Int? = null,
    @ColumnInfo(name = "warmup_required") val warmupRequired: Int = 0,
    @ColumnInfo(name = "active_epoch") val activeEpoch: Int = 1,
    val notes: String? = null,
    val archived: Int = 0
)

@Entity(
    tableName = "workout_sessions",
    indices = [Index(value = ["date"], name = "idx_workout_sessions_date")]
)
data class WorkoutSessionEntity(
    @PrimaryKey val id: String,
    val date: String,
    @ColumnInfo(name = "started_at") val startedAt: String? = null,
    @ColumnInfo(name = "completed_at") val completedAt: String? = null,
    val title: String,
    val source: String = "custom",
    val status: String = "planned",
    @ColumnInfo(name = "plan_id") val planId: String? = null,
    @ColumnInfo(name = "plan_session_id") val planSessionId: String? = null,
    @ColumnInfo(name = "template_id") val templateId: String? = null,
    @ColumnInfo(name = "equipment_profile_id") val equipmentProfileId: String? = null,
    val location: String? = null,
    @ColumnInfo(name = "session_rpe") val sessionRpe: Double? = null,
    @ColumnInfo(name = "bodyweight_kg") val bodyweightKg: Double? = null,
    val notes: String? = null
)

@Entity(
    tableName = "workout_blocks",
    foreignKeys = [
        ForeignKey(
            entity = WorkoutSessionEntity::class,
            parentColumns = ["id"],
            childColumns = ["session_id"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index(value = ["session_id", "order_index"], name = "idx_workout_blocks_session")]
)
data class WorkoutBlockEntity(
    @PrimaryKey val id: String,
    @ColumnInfo(name = "session_id") val sessionId: String,
    @ColumnInfo(name = "order_index") val orderIndex: Int,
    @ColumnInfo(name = "block_type") val blockType: String = "straight",
    val title: String? = null,
    @ColumnInfo(name = "time_cap_sec") val timeCapSec: Int? = null,
    @ColumnInfo(name = "rounds_target") val roundsTarget: Int? = null,
    @ColumnInfo(name = "rounds_completed") val roundsCompleted: Int? = null,
    @ColumnInfo(name = "extra_reps") val extraReps: Int? = null,
    @ColumnInfo(name = "duration_sec") val durationSec: Int? = null,
    @ColumnInfo(name = "rest_between_rounds_sec") val restBetweenRoundsSec: Int? = null,
    val notes: String? = null
)

@Entity(
    tableName = "logged_sets",
    foreignKeys = [
        ForeignKey(
            entity = WorkoutSessionEntity::class,
            parentColumns = ["id"],
            childColumns = ["session_id"],
            onDelete = ForeignKey.CASCADE
        ),
        ForeignKey(
            entity = WorkoutBlockEntity::class,
            parentColumns = ["id"],
            childColumns = ["block_id"],
            onDelete = ForeignKey.CASCADE
        ),
        ForeignKey(
            entity = ExerciseEntity::class,
            parentColumns = ["id"],
            childColumns = ["exercise_id"]
        ),
        ForeignKey(
            entity = LoggedSetEntity::class,
            parentColumns = ["id"],
            childColumns = ["parent_set_id"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [
        Index(value = ["session_id", "order_index"], name = "idx_logged_sets_session"),
        Index(value = ["exercise_id"], name = "idx_logged_sets_exercise"),
        Index(value = ["parent_set_id"], name = "idx_logged_sets_parent"),
        Index(value = ["block_id"], name = "idx_logged_sets_block")
    ]
)
data class LoggedSetEntity(
    @PrimaryKey val id: String,
    @ColumnInfo(name = "session_id") val sessionId: String,
    @ColumnInfo(name = "block_id") val blockId: String,
    @ColumnInfo(name = "exercise_id") val exerciseId: String,
    @ColumnInfo(name = "order_index") val orderIndex: Int,
    @ColumnInfo(name = "round_number") val roundNumber: Int? = null,
    @ColumnInfo(name = "set_type") val setType: String = "working",
    @ColumnInfo(name = "parent_set_id") val parentSetId: String? = null,
    @ColumnInfo(name = "drop_index") val dropIndex: Int? = null,
    @ColumnInfo(name = "weight_kg") val weightKg: Double? = null,
    val reps: Int? = null,
    @ColumnInfo(name = "duration_sec") val durationSec: Int? = null,
    @ColumnInfo(name = "distance_m") val distanceM: Double? = null,
    val calories: Int? = null,
    val rir: Double? = null,
    val rpe: Double? = null,
    val side: String = "both",
    @ColumnInfo(name = "rest_sec") val restSec: Int? = null,
    @ColumnInfo(name = "is_complete") val isComplete: Int = 0,
    @ColumnInfo(name = "completed_at") val completedAt: String? = null,
    @ColumnInfo(name = "is_pr") val isPr: Int = 0,
    val notes: String? = null
)

@Entity(
    tableName = "performance_records",
    indices = [
        Index(value = ["exercise_id", "epoch", "record_type"], name = "idx_perf_exercise"),
        Index(value = ["benchmark_key", "record_type"], name = "idx_perf_benchmark")
    ]
)
data class PerformanceRecordEntity(
    @PrimaryKey val id: String,
    @ColumnInfo(name = "record_type") val recordType: String,
    @ColumnInfo(name = "exercise_id") val exerciseId: String? = null,
    @ColumnInfo(name = "benchmark_key") val benchmarkKey: String? = null,
    val date: String,
    val epoch: Int = 1,
    @ColumnInfo(name = "value_primary") val valuePrimary: Double,
    @ColumnInfo(name = "value_secondary") val valueSecondary: Double? = null,
    val confidence: String = "direct",
    @ColumnInfo(name = "source_session_id") val sourceSessionId: String? = null,
    @ColumnInfo(name = "source_set_id") val sourceSetId: String? = null,
    @ColumnInfo(name = "is_pr") val isPr: Int = 0,
    @ColumnInfo(name = "is_epoch_pr") val isEpochPr: Int = 0,
    @ColumnInfo(name = "created_at") val createdAt: String
)

@Entity(tableName = "plans")
data class PlanEntity(
    @PrimaryKey val id: String,
    val name: String,
    @ColumnInfo(name = "style_id") val styleId: String,
    @ColumnInfo(name = "split_id") val splitId: String,
    @ColumnInfo(name = "request_json") val requestJson: String,
    @ColumnInfo(name = "program_json") val programJson: String,
    @ColumnInfo(name = "is_active") val isActive: Int = 0,
    @ColumnInfo(name = "created_at") val createdAt: String,
    @ColumnInfo(name = "updated_at") val updatedAt: String
)

@Entity(tableName = "workout_templates")
data class WorkoutTemplateEntity(
    @PrimaryKey val id: String,
    val name: String,
    val category: String = "custom",
    val source: String = "user",
    @ColumnInfo(name = "template_json") val templateJson: String,
    @ColumnInfo(name = "last_used_at") val lastUsedAt: String? = null,
    @ColumnInfo(name = "created_at") val createdAt: String,
    @ColumnInfo(name = "updated_at") val updatedAt: String
)

@Entity(tableName = "equipment_profiles")
data class EquipmentProfileEntity(
    @PrimaryKey val id: String,
    val name: String,
    @ColumnInfo(name = "tokens_json") val tokensJson: String = "[]",
    @ColumnInfo(name = "is_custom") val isCustom: Int = 1,
    @ColumnInfo(name = "is_active") val isActive: Int = 0,
    @ColumnInfo(name = "updated_at") val updatedAt: String
)

@Entity(
    tableName = "body_metrics",
    indices = [Index(value = ["date"], name = "idx_body_metrics_date")]
)
data class BodyMetricEntity(
    @PrimaryKey val id: String,
    val date: String,
    @ColumnInfo(name = "weight_kg") val weightKg: Double? = null,
    @ColumnInfo(name = "body_fat_pct") val bodyFatPct: Double? = null,
    val notes: String? = null,
    @ColumnInfo(name = "created_at") val createdAt: String
)

@Entity(tableName = "user_settings")
data class UserSettingEntity(
    @PrimaryKey val key: String,
    @ColumnInfo(name = "value_json") val valueJson: String
)

@Entity(
    tableName = "meal_logs",
    indices = [Index(value = ["date"], name = "idx_meal_logs_date")]
)
data class MealLogEntity(
    @PrimaryKey val id: String,
    val date: String,
    @ColumnInfo(name = "meal_slot") val mealSlot: String = "snack",
    val name: String,
    val calories: Int? = null,
    @ColumnInfo(name = "protein_g") val proteinG: Double? = null,
    @ColumnInfo(name = "carbs_g") val carbsG: Double? = null,
    @ColumnInfo(name = "fat_g") val fatG: Double? = null,
    val notes: String? = null,
    @ColumnInfo(name = "created_at") val createdAt: String
)

@Entity(tableName = "meal_presets")
data class MealPresetEntity(
    @PrimaryKey val id: String,
    val name: String,
    @ColumnInfo(name = "meal_slot") val mealSlot: String = "snack",
    val calories: Int? = null,
    @ColumnInfo(name = "protein_g") val proteinG: Double? = null,
    @ColumnInfo(name = "carbs_g") val carbsG: Double? = null,
    @ColumnInfo(name = "fat_g") val fatG: Double? = null,
    val notes: String? = null,
    @ColumnInfo(name = "created_at") val createdAt: String
)
