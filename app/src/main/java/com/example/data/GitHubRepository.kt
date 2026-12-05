package com.example.data

import android.content.ContentResolver
import android.net.Uri
import android.util.Base64
import com.example.model.AssetCategory
import com.example.model.AssetReport
import com.example.model.AssetStage
import com.example.model.BlueprintFile
import com.example.model.GitHubConfig
import com.example.model.PickedLocalFile
import com.example.model.ReleaseArtifact
import com.example.model.RepoAssetItem
import com.example.model.UploadRoutingTarget
import com.example.model.WorkflowRunItem
import com.squareup.moshi.Moshi
import com.squareup.moshi.kotlin.reflect.KotlinJsonAdapterFactory
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody
import okio.BufferedSink
import okio.source
import org.json.JSONObject
import retrofit2.Retrofit
import retrofit2.converter.moshi.MoshiConverterFactory
import java.net.URLEncoder
import java.nio.charset.StandardCharsets
import java.util.concurrent.TimeUnit

data class RepoSyncBundle(
    val assets: List<RepoAssetItem>,
    val workflowRuns: List<WorkflowRunItem>,
    val releaseArtifacts: List<ReleaseArtifact>,
    val bootstrapped: Boolean
)

class GitHubRepository {

    private val okHttpClient: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(90, TimeUnit.SECONDS)
        .writeTimeout(180, TimeUnit.SECONDS)
        .addInterceptor { chain ->
            val request = chain.request().newBuilder()
                .header("Accept", "application/vnd.github+json")
                .header("X-GitHub-Api-Version", "2022-11-28")
                .build()
            chain.proceed(request)
        }
        .build()

    private val moshi: Moshi = Moshi.Builder()
        .add(KotlinJsonAdapterFactory())
        .build()

    private val api: GitHubApiService = Retrofit.Builder()
        .baseUrl("https://api.github.com/")
        .client(okHttpClient)
        .addConverterFactory(MoshiConverterFactory.create(moshi))
        .build()
        .create(GitHubApiService::class.java)

    private fun authHeader(token: String): String = "Bearer ${token.trim()}"

    suspend fun verifyConnection(config: GitHubConfig): Result<GitHubRepoResponse> =
        withContext(Dispatchers.IO) {
            runCatching {
                val resp = api.getRepository(
                    auth = authHeader(config.token),
                    owner = config.owner.trim(),
                    repo = config.repo.trim()
                )
                if (!resp.isSuccessful) {
                    val code = resp.code()
                    val msg = when (code) {
                        401 -> "Invalid GitHub token (401 Unauthorized)."
                        403 -> "Token lacks repository access scope (403 Forbidden)."
                        404 -> "Repository '${config.owner}/${config.repo}' not found (404)."
                        else -> "GitHub API error ($code)."
                    }
                    error(msg)
                }
                resp.body() ?: error("Empty repository response from GitHub.")
            }
        }

