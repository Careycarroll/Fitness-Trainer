package com.careycarroll.fitnesstrainer.ui.nav

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalDrawerSheet
import androidx.compose.material3.NavigationDrawerItem
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp

enum class AppDestination(val title: String, val icon: String) {
    LOG_HOME("Workout Log", "📅"),
    CATALOG("Exercise Catalog", "📚"),
    SETTINGS("Settings", "⚙️")
}

@Composable
fun AppDrawerContent(
    current: AppDestination,
    onSelect: (AppDestination) -> Unit
) {
    ModalDrawerSheet(
        modifier = Modifier
            .width(280.dp)
            .fillMaxHeight(),
        drawerContainerColor = MaterialTheme.colorScheme.surface
    ) {
        Column(
            modifier = Modifier
                .fillMaxHeight()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Text(
                text = "Menu",
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.padding(bottom = 8.dp)
            )
            HorizontalDivider(color = MaterialTheme.colorScheme.outline)
            AppDestination.entries.forEach { dest ->
                NavigationDrawerItem(
                    label = { Text("${dest.icon}  ${dest.title}") },
                    selected = current == dest,
                    onClick = { onSelect(dest) }
                )
            }
            Spacer(modifier = Modifier.weight(1f))
            HorizontalDivider(color = MaterialTheme.colorScheme.outline)
            NavigationDrawerItem(
                label = { Text("🏠  Calendar / Home") },
                selected = false,
                onClick = { onSelect(AppDestination.LOG_HOME) },
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}
