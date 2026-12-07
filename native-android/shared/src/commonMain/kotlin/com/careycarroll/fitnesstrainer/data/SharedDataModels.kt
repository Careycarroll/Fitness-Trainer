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
