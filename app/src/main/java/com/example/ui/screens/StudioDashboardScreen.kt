package com.example.ui.screens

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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.CloudDone
import androidx.compose.material.icons.filled.CloudOff
import androidx.compose.material.icons.filled.CloudUpload
import androidx.compose.material.icons.filled.FolderZip
import androidx.compose.material.icons.filled.Layers
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.RocketLaunch
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.SportsEsports
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import com.example.R
import com.example.ui.components.ForgeCard
import com.example.ui.components.MetricTile
import com.example.ui.components.SectionHeader
import com.example.ui.components.StatusPill
import com.example.ui.components.formatNumberCompact
import com.example.ui.components.statusColors
import com.example.ui.theme.EmeraldFps
import com.example.ui.theme.EmeraldFpsContainer
import com.example.ui.theme.ForgeAmber
import com.example.ui.theme.ForgeAmberContainer
import com.example.ui.theme.ObsidianBg
import com.example.ui.theme.ObsidianOutline
import com.example.ui.theme.ObsidianSurfaceHigh
import com.example.ui.theme.WireframeCyan
import com.example.ui.theme.WireframeCyanContainer
import com.example.viewmodel.StudioUiState

@Composable
fun StudioDashboardScreen(
    state: StudioUiState,
    onRefresh: () -> Unit,
    onNavigateToUpload: () -> Unit,
    onNavigateToPipeline: () -> Unit,
    onNavigateToRules: () -> Unit,
    onNavigateToGameShell: () -> Unit,
    onBootstrapRepo: () -> Unit,
    onTriggerApkBuild: () -> Unit
) {
    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("studio_dashboard_list"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // Hero Viewport Banner
        item {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(210.dp)
                    .clip(MaterialTheme.shapes.large)
            ) {
                Image(
                    painter = painterResource(id = R.drawable.img_studio_hero_1796502915123),
                    contentDescription = "AssetForge 3D Studio Viewport",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.verticalGradient(
                                colors = listOf(
                                    ObsidianBg.copy(alpha = 0.25f),
                                    ObsidianBg.copy(alpha = 0.72f),
                                    ObsidianBg.copy(alpha = 0.96f)
                                )
                            )
                        )
                )
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(18.dp),
                    verticalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        StatusPill(
                            text = if (state.gitHubConfig.isConnected) {
                                state.gitHubConfig.fullRepoPath
                            } else {
                                "GitHub Setup Required"
                            },
                            accent = if (state.gitHubConfig.isConnected) EmeraldFps else ForgeAmber,
                            container = if (state.gitHubConfig.isConnected) EmeraldFpsContainer else ForgeAmberContainer
                        )
                        IconButton(
                            onClick = onRefresh,
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("dashboard_refresh_button")
                        ) {
                            if (state.isLoading) {
                                CircularProgressIndicator(
                                    modifier = Modifier.size(20.dp),
                                    strokeWidth = 2.dp,
                                    color = WireframeCyan
                                )
                            } else {
                                Icon(
                                    imageVector = Icons.Filled.Refresh,
                                    contentDescription = "Sync GitHub repository",
                                    tint = WireframeCyan
                                )
                            }
                        }
                    }

                    Column {
                        Text(
                            text = "SMART ASSET ENGINE",
                            style = MaterialTheme.typography.labelMedium,
                            color = WireframeCyan
                        )
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(
                            text = "Godot 4 Mobile Studio",
                            style = MaterialTheme.typography.headlineMedium,
                            color = MaterialTheme.colorScheme.onBackground
                        )
                        Spacer(modifier = Modifier.height(6.dp))
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            MiniSpecChip("Vulkan Mobile")
                            MiniSpecChip("${state.smartConfig.targetFps} FPS")
                            MiniSpecChip("${state.smartConfig.targetRamRange} RAM")
                            MiniSpecChip("100K+ Smart")
                        }
                    }
                }
            }
        }

        // Connection / Bootstrap Callout if not connected or not bootstrapped
        if (!state.gitHubConfig.isConnected) {
            item {
                ForgeCard(
                    containerColor = ObsidianSurfaceHigh,
                    borderColor = ForgeAmber.copy(alpha = 0.6f)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Filled.CloudOff,
                            contentDescription = "Repository disconnected",
                            tint = ForgeAmber,
                            modifier = Modifier.size(26.dp)
                        )
                        Spacer(modifier = Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Connect Your GitHub Repository",
                                style = MaterialTheme.typography.titleMedium,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                            Text(
                                text = "Link your repo + Personal Access Token once to auto-scaffold Godot 4, Blender scripts, and GitHub Actions.",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(12.dp))
                    Button(
                        onClick = onNavigateToRules,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                            .testTag("dashboard_connect_repo_button")
                    ) {
                        Icon(Icons.Filled.Tune, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Configure GitHub Connection")
                    }
                }
            }
        } else if (!state.isRepoBootstrapped) {
            item {
                ForgeCard(
                    containerColor = ObsidianSurfaceHigh,
                    borderColor = WireframeCyan.copy(alpha = 0.6f)
                ) {
                    Text(
                        text = "One-Tap Repo Bootstrap Ready",
                        style = MaterialTheme.typography.titleMedium,
                        color = WireframeCyan
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Push project.godot, 6 GDScript managers, Python/Blender Smart Asset Engine, and all 3 GitHub Actions workflows directly to ${state.gitHubConfig.fullRepoPath}.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    if (state.bootstrapProgress != null) {
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(
                            text = state.bootstrapProgress,
                            style = MaterialTheme.typography.labelMedium,
                            color = ForgeAmber
                        )
                    }
                    Spacer(modifier = Modifier.height(12.dp))
                    Button(
                        onClick = onBootstrapRepo,
                        enabled = !state.isLoading,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                            .testTag("dashboard_bootstrap_button")
                    ) {
                        Icon(Icons.Filled.RocketLaunch, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Bootstrap Complete Project Architecture")
                    }
                }
            }
        }

        // KPI Telemetry Grid
        item {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    MetricTile(
                        label = "OPTIMIZED ASSETS",
                        value = state.optimizedModelCount.toString(),
                        hint = "${state.incomingCount} in incoming queue",
                        icon = Icons.Filled.Layers,
                        accent = WireframeCyan,
                        modifier = Modifier.weight(1f)
                    )
                    MetricTile(
                        label = "ORIGINALS VAULT",
                        value = state.vaultOriginalCount.toString(),
                        hint = if (state.smartConfig.preserveOriginalModels) "Always Preserved" else "Backup Off",
                        icon = Icons.Filled.FolderZip,
                        accent = ForgeAmber,
                        modifier = Modifier.weight(1f)
                    )
                }
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    MetricTile(
                        label = "TRIANGLE TARGET",
                        value = formatNumberCompact(state.smartConfig.characterTargetTriangles),
                        hint = "Override up to ${formatNumberCompact(state.smartConfig.qualityOverrideCapTriangles)}",
                        icon = Icons.Filled.Memory,
                        accent = EmeraldFps,
                        modifier = Modifier.weight(1f)
                    )
                    MetricTile(
                        label = "APK BUILDS",
                        value = state.apkReleases.size.toString(),
                        hint = "${state.smartConfig.preferredGlbMinMb}–${state.smartConfig.preferredGlbMaxMb} MB pref GLB",
                        icon = Icons.Filled.Speed,
                        accent = WireframeCyan,
                        modifier = Modifier.weight(1f)
                    )
                }
            }
        }

        // Quick Actions including Game UI Pages Shell
        item {
            SectionHeader(
                title = "Studio Pages & Actions",
                subtitle = "All non-engine game screens, upload flows, and build controls"
            )
        }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    ActionTileCard(
                        title = "Game UI Shell",
                        subtitle = "Title, Loadout & HUD Pages",
                        icon = Icons.Filled.SportsEsports,
                        accent = ForgeAmber,
                        testTag = "quick_game_shell_card",
                        onClick = onNavigateToGameShell,
                        modifier = Modifier.weight(1f)
                    )
                    ActionTileCard(
                        title = "Upload 3D Asset",
                        subtitle = "GLB, FBX, OBJ, Texture",
                        icon = Icons.Filled.CloudUpload,
                        accent = WireframeCyan,
                        testTag = "quick_upload_card",
                        onClick = onNavigateToUpload,
                        modifier = Modifier.weight(1f)
                    )
                }
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    ActionTileCard(
                        title = "Code Blueprints",
                        subtitle = "${state.blueprints.size} Godot + Python + YML",
                        icon = Icons.Filled.Build,
                        accent = EmeraldFps,
                        testTag = "quick_pipeline_card",
                        onClick = onNavigateToPipeline,
                        modifier = Modifier.weight(1f)
                    )
                    ActionTileCard(
                        title = "Build Android APK",
                        subtitle = "Dispatch build_apk.yml",
                        icon = Icons.Filled.PlayArrow,
                        accent = WireframeCyan,
                        testTag = "quick_apk_build_card",
                        onClick = onTriggerApkBuild,
                        modifier = Modifier.weight(1f)
                    )
                }
            }
        }

        // 5-Phase Roadmap Status
        item {
            SectionHeader(
                title = "5-Phase Architecture Roadmap",
                subtitle = "Fixed milestones for Godot 4 Mobile + Smart Asset Engine"
            )
        }
        item {
            val phases = listOf(
                Triple("Phase 1", "Godot 4 Starter Project", state.isRepoBootstrapped),
                Triple("Phase 2", "Smart Asset Engine (Blender + Python)", state.isRepoBootstrapped),
                Triple("Phase 3", "Automatic LOD 0–3 + ASTC Textures", state.optimizedModelCount > 0),
                Triple("Phase 4", "60 FPS Performance & Quality Manager", state.isRepoBootstrapped),
                Triple("Phase 5", "GitHub Automatic APK Builder", state.apkReleases.isNotEmpty())
            )
            ForgeCard {
                phases.forEachIndexed { idx, (phase, name, done) ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            imageVector = if (done) Icons.Filled.CheckCircle else Icons.Filled.CloudDone,
                            contentDescription = name,
                            tint = if (done) EmeraldFps else MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.size(20.dp)
                        )
                        Spacer(modifier = Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = phase,
                                style = MaterialTheme.typography.labelMedium,
                                color = if (done) EmeraldFps else WireframeCyan
                            )
                            Text(
                                text = name,
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                        }
                        StatusPill(
                            text = if (done) "ACTIVE" else "READY",
                            accent = if (done) EmeraldFps else WireframeCyan,
                            container = if (done) EmeraldFpsContainer else WireframeCyanContainer
                        )
                    }
                    if (idx < phases.lastIndex) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(1.dp)
                                .background(ObsidianOutline.copy(alpha = 0.5f))
                        )
                    }
                }
            }
        }

        // Recent GitHub Actions Runs
        item {
            SectionHeader(
                title = "Recent Pipeline Runs",
                subtitle = "Last synced: ${state.gitHubConfig.lastSyncedLabel}",
                trailing = {
                    OutlinedButton(
                        onClick = onNavigateToPipeline,
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                        modifier = Modifier.testTag("dashboard_view_all_runs_button")
                    ) {
                        Text("Open Pipeline", style = MaterialTheme.typography.labelLarge)
                    }
                }
            )
        }
        item {
            if (state.workflowRuns.isEmpty()) {
                ForgeCard {
                    Text(
                        text = if (state.gitHubConfig.isConnected) {
                            "No GitHub Actions runs yet. Bootstrap the repo or upload a model to incoming/ to start Smart Asset Optimizer."
                        } else {
                            "Connect your repository in Rules to monitor live asset_optimizer.yml, asset_validator.yml, and build_apk.yml runs."
                        },
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            } else {
                ForgeCard {
                    state.workflowRuns.take(4).forEachIndexed { idx, run ->
                        val badgeLabel = (run.conclusion ?: run.status).uppercase()
                        val (accent, container) = statusColors(badgeLabel)
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = run.name,
                                    style = MaterialTheme.typography.titleSmall,
                                    color = MaterialTheme.colorScheme.onSurface
                                )
                                Text(
                                    text = run.updatedAt.take(16).replace("T", " "),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                            StatusPill(text = badgeLabel, accent = accent, container = container)
                        }
                        if (idx < state.workflowRuns.take(4).lastIndex) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(1.dp)
                                    .background(ObsidianOutline.copy(alpha = 0.5f))
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun MiniSpecChip(label: String) {
    Surface(
        color = ObsidianSurfaceHigh.copy(alpha = 0.85f),
        shape = RoundedCornerShape(6.dp),
        border = BorderStroke(1.dp, ObsidianOutline)
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp)
        )
    }
}

@Composable
private fun ActionTileCard(
    title: String,
    subtitle: String,
    icon: ImageVector,
    accent: Color,
    testTag: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    ForgeCard(
        modifier = modifier.testTag(testTag),
        containerColor = ObsidianSurfaceHigh,
        borderColor = accent.copy(alpha = 0.35f),
        onClick = onClick
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Surface(
                color = accent.copy(alpha = 0.14f),
                shape = RoundedCornerShape(10.dp)
            ) {
                Icon(
                    imageVector = icon,
                    contentDescription = title,
                    tint = accent,
                    modifier = Modifier.padding(8.dp).size(20.dp)
                )
            }
            Icon(
                imageVector = Icons.AutoMirrored.Filled.ArrowForward,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.size(16.dp)
            )
        }
        Spacer(modifier = Modifier.height(12.dp))
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            color = MaterialTheme.colorScheme.onSurface
        )
        Spacer(modifier = Modifier.height(2.dp))
        Text(
            text = subtitle,
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}
