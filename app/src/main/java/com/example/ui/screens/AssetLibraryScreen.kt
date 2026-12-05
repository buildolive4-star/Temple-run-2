package com.example.ui.screens

import androidx.compose.foundation.Image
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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.CloudUpload
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.ViewInAr
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import com.example.R
import com.example.model.AssetStage
import com.example.model.RepoAssetItem
import com.example.ui.components.ForgeCard
import com.example.ui.components.SectionHeader
import com.example.ui.components.StatusPill
import com.example.ui.components.formatBytes
import com.example.ui.components.formatNumberCompact
import com.example.ui.components.statusColors
import com.example.ui.theme.CrimsonAlert
import com.example.ui.theme.EmeraldFps
import com.example.ui.theme.ForgeAmber
import com.example.ui.theme.ObsidianBg
import com.example.ui.theme.ObsidianSurfaceHigh
import com.example.ui.theme.WireframeCyan
import com.example.ui.theme.WireframeCyanContainer
import com.example.viewmodel.StudioUiState

@Composable
fun AssetLibraryScreen(
    state: StudioUiState,
    onSearchChange: (String) -> Unit,
    onStageFilterChange: (AssetStage?) -> Unit,
    onRefresh: () -> Unit,
    onOpenAssetDetail: (RepoAssetItem) -> Unit,
    onNavigateToUpload: () -> Unit,
    onNavigateToRules: () -> Unit
) {
    val filteredAssets = remember(state.assets, state.selectedLibraryFilter, state.searchQuery) {
        state.assets.filter { item ->
            val matchStage = state.selectedLibraryFilter == null || item.stage == state.selectedLibraryFilter
            val matchQuery = state.searchQuery.isBlank() ||
                item.name.contains(state.searchQuery, ignoreCase = true) ||
                item.category.displayName.contains(state.searchQuery, ignoreCase = true)
            matchStage && matchQuery
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("asset_library_list"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            SectionHeader(
                title = "Asset Library & QA",
                subtitle = "Inspect processed GLBs, LOD meshes, originals vault, and quality reports",
                trailing = {
                    IconButton(
                        onClick = onRefresh,
                        modifier = Modifier
                            .size(48.dp)
                            .testTag("library_refresh_button")
                    ) {
                        Icon(
                            imageVector = Icons.Filled.Refresh,
                            contentDescription = "Refresh asset library",
                            tint = WireframeCyan
                        )
                    }
                }
            )
        }

        item {
            OutlinedTextField(
                value = state.searchQuery,
                onValueChange = onSearchChange,
                placeholder = { Text("Search models, categories, prefixes...") },
                leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
                singleLine = true,
                modifier = Modifier
                    .fillMaxWidth()
                    .testTag("library_search_input")
            )
        }

        item {
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                item {
                    FilterChip(
                        selected = state.selectedLibraryFilter == null,
                        onClick = { onStageFilterChange(null) },
                        label = { Text("All (${state.assets.size})") },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = WireframeCyanContainer,
                            selectedLabelColor = WireframeCyan
                        )
                    )
                }
                items(AssetStage.entries) { stage ->
                    val count = state.assets.count { it.stage == stage }
                    FilterChip(
                        selected = state.selectedLibraryFilter == stage,
                        onClick = { onStageFilterChange(stage) },
                        label = { Text("${stage.label} ($count)") },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = WireframeCyanContainer,
                            selectedLabelColor = WireframeCyan
                        )
                    )
                }
            }
        }

        if (filteredAssets.isEmpty()) {
            item {
                ForgeCard(containerColor = ObsidianSurfaceHigh) {
                    Image(
                        painter = painterResource(id = R.drawable.img_mesh_vault_1796502915969),
                        contentDescription = "Empty Asset Library Vault",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(140.dp)
                            .clip(MaterialTheme.shapes.small)
                    )
                    Spacer(modifier = Modifier.height(14.dp))
                    Text(
                        text = if (!state.gitHubConfig.isConnected) {
                            "No Repository Connected"
                        } else {
                            "No Assets Found in This Folder"
                        },
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = if (!state.gitHubConfig.isConnected) {
                            "Connect your GitHub repository in Rules to browse live processed GLBs, LOD hierarchies, and Smart Asset Engine JSON reports."
                        } else {
                            "Upload your first Tripo AI GLB/FBX model from the Upload tab to trigger automatic optimization and LOD generation."
                        },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Button(
                        onClick = if (state.gitHubConfig.isConnected) onNavigateToUpload else onNavigateToRules,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                            .testTag("library_empty_cta_button")
                    ) {
                        Icon(Icons.Filled.CloudUpload, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(if (state.gitHubConfig.isConnected) "Upload First Asset" else "Connect GitHub Repo")
                    }
                }
            }
        } else {
            items(filteredAssets, key = { it.path }) { asset ->
                AssetLibraryRowCard(
                    asset = asset,
                    onClick = { onOpenAssetDetail(asset) }
                )
            }
        }
    }
}

