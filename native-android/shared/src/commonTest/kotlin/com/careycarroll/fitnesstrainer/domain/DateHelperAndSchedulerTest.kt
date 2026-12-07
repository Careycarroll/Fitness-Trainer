package com.careycarroll.fitnesstrainer.domain

import com.careycarroll.fitnesstrainer.engine.GeneratedProgram
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import com.careycarroll.fitnesstrainer.engine.GeneratedWeek
import kotlin.test.Test
import kotlin.test.assertEquals

class DateHelperAndSchedulerTest {
    @Test
    fun dateHelperComputesWeekdaysAndOffsets() {
        assertEquals("sat", DateHelper.dayOfWeekShort("2026-12-05"))
        assertEquals("mon", DateHelper.dayOfWeekShort("2026-12-07"))
        assertEquals("2026-12-08", DateHelper.addDays("2026-12-07", 1))
        assertEquals("2027-01-01", DateHelper.addDays("2026-12-31", 1))
    }

    @Test
    fun programSchedulerRespects4DayPlanWith5AvailableDays() {
        val dummySessions = (1..4).map { GeneratedSession("Day $it", emptyList()) }
        val program = GeneratedProgram(
            styleId = "gzclp",
            styleName = "GZCLP",
            splitId = "gzclp",
            splitName = "4d",
            weeks = listOf(
                GeneratedWeek(1, false, dummySessions),
                GeneratedWeek(2, false, dummySessions)
            )
        )
        val sched = ProgramScheduler.computeSchedule(
            program = program,
            startIsoDate = "2026-12-07",
            availableDays = listOf("mon", "tue", "wed", "thu", "fri")
        )
        assertEquals(8, sched.size)
        assertEquals(
            listOf("2026-12-07", "2026-12-08", "2026-12-09", "2026-12-11"),
            sched.take(4).map { it.isoDate }
        )
        assertEquals(
            listOf("2026-12-14", "2026-12-15", "2026-12-16", "2026-12-18"),
            sched.drop(4).map { it.isoDate }
        )
    }
}
