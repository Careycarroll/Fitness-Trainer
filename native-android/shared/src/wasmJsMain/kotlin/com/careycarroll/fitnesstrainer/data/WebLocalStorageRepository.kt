package com.careycarroll.fitnesstrainer.data

import com.careycarroll.fitnesstrainer.domain.nowEpochMillis
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@JsFun("(k) => { try { return window.localStorage.getItem(k); } catch (e) { return null; } }")
private external fun jsGetItem(key: String): String?

@JsFun("(k, v) => { try { window.localStorage.setItem(k, v); } catch (e) {} }")
private external fun jsSetItem(key: String, value: String)

class WebLocalStorageRepository : DataRepository {
    private val json = Json { ignoreUnknownKeys = true }

    private val sessionsFlow = MutableStateFlow(loadList<SharedSession>(KEY_SESSIONS))
    private val blocksFlow = MutableStateFlow(loadList<SharedBlock>(KEY_BLOCKS))
    private val setsFlow = MutableStateFlow(loadList<SharedSet>(KEY_SETS))
    private val profilesFlow = MutableStateFlow(loadList<SharedEquipmentProfile>(KEY_PROFILES))
    private val settingsFlow = MutableStateFlow(loadSettingsMap())

    private inline fun <reified T> loadList(key: String): List<T> {
        val raw = jsGetItem(key) ?: return emptyList()
        return runCatching { json.decodeFromString<List<T>>(raw) }.getOrDefault(emptyList())
    }

    private fun loadSettingsMap(): Map<String, String> {
        val raw = jsGetItem(KEY_SETTINGS) ?: return emptyMap()
        return runCatching { json.decodeFromString<Map<String, String>>(raw) }.getOrDefault(emptyMap())
    }

    private fun saveSessions(list: List<SharedSession>) {
        sessionsFlow.value = list
        jsSetItem(KEY_SESSIONS, json.encodeToString(list))
    }

    private fun saveBlocks(list: List<SharedBlock>) {
        blocksFlow.value = list
        jsSetItem(KEY_BLOCKS, json.encodeToString(list))
    }

    private fun saveSets(list: List<SharedSet>) {
        setsFlow.value = list
        jsSetItem(KEY_SETS, json.encodeToString(list))
    }

    override fun observeSessionsInRange(startDate: String, endDate: String): Flow<List<SharedSession>> =
        sessionsFlow.map { list ->
            list.filter { it.date in startDate..endDate }.sortedBy { it.date }
        }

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
        val next = settingsFlow.value + (key to valueJson)
        settingsFlow.value = next
        jsSetItem(KEY_SETTINGS, json.encodeToString(next))
    }

    override suspend fun upsertSession(session: SharedSession) {
        val cur = sessionsFlow.value.filterNot { it.id == session.id } + session
        saveSessions(cur)
    }

    override suspend fun upsertSessions(sessions: List<SharedSession>) {
        val ids = sessions.map { it.id }.toSet()
        val cur = sessionsFlow.value.filterNot { it.id in ids } + sessions
        saveSessions(cur)
    }

    override suspend fun rescheduleSession(sessionId: String, newDate: String) {
        val next = sessionsFlow.value.map { s ->
            if (s.id == sessionId && s.status != "completed") s.copy(date = newDate) else s
        }
        saveSessions(next)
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

    private fun saveProfiles(list: List<SharedEquipmentProfile>) {
        profilesFlow.value = list
        jsSetItem(KEY_PROFILES, json.encodeToString(list))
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
            jsSetItem(KEY_SETTINGS, json.encodeToString(nextSettings))
        }
    }

    private companion object {
        const val KEY_SESSIONS = "ft_cmp_sessions"
        const val KEY_BLOCKS = "ft_cmp_blocks"
        const val KEY_SETS = "ft_cmp_sets"
        const val KEY_PROFILES = "ft_cmp_profiles"
        const val KEY_SETTINGS = "ft_cmp_settings"
    }
}
