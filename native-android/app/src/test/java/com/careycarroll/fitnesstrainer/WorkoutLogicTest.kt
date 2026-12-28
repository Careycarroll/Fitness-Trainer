package com.careycarroll.fitnesstrainer

import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WorkoutLogicTest {
    @Test
    fun formatInlinePlates_matchesEquipmentBarWeight() {
        assertEquals("45 per side on a 45 lb bar", WorkoutLogic.formatInlinePlates(135.0, "lb", listOf("barbell")))
        assertEquals("10 + 10 per side on a 25 lb bar", WorkoutLogic.formatInlinePlates(65.0, "lb", listOf("ez_bar")))
        assertNull(WorkoutLogic.formatInlinePlates(50.0, "lb", listOf("dumbbell")))
        assertNull(WorkoutLogic.formatInlinePlates(80.0, "lb", listOf("cable")))
    }

    @Test
    fun computePlateLoad_breaksDown225LbBarbell() {
        val res = WorkoutLogic.computePlateLoad(225.0, 45.0, listOf(45.0, 35.0, 25.0, 10.0, 5.0, 2.5))
        assertTrue(res.achievable)
        assertEquals("45×2", res.formatted)
    }

    @Test
    fun balanceGroupSetCounts_extendsShorterExercisesToMax() {
        val missing = WorkoutLogic.balanceGroupSetCounts(mapOf("exA" to 5, "exB" to 3, "exC" to 5))
        assertEquals(mapOf("exB" to 2), missing)
    }

    @Test
    fun computeConditioningState_emomRotatesSetLabels() {
        val st = WorkoutLogic.computeConditioningState(
            mode = "emom",
            elapsedSec = 65,
            roundsTarget = 4,
            timeCapSec = null,
            movements = listOf("Ex A", "Ex B"),
            roundLabels = listOf("10 Ex A", "15 Ex B", "10 Ex A", "20 Ex B")
        )
        assertEquals(2, st.currentRound)
        assertEquals(4, st.totalRounds)
        assertEquals("00:55", st.displayClock)
        assertEquals("15 Ex B", st.currentMovement)
        assertEquals("10 Ex A", st.nextMovement)
    }
}
