package com.careycarroll.fitnesstrainer.ui.planner

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier

@Composable
fun PlannerScreen(
    vm: PlannerViewModel,
    showWodMode: Boolean,
    onOpenSession: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    PlannerContent(
        controller = vm.sharedController,
        showWodMode = showWodMode,
        onOpenSession = onOpenSession,
        modifier = modifier
    )
}

@Composable
fun ProgramsLibraryScreen(
    vm: PlannerViewModel,
    onOpenedProgram: () -> Unit,
    modifier: Modifier = Modifier
) {
    val defs by vm.sharedController.defs.collectAsState()
    val currentProgram by vm.sharedController.program.collectAsState()
    ProgramsLibraryContent(
        defs = defs,
        currentProgram = currentProgram,
        onOpenStaticProgram = { id ->
            vm.sharedController.loadStaticProgram(id)
            onOpenedProgram()
        },
        onOpenAssetProgram = { prog ->
            vm.sharedController.loadAssetStaticProgram(prog)
            onOpenedProgram()
        },
        modifier = modifier
    )
}
