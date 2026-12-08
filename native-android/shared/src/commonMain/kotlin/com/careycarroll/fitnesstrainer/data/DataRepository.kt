package com.careycarroll.fitnesstrainer.data

import kotlinx.coroutines.flow.Flow

interface DataRepository {
    fun observeSessionsInRange(startDate: String, endDate: String): Flow<List<SharedSession>>
    fun observeRecentSessions(): Flow<List<SharedSession>>
    fun observeInProgressSession(): Flow<SharedSession?>
    fun observeBlocks(sessionId: String): Flow<List<SharedBlock>>
    fun observeSets(sessionId: String): Flow<List<SharedSet>>
    fun observeProfiles(): Flow<List<SharedEquipmentProfile>>
    fun observeCompletedSets(): Flow<List<SharedCompletedSetSummary>>
    fun observeSetting(key: String): Flow<String?>

    suspend fun getSetting(key: String): String?
    suspend fun setSetting(key: String, valueJson: String)

    suspend fun upsertSession(session: SharedSession)
    suspend fun upsertSessions(sessions: List<SharedSession>)
    suspend fun rescheduleSession(sessionId: String, newDate: String)
    suspend fun deleteSession(sessionId: String)
    suspend fun deletePlannedSessionsFrom(fromDate: String)
    suspend fun deletePlannedSessionsByPlan(planId: String)
    suspend fun deleteAllPlannedSessions()

    suspend fun upsertBlocks(blocks: List<SharedBlock>)
    suspend fun upsertSets(sets: List<SharedSet>)
    suspend fun deleteSet(setId: String)
    suspend fun deleteBlock(blockId: String)

    suspend fun upsertProfile(profile: SharedEquipmentProfile)
    suspend fun setActiveProfile(profileId: String)
    suspend fun seedDefaultProfilesIfEmpty(profiles: List<SharedEquipmentProfile>)

    suspend fun exportSnapshot(): SharedBackupPayload
    suspend fun importSnapshot(payload: SharedBackupPayload)
}
