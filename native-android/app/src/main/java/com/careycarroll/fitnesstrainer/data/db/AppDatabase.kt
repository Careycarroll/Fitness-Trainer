package com.careycarroll.fitnesstrainer.data.db

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.migration.Migration

@Database(
    entities = [
        SchemaMigrationEntity::class,
        ExerciseEntity::class,
        WorkoutSessionEntity::class,
        WorkoutBlockEntity::class,
        LoggedSetEntity::class,
        PerformanceRecordEntity::class,
        PlanEntity::class,
        WorkoutTemplateEntity::class,
        EquipmentProfileEntity::class,
        BodyMetricEntity::class,
        UserSettingEntity::class,
        MealLogEntity::class,
        MealPresetEntity::class
    ],
    version = 1,
    exportSchema = true
)
abstract class AppDatabase : RoomDatabase() {
    abstract fun exerciseDao(): ExerciseDao
    abstract fun workoutDao(): WorkoutDao
    abstract fun workoutLoggerDao(): WorkoutLoggerDao
    abstract fun templateDao(): TemplateDao
    abstract fun profileDao(): ProfileDao
    abstract fun settingsDao(): SettingsDao
    abstract fun trendsDao(): TrendsDao
    abstract fun mealDao(): MealDao

    companion object {
        val ALL_MIGRATIONS: Array<Migration> = emptyArray()

        @Volatile
        private var INSTANCE: AppDatabase? = null

        fun getInstance(context: Context): AppDatabase =
            INSTANCE ?: synchronized(this) {
                INSTANCE ?: Room.databaseBuilder(
                    context.applicationContext,
                    AppDatabase::class.java,
                    "fitness_trainer.db"
                ).addMigrations(*ALL_MIGRATIONS).build().also { INSTANCE = it }
            }
    }
}
