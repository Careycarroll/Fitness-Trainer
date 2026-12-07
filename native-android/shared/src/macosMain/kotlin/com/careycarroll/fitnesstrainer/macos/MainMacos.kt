package com.careycarroll.fitnesstrainer.macos

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.window.Window
import com.careycarroll.fitnesstrainer.data.AppleUserDefaultsRepository
import com.careycarroll.fitnesstrainer.ui.planner.ProgramsLibraryContent
import com.careycarroll.fitnesstrainer.ui.planner.SharedPlannerController
import com.careycarroll.fitnesstrainer.ui.theme.FitnessTrainerTheme
import platform.AppKit.NSApplication
import platform.AppKit.NSApplicationActivationPolicy

fun main() {
    val app = NSApplication.sharedApplication()
    app.setActivationPolicy(NSApplicationActivationPolicy.NSApplicationActivationPolicyRegular)
    Window("Fitness-Trainer") {
        FitnessTrainerTheme {
            val repo = remember { AppleUserDefaultsRepository() }
            val scope = rememberCoroutineScope()
            val controller = remember { SharedPlannerController(repo, scope) }
            val defs by controller.defs.collectAsState()
            val program by controller.program.collectAsState()
            Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                ProgramsLibraryContent(
                    defs = defs,
                    currentProgram = program,
                    onOpenStaticProgram = { controller.loadStaticProgram(it) },
                    onOpenAssetProgram = { controller.loadAssetStaticProgram(it) }
                )
            }
        }
    }
    app.run()
}
