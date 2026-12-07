package com.careycarroll.fitnesstrainer.data.db

import androidx.room.Dao
import androidx.room.Query
import androidx.room.Upsert
import kotlinx.coroutines.flow.Flow

data class PriorSetRow(
    val date: String,
    val weightKg: Double?,
    val reps: Int?,
    val durationSec: Int?,
    val rir: Double?,
    val isPr: Int,
    val setType: String,
    val notes: String?
)

@Dao
interface WorkoutLoggerDao {
    @Query("SELECT * FROM workout_sessions WHERE id = :sessionId LIMIT 1")
    fun observeSession(sessionId: String): Flow<WorkoutSessionEntity?>

    @Query("SELECT * FROM workout_sessions WHERE id = :sessionId LIMIT 1")
    suspend fun getSession(sessionId: String): WorkoutSessionEntity?

    @Query("SELECT * FROM workout_blocks WHERE session_id = :sessionId ORDER BY order_index ASC")
    fun observeBlocks(sessionId: String): Flow<List<WorkoutBlockEntity>>

    @Query("SELECT * FROM workout_blocks WHERE session_id = :sessionId ORDER BY order_index ASC")
    suspend fun getBlocks(sessionId: String): List<WorkoutBlockEntity>

    @Query("SELECT * FROM logged_sets WHERE session_id = :sessionId ORDER BY order_index ASC")
    fun observeSets(sessionId: String): Flow<List<LoggedSetEntity>>

    @Query("SELECT * FROM logged_sets WHERE session_id = :sessionId ORDER BY order_index ASC")
    suspend fun getSets(sessionId: String): List<LoggedSetEntity>

    @Query("SELECT * FROM logged_sets WHERE block_id = :blockId ORDER BY order_index ASC")
    suspend fun getSetsForBlock(blockId: String): List<LoggedSetEntity>

    @Query("SELECT * FROM logged_sets WHERE id = :setId LIMIT 1")
    suspend fun getSet(setId: String): LoggedSetEntity?

    @Query("SELECT * FROM workout_blocks ORDER BY order_index ASC")
    suspend fun getAllBlocks(): List<WorkoutBlockEntity>

    @Query("SELECT * FROM logged_sets ORDER BY order_index ASC")
    suspend fun getAllSets(): List<LoggedSetEntity>

    @Upsert
    suspend fun upsertSession(session: WorkoutSessionEntity)

    @Upsert
    suspend fun upsertSessions(sessions: List<WorkoutSessionEntity>)

    @Query("DELETE FROM workout_sessions WHERE status = 'planned' AND date >= :fromDate")
    suspend fun deletePlannedSessionsFrom(fromDate: String)

    @Upsert
    suspend fun upsertBlock(block: WorkoutBlockEntity)

    @Upsert
    suspend fun upsertBlocks(blocks: List<WorkoutBlockEntity>)

    @Query("DELETE FROM workout_blocks WHERE id = :blockId")
    suspend fun deleteBlock(blockId: String)

    @Upsert
    suspend fun upsertSet(set: LoggedSetEntity)

    @Upsert
    suspend fun upsertSets(sets: List<LoggedSetEntity>)

    @Query("DELETE FROM logged_sets WHERE id = :setId")
    suspend fun deleteSet(setId: String)

    @Query("UPDATE workout_blocks SET block_type = :blockType WHERE id = :blockId")
    suspend fun updateBlockType(blockId: String, blockType: String)

    @Query("UPDATE workout_blocks SET title = :title WHERE id = :blockId")
    suspend fun updateBlockTitle(blockId: String, title: String?)

    @Query("UPDATE workout_blocks SET time_cap_sec = :timeCapSec WHERE id = :blockId")
    suspend fun updateBlockTimeCap(blockId: String, timeCapSec: Int?)

    @Query("UPDATE workout_blocks SET rounds_target = :roundsTarget WHERE id = :blockId")
    suspend fun updateBlockRoundsTarget(blockId: String, roundsTarget: Int?)

    @Query("UPDATE workout_blocks SET duration_sec = :durationSec, rounds_completed = :roundsCompleted WHERE id = :blockId")
    suspend fun updateBlockScore(blockId: String, durationSec: Int?, roundsCompleted: Int?)

    @Query("UPDATE exercises SET user_rest_sec = :restSec WHERE id = :exerciseId")
    suspend fun updateExerciseUserRest(exerciseId: String, restSec: Int)

    @Query(
        """
        SELECT ws.date AS date, ls.weight_kg AS weightKg, ls.reps AS reps,
               ls.duration_sec AS durationSec, ls.rir AS rir, ls.is_pr AS isPr,
               ls.set_type AS setType, ls.notes AS notes
        FROM logged_sets ls
        JOIN workout_sessions ws ON ws.id = ls.session_id
        WHERE ls.exercise_id = :exerciseId AND ls.session_id != :excludeSessionId
        ORDER BY ws.date DESC, ls.order_index ASC
        LIMIT 60
        """
    )
    suspend fun getPriorSets(exerciseId: String, excludeSessionId: String): List<PriorSetRow>
}