@Composable
private fun AssetLibraryRowCard(
    asset: RepoAssetItem,
    onClick: () -> Unit
) {
    val report = asset.report
    val statusText = report?.manualApproval?.takeIf { it != "PENDING" }
        ?: report?.status
        ?: asset.stage.label.uppercase()
    val (accent, container) = statusColors(statusText)

    ForgeCard(
        onClick = onClick,
        modifier = Modifier.testTag("asset_card_${asset.name}")
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(
                imageVector = Icons.Filled.ViewInAr,
                contentDescription = asset.name,
                tint = WireframeCyan,
                modifier = Modifier.size(28.dp)
            )
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = asset.name,
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurface
                )
                Text(
                    text = "${asset.category.displayName} • ${formatBytes(asset.sizeBytes)} • ${asset.stage.label}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            StatusPill(text = statusText, accent = accent, container = container)
        }

        if (report != null) {
            Spacer(modifier = Modifier.height(10.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(
                    text = "Orig ${formatNumberCompact(report.originalTriangles)} → LOD0 ${formatNumberCompact(report.lod0Triangles)}",
                    style = MaterialTheme.typography.labelMedium,
                    color = WireframeCyan
                )
                Text(
                    text = "QA ${report.qualityScore}/100",
                    style = MaterialTheme.typography.labelMedium,
                    color = EmeraldFps
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AssetDetailScreen(
    asset: RepoAssetItem,
    isLoading: Boolean,
    onBack: () -> Unit,
    onSubmitDecision: (decision: String, note: String) -> Unit
) {
    var reviewerNote by remember(asset.path) { mutableStateOf(asset.report?.notes.orEmpty()) }
    val report = asset.report

    Scaffold(
        containerColor = ObsidianBg,
        topBar = {
            TopAppBar(
                title = { Text(asset.name, maxLines = 1) },
                navigationIcon = {
                    IconButton(
                        onClick = onBack,
                        modifier = Modifier.testTag("asset_detail_back_button")
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "Back to library"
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
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .testTag("asset_detail_screen"),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            item {
                ForgeCard(containerColor = ObsidianSurfaceHigh) {
                    Text(
                        text = asset.path,
                        style = MaterialTheme.typography.labelMedium,
                        color = WireframeCyan
                    )
                    Spacer(modifier = Modifier.height(8.dp))
                    DetailRow("Category Profile", asset.category.displayName)
                    DetailRow("Repository Stage", asset.stage.label)
                    DetailRow("File Size", formatBytes(asset.sizeBytes))
                    DetailRow("Texture Strategy", report?.textureResolution ?: asset.category.textureResolution)
                    DetailRow("Auto-Scene Placement", "Blocked (Asset Library Only)")
                }
            }

            item {
                ForgeCard {
                    Text(
                        text = "LOD Hierarchy & Geometry Telemetry",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Spacer(modifier = Modifier.height(10.dp))
                    DetailRow(
                        "Original Backup",
                        report?.originalTriangles?.takeIf { it > 0 }?.let { "${formatNumberCompact(it)} tris" } ?: "Preserved in Vault"
                    )
                    DetailRow(
                        "LOD 0 (Very Close)",
                        report?.lod0Triangles?.takeIf { it > 0 }?.let { "${formatNumberCompact(it)} tris" } ?: "${formatNumberCompact(asset.category.defaultTargetTriangles)} target"
                    )
                    DetailRow(
                        "LOD 1 (Medium)",
                        report?.lod1Triangles?.takeIf { it > 0 }?.let { "${formatNumberCompact(it)} tris" } ?: "15K–40K budget"
                    )
                    DetailRow(
                        "LOD 2 (Far)",
                        report?.lod2Triangles?.takeIf { it > 0 }?.let { "${formatNumberCompact(it)} tris" } ?: "3K–15K budget"
                    )
                    DetailRow(
                        "LOD 3 (Very Far)",
                        if (report?.hasBillboardLod3 != false) "Billboard Enabled" else "Culled"
                    )
                    if (report != null) {
                        DetailRow("Materials / Vertices", "${report.materialCount} mats • ${formatNumberCompact(report.vertexCount)} verts")
                        DetailRow("UV / Normal / Anim", "${if (report.hasUvMap) "UV ✓" else "UV ✗"}  ${if (report.hasNormalMap) "Norm ✓" else "Norm ✗"}  ${if (report.hasAnimations) "Anim ✓" else "Static"}")
                    }
                }
            }

            item {
                ForgeCard(containerColor = ObsidianSurfaceHigh) {
                    Text(
                        text = "Manual Quality Approval",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Automated geometry metrics never replace visual inspection. Record your manual QA decision to reports/${asset.name.substringBeforeLast('.')}_report.json.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Spacer(modifier = Modifier.height(10.dp))
                    OutlinedTextField(
                        value = reviewerNote,
                        onValueChange = { reviewerNote = it },
                        label = { Text("QA Reviewer Notes") },
                        placeholder = { Text("e.g. Silhouette crisp at 115K tris, keep override") },
                        modifier = Modifier
                            .fillMaxWidth()
                            .testTag("qa_reviewer_note_input")
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Button(
                            onClick = { onSubmitDecision("APPROVED", reviewerNote) },
                            enabled = !isLoading,
                            colors = ButtonDefaults.buttonColors(containerColor = EmeraldFps),
                            modifier = Modifier
                                .weight(1f)
                                .height(48.dp)
                                .testTag("approve_asset_button")
                        ) {
                            Icon(Icons.Filled.CheckCircle, contentDescription = null, modifier = Modifier.size(18.dp))
                            Spacer(modifier = Modifier.width(6.dp))
                            Text("Approve")
                        }
                        OutlinedButton(
                            onClick = { onSubmitDecision("REJECTED", reviewerNote) },
                            enabled = !isLoading,
                            modifier = Modifier
                                .weight(1f)
                                .height(48.dp)
                                .testTag("reject_asset_button")
                        ) {
                            Icon(
                                Icons.Filled.Close,
                                contentDescription = null,
                                tint = CrimsonAlert,
                                modifier = Modifier.size(18.dp)
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Text("Reject", color = CrimsonAlert)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DetailRow(label: String, value: String) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Text(
            text = value,
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurface
        )
    }
}