    suspend fun syncRepositoryState(config: GitHubConfig): Result<RepoSyncBundle> =
        withContext(Dispatchers.IO) {
            runCatching {
                val auth = authHeader(config.token)
                val owner = config.owner.trim()
                val repo = config.repo.trim()
                val branch = config.branch.trim().ifEmpty { "main" }

                val reportsByStem = mutableMapOf<String, AssetReport>()
                val reportFiles = safeListDir(auth, owner, repo, "reports", branch)
                reportFiles.filter { it.name.endsWith(".json") }.take(40).forEach { file ->
                    val contentResp = runCatching {
                        api.getFile(auth, owner, repo, file.path, branch)
                    }.getOrNull()
                    val encoded = contentResp?.body()?.content
                    if (!encoded.isNullOrBlank()) {
                        val decoded = String(
                            Base64.decode(encoded.replace("\n", ""), Base64.DEFAULT),
                            StandardCharsets.UTF_8
                        )
                        parseAssetReport(decoded)?.let { parsed ->
                            val stem = file.name.removeSuffix(".json").removeSuffix("_report")
                            reportsByStem[stem.lowercase()] = parsed
                        }
                    }
                }

                val assets = mutableListOf<RepoAssetItem>()
                val folderQueries = listOf(
                    "Asset" to AssetStage.PROCESSED,
                    "processed/models" to AssetStage.PROCESSED,
                    "processed/textures" to AssetStage.PROCESSED,
                    "processed/audio" to AssetStage.PROCESSED,
                    "incoming/models" to AssetStage.INCOMING,
                    "incoming/textures" to AssetStage.INCOMING,
                    "incoming/audio" to AssetStage.INCOMING,
                    "generated/lod" to AssetStage.LOD_GENERATED
                )

                for ((path, stage) in folderQueries) {
                    val files = safeListDir(auth, owner, repo, path, branch)
                    files.filter { it.type == "file" && it.name != ".gitkeep" }.forEach { dto ->
                        val stem = dto.name.substringBeforeLast('.').lowercase()
                        assets += RepoAssetItem(
                            name = dto.name,
                            path = dto.path,
                            sizeBytes = dto.size,
                            stage = stage,
                            category = AssetCategory.inferFromFilename(dto.name),
                            sha = dto.sha,
                            downloadUrl = dto.downloadUrl,
                            report = reportsByStem[stem]
                        )
                    }
                }

                // Fetch Releases (originals-vault & APK builds)
                val releaseArtifacts = mutableListOf<ReleaseArtifact>()
                val releasesResp = runCatching { api.getReleases(auth, owner, repo) }.getOrNull()
                if (releasesResp?.isSuccessful == true) {
                    releasesResp.body().orEmpty().forEach { rel ->
                        rel.assets.forEach { ra ->
                            val isApk = ra.name.endsWith(".apk", ignoreCase = true) ||
                                ra.name.endsWith(".aab", ignoreCase = true)
                            releaseArtifacts += ReleaseArtifact(
                                tagName = rel.tagName,
                                releaseName = rel.name ?: rel.tagName,
                                fileName = ra.name,
                                sizeBytes = ra.size,
                                downloadUrl = ra.browserDownloadUrl,
                                updatedAt = ra.updatedAt,
                                isApk = isApk
                            )
                            if (rel.tagName.contains("original", ignoreCase = true) && !isApk) {
                                assets += RepoAssetItem(
                                    name = ra.name,
                                    path = "releases/${rel.tagName}/${ra.name}",
                                    sizeBytes = ra.size,
                                    stage = AssetStage.ORIGINALS_VAULT,
                                    category = AssetCategory.inferFromFilename(ra.name),
                                    sha = ra.id.toString(),
                                    downloadUrl = ra.browserDownloadUrl,
                                    report = reportsByStem[ra.name.substringBeforeLast('.').lowercase()]
                                )
                            }
                        }
                    }
                }

                // Fetch GitHub Actions workflow runs
                val runsResp = runCatching { api.getWorkflowRuns(auth, owner, repo) }.getOrNull()
                val runs = if (runsResp?.isSuccessful == true) {
                    runsResp.body()?.workflowRuns.orEmpty().map { dto ->
                        WorkflowRunItem(
                            id = dto.id,
                            name = dto.name ?: dto.path.orEmpty(),
                            workflowPath = dto.path.orEmpty(),
                            status = dto.status,
                            conclusion = dto.conclusion,
                            updatedAt = dto.updatedAt,
                            htmlUrl = dto.htmlUrl
                        )
                    }
                } else {
                    emptyList()
                }

                val hasProjectGodot = runCatching {
                    api.getFile(auth, owner, repo, "project.godot", branch).isSuccessful
                }.getOrDefault(false)

                RepoSyncBundle(
                    assets = assets,
                    workflowRuns = runs,
                    releaseArtifacts = releaseArtifacts,
                    bootstrapped = hasProjectGodot
                )
            }
        }

