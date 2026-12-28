package com.careycarroll.fitnesstrainer.data

import com.careycarroll.fitnesstrainer.domain.nowEpochMillis
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

@Serializable
private data class JvmPersistedState(
    val sessions: List<SharedSession> = emptyList(),
    val blocks: List<SharedBlock> = emptyList(),
    val sets: List<SharedSet> = emptyList(),
    val profiles: List<SharedEquipmentProfile> = emptyList(),
    val settings: Map<String, String> = emptyMap()
)

class JvmFileRepository(
    private val stateFile: File = File(
        System.getProperty("user.home"),
        ".fitness-trainer-dev/state.json"
    )
) : DataRepository {
    private val json = Json {
        ignoreUnknownKeys = true
        prettyPrint = true
    }

    private val initial: JvmPersistedState = loadFromDisk()
    private val sessionsFlow = MutableStateFlow(initial.sessions)
    private val blocksFlow = MutableStateFlow(initial.blocks)
    private val setsFlow = MutableStateFlow(initial.sets)
    private val profilesFlow = MutableStateFlow(initial.profiles)
    private val settingsFlow = MutableStateFlow(initial.settings)

    private fun loadFromDisk(): JvmPersistedState {
        if (!stateFile.exists()) return JvmPersistedState()
        return runCatching {
            json.decodeFromString<JvmPersistedState>(stateFile.readText())
        }.getOrDefault(JvmPersistedState())
    }

    @Synchronized
    private fun persist() {
        val snapshot = JvmPersistedState(
            sessions = sessionsFlow.value,
            blocks = blocksFlow.value,
            sets = setsFlow.value,
            profiles = profilesFlow.value,
            settings = settingsFlow.value
        )
        runCatching {
            stateFile.parentFile?.mkdirs()
            val tmp = File(stateFile.parentFile, "${stateFile.name}.tmp")
            tmp.writeText(json.encodeToString(snapshot))
            tmp.renameTo(stateFile)
        }
    }

    private fun saveSessions(list: List<SharedSession>) {
        sessionsFlow.value = list
        persist()
    }

    private fun saveBlocks(list: List<SharedBlock>) {
        blocksFlow.value = list
        persist()
    }

    private fun saveSets(list: List<SharedSet>) {
        setsFlow.value = list
        persist()
    }

    private fun saveProfiles(list: List<SharedEquipmentProfile>) {
        profilesFlow.value = list
        persist()
    }

    override fun observeSessionsInRange(startDate: String, endDate: String): Flow<List<SharedSession>> =
        sessionsFlow.map { list -> list.filter { it.date in startDate..endDate }.sortedBy { it.date } }

    override fun observeRecentSessions(): Flow<List<SharedSession>> =
        sessionsFlow.map { list -> list.sortedByDescending { it.date }.take(100) }

    override fun observeInProgressSession(): Flow<SharedSession?> =
        sessionsFlow.map { list -> list.firstOrNull { it.status == "in_progress" } }

    override fun observeBlocks(sessionId: String): Flow<List<SharedBlock>> =
        blocksFlow.map { list -> list.filter { it.sessionId == sessionId }.sortedBy { it.orderIndex } }

    override fun observeSets(sessionId: String): Flow<List<SharedSet>> =
        setsFlow.map { list -> list.filter { it.sessionId == sessionId }.sortedBy { it.orderIndex } }

    override fun observeProfiles(): Flow<List<SharedEquipmentProfile>> = profilesFlow

    override fun observeCompletedSets(): Flow<List<SharedCompletedSetSummary>> =
        combine(setsFlow, sessionsFlow) { sets, sessions ->
            val dateBySess = sessions.associate { it.id to it.date }
            sets.filter { it.isComplete == 1 && it.setType != "warmup" }.mapNotNull { st ->
                val d = dateBySess[st.sessionId] ?: return@mapNotNull null
                SharedCompletedSetSummary(st.exerciseId, d, st.weightKg, st.reps, st.isPr, st.rir)
            }.sortedByDescending { it.date }
        }

    override fun observeSetting(key: String): Flow<String?> = settingsFlow.map { it[key] }

    override suspend fun getSetting(key: String): String? = settingsFlow.value[key]

    override suspend fun setSetting(key: String, valueJson: String) {
        settingsFlow.value = settingsFlow.value + (key to valueJson)
        persist()
    }

    override suspend fun upsertSession(session: SharedSession) {
        saveSessions(sessionsFlow.value.filterNot { it.id == session.id } + session)
    }

    override suspend fun upsertSessions(sessions: List<SharedSession>) {
        val ids = sessions.map { it.id }.toSet()
        saveSessions(sessionsFlow.value.filterNot { it.id in ids } + sessions)
    }

    override suspend fun rescheduleSession(sessionId: String, newDate: String) {
        saveSessions(sessionsFlow.value.map { s ->
            if (s.id == sessionId && s.status != "completed") s.copy(date = newDate) else s
        })
    }

    override suspend fun deleteSession(sessionId: String) {
        saveSessions(sessionsFlow.value.filterNot { it.id == sessionId })
        saveBlocks(blocksFlow.value.filterNot { it.sessionId == sessionId })
        saveSets(setsFlow.value.filterNot { it.sessionId == sessionId })
    }

    override suspend fun deletePlannedSessionsFrom(fromDate: String) {
        val removedIds = sessionsFlow.value.filter { it.status == "planned" && it.date >= fromDate }.map { it.id }.toSet()
        saveSessions(sessionsFlow.value.filterNot { it.id in removedIds })
        saveBlocks(blocksFlow.value.filterNot { it.sessionId in removedIds })
        saveSets(setsFlow.value.filterNot { it.sessionId in removedIds })
    }

    override suspend fun deletePlannedSessionsByPlan(planId: String) {
        val removedIds = sessionsFlow.value.filter { it.status == "planned" && it.planId == planId }.map { it.id }.toSet()
        saveSessions(sessionsFlow.value.filterNot { it.id in removedIds })
        saveBlocks(blocksFlow.value.filterNot { it.sessionId in removedIds })
        saveSets(setsFlow.value.filterNot { it.sessionId in removedIds })
    }

    override suspend fun deleteAllPlannedSessions() {
        val removedIds = sessionsFlow.value.filter { it.status == "planned" }.map { it.id }.toSet()
        saveSessions(sessionsFlow.value.filterNot { it.id in removedIds })
        saveBlocks(blocksFlow.value.filterNot { it.sessionId in removedIds })
        saveSets(setsFlow.value.filterNot { it.sessionId in removedIds })
    }

    override suspend fun upsertBlocks(blocks: List<SharedBlock>) {
        val ids = blocks.map { it.id }.toSet()
        saveBlocks(blocksFlow.value.filterNot { it.id in ids } + blocks)
    }

    override suspend fun upsertSets(sets: List<SharedSet>) {
        val ids = sets.map { it.id }.toSet()
        saveSets(setsFlow.value.filterNot { it.id in ids } + sets)
    }

    override suspend fun deleteSet(setId: String) {
        saveSets(setsFlow.value.filterNot { it.id == setId || it.parentSetId == setId })
    }

    override suspend fun deleteBlock(blockId: String) {
        saveBlocks(blocksFlow.value.filterNot { it.id == blockId })
        saveSets(setsFlow.value.filterNot { it.blockId == blockId })
    }

    override suspend fun upsertProfile(profile: SharedEquipmentProfile) {
        val updated = profilesFlow.value.filterNot { it.id == profile.id } + profile
        val normalized = if (profile.isActive) {
            updated.map { it.copy(isActive = it.id == profile.id) }
        } else {
            updated
        }
        saveProfiles(normalized.sortedWith(compareByDescending<SharedEquipmentProfile> { it.isActive }.thenBy { it.name }))
    }

    override suspend fun setActiveProfile(profileId: String) {
        val next = profilesFlow.value.map { it.copy(isActive = it.id == profileId) }
            .sortedWith(compareByDescending<SharedEquipmentProfile> { it.isActive }.thenBy { it.name })
        saveProfiles(next)
    }

    override suspend fun seedDefaultProfilesIfEmpty(profiles: List<SharedEquipmentProfile>) {
        if (profilesFlow.value.isNotEmpty() || profiles.isEmpty()) return
        saveProfiles(profiles)
    }

    override suspend fun exportSnapshot(): SharedBackupPayload {
        val tmpls = settingsFlow.value["shared_templates"]?.let { raw ->
            runCatching { json.decodeFromString<List<SharedTemplate>>(raw) }.getOrNull()
        }.orEmpty()
        val bms = settingsFlow.value["shared_body_metrics"]?.let { raw ->
            runCatching { json.decodeFromString<List<SharedBodyMetric>>(raw) }.getOrNull()
        }.orEmpty()
        val meals = settingsFlow.value["shared_meals"]?.let { raw ->
            runCatching { json.decodeFromString<List<SharedMealLog>>(raw) }.getOrNull()
        }.orEmpty()
        return SharedBackupPayload(
            version = 2,
            exportedAt = "${nowEpochMillis()}",
            sessions = sessionsFlow.value,
            blocks = blocksFlow.value,
            sets = setsFlow.value,
            profiles = profilesFlow.value,
            settings = settingsFlow.value,
            templates = tmpls,
            bodyMetrics = bms,
            meals = meals
        )
    }

    override suspend fun importSnapshot(payload: SharedBackupPayload) {
        if (payload.sessions.isNotEmpty()) upsertSessions(payload.sessions)
        if (payload.blocks.isNotEmpty()) upsertBlocks(payload.blocks)
        if (payload.sets.isNotEmpty()) upsertSets(payload.sets)
        if (payload.profiles.isNotEmpty()) {
            val ids = payload.profiles.map { it.id }.toSet()
            val merged = (profilesFlow.value.filterNot { it.id in ids } + payload.profiles)
                .sortedWith(compareByDescending<SharedEquipmentProfile> { it.isActive }.thenBy { it.name })
            saveProfiles(merged)
        }
        val nextSettings = settingsFlow.value.toMutableMap()
        if (payload.settings.isNotEmpty()) nextSettings.putAll(payload.settings)
        if (payload.templates.isNotEmpty()) {
            val existing = nextSettings["shared_templates"]?.let {
                runCatching { json.decodeFromString<List<SharedTemplate>>(it) }.getOrNull()
            }.orEmpty()
            val ids = payload.templates.map { it.id }.toSet()
            nextSettings["shared_templates"] = json.encodeToString(existing.filterNot { it.id in ids } + payload.templates)
        }
        if (payload.bodyMetrics.isNotEmpty()) {
            val existing = nextSettings["shared_body_metrics"]?.let {
                runCatching { json.decodeFromString<List<SharedBodyMetric>>(it) }.getOrNull()
            }.orEmpty()
            val ids = payload.bodyMetrics.map { it.id }.toSet()
            nextSettings["shared_body_metrics"] = json.encodeToString(existing.filterNot { it.id in ids } + payload.bodyMetrics)
        }
        if (payload.meals.isNotEmpty()) {
            val existing = nextSettings["shared_meals"]?.let {
                runCatching { json.decodeFromString<List<SharedMealLog>>(it) }.getOrNull()
            }.orEmpty()
            val ids = payload.meals.map { it.id }.toSet()
            nextSettings["shared_meals"] = json.encodeToString(existing.filterNot { it.id in ids } + payload.meals)
        }
        if (nextSettings != settingsFlow.value) {
            settingsFlow.value = nextSettings
            persist()
        }
    }
}
