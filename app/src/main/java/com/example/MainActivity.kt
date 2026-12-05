package com.example

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.CloudUpload
import androidx.compose.material.icons.filled.Dashboard
import androidx.compose.material.icons.filled.Inventory2
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material.icons.outlined.Build
import androidx.compose.material.icons.outlined.CloudUpload
import androidx.compose.material.icons.outlined.Dashboard
import androidx.compose.material.icons.outlined.Inventory2
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.NavigationRailItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.example.model.BlueprintFile
import com.example.model.RepoAssetItem
import com.example.ui.components.FeedbackBanner
import com.example.ui.screens.AssetDetailScreen
import com.example.ui.screens.AssetLibraryScreen
import com.example.ui.screens.AssetUploadScreen
import com.example.ui.screens.BlueprintViewerScreen
import com.example.ui.screens.GameShellPagesScreen
import com.example.ui.screens.PipelineScreen
import com.example.ui.screens.RulesAndSettingsScreen
import com.example.ui.screens.StudioDashboardScreen
import com.example.ui.theme.AssetForgeTheme
import com.example.ui.theme.ObsidianBg
import com.example.ui.theme.ObsidianSurface
import com.example.ui.theme.WireframeCyan
import com.example.ui.theme.WireframeCyanContainer
import com.example.viewmodel.StudioViewModel

private enum class StudioTab(
    val route: String,
    val label: String,
    val selectedIcon: ImageVector,
    val unselectedIcon: ImageVector
) {
    STUDIO("studio", "Studio", Icons.Filled.Dashboard, Icons.Outlined.Dashboard),
    UPLOAD("upload", "Upload", Icons.Filled.CloudUpload, Icons.Outlined.CloudUpload),
    LIBRARY("library", "Library", Icons.Filled.Inventory2, Icons.Outlined.Inventory2),
    PIPELINE("pipeline", "Pipeline", Icons.Filled.Build, Icons.Outlined.Build),
    RULES("rules", "Rules", Icons.Filled.Tune, Icons.Outlined.Tune)
}

private sealed interface SecondaryPage {
    data class BlueprintDetail(val file: BlueprintFile) : SecondaryPage
    data class AssetReportDetail(val asset: RepoAssetItem) : SecondaryPage
    data object GameUiShell : SecondaryPage
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
        )
        setContent {
            AssetForgeTheme {
                AssetForgeApp()
            }
        }
    }
}

