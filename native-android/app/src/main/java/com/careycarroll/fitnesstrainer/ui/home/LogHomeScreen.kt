package com.careycarroll.fitnesstrainer.ui.home

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.compose.collectAsStateWithLifecycle

@Composable
fun LogHomeScreen(
    vm: LogHomeViewModel,
    onOpenSession: (String) -> Unit,
    onCreateFromTemplate: (templateId: String, date: String, onCreated: (String) -> Unit) -> Unit,
    onNavigatePlanner: (wod: Boolean) -> Unit,
    modifier: Modifier = Modifier
) {
    val templates by vm.templates.collectAsStateWithLifecycle()
    LogHomeContent(
        controller = vm.sharedController,
        templateItems = templates.map { it.id to it.name },
        onOpenSession = onOpenSession,
        onCreateFromTemplate = onCreateFromTemplate,
        onNavigatePlanner = onNavigatePlanner,
        modifier = modifier
    )
}
