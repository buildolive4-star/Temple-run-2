package com.example.ui.screens

import android.app.ActivityManager
import android.content.Context
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.DisplaySettings
import androidx.compose.material.icons.filled.Inventory2
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.SportsEsports
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import com.example.R
import com.example.model.AssetStage
import com.example.model.SmartAssetConfig
import com.example.ui.components.ForgeCard
import com.example.ui.components.StatusPill
import com.example.ui.components.formatBytes
import com.example.ui.components.formatNumberCompact
import com.example.ui.theme.EmeraldFps
import com.example.ui.theme.EmeraldFpsContainer
import com.example.ui.theme.ForgeAmber
import com.example.ui.theme.ForgeAmberContainer
import com.example.ui.theme.ObsidianBg
import com.example.ui.theme.ObsidianOutline
import com.example.ui.theme.ObsidianSurface
import com.example.ui.theme.ObsidianSurfaceHigh
import com.example.ui.theme.WireframeCyan
import com.example.ui.theme.WireframeCyanContainer
import com.example.viewmodel.StudioUiState

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GameShellPagesScreen(
    state: StudioUiState,
    onBack: () -> Unit,
    onOpenPipelineForApk: () -> Unit,
    onOpenUpload: () -> Unit,
    onUpdateSmartConfig: ((SmartAssetConfig) -> SmartAssetConfig) -> Unit
) {
    var activeTab by remember { mutableIntStateOf(0) }
    val tabs = listOf("Main Menu", "Loadout", "Graphics", "HUD & RAM")

    Scaffold(
        containerColor = ObsidianBg,
        topBar = {
            TopAppBar(
                title = {
                    Column {
                        Text("Game UI Pages", style = MaterialTheme.typography.titleMedium)
                        Text(
                            "Non-Engine Menu, Loadout, Graphics & HUD Shell",
                            style = MaterialTheme.typography.labelSmall,
                            color = ForgeAmber
                        )
                    }
                },
                navigationIcon = {
                    IconButton(
                        onClick = onBack,
                        modifier = Modifier.testTag("game_shell_back_button")
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "Back to Studio"
                        )
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = ObsidianBg,
                    titleContentColor = MaterialTheme.colorScheme.onBackground
                )
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
        ) {
            TabRow(
                selectedTabIndex = activeTab,
                containerColor = ObsidianSurface,
                contentColor = WireframeCyan
            ) {
                tabs.forEachIndexed { index, title ->
                    Tab(
                        selected = activeTab == index,
                        onClick = { activeTab = index },
                        text = {
                            Text(
                                text = title,
                                style = MaterialTheme.typography.labelLarge,
                                maxLines = 1
                            )
                        },
                        modifier = Modifier.testTag("game_shell_tab_$index")
                    )
                }
            }

            when (activeTab) {
                0 -> GameMainMenuPage(
                    state = state,
                    onOpenLoadout = { activeTab = 1 },
                    onOpenGraphics = { activeTab = 2 },
                    onOpenHud = { activeTab = 3 },
                    onOpenPipelineForApk = onOpenPipelineForApk
                )
                1 -> GameLoadoutLibraryPage(
                    state = state,
                    onOpenUpload = onOpenUpload
                )
                2 -> GameGraphicsSettingsPage(
                    config = state.smartConfig,
                    onUpdateSmartConfig = onUpdateSmartConfig
                )
                3 -> GameHudTelemetryPage(
                    config = state.smartConfig
                )
            }
        }
    }
}

@Composable
private fun GameMainMenuPage(
    state: StudioUiState,
    onOpenLoadout: () -> Unit,
    onOpenGraphics: () -> Unit,
    onOpenHud: () -> Unit,
    onOpenPipelineForApk: () -> Unit
) {
    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("game_main_menu_page"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(270.dp)
                    .clip(MaterialTheme.shapes.large)
            ) {
                Image(
                    painter = painterResource(id = R.drawable.img_studio_hero_1796502915123),
                    contentDescription = "Game Title Key Art",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.verticalGradient(
                                listOf(
                                    ObsidianBg.copy(alpha = 0.2f),
                                    ObsidianBg.copy(alpha = 0.65f),
                                    ObsidianBg.copy(alpha = 0.96f)
                                )
                            )
                        )
                )
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(20.dp),
                    verticalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        StatusPill(
                            text = "GODOT 4 VULKAN",
                            accent = WireframeCyan,
                            container = WireframeCyanContainer
                        )
                        StatusPill(
                            text = "${state.smartConfig.targetFps} FPS TARGET",
                            accent = EmeraldFps,
                            container = EmeraldFpsContainer
                        )
                    }

                    Column {
                        Text(
                            text = "ASSETFORGE REALM",
                            style = MaterialTheme.typography.displaySmall,
                            color = MaterialTheme.colorScheme.onBackground
                        )
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(
                            text = "High-Fidelity Mobile 3D Shell • ${state.optimizedModelCount} Optimized Assets Ready",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
        }

        item {
            Button(
                onClick = onOpenPipelineForApk,
                colors = ButtonDefaults.buttonColors(containerColor = ForgeAmber),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(54.dp)
                    .testTag("game_menu_launch_apk_button")
            ) {
                Icon(Icons.Filled.PlayArrow, contentDescription = null, modifier = Modifier.size(22.dp))
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "Launch / Build Playable Godot APK",
                    style = MaterialTheme.typography.titleMedium
                )
            }
        }

        item {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                MenuActionCard(
                    title = "World & Asset Loadout",
                    subtitle = "Browse optimized 3D characters, trees, buildings, vehicles & LOD tiers",
                    icon = Icons.Filled.Inventory2,
                    onClick = onOpenLoadout,
                    testTag = "game_menu_loadout_card"
                )
                MenuActionCard(
                    title = "Graphics & Quality Settings",
                    subtitle = "Vulkan presets, ASTC textures, shadow range & Hero detail lock",
                    icon = Icons.Filled.DisplaySettings,
                    onClick = onOpenGraphics,
                    testTag = "game_menu_graphics_card"
                )
                MenuActionCard(
                    title = "Performance HUD & Device RAM",
                    subtitle = "Inspect this phone's live RAM headroom & 60 FPS overlay preview",
                    icon = Icons.Filled.Speed,
                    onClick = onOpenHud,
                    testTag = "game_menu_hud_card"
                )
            }
        }
    }
}

