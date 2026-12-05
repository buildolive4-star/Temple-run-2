package com.example.viewmodel

import android.app.Application
import android.net.Uri
import android.provider.OpenableColumns
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.data.BlueprintTemplates
import com.example.data.GitHubRepository
import com.example.data.SettingsStore
import com.example.model.AssetCategory
import com.example.model.AssetStage
import com.example.model.BlueprintFile
import com.example.model.GitHubConfig
import com.example.model.PickedLocalFile
import com.example.model.ReleaseArtifact
import com.example.model.RepoAssetItem
import com.example.model.SmartAssetConfig
import com.example.model.ValidationCheckItem
import com.example.model.WorkflowRunItem
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class StudioUiState(
    val gitHubConfig: GitHubConfig = GitHubConfig(),
    val smartConfig: SmartAssetConfig = SmartAssetConfig(),
    val assets: List<RepoAssetItem> = emptyList(),
    val workflowRuns: List<WorkflowRunItem> = emptyList(),
    val releaseArtifacts: List<ReleaseArtifact> = emptyList(),
    val blueprints: List<BlueprintFile> = BlueprintTemplates.generateAll(SmartAssetConfig()),
    val isRepoBootstrapped: Boolean = false,
    val isLoading: Boolean = false,
    val isUploading: Boolean = false,
    val bootstrapProgress: String? = null,
    val statusBanner: String? = null,
    val errorMessage: String? = null,
    val pickedFile: PickedLocalFile? = null,
    val selectedLibraryFilter: AssetStage? = null,
    val searchQuery: String = ""
) {
    val optimizedModelCount: Int
        get() = assets.count { it.stage == AssetStage.PROCESSED }

    val incomingCount: Int
        get() = assets.count { it.stage == AssetStage.INCOMING }

    val vaultOriginalCount: Int
        get() = assets.count { it.stage == AssetStage.ORIGINALS_VAULT }

    val apkReleases: List<ReleaseArtifact>
        get() = releaseArtifacts.filter { it.isApk }

    val validationChecklist: List<ValidationCheckItem>
        get() {
            val latestValidator = workflowRuns.firstOrNull {
                it.workflowPath.contains("validator", ignoreCase = true) ||
                    it.name.contains("validator", ignoreCase = true)
            }
            val latestBuild = workflowRuns.firstOrNull {
                it.workflowPath.contains("build_apk", ignoreCase = true) ||
                    it.name.contains("apk", ignoreCase = true)
            }
            val valStatus = when {
                latestValidator == null -> "READY"
                latestValidator.status != "completed" -> "RUNNING"
                latestValidator.conclusion == "success" -> "PASSED"
                else -> "FAILED"
            }
            val apkStatus = when {
                latestBuild == null -> "READY"
                latestBuild.status != "completed" -> "RUNNING"
                latestBuild.conclusion == "success" -> "PASSED"
                else -> "FAILED"
            }
            return listOf(
                ValidationCheckItem("model_import", "Model Import", "Pass", valStatus),
                ValidationCheckItem("texture_import", "Texture Import (ASTC)", "Pass", valStatus),
                ValidationCheckItem("material_val", "Material Validation", "Pass", valStatus),
                ValidationCheckItem("anim_val", "Animation Validation", "Pass", valStatus),
                ValidationCheckItem("lod_gen", "LOD 0–3 Generation", "Pass", valStatus),
                ValidationCheckItem("scene_val", "Scene Validation", "Pass", valStatus),
                ValidationCheckItem("apk_build", "Android APK Build", "Pass", apkStatus)
            )
        }
}

class StudioViewModel(application: Application) : AndroidViewModel(application) {

    private val settingsStore = SettingsStore(application)
    private val gitHubRepository = GitHubRepository()

