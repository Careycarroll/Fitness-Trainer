package com.careycarroll.fitnesstrainer

import com.careycarroll.fitnesstrainer.data.seed.CatalogSeeder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CatalogSeedTest {
    @Test
    fun parseSeedJson_decodesShippedExerciseShape() {
        val sample = """
            {
              "schemaVersion": 1,
              "exercises": [
                {
                  "id": "back-squat",
                  "name": "Back Squat",
                  "pattern": "squat",
                  "equipment": ["barbell", "rack"],
                  "primaryMuscles": ["quads", "glutes"],
                  "secondaryMuscles": ["adductors"],
                  "restSeconds": 180,
                  "warmupRequired": true,
                  "unilateral": false,
                  "trackingType": "weight_reps",
                  "scoring": "load"
                }
              ]
            }
        """.trimIndent()

        val parsed = CatalogSeeder.parseSeedJson(sample)
        assertEquals(1, parsed.size)
        val sq = parsed.first()
        assertEquals("back-squat", sq.id)
        assertEquals("Back Squat", sq.name)
        assertEquals(180, sq.restSeconds)
        assertTrue(sq.warmupRequired)
    }
}
