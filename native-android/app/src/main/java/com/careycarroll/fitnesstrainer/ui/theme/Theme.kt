package com.careycarroll.fitnesstrainer.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance

object AppColors {
    val DarkBg = Color(0xFF12161C)
    val DarkSurface = Color(0xFF1E2632)
    val DarkSurfaceRaised = Color(0xFF273140)
    val DarkBorder = Color(0xFF364354)
    val DarkText = Color(0xFFE6EDF3)
    val DarkMuted = Color(0xFF9AA7B4)
    val Accent = Color(0xFF4C9AFF)
    val AccentInk = Color(0xFF08121F)
    val Success = Color(0xFF4ADE80)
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

private val BlackoutColorScheme = darkColorScheme(
    primary = Color(0xFF4C9AFF),
    onPrimary = Color(0xFF000000),
    background = Color(0xFF000000),
    onBackground = Color(0xFFF0F4F8),
    surface = Color(0xFF0A0A0C),
    onSurface = Color(0xFFF0F4F8),
    surfaceVariant = Color(0xFF141418),
    onSurfaceVariant = Color(0xFF9CA3AF),
    outline = Color(0xFF26262C),
    error = AppColors.Error
)

private val DarkGreyColorScheme = darkColorScheme(
    primary = Color(0xFFA1A1AA),
    onPrimary = Color(0xFF111113),
    background = Color(0xFF18181B),
    onBackground = Color(0xFFF4F4F5),
    surface = Color(0xFF222227),
    onSurface = Color(0xFFF4F4F5),
    surfaceVariant = Color(0xFF2D2D34),
    onSurfaceVariant = Color(0xFFA1A1AA),
    outline = Color(0xFF3F3F48),
    error = AppColors.Error
)

enum class AppAccentColor(
    val key: String,
    val label: String,
    val primary: Color,
    val onPrimary: Color
) {
    BLUE("blue", "Blue", Color(0xFF4C9AFF), Color(0xFF08121F)),
    RED("red", "Red", Color(0xFFEF4444), Color(0xFFFFFFFF)),
    YELLOW("yellow", "Yellow", Color(0xFFF0B429), Color(0xFF1A1200)),
    GREEN("green", "Green", Color(0xFF3FB950), Color(0xFF06160A)),
    ORANGE("orange", "Orange", Color(0xFFFF8C42), Color(0xFF1F0D00)),
    PURPLE("purple", "Purple", Color(0xFFB388FF), Color(0xFF120822)),
    WHITE("white", "White", Color(0xFFE6EDF3), Color(0xFF090B0E)),
    CUSTOM("custom", "Custom", Color(0xFFEF4444), Color(0xFFFFFFFF));

    companion object {
        fun fromKey(key: String?): AppAccentColor =
            entries.firstOrNull { it.key == key } ?: BLUE

        fun parseHexOrNull(hex: String?): Color? {
            val clean = hex?.trim()?.removePrefix("#") ?: return null
            if (clean.length != 6) return null
            val rgb = clean.toLongOrNull(16) ?: return null
            return Color((0xFF000000L or rgb).toInt())
        }

        fun resolve(accent: AppAccentColor, customHex: String?): Pair<Color, Color> {
            if (accent != CUSTOM) return accent.primary to accent.onPrimary
            val primary = parseHexOrNull(customHex) ?: CUSTOM.primary
            val onPrimary = if (primary.luminance() > 0.5f) Color(0xFF090B0E) else Color(0xFFFFFFFF)
            return primary to onPrimary
        }
    }
}

enum class AppColorTheme(
    val key: String,
    val label: String,
    val subtitle: String,
    val scheme: androidx.compose.material3.ColorScheme
) {
    SLATE_BLUE("slate_blue", "Slate", "Deep navy slate background", DarkColorScheme),
    BLACKOUT("blackout", "Blackout", "Pure black AMOLED background", BlackoutColorScheme),
    DARK_GREY("dark_grey", "Dark Grey", "Neutral graphite background", DarkGreyColorScheme);

    fun withAccent(accent: AppAccentColor, customHex: String? = null): androidx.compose.material3.ColorScheme {
        val (p, onP) = AppAccentColor.resolve(accent, customHex)
        return scheme.copy(primary = p, onPrimary = onP)
    }

    companion object {
        fun fromKey(key: String?): AppColorTheme =
            entries.firstOrNull { it.key == key } ?: SLATE_BLUE
    }
}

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
    colorTheme: AppColorTheme = AppColorTheme.SLATE_BLUE,
    accentColor: AppAccentColor = AppAccentColor.BLUE,
    customAccentHex: String? = null,
    content: @Composable () -> Unit
) {
    val (p, onP) = AppAccentColor.resolve(accentColor, customAccentHex)
    MaterialTheme(
        colorScheme = if (darkTheme) {
            colorTheme.withAccent(accentColor, customAccentHex)
        } else {
            LightColorScheme.copy(primary = p, onPrimary = onP)
        },
        content = content
    )
}
