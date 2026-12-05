package com.example.ui.screens

import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CloudSync
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.LinkOff
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.example.model.SmartAssetConfig
import com.example.ui.components.ForgeCard
import com.example.ui.components.SectionHeader
import com.example.ui.components.StatusPill
import com.example.ui.components.formatNumberCompact
import com.example.ui.theme.EmeraldFps
import com.example.ui.theme.EmeraldFpsContainer
import com.example.ui.theme.ForgeAmber
import com.example.ui.theme.ForgeAmberContainer
import com.example.ui.theme.ObsidianSurfaceHigh
import com.example.ui.theme.WireframeCyan
import com.example.viewmodel.StudioUiState
import kotlin.math.roundToInt

@Composable
fun RulesAndSettingsScreen(
    state: StudioUiState,
    onConnectGitHub: (owner: String, repo: String, branch: String, token: String) -> Unit,
    onDisconnectGitHub: () -> Unit,
    onUpdateSmartConfig: ((SmartAssetConfig) -> SmartAssetConfig) -> Unit,
    onSyncConfigToGitHub: () -> Unit
) {
    var owner by remember { mutableStateOf(state.gitHubConfig.owner) }
    var repo by remember { mutableStateOf(state.gitHubConfig.repo) }
    var branch by remember { mutableStateOf(state.gitHubConfig.branch) }
    var token by remember { mutableStateOf(state.gitHubConfig.token) }
    var showToken by remember { mutableStateOf(false) }

    LaunchedEffect(state.gitHubConfig.owner, state.gitHubConfig.repo, state.gitHubConfig.branch) {
        if (owner.isBlank() && state.gitHubConfig.owner.isNotBlank()) owner = state.gitHubConfig.owner
        if (repo.isBlank() && state.gitHubConfig.repo.isNotBlank()) repo = state.gitHubConfig.repo
        if (state.gitHubConfig.branch.isNotBlank()) branch = state.gitHubConfig.branch
        if (token.isBlank() && state.gitHubConfig.token.isNotBlank()) token = state.gitHubConfig.token
    }

    val cfg = state.smartConfig

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("rules_settings_screen"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        item {
            SectionHeader(
                title = "Engine Rules & GitHub",
                subtitle = "Connect repository and lock Smart Asset Engine budgets & quality rules"
            )
        }

        // GitHub Repository Credentials
        item {
            ForgeCard(
                containerColor = ObsidianSurfaceHigh,
                borderColor = if (state.gitHubConfig.isConnected) EmeraldFps.copy(alpha = 0.5f) else ForgeAmber.copy(alpha = 0.5f)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "GitHub Repository Connection",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    StatusPill(
                        text = if (state.gitHubConfig.isConnected) "CONNECTED" else "DISCONNECTED",
                        accent = if (state.gitHubConfig.isConnected) EmeraldFps else ForgeAmber,
                        container = if (state.gitHubConfig.isConnected) EmeraldFpsContainer else ForgeAmberContainer
                    )
                }
                Spacer(modifier = Modifier.height(10.dp))
                OutlinedTextField(
                    value = owner,
                    onValueChange = { owner = it },
                    label = { Text("GitHub Username / Org") },
                    placeholder = { Text("e.g. your-username") },
                    singleLine = true,
                    modifier = Modifier
                        .fillMaxWidth()
                        .testTag("github_owner_input")
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = repo,
                        onValueChange = { repo = it },
                        label = { Text("Repository Name") },
                        placeholder = { Text("my-godot-3d-game") },
                        singleLine = true,
                        modifier = Modifier
                            .weight(1.4f)
                            .testTag("github_repo_input")
                    )
                    OutlinedTextField(
                        value = branch,
                        onValueChange = { branch = it },
                        label = { Text("Branch") },
                        singleLine = true,
                        modifier = Modifier
                            .weight(0.8f)
                            .testTag("github_branch_input")
                    )
                }
                Spacer(modifier = Modifier.height(8.dp))
                OutlinedTextField(
                    value = token,
                    onValueChange = { token = it },
                    label = { Text("Personal Access Token (repo + workflow)") },
                    singleLine = true,
                    visualTransformation = if (showToken) VisualTransformation.None else PasswordVisualTransformation(),
                    trailingIcon = {
                        IconButton(onClick = { showToken = !showToken }) {
                            Icon(
                                imageVector = if (showToken) Icons.Filled.VisibilityOff else Icons.Filled.Visibility,
                                contentDescription = "Toggle token visibility"
                            )
                        }
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .testTag("github_token_input")
                )
                Spacer(modifier = Modifier.height(12.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = { onConnectGitHub(owner, repo, branch, token) },
                        enabled = !state.isLoading,
                        modifier = Modifier
                            .weight(1f)
                            .height(48.dp)
                            .testTag("connect_github_button")
                    ) {
                        Icon(Icons.Filled.Link, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("Verify & Connect")
                    }
                    if (state.gitHubConfig.isConnected) {
                        OutlinedButton(
                            onClick = {
                                onDisconnectGitHub()
                                token = ""
                            },
                            modifier = Modifier
                                .height(48.dp)
                                .testTag("disconnect_github_button")
                        ) {
                            Icon(Icons.Filled.LinkOff, contentDescription = "Disconnect", modifier = Modifier.size(18.dp))
                        }
                    }
                }
            }
        }

        // The 3 Core Project Decisions
        item {
            SectionHeader(
                title = "Core Architecture Decisions",
                subtitle = "Fixed Smart Asset Engine rules synced into smart_asset_config.json"
            )
        }
        item {
            ForgeCard {
                RuleToggleRow(
                    title = "1. Always Preserve Original Models",
                    description = "Keep 4M-polygon originals untouched; optimize copies only.",
                    checked = cfg.preserveOriginalModels,
                    testTag = "toggle_preserve_originals",
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(preserveOriginalModels = v) } }
                )
                RuleToggleRow(
                    title = "2. Quality Protection Override (>100K)",
                    description = "Allow above 100K triangles if aggressive reduction damages silhouette detail.",
                    checked = cfg.allowQualityOverrideAbove100k,
                    testTag = "toggle_quality_override",
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(allowQualityOverrideAbove100k = v) } }
                )
                RuleToggleRow(
                    title = "3. Auto-Add to Library Only",
                    description = "Index newly optimized models in Asset Library without auto-placing into scenes.",
                    checked = cfg.autoAddToLibraryOnly,
                    testTag = "toggle_library_only",
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(autoAddToLibraryOnly = v) } }
                )

                if (cfg.allowQualityOverrideAbove100k) {
                    Spacer(modifier = Modifier.height(8.dp))
                    BudgetSliderRow(
                        label = "Quality Override Cap",
                        value = cfg.qualityOverrideCapTriangles,
                        range = 100_000f..200_000f,
                        onChange = { next -> onUpdateSmartConfig { it.copy(qualityOverrideCapTriangles = next) } }
                    )
                }
            }
        }

        // Category Triangle Budgets
        item {
            SectionHeader(
                title = "100K Smart Triangle Budgets",
                subtitle = "Preferred GLB size 2–10 MB (soft target — never padded artificially)"
            )
        }
        item {
            ForgeCard {
                BudgetSliderRow(
                    label = "Tree (4M orig → target)",
                    value = cfg.treeTargetTriangles,
                    range = 30_000f..150_000f,
                    onChange = { v -> onUpdateSmartConfig { it.copy(treeTargetTriangles = v) } }
                )
                BudgetSliderRow(
                    label = "Character (2M orig → target)",
                    value = cfg.characterTargetTriangles,
                    range = 40_000f..150_000f,
                    onChange = { v -> onUpdateSmartConfig { it.copy(characterTargetTriangles = v) } }
                )
                BudgetSliderRow(
                    label = "Building (800K orig → target)",
                    value = cfg.buildingTargetTriangles,
                    range = 30_000f..150_000f,
                    onChange = { v -> onUpdateSmartConfig { it.copy(buildingTargetTriangles = v) } }
                )
                BudgetSliderRow(
                    label = "Vehicle (500K orig → target)",
                    value = cfg.vehicleTargetTriangles,
                    range = 25_000f..120_000f,
                    onChange = { v -> onUpdateSmartConfig { it.copy(vehicleTargetTriangles = v) } }
                )
                BudgetSliderRow(
                    label = "Rock / Small Prop (200K orig → target)",
                    value = cfg.rockPropTargetTriangles,
                    range = 10_000f..80_000f,
                    onChange = { v -> onUpdateSmartConfig { it.copy(rockPropTargetTriangles = v) } }
                )
            }
        }

        // Texture & Performance Manager
        item {
            SectionHeader(
                title = "ASTC Textures & 60 FPS Manager",
                subtitle = "Target 4–6 GB RAM • Godot 4 Mobile Vulkan"
            )
        }
        item {
            ForgeCard {
                RuleToggleRow(
                    title = "ASTC Android Texture Compression",
                    description = "Hero 2K • Character 1K–2K • Buildings 1K • Trees 512–1K • Props 256–512",
                    checked = cfg.astcTextureCompression,
                    testTag = "toggle_astc",
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(astcTextureCompression = v) } }
                )
                RuleToggleRow(
                    title = "Preserve Normal Map Details",
                    description = "Retain high-frequency normal maps while decimating mesh polygons.",
                    checked = cfg.preserveNormalMaps,
                    testTag = "toggle_normals",
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(preserveNormalMaps = v) } }
                )
                RuleToggleRow(
                    title = "Auto Distant LOD & Object Culling",
                    description = "Step down distant meshes to LOD 2 / LOD 3 Billboard under GPU load.",
                    checked = cfg.autoDistantLod && cfg.dynamicObjectCulling,
                    testTag = "toggle_auto_lod",
                    onCheckedChange = { v ->
                        onUpdateSmartConfig { it.copy(autoDistantLod = v, dynamicObjectCulling = v) }
                    }
                )
                RuleToggleRow(
                    title = "Adaptive Shadows & Particle Density",
                    description = "Trim shadow distance and excess particles before touching hero meshes.",
                    checked = cfg.adaptiveShadowDistance && cfg.adaptiveParticleDensity,
                    testTag = "toggle_adaptive_fx",
                    onCheckedChange = { v ->
                        onUpdateSmartConfig { it.copy(adaptiveShadowDistance = v, adaptiveParticleDensity = v) }
                    }
                )
                RuleToggleRow(
                    title = "Hero Visual Quality Lock",
                    description = "Never downgrade hero characters or key focal landmarks.",
                    checked = cfg.preserveHeroQuality,
                    testTag = "toggle_hero_lock",
                    onCheckedChange = { v -> onUpdateSmartConfig { it.copy(preserveHeroQuality = v) } }
                )

                Spacer(modifier = Modifier.height(12.dp))
                Button(
                    onClick = onSyncConfigToGitHub,
                    enabled = !state.isLoading,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp)
                        .testTag("sync_config_github_button")
                ) {
                    Icon(Icons.Filled.CloudSync, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Commit smart_asset_config.json to GitHub")
                }
            }
        }
    }
}

@Composable
private fun RuleToggleRow(
    title: String,
    description: String,
    checked: Boolean,
    testTag: String,
    onCheckedChange: (Boolean) -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onSurface
            )
            Text(
                text = description,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Spacer(modifier = Modifier.width(12.dp))
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            modifier = Modifier.testTag(testTag)
        )
    }
}

@Composable
private fun BudgetSliderRow(
    label: String,
    value: Int,
    range: ClosedFloatingPointRange<Float>,
    onChange: (Int) -> Unit
) {
    Column(modifier = Modifier.padding(vertical = 4.dp)) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(
                text = label,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurface
            )
            Text(
                text = "${formatNumberCompact(value)} tris",
                style = MaterialTheme.typography.labelMedium,
                color = WireframeCyan
            )
        }
        Slider(
            value = value.toFloat().coerceIn(range.start, range.endInclusive),
            onValueChange = { raw ->
                val snapped = (raw / 5_000f).roundToInt() * 5_000
                onChange(snapped)
            },
            valueRange = range
        )
    }
}
