package com.careycarroll.fitnesstrainer.ios

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.window.ComposeUIViewController
import com.careycarroll.fitnesstrainer.data.AppleUserDefaultsRepository
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.ui.planner.ProgramsLibraryContent
import com.careycarroll.fitnesstrainer.ui.planner.SharedPlannerController
import com.careycarroll.fitnesstrainer.ui.theme.FitnessTrainerTheme
import platform.UIKit.UIViewController

fun MainViewController(defs: EngineDefs? = null): UIViewController = ComposeUIViewController {
    FitnessTrainerTheme {
        val repo = remember { AppleUserDefaultsRepository() }
        val scope = rememberCoroutineScope()
        val controller = remember {
            SharedPlannerController(repo, scope).apply {
                if (defs != null) initWithDefs(defs)
            }
        }
        val loadedDefs by controller.defs.collectAsState()
        val program by controller.program.collectAsState()
        Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            ProgramsLibraryContent(
                defs = loadedDefs,
                currentProgram = program,
                onOpenStaticProgram = { controller.loadStaticProgram(it) },
                onOpenAssetProgram = { controller.loadAssetStaticProgram(it) }
            )
        }
    }
}
