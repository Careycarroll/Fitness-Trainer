package com.careycarroll.fitnesstrainer.engine

import android.content.Context

fun EngineDefs.Companion.loadFromAssets(context: Context): EngineDefs {
    fun readAsset(path: String): String =
        context.assets.open(path).bufferedReader().use { it.readText() }
    return loadFromJson(
        exercisesJson = readAsset("data/exercises.seed.json"),
        stylesJson = readAsset("data/styles.json"),
        splitsJson = readAsset("data/splits.json"),
        equipmentJson = readAsset("data/equipment.json"),
        benchmarksJson = readAsset("data/benchmarks.json"),
        landmarksJson = readAsset("data/landmarks.json"),
        mobilityFlowsJson = readAsset("data/mobility-flows.json"),
        staticProgramsJson = runCatching { readAsset("data/static_programs.json") }.getOrNull()
    )
}
