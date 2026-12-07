package com.careycarroll.fitnesstrainer.data.db

import com.careycarroll.fitnesstrainer.data.DataRepository
import com.careycarroll.fitnesstrainer.data.SharedBackupPayload
import com.careycarroll.fitnesstrainer.data.SharedBlock
import com.careycarroll.fitnesstrainer.data.SharedCompletedSetSummary
import com.careycarroll.fitnesstrainer.data.SharedEquipmentProfile
import com.careycarroll.fitnesstrainer.data.SharedSession
import com.careycarroll.fitnesstrainer.data.SharedSet
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

class AndroidRoomRepository(private val db: AppDatabase) : DataRepository {
    private val json = Json { ignoreUnknownKeys = true }

    override fun observeSessionsInRange(startDate: String, endDate: String): Flow<List<SharedSession>> =
        db.workoutDao().observeSessionsInRange(startDate, endDate).map { list -> list.map { it.toShared() } }

    override fun observeRecentSessions(): Flow<List<SharedSession>> =
        db.workoutDao().observeRecentSessions().map { list -> list.map { it.toShared() } }

    override fun observeInProgressSession(): Flow<SharedSession?> =
        db.workoutDao().observeInProgressSession().map { it?.toShared() }

    override fun observeBlocks(sessionId: String): Flow<List<SharedBlock>> =
        db.workoutLoggerDao().observeBlocks(sessionId).map { list -> list.map { it.toShared() } }

    override fun observeSets(sessionId: String): Flow<List<SharedSet>> =
        db.workoutLoggerDao().observeSets(sessionId).map { list -> list.map { it.toShared() } }

    override fun observeProfiles(): Flow<List<SharedEquipmentProfile>> =
        db.profileDao().observeAll().map { list ->
            list.map { p ->
                val tokens = runCatching { json.decodeFromString<List<String>>(p.tokensJson) }.getOrDefault(emptyList())
                SharedEquipmentProfile(
                    id = p.id,
                    name = p.name,
                    available = tokens,
                    isCustom = p.isCustom == 1,
                    isActive = p.isActive == 1,
                    updatedAt = p.updatedAt
                )
            }
        }

    override fun observeCompletedSets(): Flow<List<SharedCompletedSetSummary>> =
        db.trendsDao().observeCompletedSets().map { list ->
            list.map { s ->
                SharedCompletedSetSummary(
                    exerciseId = s.exerciseId,
                    date = s.date,
                    weightKg = s.weightKg,
                    reps = s.reps,
                    isPr = s.isPr,
                    rir = s.rir
                )
            }
        }

    override fun observeSetting(key: String): Flow<String?> = db.settingsDao().observe(key)

    override suspend fun getSetting(key: String): String? = db.settingsDao().get(key)

    override suspend fun setSetting(key: String, valueJson: String) =
        db.settingsDao().set(UserSettingEntity(key, valueJson))

    override suspend fun upsertSession(session: SharedSession) =
        db.workoutDao().upsertSession(session.toEntity())

    override suspend fun upsertSessions(sessions: List<SharedSession>) =
        db.workoutLoggerDao().upsertSessions(sessions.map { it.toEntity() })

    override suspend fun rescheduleSession(sessionId: String, newDate: String) =
        db.workoutDao().rescheduleSession(sessionId, newDate)

    override suspend fun deleteSession(sessionId: String) =
        db.workoutDao().deleteSession(sessionId)

    override suspend fun deletePlannedSessionsFrom(fromDate: String) =
        db.workoutLoggerDao().deletePlannedSessionsFrom(fromDate)

    override suspend fun deletePlannedSessionsByPlan(planId: String) =
        db.workoutDao().deletePlannedSessionsByPlan(planId)

    override suspend fun deleteAllPlannedSessions() =
        db.workoutDao().deleteAllPlannedSessions()

    override suspend fun upsertBlocks(blocks: List<SharedBlock>) =
        db.workoutLoggerDao().upsertBlocks(blocks.map { it.toEntity() })

    override suspend fun upsertSets(sets: List<SharedSet>) =
        db.workoutLoggerDao().upsertSets(sets.map { it.toEntity() })

    override suspend fun upsertProfile(profile: SharedEquipmentProfile) {
        db.profileDao().upsert(
            EquipmentProfileEntity(
                id = profile.id,
                name = profile.name,
                tokensJson = json.encodeToString(profile.available.sorted()),
                isCustom = if (profile.isCustom) 1 else 0,
                isActive = if (profile.isActive) 1 else 0,
                updatedAt = profile.updatedAt.ifEmpty { java.time.Instant.now().toString() }
            )
        )
        if (profile.isActive) {
            db.profileDao().setActive(profile.id)
        }
    }

