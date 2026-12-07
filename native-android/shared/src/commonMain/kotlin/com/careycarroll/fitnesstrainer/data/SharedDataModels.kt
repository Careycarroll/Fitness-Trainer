package com.careycarroll.fitnesstrainer.data

import kotlinx.serialization.Serializable

@Serializable
data class SharedSession(
    val id: String,
    val date: String,
    val startedAt: String? = null,
    val completedAt: String? = null,
    val title: String,
    val source: String = "custom",
    val status: String = "planned",
    val planId: String? = null,
    val planSessionId: String? = null,
    val templateId: String? = null,
    val equipmentProfileId: String? = null,
    val location: String? = null,
    val sessionRpe: Double? = null,
    val bodyweightKg: Double? = null,
    val notes: String? = null
)

@Serializable
data class SharedBlock(
    val id: String,
    val sessionId: String,
    val orderIndex: Int,
    val blockType: String = "straight",
    val title: String? = null,
    val timeCapSec: Int? = null,
    val roundsTarget: Int? = null,
    val roundsCompleted: Int? = null,
    val extraReps: Int? = null,
    val durationSec: Int? = null,
    val restBetweenRoundsSec: Int? = null,
    val notes: String? = null
)

@Serializable
data class SharedSet(
    val id: String,
    val sessionId: String,
    val blockId: String,
    val exerciseId: String,
    val orderIndex: Int,
    val setType: String = "working",
    val weightKg: Double? = null,
    val reps: Int? = null,
    val durationSec: Int? = null,
    val distanceM: Double? = null,
    val rir: Double? = null,
    val restSec: Int? = null,
    val isComplete: Int = 0,
    val completedAt: String? = null,
    val isPr: Int = 0,
    val parentSetId: String? = null,
    val dropIndex: Int? = null,
    val notes: String? = null
)

@Serializable
data class SharedEquipmentProfile(
    val id: String,
    val name: String,
    val available: List<String> = emptyList(),
    val isCustom: Boolean = true,
    val isActive: Boolean = false,
    val updatedAt: String = ""
)

@Serializable
data class SharedCompletedSetSummary(
    val exerciseId: String,
    val date: String,
    val weightKg: Double?,
    val reps: Int?,
    val isPr: Int = 0,
    val rir: Double? = null
)

@Serializable
data class SharedMealLog(
    val id: String,
    val date: String,
    val name: String,
    val mealSlot: String = "meal",
    val calories: Int = 0,
    val proteinG: Int = 0,
    val carbsG: Int = 0,
    val fatG: Int = 0
)

@Serializable
data class SharedBodyMetric(
    val id: String,
    val date: String,
    val weightKg: Double
)

@Serializable
data class SharedTemplate(
    val id: String,
    val name: String,
    val summary: String,
    val exerciseIds: List<String> = emptyList(),
    val rawTemplateJson: String? = null
)

@Serializable
data class SharedBackupPayload(
    val version: Int = 2,
    val exportedAt: String = "",
    val sessions: List<SharedSession> = emptyList(),
    val blocks: List<SharedBlock> = emptyList(),
    val sets: List<SharedSet> = emptyList(),
    val profiles: List<SharedEquipmentProfile> = emptyList(),
    val settings: Map<String, String> = emptyMap(),
    val templates: List<SharedTemplate> = emptyList(),
    val bodyMetrics: List<SharedBodyMetric> = emptyList(),
    val meals: List<SharedMealLog> = emptyList()
)
