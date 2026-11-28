package com.careycarroll.fitnesstrainer.data.seed

import android.content.Context
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.data.db.EquipmentProfileEntity
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.time.Instant

@Serializable
data class SeedCatalogFile(
    val schemaVersion: Int = 1,
    val exercises: List<SeedExercise> = emptyList()
)

@Serializable
data class SeedExercise(
    val id: String,
    val name: String,
    val pattern: String? = null,
    val equipment: List<String> = emptyList(),
    val primaryMuscles: List<String> = emptyList(),
    val secondaryMuscles: List<String> = emptyList(),
    val restSeconds: Int? = 90,
    val warmupRequired: Boolean = false,
    val unilateral: Boolean = false,
    val trackingType: String? = "weight_reps",
    val scoring: String? = "load"
)

object CatalogSeeder {
    private val json = Json { ignoreUnknownKeys = true }

    fun parseSeedJson(rawJson: String): List<SeedExercise> =
        json.decodeFromString<SeedCatalogFile>(rawJson).exercises

    suspend fun seedIfNeeded(context: Context, db: AppDatabase) = withContext(Dispatchers.IO) {
        val raw = context.assets.open("data/exercises.seed.json").bufferedReader().use { it.readText() }
        val exercises = parseSeedJson(raw)
        val exerciseDao = db.exerciseDao()

        val entities = exercises.map { ex ->
            ExerciseEntity(
                id = ex.id,
                name = ex.name,
                isCustom = 0,
                trackingType = ex.trackingType ?: "weight_reps",
                scoring = ex.scoring ?: "load",
                pattern = ex.pattern,
                primaryMuscles = json.encodeToString(ex.primaryMuscles),
                secondaryMuscles = json.encodeToString(ex.secondaryMuscles),
                equipment = json.encodeToString(ex.equipment),
                unilateral = if (ex.unilateral) 1 else 0,
                defaultRestSec = ex.restSeconds ?: 90,
                warmupRequired = if (ex.warmupRequired) 1 else 0
            )
        }
        exerciseDao.insertAllIgnore(entities)

        // Preserve user_rest_sec and active_epoch while refreshing shipped metadata.
        for (ex in entities) {
            exerciseDao.updateShippedMetadata(
                id = ex.id,
                name = ex.name,
                trackingType = ex.trackingType,
                scoring = ex.scoring,
                pattern = ex.pattern,
                primaryMuscles = ex.primaryMuscles,
                secondaryMuscles = ex.secondaryMuscles,
                equipment = ex.equipment,
                unilateral = ex.unilateral,
                defaultRestSec = ex.defaultRestSec,
                warmupRequired = ex.warmupRequired
            )
        }

        val profileDao = db.profileDao()
        if (profileDao.count() == 0) {
            profileDao.upsert(
                EquipmentProfileEntity(
                    id = "prof_home_default",
                    name = "Home / Garage",
                    tokensJson = """["barbell","rack","bench","dumbbell","pullup_bar","bodyweight"]""",
                    isCustom = 0,
                    isActive = 1,
                    updatedAt = Instant.now().toString()
                )
            )
        }
    }
}
