package com.careycarroll.fitnesstrainer.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

object AppColors {
    val DarkBg = Color(0xFF12161C)
    val DarkSurface = Color(0xFF1E2632)
    val DarkSurfaceRaised = Color(0xFF273140)
    val DarkBorder = Color(0xFF364354)
    val DarkText = Color(0xFFE6EDF3)
    val DarkMuted = Color(0xFF9AA7B4)
    val Accent = Color(0xFF4C9AFF)
    val AccentInk = Color(0xFF08121F)
    val Warn = Color(0xFFF0B429)
    val Error = Color(0xFFFF6B6B)

    val GroupPaletteDark = listOf(
        Color(0xFF93C5FD), Color(0xFF86EFAC), Color(0xFFFCD34D), Color(0xFFD8B4FE),
        Color(0xFFFDA4AF), Color(0xFF67E8F9), Color(0xFFBEF264), Color(0xFFF9A8D4),
        Color(0xFFA5B4FC), Color(0xFF5EEAD4), Color(0xFFFDBA74), Color(0xFFC4B5FD),
        Color(0xFF6EE7B7), Color(0xFFFDE047), Color(0xFFF0ABFC), Color(0xFF7DD3FC)
    )
}

private val DarkColorScheme = darkColorScheme(
    primary = AppColors.Accent,
    onPrimary = AppColors.AccentInk,
    background = AppColors.DarkBg,
    onBackground = AppColors.DarkText,
    surface = AppColors.DarkSurface,
    onSurface = AppColors.DarkText,
    surfaceVariant = AppColors.DarkSurfaceRaised,
    onSurfaceVariant = AppColors.DarkMuted,
    outline = AppColors.DarkBorder,
    error = AppColors.Error
)

private val LightColorScheme = lightColorScheme(
    primary = Color(0xFF2563EB),
    onPrimary = Color.White,
    background = Color(0xFFF6F8FA),
    onBackground = Color(0xFF1A212A),
    surface = Color.White,
    onSurface = Color(0xFF1A212A),
    surfaceVariant = Color(0xFFF0F4F8),
    onSurfaceVariant = Color(0xFF5B6773),
    outline = Color(0xFFD7DEE6)
)

@Composable
fun FitnessTrainerTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = if (darkTheme) DarkColorScheme else LightColorScheme,
        content = content
    )
}