@Composable
private fun MenuActionCard(
    title: String,
    subtitle: String,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    onClick: () -> Unit,
    testTag: String
) {
    ForgeCard(
        containerColor = ObsidianSurfaceHigh,
        onClick = onClick,
        modifier = Modifier.testTag(testTag)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(
                imageVector = icon,
                contentDescription = title,
                tint = WireframeCyan,
                modifier = Modifier.size(26.dp)
            )
            Spacer(modifier = Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurface)
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun GameLoadoutLibraryPage(
    state: StudioUiState,
    onOpenUpload: () -> Unit
) {
    var selectedLodTier by remember { mutableStateOf("LOD 0") }
    val lodTiers = listOf("LOD 0" to "50K–100K", "LOD 1" to "15K–40K", "LOD 2" to "3K–15K", "LOD 3" to "Billboard")
    val processedAssets = remember(state.assets) {
        state.assets.filter { it.stage == AssetStage.PROCESSED }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("game_loadout_page"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            ForgeCard(containerColor = ObsidianSurfaceHigh) {
                Text(
                    text = "Active LOD Distance Preview Tier",
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurface
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    lodTiers.forEach { (tier, budget) ->
                        FilterChip(
                            selected = selectedLodTier == tier,
                            onClick = { selectedLodTier = tier },
                            label = { Text(tier, style = MaterialTheme.typography.labelSmall) },
                            colors = FilterChipDefaults.filterChipColors(
                                selectedContainerColor = WireframeCyanContainer,
                                selectedLabelColor = WireframeCyan
                            ),
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
                Spacer(modifier = Modifier.height(6.dp))
                val activeBudget = lodTiers.first { it.first == selectedLodTier }.second
                Text(
                    text = "Selected budget for $selectedLodTier: $activeBudget triangles • Auto-scene placement remains OFF until you place assets inside Godot.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }

        if (processedAssets.isEmpty()) {
            item {
                ForgeCard {
                    Text(
                        text = "Asset Library Slots Empty",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Optimized GLB models from processed/models/ will appear here automatically once uploaded and processed by Smart Asset Engine.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    OutlinedButton(
                        onClick = onOpenUpload,
                        modifier = Modifier.fillMaxWidth().height(46.dp)
                    ) {
                        Text("Go to Asset Uploader")
                    }
                }
            }
        } else {
            items(processedAssets, key = { it.path }) { asset ->
                ForgeCard {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            imageVector = Icons.Filled.SportsEsports,
                            contentDescription = asset.name,
                            tint = ForgeAmber,
                            modifier = Modifier.size(24.dp)
                        )
                        Spacer(modifier = Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(asset.name, style = MaterialTheme.typography.titleSmall)
                            Text(
                                "${asset.category.displayName} • ${formatBytes(asset.sizeBytes)} • ${asset.category.textureResolution}",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        StatusPill(
                            text = selectedLodTier,
                            accent = WireframeCyan,
                            container = WireframeCyanContainer
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun GameGraphicsSettingsPage(
    config: SmartAssetConfig,
    onUpdateSmartConfig: ((SmartAssetConfig) -> SmartAssetConfig) -> Unit
) {
    var preset by remember { mutableStateOf("60 FPS High") }
    val presets = listOf("Ultra Quality", "60 FPS High", "4 GB RAM Safe")

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("game_graphics_page"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            ForgeCard(containerColor = ObsidianSurfaceHigh) {
                Text("Mobile Vulkan Graphics Preset", style = MaterialTheme.typography.titleMedium)
                Spacer(modifier = Modifier.height(10.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    presets.forEach { p ->
                        FilterChip(
                            selected = preset == p,
                            onClick = {
                                preset = p
                                when (p) {
                                    "Ultra Quality" -> onUpdateSmartConfig {
                                        it.copy(targetFps = 60, preserveHeroQuality = true, adaptiveShadowDistance = false)
                                    }
                                    "60 FPS High" -> onUpdateSmartConfig {
                                        it.copy(targetFps = 60, preserveHeroQuality = true, adaptiveShadowDistance = true, autoDistantLod = true)
                                    }
                                    "4 GB RAM Safe" -> onUpdateSmartConfig {
                                        it.copy(targetFps = 60, autoDistantLod = true, dynamicObjectCulling = true, adaptiveParticleDensity = true)
                                    }
                                }
                            },
                            label = { Text(p, style = MaterialTheme.typography.labelSmall) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
            }
        }

        item {
            ForgeCard {
                GraphicsSwitchRow(
                    title = "Hero Character Quality Lock",
                    subtitle = "Protects hero silhouette & 2K ASTC textures from dynamic downgrade",
                    checked = config.preserveHeroQuality,
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(preserveHeroQuality = v) } }
                )
                GraphicsSwitchRow(
                    title = "Dynamic Distant LOD Scaling",
                    subtitle = "Automatically activates LOD 2 & Billboard when frame time spikes",
                    checked = config.autoDistantLod,
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(autoDistantLod = v) } }
                )
                GraphicsSwitchRow(
                    title = "Adaptive Shadow Distance",
                    subtitle = "Reduces distant shadow cascade range before lowering mesh detail",
                    checked = config.adaptiveShadowDistance,
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(adaptiveShadowDistance = v) } }
                )
                GraphicsSwitchRow(
                    title = "Adaptive Particle Density",
                    subtitle = "Throttles background FX to keep frame pacing steady at 60 FPS",
                    checked = config.adaptiveParticleDensity,
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(adaptiveParticleDensity = v) } }
                )
            }
        }
    }
}

@Composable
private fun GraphicsSwitchRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleSmall)
            Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Spacer(modifier = Modifier.width(10.dp))
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}

@Composable
private fun GameHudTelemetryPage(config: SmartAssetConfig) {
    val context = LocalContext.current
    val memoryInfo = remember(context) {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        ActivityManager.MemoryInfo().also { am.getMemoryInfo(it) }
    }
    val totalRamGb = memoryInfo.totalMem / (1024.0 * 1024.0 * 1024.0)
    val availRamGb = memoryInfo.availMem / (1024.0 * 1024.0 * 1024.0)
    val usedRatio = ((totalRamGb - availRamGb) / totalRamGb.coerceAtLeast(0.1)).toFloat().coerceIn(0f, 1f)
    val meetsRamTarget = totalRamGb >= 3.5

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("game_hud_page"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            ForgeCard(
                containerColor = ObsidianSurfaceHigh,
                borderColor = if (meetsRamTarget) EmeraldFps.copy(alpha = 0.55f) else ForgeAmber.copy(alpha = 0.55f)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Filled.Memory, contentDescription = null, tint = WireframeCyan)
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Live Android Device RAM", style = MaterialTheme.typography.titleMedium)
                    }
                    StatusPill(
                        text = if (meetsRamTarget) "TARGET READY" else "LOW RAM",
                        accent = if (meetsRamTarget) EmeraldFps else ForgeAmber,
                        container = if (meetsRamTarget) EmeraldFpsContainer else ForgeAmberContainer
                    )
                }
                Spacer(modifier = Modifier.height(12.dp))
                Text(
                    text = String.format("%.2f GB Available / %.2f GB Total", availRamGb, totalRamGb),
                    style = MaterialTheme.typography.headlineSmall,
                    color = WireframeCyan
                )
                Spacer(modifier = Modifier.height(8.dp))
                LinearProgressIndicator(
                    progress = { usedRatio },
                    modifier = Modifier.fillMaxWidth().height(8.dp).clip(RoundedCornerShape(4.dp)),
                    color = if (usedRatio > 0.85f) ForgeAmber else EmeraldFps,
                    trackColor = ObsidianOutline
                )
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                    text = "Project Requirement: ${config.targetRamRange} RAM • Frame budget: ${String.format("%.1f ms", 1000.0 / config.targetFps)} per frame at ${config.targetFps} FPS.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }

        item {
            ForgeCard {
                Text("In-Game Performance Manager HUD Preview", style = MaterialTheme.typography.titleMedium)
                Spacer(modifier = Modifier.height(10.dp))
                Surface(
                    color = ObsidianBg,
                    shape = MaterialTheme.shapes.small,
                    border = BorderStroke(1.dp, WireframeCyan.copy(alpha = 0.4f)),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        modifier = Modifier.padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        HudRow("TARGET FPS", "${config.targetFps} FPS (Mobile Vulkan)")
                        HudRow("MAX MESH BUDGET", "${formatNumberCompact(config.characterTargetTriangles)} (Override ≤ ${formatNumberCompact(config.qualityOverrideCapTriangles)})")
                        HudRow("DISTANT LOD BIAS", if (config.autoDistantLod) "ACTIVE (LOD 0 → Billboard)" else "FIXED")
                        HudRow("OBJECT CULLING", if (config.dynamicObjectCulling) "FRUSTUM + DISTANCE ON" else "MANUAL")
                        HudRow("TEXTURE FORMAT", if (config.astcTextureCompression) "ASTC Hardware Compressed" else "ETC2")
                        HudRow("HERO QUALITY", if (config.preserveHeroQuality) "LOCKED HIGH" else "ADAPTIVE")
                    }
                }
            }
        }
    }
}

@Composable
private fun HudRow(label: String, value: String) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(value, style = MaterialTheme.typography.labelMedium, color = WireframeCyan)
    }
}
