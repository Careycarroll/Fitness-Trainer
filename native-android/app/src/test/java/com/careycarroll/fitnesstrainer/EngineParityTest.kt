package com.careycarroll.fitnesstrainer

import com.careycarroll.fitnesstrainer.engine.BenchmarkDef
import com.careycarroll.fitnesstrainer.engine.BenchmarkMovementDef
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.engine.EquipmentProfileDef
import com.careycarroll.fitnesstrainer.engine.PlanRequest
import com.careycarroll.fitnesstrainer.engine.PlannerEngine
import com.careycarroll.fitnesstrainer.engine.RangeDouble
import com.careycarroll.fitnesstrainer.engine.RangeInt
import com.careycarroll.fitnesstrainer.engine.SeededRng
import com.careycarroll.fitnesstrainer.engine.SplitDayDef
import com.careycarroll.fitnesstrainer.engine.SplitDef
import com.careycarroll.fitnesstrainer.engine.StyleDef
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EngineParityTest {
    private fun sampleDefs(): EngineDefs {
        val exercises = listOf(
            EngineExerciseDef("back-squat", "Back Squat", "squat", listOf("barbell", "rack"), listOf("quads"), 5, 3, 2, 180, true),
            EngineExerciseDef("goblet-squat", "Goblet Squat", "squat", listOf("dumbbell"), listOf("quads"), 3, 2, 2, 90, true),
            EngineExerciseDef("bench-press", "Flat Barbell Bench Press", "push_h", listOf("barbell", "bench"), listOf("chest"), 4, 3, 2, 150, true),
            EngineExerciseDef("barbell-row", "Barbell Row", "pull_h", listOf("barbell"), listOf("back"), 4, 2, 2, 120, true),
            EngineExerciseDef("plank", "Plank", "core", listOf("bodyweight"), listOf("abs"), 1, 1, 2, 60, false, true, "time", "both")
        )
        val styles = listOf(
            StyleDef(
                id = "hypertrophy",
                name = "Hypertrophy",
                domain = "load",
                repRange = RangeInt(8, 12),
                intensityBand = RangeDouble(0.65, 0.8),
                setsPerMainLift = RangeInt(3, 4),
                patternEmphasis = mapOf("squat" to 1.0, "push_h" to 1.0, "pull_h" to 1.0, "core" to 0.5)
            )
        )
        val splits = listOf(
            SplitDef("full-body-2", "Full Body x2", 2, 2, listOf(
                SplitDayDef("Full Body A", listOf("squat", "push_h", "pull_h", "core")),
                SplitDayDef("Full Body B", listOf("squat", "push_h", "pull_h", "core"))
            ))
        )
        val profiles = listOf(
            EquipmentProfileDef("db-only", "Dumbbell Only", listOf("dumbbell", "bodyweight")),
            EquipmentProfileDef("home", "Home Gym", listOf("barbell", "rack", "bench", "dumbbell", "bodyweight"))
        )
        val benchmarks = listOf(
            BenchmarkDef("angie", "Angie", "The Girls", "intervals", "circuit", 1800, 1, "100 each", listOf(
                BenchmarkMovementDef("plank", workSeconds = 60)
            ))
        )
        return EngineDefs(exercises, styles, splits, profiles, benchmarks)
    }

    @Test
    fun seededRng_isDeterministic() {
        val a = SeededRng(42L)
        val b = SeededRng(42L)
        repeat(10) {
            assertEquals(a.next(), b.next(), 1e-12)
        }
    }

    @Test
    fun generate_isDeterministicAndRespectsEquipment() {
        val defs = sampleDefs()
        val req = PlanRequest(styleId = "hypertrophy", equipmentProfileId = "db-only", daysPerWeek = 2, blockWeeks = 4, seed = 99L)
        val p1 = PlannerEngine.generate(req, defs)
        val p2 = PlannerEngine.generate(req, defs)
        assertEquals(p1, p2)
        assertEquals(4, p1.weeks.size)
        assertTrue(p1.weeks.last().isDeload)
        val allExIds = p1.weeks.flatMap { it.sessions }.flatMap { it.blocks }.flatMap { it.items }.map { it.exerciseId }
        assertTrue(allExIds.all { it == "goblet-squat" || it == "plank" })
    }

    @Test
    fun expandBenchmark_preservesBlockTypeAndCap() {
        val defs = sampleDefs()
        val sess = PlannerEngine.expandBenchmark(defs.benchmarks.first(), defs)
        assertEquals("Angie", sess.dayLabel)
        assertEquals("circuit", sess.blocks.first().blockType)
        assertEquals(1800, sess.blocks.first().timeCapSec)
    }
}
