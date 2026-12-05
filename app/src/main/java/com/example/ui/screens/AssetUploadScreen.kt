package com.example.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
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
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.CloudUpload
import androidx.compose.material.icons.filled.DeleteOutline
import androidx.compose.material.icons.filled.FolderOpen
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import com.example.R
import com.example.model.AssetCategory
import com.example.model.UploadRoutingTarget
import com.example.ui.components.ForgeCard
import com.example.ui.components.SectionHeader
import com.example.ui.components.StatusPill
import com.example.ui.components.formatBytes
import com.example.ui.components.formatNumberCompact
import com.example.ui.theme.CrimsonAlert
import com.example.ui.theme.CrimsonAlertContainer
import com.example.ui.theme.EmeraldFps
import com.example.ui.theme.EmeraldFpsContainer
import com.example.ui.theme.ForgeAmber
import com.example.ui.theme.ForgeAmberContainer
import com.example.ui.theme.ObsidianSurfaceHigh
import com.example.ui.theme.WireframeCyan
import com.example.ui.theme.WireframeCyanContainer
import com.example.viewmodel.StudioUiState

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun AssetUploadScreen(
    state: StudioUiState,
    onFileSelected: (android.net.Uri) -> Unit,
    onCategorySelected: (AssetCategory) -> Unit,
    onCleanNameChanged: (String) -> Unit,
    onClearFile: () -> Unit,
    onUploadClick: () -> Unit
) {
    val filePicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            onFileSelected(uri)
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("asset_upload_screen"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        item {
            SectionHeader(
                title = "Smart Asset Uploader",
                subtitle = "Upload Tripo AI 3D models, textures, or audio straight from your phone"
            )
        }

        // File Picker / Selected File Card
        item {
            val picked = state.pickedFile
            if (picked == null) {
                ForgeCard(
                    containerColor = ObsidianSurfaceHigh,
                    borderColor = WireframeCyan.copy(alpha = 0.45f)
                ) {
                    Image(
                        painter = painterResource(id = R.drawable.img_mesh_vault_1796502915969),
                        contentDescription = "3D Mesh Vault Dropzone",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(150.dp)
                            .clip(MaterialTheme.shapes.small)
                    )
                    Spacer(modifier = Modifier.height(14.dp))
                    Text(
                        text = "Pick a 3D Model, Texture, or Audio File",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Supported: GLB, GLTF, FBX, OBJ, PNG, JPG, WAV, MP3. Files under 80 MB commit straight to incoming/. Files ≥ 80 MB stream to GitHub Releases automatically.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Spacer(modifier = Modifier.height(14.dp))
                    Button(
                        onClick = { filePicker.launch(arrayOf("*/*")) },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                            .testTag("pick_asset_file_button")
                    ) {
                        Icon(Icons.Filled.FolderOpen, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Select Asset From Device")
                    }
                }
            } else {
                ForgeCard(
                    containerColor = ObsidianSurfaceHigh,
                    borderColor = if (picked.supportedFormat) WireframeCyan else CrimsonAlert
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = picked.originalName,
                                style = MaterialTheme.typography.titleMedium,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                            Spacer(modifier = Modifier.height(4.dp))
                            Text(
                                text = "${formatBytes(picked.sizeBytes)} • .${picked.extension.uppercase()}",
                                style = MaterialTheme.typography.labelMedium,
                                color = WireframeCyan
                            )
                        }
                        IconButton(
                            onClick = onClearFile,
                            modifier = Modifier
                                .size(48.dp)
                                .testTag("clear_picked_file_button")
                        ) {
                            Icon(
                                imageVector = Icons.Filled.DeleteOutline,
                                contentDescription = "Remove selected file",
                                tint = CrimsonAlert
                            )
                        }
                    }

                    Spacer(modifier = Modifier.height(10.dp))
                    val routeAccent = if (picked.routingTarget == UploadRoutingTarget.REPO_INCOMING) {
                        EmeraldFps
                    } else {
                        ForgeAmber
                    }
                    val routeContainer = if (picked.routingTarget == UploadRoutingTarget.REPO_INCOMING) {
                        EmeraldFpsContainer
                    } else {
                        ForgeAmberContainer
                    }
                    StatusPill(
                        text = "${picked.routingTarget.label} (${picked.routingTarget.badge})",
                        accent = routeAccent,
                        container = routeContainer
                    )

                    if (!picked.supportedFormat) {
                        Spacer(modifier = Modifier.height(10.dp))
                        StatusPill(
                            text = "Unsupported format .${picked.extension}",
                            accent = CrimsonAlert,
                            container = CrimsonAlertContainer
                        )
                    }

                    Spacer(modifier = Modifier.height(14.dp))
                    Text(
                        text = "Auto-Prefixed Target Filename",
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    OutlinedTextField(
                        value = picked.cleanFileName,
                        onValueChange = onCleanNameChanged,
                        singleLine = true,
                        modifier = Modifier
                            .fillMaxWidth()
                            .testTag("clean_filename_input"),
                        supportingText = {
                            Text("Destination: ${picked.category.folderPath}/${picked.cleanFileName}")
                        }
                    )

                    Spacer(modifier = Modifier.height(10.dp))
                    OutlinedButton(
                        onClick = { filePicker.launch(arrayOf("*/*")) },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(44.dp)
                            .testTag("change_asset_file_button")
                    ) {
                        Text("Pick Different File")
                    }
                }
            }
        }

        // Category Profile Selector
        item {
            val activeCategory = state.pickedFile?.category ?: AssetCategory.CHARACTER
            ForgeCard {
                Text(
                    text = "Optimization Category Profile",
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurface
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "Prefix determines triangle budget, LOD curve, and ASTC texture size automatically.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(modifier = Modifier.height(12.dp))
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    AssetCategory.entries.forEach { cat ->
                        val selected = activeCategory == cat
                        FilterChip(
                            selected = selected,
                            onClick = { onCategorySelected(cat) },
                            label = {
                                Text(
                                    text = "${cat.displayName} (${cat.prefix})",
                                    style = MaterialTheme.typography.labelSmall
                                )
                            },
                            colors = FilterChipDefaults.filterChipColors(
                                selectedContainerColor = WireframeCyanContainer,
                                selectedLabelColor = WireframeCyan
                            ),
                            modifier = Modifier.testTag("category_chip_${cat.name.lowercase()}")
                        )
                    }
                }

                Spacer(modifier = Modifier.height(14.dp))
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    ProfileDetailRow(
                        label = "Triangle Target",
                        value = if (activeCategory.is3DModel) {
                            "${formatNumberCompact(activeCategory.defaultTargetTriangles)} (Quality Override ≤ ${formatNumberCompact(activeCategory.maxQualityOverrideTriangles)})"
                        } else {
                            "N/A (Non-Mesh Asset)"
                        }
                    )
                    ProfileDetailRow(label = "Texture Strategy", value = activeCategory.textureResolution)
                    ProfileDetailRow(label = "LOD Pipeline", value = activeCategory.lodSummary)
                }
            }
        }

        // Quality & Safety Protection Rules Summary
        item {
            ForgeCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Filled.Shield,
                        contentDescription = "Quality Protection",
                        tint = EmeraldFps,
                        modifier = Modifier.size(20.dp)
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = "Active Protection Rules",
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                }
                Spacer(modifier = Modifier.height(10.dp))
                ProtectionCheckLine(
                    text = "Original 4M-polygon asset preserved untouched in originals/ vault",
                    enabled = state.smartConfig.preserveOriginalModels
                )
                ProtectionCheckLine(
                    text = "Quality Priority: allow >100K triangles (up to ${formatNumberCompact(state.smartConfig.qualityOverrideCapTriangles)}) if detail degrades",
                    enabled = state.smartConfig.allowQualityOverrideAbove100k
                )
                ProtectionCheckLine(
                    text = "Auto-add to Asset Library only — never auto-place into active scenes",
                    enabled = state.smartConfig.autoAddToLibraryOnly
                )
            }
        }

        // Batching Guidance & Upload CTA
        item {
            ForgeCard(
                containerColor = ObsidianSurfaceHigh,
                borderColor = ForgeAmber.copy(alpha = 0.35f)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Filled.Info,
                        contentDescription = null,
                        tint = ForgeAmber,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = "100+ Models Tip: Upload 3–5 heavy Tripo AI models per batch so GitHub Actions finishes cleanly without timeout.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Spacer(modifier = Modifier.height(14.dp))
                Button(
                    onClick = onUploadClick,
                    enabled = state.pickedFile != null && state.pickedFile.supportedFormat && !state.isUploading,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                        .testTag("upload_asset_submit_button")
                ) {
                    if (state.isUploading) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(20.dp),
                            strokeWidth = 2.dp,
                            color = MaterialTheme.colorScheme.onPrimary
                        )
                        Spacer(modifier = Modifier.width(10.dp))
                        Text("Uploading to GitHub...")
                    } else {
                        Icon(Icons.Filled.CloudUpload, contentDescription = null, modifier = Modifier.size(20.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            if (state.gitHubConfig.isConnected) {
                                "Push to ${state.gitHubConfig.repo}"
                            } else {
                                "Connect GitHub Repo First"
                            }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ProfileDetailRow(label: String, value: String) {
    Row(
        modifier = Modifier.fillMaxWidth(),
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
            color = WireframeCyan
        )
    }
}

@Composable
private fun ProtectionCheckLine(text: String, enabled: Boolean) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 4.dp),
        verticalAlignment = Alignment.Top
    ) {
        Icon(
            imageVector = if (enabled) Icons.Filled.CheckCircle else Icons.Filled.WarningAmber,
            contentDescription = null,
            tint = if (enabled) EmeraldFps else ForgeAmber,
            modifier = Modifier
                .padding(top = 2.dp)
                .size(16.dp)
        )
        Spacer(modifier = Modifier.width(8.dp))
        Text(
            text = text,
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurface
        )
    }
}
