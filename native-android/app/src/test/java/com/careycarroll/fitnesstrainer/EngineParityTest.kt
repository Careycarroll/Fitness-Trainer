package com.careycarroll.fitnesstrainer

import com.careycarroll.fitnesstrainer.engine.BenchmarkDef
import com.careycarroll.fitnesstrainer.engine.BenchmarkMovementDef
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.engine.EquipmentProfileDef
import com.careycarroll.fitnesstrainer.engine.MobilityFlowDef
import com.careycarroll.fitnesstrainer.engine.MobilityPoseDef
import com.careycarroll.fitnesstrainer.engine.PlanRequest
import com.careycarroll.fitnesstrainer.engine.PlannerEngine
import com.careycarroll.fitnesstrainer.engine.RangeDouble
import com.careycarroll.fitnesstrainer.engine.RangeInt
import com.careycarroll.fitnesstrainer.engine.SeededRng
import com.careycarroll.fitnesstrainer.engine.SplitDayDef
import com.careycarroll.fitnesstrainer.engine.SplitDef
import com.careycarroll.fitnesstrainer.engine.StyleDef
import com.careycarroll.fitnesstrainer.engine.VolumeLandmarkDef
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

    @Test
    fun chooseSplit_respectsStylePreferredSplitsAndDomain() {
        val splits = listOf(
            SplitDef("upper-lower-4", "Upper / Lower x4", 4, 4, listOf(
                SplitDayDef("Upper A", listOf("push_h", "pull_h")),
                SplitDayDef("Lower A", listOf("squat", "hinge")),
                SplitDayDef("Upper B", listOf("push_h", "pull_h")),
                SplitDayDef("Lower B", listOf("squat", "hinge"))
            )),
            SplitDef("powerlifting-4", "Powerlifting x4", 4, 4, listOf(
                SplitDayDef("Squat", listOf("squat")),
                SplitDayDef("Bench", listOf("push_h")),
                SplitDayDef("Deadlift", listOf("hinge")),
                SplitDayDef("Accessories", listOf("pull_h"))
            )),
            SplitDef("conditioning-3", "Conditioning x3", 3, 3, listOf(
                SplitDayDef("Metcon A", listOf("core")),
                SplitDayDef("Metcon B", listOf("core")),
                SplitDayDef("Metcon C", listOf("core"))
            )),
            SplitDef("mobility-3", "Mobility x3", 3, 3, listOf(
                SplitDayDef("Flow A", listOf("core")),
                SplitDayDef("Flow B", listOf("core")),
                SplitDayDef("Flow C", listOf("core"))
            ))
        )
        val pl = StyleDef(
            id = "powerlifting", name = "Powerlifting", domain = "load",
            repRange = RangeInt(1, 5), intensityBand = RangeDouble(0.75, 0.92),
            setsPerMainLift = RangeInt(3, 5),
            preferredSplits = listOf("powerlifting-4", "upper-lower-4")
        )
        val hiit = StyleDef(
            id = "hiit", name = "HIIT", domain = "time",
            repRange = RangeInt(10, 20), intensityBand = RangeDouble(0.0, 0.0),
            setsPerMainLift = RangeInt(3, 4),
            preferredSplits = listOf("conditioning-3")
        )
        val yoga = StyleDef(
            id = "yoga", name = "Yoga", domain = "mobility",
            repRange = RangeInt(1, 1), intensityBand = RangeDouble(0.0, 0.0),
            setsPerMainLift = RangeInt(1, 2)
        )

        assertEquals("powerlifting-4", PlannerEngine.chooseSplit(splits, 4, pl).id)
        assertEquals("conditioning-3", PlannerEngine.chooseSplit(splits, 3, hiit).id)
        assertEquals("mobility-3", PlannerEngine.chooseSplit(splits, 3, yoga).id)
    }

    @Test
    fun generate_respectsAvoidJointsFilter() {
        val base = sampleDefs()
        val updatedExercises = base.exercises.map { ex ->
            if (ex.id == "back-squat") ex.copy(jointLoad = listOf("knee", "low_back")) else ex
        }
        val defs = base.copy(exercises = updatedExercises)
        val req = PlanRequest(
            styleId = "hypertrophy",
            equipmentProfileId = "home",
            daysPerWeek = 2,
            blockWeeks = 2,
            avoidJoints = setOf("knee"),
            seed = 77L
        )
        val prog = PlannerEngine.generate(req, defs)
        val allExIds = prog.weeks.flatMap { it.sessions }.flatMap { it.blocks }.flatMap { it.items }.map { it.exerciseId }
        assertTrue(allExIds.isNotEmpty())
        assertTrue("back-squat should be excluded when avoiding knee", "back-squat" !in allExIds)
        assertTrue("goblet-squat should still be eligible", "goblet-squat" in allExIds)
    }

    @Test
    fun generate_mobilityStyleUsesPredefinedFlow() {
        val base = sampleDefs()
        val poses = listOf(
            EngineExerciseDef("mountain-pose", "Mountain Pose", "mobility", listOf("bodyweight"), listOf("abs"), 1, 1, 2, 5, false, true, "time", "mobility", position = "standing"),
            EngineExerciseDef("downward-dog", "Downward Dog", "mobility", listOf("bodyweight"), listOf("hamstrings"), 1, 1, 2, 5, false, true, "time", "mobility", position = "hinge")
        )
        val yoga = StyleDef(
            id = "yoga", name = "Yoga", domain = "mobility",
            repRange = RangeInt(1, 1), intensityBand = RangeDouble(0.0, 0.0),
            setsPerMainLift = RangeInt(1, 2)
        )
        val mobSplit = SplitDef("mobility-2", "Mobility x2", 2, 2, listOf(
            SplitDayDef("Flow A", listOf("mobility")),
            SplitDayDef("Flow B", listOf("mobility"))
        ))
        val flow = MobilityFlowDef(
            id = "sun-a",
            name = "Sun Salutation A",
            styles = listOf("yoga"),
            poses = listOf(
                MobilityPoseDef("mountain-pose", 20),
                MobilityPoseDef("downward-dog", 40)
            )
        )
        val defs = base.copy(
            exercises = base.exercises + poses,
            styles = base.styles + yoga,
            splits = base.splits + mobSplit,
            mobilityFlows = listOf(flow)
        )
        val req = PlanRequest(styleId = "yoga", equipmentProfileId = "db-only", daysPerWeek = 2, blockWeeks = 1, seed = 10L)
        val prog = PlannerEngine.generate(req, defs)
        val sess = prog.weeks.first().sessions.first()
        assertTrue(sess.dayLabel.contains("Sun Salutation A"))
        assertEquals("flow", sess.blocks.first().blockType)
        assertEquals(listOf(20, 40), sess.blocks.first().items.map { it.durationSec })
        assertTrue(prog.weeks.first().volume.isEmpty())
    }

    @Test
    fun generate_computesWeeklyVolumeAndGuardsMrv() {
        val base = sampleDefs()
        val landmarks = mapOf(
            "quads" to VolumeLandmarkDef(mv = 4, mev = 8, mav = 14, mrv = 6),
            "chest" to VolumeLandmarkDef(mv = 4, mev = 8, mav = 16, mrv = 22)
        )
        val defs = base.copy(landmarks = landmarks)
        val req = PlanRequest(styleId = "hypertrophy", equipmentProfileId = "home", daysPerWeek = 2, blockWeeks = 1, seed = 99L)
        val prog = PlannerEngine.generate(req, defs)
        val week = prog.weeks.first()
        val quadsVol = week.volume["quads"]
        assertTrue("quads volume should be reported", quadsVol != null && quadsVol.direct > 0)
        assertTrue("quads direct sets should be capped at or near MRV", quadsVol!!.total <= 6.0)
    }

    @Test
    fun generateDailyWod_excludesAvoidedJoints() {
        val base = sampleDefs()
        val withJoints = base.copy(
            exercises = base.exercises.map { ex ->
                when (ex.id) {
                    "back-squat" -> ex.copy(jointLoad = listOf("knee", "lower_back"))
                    "goblet-squat" -> ex.copy(jointLoad = emptyList())
                    else -> ex
                }
            },
            benchmarks = listOf(
                BenchmarkDef(
                    id = "knee-bm",
                    name = "Knee Heavy",
                    description = "Heavy squats",
                    movements = listOf(BenchmarkMovementDef("back-squat", reps = 20))
                ),
                BenchmarkDef(
                    id = "safe-bm",
                    name = "Safe WOD",
                    description = "Joint-friendly",
                    movements = listOf(BenchmarkMovementDef("goblet-squat", reps = 15))
                )
            )
        )
        val (hiitSess, _) = PlannerEngine.generateDailyWod(
            track = "hiit",
            sessionMinutes = 20,
            benchmarkId = "daily",
            equipmentProfileId = "home",
            skillLevel = 2,
            seed = 42L,
            defs = withJoints,
            avoidJoints = setOf("knee", "lower_back")
        )
        val hiitIds = hiitSess.blocks.flatMap { it.items }.map { it.exerciseId }
        assertTrue("back-squat must be excluded from HIIT WOD", "back-squat" !in hiitIds)

        val (bmSess, _) = PlannerEngine.generateDailyWod(
            track = "crossfit",
            sessionMinutes = 20,
            benchmarkId = "daily",
            equipmentProfileId = "home",
            skillLevel = 2,
            seed = 42L,
            defs = withJoints,
            avoidJoints = setOf("knee", "lower_back")
        )
        assertEquals("Safe WOD", bmSess.dayLabel)
    }
}