@Composable
fun AssetForgeApp(
    viewModel: StudioViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var activeTab by remember { mutableStateOf(StudioTab.STUDIO) }
    var secondaryPage by remember { mutableStateOf<SecondaryPage?>(null) }

    // Intercept system back on secondary screens to return cleanly to the active tab
    BackHandler(enabled = secondaryPage != null) {
        secondaryPage = null
    }

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = ObsidianBg
    ) {
        val currentSecondary = secondaryPage
        if (currentSecondary != null) {
            Column(modifier = Modifier.fillMaxSize()) {
                Box(modifier = Modifier.weight(1f)) {
                    when (currentSecondary) {
                        is SecondaryPage.BlueprintDetail -> {
                            BlueprintViewerScreen(
                                blueprint = currentSecondary.file,
                                isLoading = state.isLoading,
                                onBack = { secondaryPage = null },
                                onPushSingleFile = { viewModel.pushSingleBlueprint(currentSecondary.file) }
                            )
                        }
                        is SecondaryPage.AssetReportDetail -> {
                            AssetDetailScreen(
                                asset = currentSecondary.asset,
                                isLoading = state.isLoading,
                                onBack = { secondaryPage = null },
                                onSubmitDecision = { decision, note ->
                                    viewModel.submitQualityDecision(currentSecondary.asset, decision, note)
                                }
                            )
                        }
                        SecondaryPage.GameUiShell -> {
                            GameShellPagesScreen(
                                state = state,
                                onBack = { secondaryPage = null },
                                onOpenPipelineForApk = {
                                    secondaryPage = null
                                    activeTab = StudioTab.PIPELINE
                                },
                                onOpenUpload = {
                                    secondaryPage = null
                                    activeTab = StudioTab.UPLOAD
                                },
                                onUpdateSmartConfig = viewModel::updateSmartConfig
                            )
                        }
                    }
                }
                FeedbackBanner(
                    statusBanner = state.statusBanner,
                    errorMessage = state.errorMessage,
                    onDismiss = viewModel::clearBanner
                )
            }
            return@Surface
        }

        BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
            val useRail = maxWidth >= 600.dp

            if (useRail) {
                Row(
                    modifier = Modifier
                        .fillMaxSize()
                        .statusBarsPadding()
                        .navigationBarsPadding()
                ) {
                    NavigationRail(
                        containerColor = ObsidianSurface,
                        modifier = Modifier.fillMaxHeight()
                    ) {
                        StudioTab.entries.forEach { tab ->
                            val selected = activeTab == tab
                            NavigationRailItem(
                                selected = selected,
                                onClick = { activeTab = tab },
                                icon = {
                                    Icon(
                                        imageVector = if (selected) tab.selectedIcon else tab.unselectedIcon,
                                        contentDescription = tab.label
                                    )
                                },
                                label = { Text(tab.label) },
                                colors = NavigationRailItemDefaults.colors(
                                    selectedIconColor = WireframeCyan,
                                    selectedTextColor = WireframeCyan,
                                    indicatorColor = WireframeCyanContainer
                                ),
                                modifier = Modifier.testTag("nav_rail_${tab.route}")
                            )
                        }
                    }

                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight(),
                        contentAlignment = Alignment.TopCenter
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxHeight()
                                .widthIn(max = 760.dp)
                        ) {
                            FeedbackBanner(
                                statusBanner = state.statusBanner,
                                errorMessage = state.errorMessage,
                                onDismiss = viewModel::clearBanner
                            )
                            StudioTabContent(
                                activeTab = activeTab,
                                state = state,
                                viewModel = viewModel,
                                onSelectTab = { activeTab = it },
                                onOpenSecondary = { secondaryPage = it }
                            )
                        }
                    }
                }
            } else {
                Scaffold(
                    containerColor = ObsidianBg,
                    contentWindowInsets = WindowInsets(0, 0, 0, 0),
                    bottomBar = {
                        NavigationBar(
                            containerColor = ObsidianSurface
                        ) {
                            StudioTab.entries.forEach { tab ->
                                val selected = activeTab == tab
                                NavigationBarItem(
                                    selected = selected,
                                    onClick = { activeTab = tab },
                                    icon = {
                                        Icon(
                                            imageVector = if (selected) tab.selectedIcon else tab.unselectedIcon,
                                            contentDescription = tab.label
                                        )
                                    },
                                    label = {
                                        Text(
                                            text = tab.label,
                                            style = MaterialTheme.typography.labelSmall,
                                            maxLines = 1
                                        )
                                    },
                                    colors = NavigationBarItemDefaults.colors(
                                        selectedIconColor = WireframeCyan,
                                        selectedTextColor = WireframeCyan,
                                        indicatorColor = WireframeCyanContainer,
                                        unselectedIconColor = MaterialTheme.colorScheme.onSurfaceVariant,
                                        unselectedTextColor = MaterialTheme.colorScheme.onSurfaceVariant
                                    ),
                                    modifier = Modifier.testTag("nav_tab_${tab.route}")
                                )
                            }
                        }
                    }
                ) { innerPadding ->
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .statusBarsPadding()
                            .padding(innerPadding)
                    ) {
                        FeedbackBanner(
                            statusBanner = state.statusBanner,
                            errorMessage = state.errorMessage,
                            onDismiss = viewModel::clearBanner
                        )
                        StudioTabContent(
                            activeTab = activeTab,
                            state = state,
                            viewModel = viewModel,
                            onSelectTab = { activeTab = it },
                            onOpenSecondary = { secondaryPage = it }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun StudioTabContent(
    activeTab: StudioTab,
    state: com.example.viewmodel.StudioUiState,
    viewModel: StudioViewModel,
    onSelectTab: (StudioTab) -> Unit,
    onOpenSecondary: (SecondaryPage) -> Unit
) {
    when (activeTab) {
        StudioTab.STUDIO -> StudioDashboardScreen(
            state = state,
            onRefresh = { viewModel.refreshFromGitHub() },
            onNavigateToUpload = { onSelectTab(StudioTab.UPLOAD) },
            onNavigateToPipeline = { onSelectTab(StudioTab.PIPELINE) },
            onNavigateToRules = { onSelectTab(StudioTab.RULES) },
            onNavigateToGameShell = { onOpenSecondary(SecondaryPage.GameUiShell) },
            onBootstrapRepo = { viewModel.bootstrapRepository() },
            onTriggerApkBuild = { viewModel.triggerWorkflow("build_apk.yml", "Godot Android APK Build") }
        )

        StudioTab.UPLOAD -> AssetUploadScreen(
            state = state,
            onFileSelected = viewModel::onFilePicked,
            onCategorySelected = viewModel::updatePickedCategory,
            onCleanNameChanged = viewModel::updatePickedCleanName,
            onClearFile = viewModel::clearPickedFile,
            onUploadClick = viewModel::uploadPickedAsset
        )

        StudioTab.LIBRARY -> AssetLibraryScreen(
            state = state,
            onSearchChange = viewModel::setSearchQuery,
            onStageFilterChange = viewModel::setLibraryFilter,
            onRefresh = { viewModel.refreshFromGitHub() },
            onOpenAssetDetail = { asset -> onOpenSecondary(SecondaryPage.AssetReportDetail(asset)) },
            onNavigateToUpload = { onSelectTab(StudioTab.UPLOAD) },
            onNavigateToRules = { onSelectTab(StudioTab.RULES) }
        )

        StudioTab.PIPELINE -> PipelineScreen(
            state = state,
            onBootstrapRepo = { viewModel.bootstrapRepository() },
            onTriggerWorkflow = viewModel::triggerWorkflow,
            onOpenBlueprint = { bp -> onOpenSecondary(SecondaryPage.BlueprintDetail(bp)) }
        )

        StudioTab.RULES -> RulesAndSettingsScreen(
            state = state,
            onConnectGitHub = viewModel::connectGitHub,
            onDisconnectGitHub = viewModel::disconnectGitHub,
            onUpdateSmartConfig = viewModel::updateSmartConfig,
            onSyncConfigToGitHub = viewModel::syncConfigToGitHub
        )
    }
}
