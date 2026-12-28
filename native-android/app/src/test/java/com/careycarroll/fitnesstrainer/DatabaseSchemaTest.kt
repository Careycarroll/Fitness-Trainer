package com.careycarroll.fitnesstrainer

import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Verifies the exported Room schema JSON baseline and migration registry.
 *
 * When bumping [AppDatabase] from v1 -> v2:
 * 1. Increment `version = 2` in `AppDatabase.kt` (never edit `1.json`).
 * 2. Define `val MIGRATION_1_2 = object : Migration(1, 2) { override fun migrate(db: SupportSQLiteDatabase) { ... } }`
 *    and register it in [AppDatabase.ALL_MIGRATIONS].
 * 3. Add an instrumented `MigrationTestHelper` test (under `androidTest`) that creates v1 from `1.json`
 *    and runs `helper.runMigrationsAndValidate("test.db", 2, true, MIGRATION_1_2)`.
 */
class DatabaseSchemaTest {
    private val expectedTables = setOf(
        "schema_migrations",
        "exercises",
        "workout_sessions",
        "workout_blocks",
        "logged_sets",
        "performance_records",
        "plans",
        "workout_templates",
        "equipment_profiles",
        "body_metrics",
        "user_settings",
        "meal_logs",
        "meal_presets"
    )

    @Test
    fun exportedSchemaV1_existsAndContainsAllTables() {
        val path = "com.careycarroll.fitnesstrainer.data.db.AppDatabase/1.json"
        val stream = javaClass.classLoader?.getResourceAsStream(path)
        assertNotNull("Expected exported Room schema resource at $path", stream)

        val root = Json.parseToJsonElement(stream!!.bufferedReader().use { it.readText() }).jsonObject
        val database = root["database"]!!.jsonObject
        assertEquals(1, database["version"]!!.jsonPrimitive.int)

        val actualTables = database["entities"]!!.jsonArray
            .map { it.jsonObject["tableName"]!!.jsonPrimitive.content }
            .toSet()

        assertTrue(
            "Missing expected tables: ${expectedTables - actualTables}",
            actualTables.containsAll(expectedTables)
        )
        assertEquals(expectedTables.size, actualTables.size)
        assertNotNull(AppDatabase.ALL_MIGRATIONS)
    }
}