    private val _uiState = MutableStateFlow(StudioUiState())
    val uiState: StateFlow<StudioUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            settingsStore.gitHubConfigFlow.collect { gh ->
                _uiState.update { it.copy(gitHubConfig = gh) }
                if (gh.isConnected && gh.isValidCredentials && _uiState.value.assets.isEmpty()) {
                    refreshFromGitHub(silent = true)
                }
            }
        }
        viewModelScope.launch {
            settingsStore.smartAssetConfigFlow.collect { cfg ->
                _uiState.update {
                    it.copy(
                        smartConfig = cfg,
                        blueprints = BlueprintTemplates.generateAll(cfg)
                    )
                }
            }
        }
    }

    fun clearBanner() {
        _uiState.update { it.copy(statusBanner = null, errorMessage = null) }
    }

    fun connectGitHub(owner: String, repo: String, branch: String, token: String) {
        val trimmed = GitHubConfig(
            owner = owner.trim(),
            repo = repo.trim(),
            branch = branch.trim().ifEmpty { "main" },
            token = token.trim(),
            isConnected = false
        )
        if (!trimmed.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Enter GitHub username, repository name, and Personal Access Token.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null, statusBanner = null) }
            val result = gitHubRepository.verifyConnection(trimmed)
            result.fold(
                onSuccess = { repoInfo ->
                    val connectedCfg = trimmed.copy(
                        branch = trimmed.branch.ifBlank { repoInfo.defaultBranch },
                        repoDefaultBranch = repoInfo.defaultBranch,
                        isConnected = true,
                        lastSyncedLabel = nowLabel()
                    )
                    settingsStore.saveGitHubConfig(connectedCfg)
                    _uiState.update {
                        it.copy(
                            gitHubConfig = connectedCfg,
                            isLoading = false,
                            statusBanner = "Connected to ${repoInfo.fullName} (${connectedCfg.branch})"
                        )
                    }
                    refreshFromGitHub(silent = true)
                },
                onFailure = { err ->
                    _uiState.update {
                        it.copy(
                            isLoading = false,
                            errorMessage = err.message ?: "Failed to connect to GitHub."
                        )
                    }
                }
            )
        }
    }

    fun disconnectGitHub() {
        viewModelScope.launch {
            val cleared = GitHubConfig()
            settingsStore.saveGitHubConfig(cleared)
            _uiState.update {
                it.copy(
                    gitHubConfig = cleared,
                    assets = emptyList(),
                    workflowRuns = emptyList(),
                    releaseArtifacts = emptyList(),
                    isRepoBootstrapped = false,
                    statusBanner = "Disconnected repository credentials."
                )
            }
        }
    }

    fun refreshFromGitHub(silent: Boolean = false) {
        val cfg = _uiState.value.gitHubConfig
        if (!cfg.isValidCredentials) {
            if (!silent) {
                _uiState.update { it.copy(errorMessage = "Connect your GitHub repository in Rules first.") }
            }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            gitHubRepository.syncRepositoryState(cfg).fold(
                onSuccess = { bundle ->
                    val updatedCfg = cfg.copy(isConnected = true, lastSyncedLabel = nowLabel())
                    settingsStore.saveGitHubConfig(updatedCfg)
                    _uiState.update {
                        it.copy(
                            gitHubConfig = updatedCfg,
                            assets = bundle.assets,
                            workflowRuns = bundle.workflowRuns,
                            releaseArtifacts = bundle.releaseArtifacts,
                            isRepoBootstrapped = bundle.bootstrapped,
                            isLoading = false,
                            statusBanner = if (silent) it.statusBanner else "Synced ${bundle.assets.size} assets & ${bundle.workflowRuns.size} runs."
                        )
                    }
                },
                onFailure = { err ->
                    _uiState.update {
                        it.copy(
                            isLoading = false,
                            errorMessage = err.message ?: "Could not refresh repository."
                        )
                    }
                }
            )
        }
    }

    fun updateSmartConfig(transform: (SmartAssetConfig) -> SmartAssetConfig) {
        val next = transform(_uiState.value.smartConfig)
        _uiState.update {
            it.copy(
                smartConfig = next,
                blueprints = BlueprintTemplates.generateAll(next)
            )
        }
        viewModelScope.launch {
            settingsStore.saveSmartAssetConfig(next)
        }
    }

    fun syncConfigToGitHub() {
        val gh = _uiState.value.gitHubConfig
        if (!gh.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Connect your GitHub repository before syncing config.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            gitHubRepository.commitTextFile(
                config = gh,
                path = "smart_asset_config.json",
                content = _uiState.value.smartConfig.toConfigJson(),
                commitMessage = "chore(config): update Smart Asset Engine rules from AssetForge"
            ).fold(
                onSuccess = {
                    _uiState.update {
                        it.copy(
                            isLoading = false,
                            statusBanner = "Committed smart_asset_config.json to ${gh.fullRepoPath}"
                        )
                    }
                },
                onFailure = { err ->
                    _uiState.update { it.copy(isLoading = false, errorMessage = err.message) }
                }
            )
        }
    }

    fun bootstrapRepository() {
        val gh = _uiState.value.gitHubConfig
        if (!gh.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Connect your GitHub repository in Rules first.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null, bootstrapProgress = "Preparing files...") }
            val result = gitHubRepository.bootstrapRepository(
                config = gh,
                blueprints = _uiState.value.blueprints,
                configJson = _uiState.value.smartConfig.toConfigJson(),
                onProgress = { current, total, path ->
                    _uiState.update { it.copy(bootstrapProgress = "Pushing $current/$total: $path") }
                }
            )
            result.fold(
                onSuccess = { count ->
                    _uiState.update {
                        it.copy(
                            isLoading = false,
                            isRepoBootstrapped = true,
                            bootstrapProgress = null,
                            statusBanner = "Bootstrapped $count Godot + Smart Asset Engine files to ${gh.fullRepoPath}."
                        )
                    }
                    refreshFromGitHub(silent = true)
                },
                onFailure = { err ->
                    _uiState.update {
                        it.copy(
                            isLoading = false,
                            bootstrapProgress = null,
                            errorMessage = err.message ?: "Bootstrap failed."
                        )
                    }
                }
            )
        }
    }

    fun pushSingleBlueprint(blueprint: BlueprintFile) {
        val gh = _uiState.value.gitHubConfig
        if (!gh.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Connect your GitHub repository first.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            gitHubRepository.commitTextFile(
                config = gh,
                path = blueprint.path,
                content = blueprint.content,
                commitMessage = "chore(blueprint): update ${blueprint.path}"
            ).fold(
                onSuccess = {
                    _uiState.update {
                        it.copy(isLoading = false, statusBanner = "Pushed ${blueprint.path} to GitHub.")
                    }
                },
                onFailure = { err ->
                    _uiState.update { it.copy(isLoading = false, errorMessage = err.message) }
                }
            )
        }
    }

    fun onFilePicked(uri: Uri) {
        val resolver = getApplication<Application>().contentResolver
        var displayName = "model.glb"
        var size = 0L
        resolver.query(uri, null, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                if (nameIdx >= 0) displayName = cursor.getString(nameIdx) ?: displayName
                if (sizeIdx >= 0) size = cursor.getLong(sizeIdx)
            }
        }
        val ext = displayName.substringAfterLast('.', "").lowercase()
        val inferred = AssetCategory.inferFromFilename(displayName)
        val cleanName = buildCleanFileName(displayName, inferred)
        _uiState.update {
            it.copy(
                pickedFile = PickedLocalFile(
                    uri = uri,
                    originalName = displayName,
                    sizeBytes = size,
                    extension = ext,
                    category = inferred,
                    cleanFileName = cleanName
                ),
                errorMessage = null
            )
        }
    }

    fun updatePickedCategory(category: AssetCategory) {
        val current = _uiState.value.pickedFile ?: return
        _uiState.update {
            it.copy(
                pickedFile = current.copy(
                    category = category,
                    cleanFileName = buildCleanFileName(current.originalName, category)
                )
            )
        }
    }

    fun updatePickedCleanName(newName: String) {
        val current = _uiState.value.pickedFile ?: return
        val sanitized = newName.replace(" ", "_").replace(Regex("[^a-zA-Z0-9._-]"), "")
        _uiState.update {
            it.copy(pickedFile = current.copy(cleanFileName = sanitized))
        }
    }

    fun clearPickedFile() {
        _uiState.update { it.copy(pickedFile = null) }
    }

    fun uploadPickedAsset() {
        val gh = _uiState.value.gitHubConfig
        val picked = _uiState.value.pickedFile
        if (!gh.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Connect your GitHub repository in Rules before uploading.") }
            return
        }
        if (picked == null) {
            _uiState.update { it.copy(errorMessage = "Select a 3D model, texture, or audio file first.") }
            return
        }
        if (!picked.supportedFormat) {
            _uiState.update { it.copy(errorMessage = "Unsupported extension .${picked.extension}. Allowed: GLB, GLTF, FBX, OBJ, PNG, JPG, WAV, MP3.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isUploading = true, errorMessage = null, statusBanner = null) }
            val result = gitHubRepository.uploadLocalAsset(
                config = gh,
                contentResolver = getApplication<Application>().contentResolver,
                file = picked
            )
            result.fold(
                onSuccess = { message ->
                    _uiState.update {
                        it.copy(
                            isUploading = false,
                            pickedFile = null,
                            statusBanner = "$message — Smart Asset Optimizer will trigger automatically."
                        )
                    }
                    refreshFromGitHub(silent = true)
                },
                onFailure = { err ->
                    _uiState.update {
                        it.copy(
                            isUploading = false,
                            errorMessage = err.message ?: "Asset upload failed."
                        )
                    }
                }
            )
        }
    }

    fun triggerWorkflow(workflowFileName: String, displayLabel: String) {
        val gh = _uiState.value.gitHubConfig
        if (!gh.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Connect your GitHub repository first.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            gitHubRepository.triggerWorkflow(gh, workflowFileName).fold(
                onSuccess = {
                    _uiState.update {
                        it.copy(isLoading = false, statusBanner = "Triggered '$displayLabel' on GitHub Actions.")
                    }
                    refreshFromGitHub(silent = true)
                },
                onFailure = { err ->
                    _uiState.update { it.copy(isLoading = false, errorMessage = err.message) }
                }
            )
        }
    }

    fun submitQualityDecision(asset: RepoAssetItem, decision: String, note: String) {
        val gh = _uiState.value.gitHubConfig
        if (!gh.isValidCredentials) {
            _uiState.update { it.copy(errorMessage = "Connect your GitHub repository to record approval.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            gitHubRepository.submitManualApproval(gh, asset, decision, note).fold(
                onSuccess = {
                    _uiState.update {
                        it.copy(isLoading = false, statusBanner = "Saved '$decision' report for ${asset.name}.")
                    }
                    refreshFromGitHub(silent = true)
                },
                onFailure = { err ->
                    _uiState.update { it.copy(isLoading = false, errorMessage = err.message) }
                }
            )
        }
    }

    fun setLibraryFilter(stage: AssetStage?) {
        _uiState.update { it.copy(selectedLibraryFilter = stage) }
    }

    fun setSearchQuery(query: String) {
        _uiState.update { it.copy(searchQuery = query) }
    }

    private fun buildCleanFileName(originalName: String, category: AssetCategory): String {
        val base = originalName.substringBeforeLast('.')
            .lowercase()
            .replace(Regex("[^a-z0-9]+"), "_")
            .trim('_')
            .ifEmpty { "asset" }
        val ext = originalName.substringAfterLast('.', "glb").lowercase()
        val knownPrefixes = AssetCategory.entries.map { it.prefix }
        val stripped = knownPrefixes.fold(base) { acc, pref ->
            if (acc.startsWith(pref)) acc.removePrefix(pref) else acc
        }.trim('_').ifEmpty { "model" }
        return "${category.prefix}${stripped}.$ext"
    }

    private fun nowLabel(): String {
        val fmt = SimpleDateFormat("HH:mm, dd MMM", Locale.getDefault())
        return fmt.format(Date())
    }
}