    suspend fun commitTextFile(
        config: GitHubConfig,
        path: String,
        content: String,
        commitMessage: String
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val auth = authHeader(config.token)
            val owner = config.owner.trim()
            val repo = config.repo.trim()
            val branch = config.branch.trim().ifEmpty { "main" }

            val existingSha = runCatching {
                val res = api.getFile(auth, owner, repo, path, branch)
                if (res.isSuccessful) res.body()?.sha else null
            }.getOrNull()

            val encoded = Base64.encodeToString(
                content.toByteArray(StandardCharsets.UTF_8),
                Base64.NO_WRAP
            )
            val resp = api.putFile(
                auth = auth,
                owner = owner,
                repo = repo,
                path = path,
                body = PutContentRequest(
                    message = commitMessage,
                    content = encoded,
                    branch = branch,
                    sha = existingSha
                )
            )
            if (!resp.isSuccessful) {
                error("Commit failed for $path (${resp.code()}): ${resp.errorBody()?.string().orEmpty().take(160)}")
            }
        }
    }

    suspend fun bootstrapRepository(
        config: GitHubConfig,
        blueprints: List<BlueprintFile>,
        configJson: String,
        onProgress: (Int, Int, String) -> Unit
    ): Result<Int> = withContext(Dispatchers.IO) {
        runCatching {
            val allFiles = mutableListOf<Pair<String, String>>()
            val folders = listOf(
                "incoming/models/.gitkeep",
                "incoming/textures/.gitkeep",
                "incoming/audio/.gitkeep",
                "originals/models/.gitkeep",
                "originals/textures/.gitkeep",
                "originals/audio/.gitkeep",
                "processed/models/.gitkeep",
                "processed/textures/.gitkeep",
                "processed/audio/.gitkeep",
                "generated/lod/.gitkeep",
                "generated/collisions/.gitkeep",
                "generated/materials/.gitkeep",
                "scenes/.gitkeep",
                "reports/.gitkeep"
            )
            folders.forEach { allFiles += it to "" }
            allFiles += "smart_asset_config.json" to configJson
            blueprints.forEach { bp -> allFiles += bp.path to bp.content }

            val total = allFiles.size
            allFiles.forEachIndexed { index, (path, content) ->
                onProgress(index + 1, total, path)
                commitTextFile(
                    config = config,
                    path = path,
                    content = content,
                    commitMessage = "chore(assetforge): scaffold $path"
                ).getOrThrow()
            }
            total
        }
    }

    suspend fun uploadLocalAsset(
        config: GitHubConfig,
        contentResolver: ContentResolver,
        file: PickedLocalFile
    ): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            if (file.routingTarget == UploadRoutingTarget.REPO_INCOMING) {
                val targetPath = "${file.category.folderPath}/${file.cleanFileName}"
                val bytes = contentResolver.openInputStream(file.uri)?.use { it.readBytes() }
                    ?: error("Unable to read selected file from device.")
                val encoded = Base64.encodeToString(bytes, Base64.NO_WRAP)

                val auth = authHeader(config.token)
                val owner = config.owner.trim()
                val repo = config.repo.trim()
                val branch = config.branch.trim().ifEmpty { "main" }
                val existingSha = runCatching {
                    val existing = api.getFile(auth, owner, repo, targetPath, branch)
                    if (existing.isSuccessful) existing.body()?.sha else null
                }.getOrNull()

                val resp = api.putFile(
                    auth = auth,
                    owner = owner,
                    repo = repo,
                    path = targetPath,
                    body = PutContentRequest(
                        message = "feat(assets): upload ${file.cleanFileName} via AssetForge",
                        content = encoded,
                        branch = branch,
                        sha = existingSha
                    )
                )
                if (!resp.isSuccessful) {
                    error("Upload failed (${resp.code()}): ${resp.errorBody()?.string().orEmpty().take(160)}")
                }
                "Committed to $targetPath"
            } else {
                uploadLargeFileToRelease(
                    config = config,
                    contentResolver = contentResolver,
                    uri = file.uri,
                    fileName = file.cleanFileName,
                    sizeBytes = file.sizeBytes
                )
            }
        }
    }

    private suspend fun uploadLargeFileToRelease(
        config: GitHubConfig,
        contentResolver: ContentResolver,
        uri: Uri,
        fileName: String,
        sizeBytes: Long
    ): String {
        val auth = authHeader(config.token)
        val owner = config.owner.trim()
        val repo = config.repo.trim()
        val tagName = "incoming-assets"

        val releases = api.getReleases(auth, owner, repo).body().orEmpty()
        val release = releases.firstOrNull { it.tagName == tagName }
            ?: api.createRelease(
                auth = auth,
                owner = owner,
                repo = repo,
                body = CreateReleaseRequest(
                    tagName = tagName,
                    name = "Incoming Large 3D Assets (≥ 80 MB)",
                    body = "Staging vault for high-poly original 3D models uploaded via AssetForge."
                )
            ).let { res ->
                if (!res.isSuccessful) error("Could not create incoming-assets release (${res.code()}).")
                res.body() ?: error("Release creation returned empty body.")
            }

        val cleanBaseUploadUrl = release.uploadUrl.substringBefore("{")
        val encodedName = URLEncoder.encode(fileName, "UTF-8")
        val uploadUrl = "$cleanBaseUploadUrl?name=$encodedName"

        val streamingBody = object : RequestBody() {
            override fun contentType() = "application/octet-stream".toMediaType()
            override fun contentLength(): Long = sizeBytes
            override fun writeTo(sink: BufferedSink) {
                contentResolver.openInputStream(uri)?.source()?.use { source ->
                    sink.writeAll(source)
                } ?: error("Cannot open stream for $fileName")
            }
        }

        val request = Request.Builder()
            .url(uploadUrl)
            .header("Authorization", auth)
            .post(streamingBody)
            .build()

        okHttpClient.newCall(request).execute().use { response ->
            if (!response.isSuccessful) {
                error("Release asset upload failed (${response.code}).")
            }
        }
        return "Uploaded to GitHub Release '$tagName' ($fileName)"
    }

    suspend fun triggerWorkflow(
        config: GitHubConfig,
        workflowFileName: String
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val resp = api.dispatchWorkflow(
                auth = authHeader(config.token),
                owner = config.owner.trim(),
                repo = config.repo.trim(),
                workflowId = workflowFileName,
                body = WorkflowDispatchRequest(ref = config.branch.trim().ifEmpty { "main" })
            )
            if (!resp.isSuccessful) {
                error("Workflow trigger failed (${resp.code()}). Ensure $workflowFileName exists on ${config.branch}.")
            }
        }
    }

    suspend fun submitManualApproval(
        config: GitHubConfig,
        asset: RepoAssetItem,
        decision: String,
        reviewerNote: String
    ): Result<Unit> {
        val stem = asset.name.substringBeforeLast('.')
        val existing = asset.report
        val json = JSONObject().apply {
            put("asset_name", asset.name)
            put("status", existing?.status ?: if (decision == "APPROVED") "PASSED" else "REJECTED")
            put("manual_approval", decision)
            put("reviewer_note", reviewerNote)
            put("original_triangles", existing?.originalTriangles ?: 0)
            put("lod0_triangles", existing?.lod0Triangles ?: asset.category.defaultTargetTriangles)
            put("lod1_triangles", existing?.lod1Triangles ?: (asset.category.defaultTargetTriangles / 3))
            put("lod2_triangles", existing?.lod2Triangles ?: (asset.category.defaultTargetTriangles / 10))
            put("has_billboard_lod3", existing?.hasBillboardLod3 ?: true)
            put("vertex_count", existing?.vertexCount ?: 0)
            put("material_count", existing?.materialCount ?: 1)
            put("texture_resolution", existing?.textureResolution ?: asset.category.textureResolution)
            put("has_uv_map", existing?.hasUvMap ?: true)
            put("has_normal_map", existing?.hasNormalMap ?: true)
            put("has_animations", existing?.hasAnimations ?: false)
            put("file_size_mb", existing?.fileSizeMb ?: asset.sizeMb)
            put("quality_score", existing?.qualityScore ?: 95)
            put("notes", reviewerNote.ifBlank { existing?.notes ?: "Reviewed via AssetForge Mobile" })
        }
        return commitTextFile(
            config = config,
            path = "reports/${stem}_report.json",
            content = json.toString(2),
            commitMessage = "chore(qa): mark ${asset.name} as $decision"
        )
    }

    private suspend fun safeListDir(
        auth: String,
        owner: String,
        repo: String,
        path: String,
        branch: String
    ): List<GitHubContentDto> {
        return runCatching {
            val resp = api.listDirectory(auth, owner, repo, path, branch)
            if (resp.isSuccessful) resp.body().orEmpty() else emptyList()
        }.getOrDefault(emptyList())
    }

    private fun parseAssetReport(jsonText: String): AssetReport? = runCatching {
        val obj = JSONObject(jsonText)
        AssetReport(
            assetName = obj.optString("asset_name", "Unknown"),
            status = obj.optString("status", "PASSED"),
            originalTriangles = obj.optInt("original_triangles", 0),
            lod0Triangles = obj.optInt("lod0_triangles", 0),
            lod1Triangles = obj.optInt("lod1_triangles", 0),
            lod2Triangles = obj.optInt("lod2_triangles", 0),
            hasBillboardLod3 = obj.optBoolean("has_billboard_lod3", true),
            vertexCount = obj.optInt("vertex_count", 0),
            materialCount = obj.optInt("material_count", 1),
            textureResolution = obj.optString("texture_resolution", "1K ASTC"),
            hasUvMap = obj.optBoolean("has_uv_map", true),
            hasNormalMap = obj.optBoolean("has_normal_map", true),
            hasAnimations = obj.optBoolean("has_animations", false),
            fileSizeMb = obj.optDouble("file_size_mb", 0.0),
            qualityScore = obj.optInt("quality_score", 90),
            notes = obj.optString("notes", ""),
            manualApproval = obj.optString("manual_approval", "PENDING")
        )
    }.getOrNull()
}
