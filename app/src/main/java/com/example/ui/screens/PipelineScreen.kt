package com.example.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.filled.Android
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.CloudUpload
import androidx.compose.material.icons.filled.Code
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.RocketLaunch
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.dp
import com.example.model.BlueprintFile
import com.example.ui.components.ForgeCard
import com.example.ui.components.SectionHeader
import com.example.ui.components.StatusPill
import com.example.ui.components.formatBytes
import com.example.ui.components.statusColors
import com.example.ui.theme.EmeraldFps
import com.example.ui.theme.ForgeAmber
import com.example.ui.theme.JetBrainsMonoFamily
import com.example.ui.theme.ObsidianBg
import com.example.ui.theme.ObsidianOutline
import com.example.ui.theme.ObsidianSurface
import com.example.ui.theme.ObsidianSurfaceHigh
import com.example.ui.theme.WireframeCyan
import com.example.ui.theme.WireframeCyanContainer
import com.example.viewmodel.StudioUiState

@Composable
fun PipelineScreen(
    state: StudioUiState,
    onBootstrapRepo: () -> Unit,
    onTriggerWorkflow: (fileName: String, label: String) -> Unit,
    onOpenBlueprint: (BlueprintFile) -> Unit
) {
    val context = LocalContext.current

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .testTag("pipeline_screen"),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        item {
            SectionHeader(
                title = "CI/CD Pipeline & Blueprints",
                subtitle = "Scaffold Godot 4 + Smart Asset Engine, run Actions, and download APKs"
            )
        }

        // One-Tap Bootstrap Card
        item {
            ForgeCard(
                containerColor = ObsidianSurfaceHigh,
                borderColor = WireframeCyan.copy(alpha = 0.55f)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Filled.RocketLaunch,
                        contentDescription = null,
                        tint = WireframeCyan,
                        modifier = Modifier.size(24.dp)
                    )
                    Spacer(modifier = Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "One-Tap GitHub Architecture Setup",
                            style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.onSurface
                        )
                        Text(
                            text = "Creates incoming/, originals/, processed/, generated/, scenes/, reports/, smart_asset_config.json, and all ${state.blueprints.size} engine & workflow files.",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
                if (state.bootstrapProgress != null) {
                    Spacer(modifier = Modifier.height(10.dp))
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
                        .testTag("pipeline_bootstrap_button")
                ) {
                    Icon(Icons.Filled.CloudUpload, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        if (state.isRepoBootstrapped) "Re-Sync All Blueprints to GitHub"
                        else "Push Complete Architecture to GitHub"
                    )
                }
            }
        }

        // GitHub Actions Manual Dispatch Triggers
        item {
            ForgeCard {
                Text(
                    text = "Trigger GitHub Actions",
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurface
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "Runs Blender Python, glTF-Transform, asset validator, or Godot headless APK export on Ubuntu runners.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(modifier = Modifier.height(12.dp))
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(
                        onClick = { onTriggerWorkflow("asset_optimizer.yml", "Smart Asset Optimizer") },
                        enabled = !state.isLoading,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(46.dp)
                            .testTag("trigger_optimizer_button")
                    ) {
                        Icon(Icons.Filled.Build, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Run Smart Asset Optimizer (asset_optimizer.yml)")
                    }
                    OutlinedButton(
                        onClick = { onTriggerWorkflow("asset_validator.yml", "7-Step Asset Validator") },
                        enabled = !state.isLoading,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(46.dp)
                            .testTag("trigger_validator_button")
                    ) {
                        Icon(Icons.Filled.Verified, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Run Asset & Scene Validator (asset_validator.yml)")
                    }
                    Button(
                        onClick = { onTriggerWorkflow("build_apk.yml", "Godot Android APK Build") },
                        enabled = !state.isLoading,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                            .testTag("trigger_apk_build_button")
                    ) {
                        Icon(Icons.Filled.PlayArrow, contentDescription = null, modifier = Modifier.size(20.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text("Build Godot Android APK (build_apk.yml)")
                    }
                }
            }
        }

        // 7-Step Pre-APK Validation Matrix
        item {
            SectionHeader(
                title = "Pre-APK Validation Gate",
                subtitle = "Automated CI checks — actual 60 FPS is verified on your Android device"
            )
        }
        item {
            ForgeCard {
                state.validationChecklist.forEachIndexed { idx, check ->
                    val (accent, container) = statusColors(check.status)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            imageVector = Icons.Filled.CheckCircle,
                            contentDescription = check.title,
                            tint = accent,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(10.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = check.title,
                                style = MaterialTheme.typography.titleSmall,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                            Text(
                                text = "Expected: ${check.expected}",
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        StatusPill(text = check.status, accent = accent, container = container)
                    }
                    if (idx < state.validationChecklist.lastIndex) {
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

        // Published APK Builds from GitHub Releases
        item {
            SectionHeader(
                title = "APK Releases & Downloads",
                subtitle = "Install built Godot 4 APKs directly onto your phone for 60 FPS testing"
            )
        }
        item {
            if (state.apkReleases.isEmpty()) {
                ForgeCard {
                    Text(
                        text = "No APK releases published yet. Run build_apk.yml after bootstrapping your repository to generate downloadable Android APKs.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    state.apkReleases.forEach { apk ->
                        ForgeCard(containerColor = ObsidianSurfaceHigh) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(
                                    imageVector = Icons.Filled.Android,
                                    contentDescription = apk.fileName,
                                    tint = EmeraldFps,
                                    modifier = Modifier.size(28.dp)
                                )
                                Spacer(modifier = Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = apk.fileName,
                                        style = MaterialTheme.typography.titleSmall,
                                        color = MaterialTheme.colorScheme.onSurface
                                    )
                                    Text(
                                        text = "${apk.tagName} • ${formatBytes(apk.sizeBytes)}",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                IconButton(
                                    onClick = {
                                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(apk.downloadUrl))
                                        context.startActivity(intent)
                                    },
                                    modifier = Modifier.size(48.dp)
                                ) {
                                    Icon(
                                        imageVector = Icons.Filled.Download,
                                        contentDescription = "Download APK",
                                        tint = WireframeCyan
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }

        // Live GitHub Actions History
        if (state.workflowRuns.isNotEmpty()) {
            item {
                SectionHeader(
                    title = "Workflow Run History",
                    subtitle = "Tap any run to open full logs on GitHub"
                )
            }
            items(state.workflowRuns.take(8), key = { it.id }) { run ->
                val label = (run.conclusion ?: run.status).uppercase()
                val (accent, container) = statusColors(label)
                ForgeCard(
                    onClick = {
                        if (run.htmlUrl.isNotBlank()) {
                            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(run.htmlUrl)))
                        }
                    }
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = run.name,
                                style = MaterialTheme.typography.titleSmall,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                            Text(
                                text = "${run.workflowPath} • ${run.updatedAt.take(16).replace("T", " ")}",
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        StatusPill(text = label, accent = accent, container = container)
                        Spacer(modifier = Modifier.width(6.dp))
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.OpenInNew,
                            contentDescription = "Open run on GitHub",
                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.size(16.dp)
                        )
                    }
                }
            }
        }

        // Complete Blueprint File Explorer
        item {
            SectionHeader(
                title = "Project Source Blueprints (${state.blueprints.size})",
                subtitle = "Inspect, copy, or push individual Godot scripts, Python tools, and workflows"
            )
        }
        items(state.blueprints, key = { it.id }) { bp ->
            ForgeCard(
                onClick = { onOpenBlueprint(bp) },
                modifier = Modifier.testTag("blueprint_card_${bp.id}")
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Filled.Code,
                        contentDescription = bp.title,
                        tint = WireframeCyan,
                        modifier = Modifier.size(22.dp)
                    )
                    Spacer(modifier = Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = bp.title,
                            style = MaterialTheme.typography.titleSmall,
                            color = MaterialTheme.colorScheme.onSurface
                        )
                        Text(
                            text = bp.path,
                            style = MaterialTheme.typography.labelMedium,
                            color = WireframeCyan
                        )
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(
                            text = bp.description,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    StatusPill(
                        text = bp.language,
                        accent = WireframeCyan,
                        container = WireframeCyanContainer
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BlueprintViewerScreen(
    blueprint: BlueprintFile,
    isLoading: Boolean,
    onBack: () -> Unit,
    onPushSingleFile: () -> Unit
) {
    val clipboard = LocalClipboardManager.current

    Scaffold(
        containerColor = ObsidianBg,
        topBar = {
            TopAppBar(
                title = {
                    Column {
                        Text(blueprint.title, maxLines = 1, style = MaterialTheme.typography.titleMedium)
                        Text(blueprint.path, style = MaterialTheme.typography.labelSmall, color = WireframeCyan)
                    }
                },
                navigationIcon = {
                    IconButton(
                        onClick = onBack,
                        modifier = Modifier.testTag("blueprint_back_button")
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "Back to pipeline"
                        )
                    }
                },
                actions = {
                    IconButton(
                        onClick = { clipboard.setText(AnnotatedString(blueprint.content)) },
                        modifier = Modifier.testTag("blueprint_copy_button")
                    ) {
                        Icon(
                            imageVector = Icons.Filled.ContentCopy,
                            contentDescription = "Copy code",
                            tint = WireframeCyan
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
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            ForgeCard(containerColor = ObsidianSurfaceHigh) {
                Text(
                    text = blueprint.phase,
                    style = MaterialTheme.typography.labelMedium,
                    color = ForgeAmber
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = blueprint.description,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(modifier = Modifier.height(10.dp))
                Button(
                    onClick = onPushSingleFile,
                    enabled = !isLoading,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(46.dp)
                        .testTag("push_single_blueprint_button")
                ) {
                    Icon(Icons.Filled.CloudUpload, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Commit ${blueprint.path} to GitHub")
                }
            }

            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .background(ObsidianSurface, MaterialTheme.shapes.medium)
                    .padding(14.dp)
                    .verticalScroll(rememberScrollState())
                    .horizontalScroll(rememberScrollState())
            ) {
                Text(
                    text = blueprint.content,
                    fontFamily = JetBrainsMonoFamily,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurface
                )
            }
        }
    }
}