    override suspend fun setActiveProfile(profileId: String) {
        db.profileDao().setActive(profileId)
    }

    override suspend fun seedDefaultProfilesIfEmpty(profiles: List<SharedEquipmentProfile>) {
        if (db.profileDao().count() > 0 || profiles.isEmpty()) return
        profiles.forEach { upsertProfile(it) }
    }

    override suspend fun exportSnapshot(): SharedBackupPayload {
        val sessions = db.workoutDao().getAllSessions().map { it.toShared() }
        val blocks = db.workoutLoggerDao().getAllBlocks().map { it.toShared() }
        val sets = db.workoutLoggerDao().getAllSets().map { it.toShared() }
        val profiles = db.profileDao().getAll().map { p ->
            val tokens = runCatching { json.decodeFromString<List<String>>(p.tokensJson) }.getOrDefault(emptyList())
            SharedEquipmentProfile(
                id = p.id,
                name = p.name,
                available = tokens,
                isCustom = p.isCustom == 1,
                isActive = p.isActive == 1,
                updatedAt = p.updatedAt
            )
        }
        val settings = db.settingsDao().getAll().associate { it.key to it.valueJson }
        return SharedBackupPayload(
            version = 2,
            exportedAt = java.time.Instant.now().toString(),
            sessions = sessions,
            blocks = blocks,
            sets = sets,
            profiles = profiles,
            settings = settings
        )
    }

    override suspend fun importSnapshot(payload: SharedBackupPayload) {
        if (payload.sessions.isNotEmpty()) upsertSessions(payload.sessions)
        if (payload.blocks.isNotEmpty()) upsertBlocks(payload.blocks)
        if (payload.sets.isNotEmpty()) upsertSets(payload.sets)
        payload.profiles.forEach { upsertProfile(it) }
        payload.settings.forEach { (k, v) ->
            db.settingsDao().set(UserSettingEntity(k, v))
        }
    }

    private fun WorkoutSessionEntity.toShared() = SharedSession(
        id = id, date = date, startedAt = startedAt, completedAt = completedAt,
        title = title, source = source, status = status, planId = planId,
        planSessionId = planSessionId, templateId = templateId,
        equipmentProfileId = equipmentProfileId, location = location,
        sessionRpe = sessionRpe, bodyweightKg = bodyweightKg, notes = notes
    )

    private fun SharedSession.toEntity() = WorkoutSessionEntity(
        id = id, date = date, startedAt = startedAt, completedAt = completedAt,
        title = title, source = source, status = status, planId = planId,
        planSessionId = planSessionId, templateId = templateId,
        equipmentProfileId = equipmentProfileId, location = location,
        sessionRpe = sessionRpe, bodyweightKg = bodyweightKg, notes = notes
    )

    private fun WorkoutBlockEntity.toShared() = SharedBlock(
        id = id, sessionId = sessionId, orderIndex = orderIndex, blockType = blockType,
        title = title, timeCapSec = timeCapSec, roundsTarget = roundsTarget,
        roundsCompleted = roundsCompleted, extraReps = extraReps, durationSec = durationSec,
        restBetweenRoundsSec = restBetweenRoundsSec, notes = notes
    )

    private fun SharedBlock.toEntity() = WorkoutBlockEntity(
        id = id, sessionId = sessionId, orderIndex = orderIndex, blockType = blockType,
        title = title, timeCapSec = timeCapSec, roundsTarget = roundsTarget,
        roundsCompleted = roundsCompleted, extraReps = extraReps, durationSec = durationSec,
        restBetweenRoundsSec = restBetweenRoundsSec, notes = notes
    )

    private fun LoggedSetEntity.toShared() = SharedSet(
        id = id, sessionId = sessionId, blockId = blockId, exerciseId = exerciseId,
        orderIndex = orderIndex, setType = setType, weightKg = weightKg, reps = reps,
        durationSec = durationSec, distanceM = distanceM, rir = rir, restSec = restSec,
        isComplete = isComplete, completedAt = completedAt, isPr = isPr,
        parentSetId = parentSetId, dropIndex = dropIndex, notes = notes
    )

    private fun SharedSet.toEntity() = LoggedSetEntity(
        id = id, sessionId = sessionId, blockId = blockId, exerciseId = exerciseId,
        orderIndex = orderIndex, setType = setType, weightKg = weightKg, reps = reps,
        durationSec = durationSec, distanceM = distanceM, rir = rir, restSec = restSec,
        isComplete = isComplete, completedAt = completedAt, isPr = isPr,
        parentSetId = parentSetId, dropIndex = dropIndex, notes = notes
    )
}
