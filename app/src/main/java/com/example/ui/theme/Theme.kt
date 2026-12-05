package com.example.ui.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp

private val AssetForgeColorScheme = darkColorScheme(
    primary = WireframeCyan,
    onPrimary = WireframeCyanDark,
    primaryContainer = WireframeCyanContainer,
    onPrimaryContainer = OnWireframeCyanContainer,
    secondary = ForgeAmber,
    onSecondary = ForgeAmberDark,
    secondaryContainer = ForgeAmberContainer,
    onSecondaryContainer = OnForgeAmberContainer,
    tertiary = EmeraldFps,
    onTertiary = ObsidianBg,
    tertiaryContainer = EmeraldFpsContainer,
    onTertiaryContainer = OnEmeraldFpsContainer,
    error = CrimsonAlert,
    onError = ObsidianBg,
    errorContainer = CrimsonAlertContainer,
    onErrorContainer = OnCrimsonAlertContainer,
    background = ObsidianBg,
    onBackground = SlateInk,
    surface = ObsidianSurface,
    onSurface = SlateInk,
    surfaceVariant = ObsidianSurfaceHigh,
    onSurfaceVariant = SlateInkSecondary,
    surfaceContainerLowest = ObsidianBg,
    surfaceContainerLow = ObsidianSurface,
    surfaceContainer = ObsidianSurfaceHigh,
    surfaceContainerHigh = ObsidianSurfaceHighest,
    surfaceContainerHighest = ObsidianSurfaceHighest,
    outline = ObsidianOutline,
    outlineVariant = ObsidianOutlineSubtle
)

val AssetForgeShapes = Shapes(
    extraSmall = RoundedCornerShape(6.dp),
    small = RoundedCornerShape(10.dp),
    medium = RoundedCornerShape(16.dp),
    large = RoundedCornerShape(22.dp),
    extraLarge = RoundedCornerShape(28.dp)
)

@Composable
fun AssetForgeTheme(
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = AssetForgeColorScheme,
        typography = Typography,
        shapes = AssetForgeShapes,
        content = content
    )
}
