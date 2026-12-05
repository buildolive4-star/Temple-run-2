package com.example.model

import android.net.Uri
import org.json.JSONObject

enum class AssetCategory(
    val displayName: String,
    val prefix: String,
    val folderPath: String,
    val defaultTargetTriangles: Int,
    val maxQualityOverrideTriangles: Int,
    val textureResolution: String,
    val lodSummary: String,
    val is3DModel: Boolean = true
) {
    HERO_CHARACTER(
        displayName = "Hero Character",
        prefix = "hero_",
        folderPath = "incoming/models",
        defaultTargetTriangles = 100_000,
        maxQualityOverrideTriangles = 160_000,
        textureResolution = "2K (ASTC 4x4)",
        lodSummary = "LOD0 100K • LOD1 40K • LOD2 15K • LOD3 4K"
    ),
    CHARACTER(
        displayName = "Character",
        prefix = "char_",
        folderPath = "incoming/models",
        defaultTargetTriangles = 100_000,
        maxQualityOverrideTriangles = 150_000,
        textureResolution = "1K–2K (ASTC 6x6)",
        lodSummary = "LOD0 100K • LOD1 35K • LOD2 12K • LOD3 Billboard"
    ),
    TREE(
        displayName = "Tree / Foliage",
        prefix = "tree_",
        folderPath = "incoming/models",
        defaultTargetTriangles = 100_000,
        maxQualityOverrideTriangles = 140_000,
        textureResolution = "512–1K (ASTC 6x6)",
        lodSummary = "LOD0 100K • LOD1 30K • LOD2 10K • LOD3 Billboard"
    ),
    BUILDING(
        displayName = "Building",
        prefix = "bldg_",
        folderPath = "incoming/models",
        defaultTargetTriangles = 100_000,
        maxQualityOverrideTriangles = 150_000,
        textureResolution = "1K (ASTC 6x6)",
        lodSummary = "LOD0 100K • LOD1 35K • LOD2 12K • LOD3 Impostor"
    ),
    VEHICLE(
        displayName = "Vehicle",
        prefix = "veh_",
        folderPath = "incoming/models",
        defaultTargetTriangles = 80_000,
        maxQualityOverrideTriangles = 130_000,
        textureResolution = "1K–2K (ASTC 4x4)",
        lodSummary = "LOD0 80K • LOD1 30K • LOD2 10K • LOD3 3K"
    ),
    SMALL_PROP(
        displayName = "Rock / Small Prop",
        prefix = "prop_",
        folderPath = "incoming/models",
        defaultTargetTriangles = 40_000,
        maxQualityOverrideTriangles = 65_000,
        textureResolution = "256–512 (ASTC 8x8)",
        lodSummary = "LOD0 40K • LOD1 15K • LOD2 4K • LOD3 Cull"
    ),
    TEXTURE(
        displayName = "Texture Map",
        prefix = "tex_",
        folderPath = "incoming/textures",
        defaultTargetTriangles = 0,
        maxQualityOverrideTriangles = 0,
        textureResolution = "ASTC Auto + Normal Safe",
        lodSummary = "Mipmaps + Normal Preservation",
        is3DModel = false
    ),
    AUDIO(
        displayName = "Audio / SFX",
        prefix = "sfx_",
        folderPath = "incoming/audio",
        defaultTargetTriangles = 0,
        maxQualityOverrideTriangles = 0,
        textureResolution = "OGG Vorbis / PCM",
        lodSummary = "Mobile Spatial Audio Ready",
        is3DModel = false
    );

    companion object {
        fun inferFromFilename(filename: String): AssetCategory {
            val lower = filename.lowercase()
            return when {
                lower.endsWith(".png") || lower.endsWith(".jpg") || lower.endsWith(".jpeg") || lower.endsWith(".webp") -> TEXTURE
                lower.endsWith(".wav") || lower.endsWith(".mp3") || lower.endsWith(".ogg") -> AUDIO
                lower.startsWith("hero_") -> HERO_CHARACTER
                lower.startsWith("char_") -> CHARACTER
                lower.startsWith("tree_") -> TREE
                lower.startsWith("bldg_") -> BUILDING
                lower.startsWith("veh_") -> VEHICLE
                lower.startsWith("prop_") || lower.startsWith("rock_") -> SMALL_PROP
                else -> CHARACTER
            }
        }
    }
}

enum class UploadRoutingTarget(val label: String, val badge: String) {
    REPO_INCOMING("GitHub Repo → incoming/", "Direct Commit (< 80 MB)"),
    GITHUB_RELEASE_INCOMING("GitHub Release → incoming-assets", "Large File Vault (≥ 80 MB)")
}

data class PickedLocalFile(
    val uri: Uri,
    val originalName: String,
    val sizeBytes: Long,
    val extension: String,
    val category: AssetCategory,
    val cleanFileName: String
) {
    val sizeMb: Double get() = sizeBytes / (1024.0 * 1024.0)
    val routingTarget: UploadRoutingTarget
        get() = if (sizeBytes >= 80L * 1024L * 1024L) {
            UploadRoutingTarget.GITHUB_RELEASE_INCOMING
        } else {
            UploadRoutingTarget.REPO_INCOMING
        }

    val supportedFormat: Boolean
        get() = extension.lowercase() in SUPPORTED_EXTENSIONS

    companion object {
        val SUPPORTED_EXTENSIONS = setOf("glb", "gltf", "fbx", "obj", "png", "jpg", "jpeg", "wav", "mp3")
    }
}

data class GitHubConfig(
    val owner: String = "buildolive4-star",
    val repo: String = "Temple-run-2",
    val branch: String = "main",
    val token: String = "",
    val isConnected: Boolean = false,
    val repoDefaultBranch: String = "main",
    val lastSyncedLabel: String = "Not synced yet"
) {
    val isValidCredentials: Boolean
        get() = owner.isNotBlank() && repo.isNotBlank() && token.isNotBlank()

    val fullRepoPath: String
        get() = if (owner.isNotBlank() && repo.isNotBlank()) "$owner/$repo" else "Not connected"
}

data class SmartAssetConfig(
    val godotVersion: String = "4.4-stable (Mobile Vulkan)",
    val targetFps: Int = 60,
    val targetRamRange: String = "4–6 GB",
    val maxOriginalTriangles: Int = 4_000_000,
    val preferredGlbMinMb: Int = 2,
    val preferredGlbMaxMb: Int = 10,
    // Core 3 Project Decisions
    val preserveOriginalModels: Boolean = true,
    val allowQualityOverrideAbove100k: Boolean = true,
    val autoAddToLibraryOnly: Boolean = true,
    // Per-Category Target Budgets
    val treeTargetTriangles: Int = 100_000,
    val characterTargetTriangles: Int = 100_000,
    val buildingTargetTriangles: Int = 100_000,
    val vehicleTargetTriangles: Int = 80_000,
    val rockPropTargetTriangles: Int = 40_000,
    val qualityOverrideCapTriangles: Int = 150_000,
    // Performance Manager Toggles
    val autoDistantLod: Boolean = true,
    val dynamicObjectCulling: Boolean = true,
    val adaptiveShadowDistance: Boolean = true,
    val adaptiveParticleDensity: Boolean = true,
    val preserveHeroQuality: Boolean = true,
    val astcTextureCompression: Boolean = true,
    val preserveNormalMaps: Boolean = true
) {
    fun toConfigJson(): String {
        val root = JSONObject()
        root.put("engine", "Godot 4 Mobile Vulkan")
        root.put("target_fps", targetFps)
        root.put("target_ram_gb", targetRamRange)
        root.put("max_original_triangles", maxOriginalTriangles)
        root.put("preferred_glb_mb_range", JSONObject().apply {
            put("min", preferredGlbMinMb)
            put("max", preferredGlbMaxMb)
            put("hard_limit", false)
        })
        root.put("core_rules", JSONObject().apply {
            put("preserve_original_models", preserveOriginalModels)
            put("allow_quality_override_above_100k", allowQualityOverrideAbove100k)
            put("quality_override_max_triangles", qualityOverrideCapTriangles)
            put("auto_add_to_library_without_scene_placement", autoAddToLibraryOnly)
        })
        root.put("category_triangle_budgets", JSONObject().apply {
            put("tree", treeTargetTriangles)
            put("character", characterTargetTriangles)
            put("hero_character", characterTargetTriangles)
            put("building", buildingTargetTriangles)
            put("vehicle", vehicleTargetTriangles)
            put("rock_prop", rockPropTargetTriangles)
        })
        root.put("lod_profiles", JSONObject().apply {
            put("lod0_close", "50K-100K")
            put("lod1_medium", "15K-40K")
            put("lod2_far", "3K-15K")
            put("lod3_very_far", "Billboard")
        })
        root.put("texture_strategy", JSONObject().apply {
            put("compression", if (astcTextureCompression) "ASTC" else "ETC2")
            put("preserve_normal_maps", preserveNormalMaps)
            put("hero_character", "2K")
            put("character", "1K-2K")
            put("building", "1K")
            put("tree", "512-1K")
            put("small_prop", "256-512")
        })
        root.put("performance_manager", JSONObject().apply {
            put("auto_distant_lod", autoDistantLod)
            put("dynamic_culling", dynamicObjectCulling)
            put("adaptive_shadow_distance", adaptiveShadowDistance)
            put("adaptive_particles", adaptiveParticleDensity)
            put("protect_hero_visuals", preserveHeroQuality)
        })
        return root.toString(2)
    }
}

enum class AssetStage(val label: String) {
    INCOMING("Incoming Queue"),
    PROCESSED("Optimized"),
    ORIGINALS_VAULT("Original Vault"),
    LOD_GENERATED("LOD Mesh")
}

data class RepoAssetItem(
    val name: String,
    val path: String,
    val sizeBytes: Long,
    val stage: AssetStage,
    val category: AssetCategory,
    val sha: String,
    val downloadUrl: String?,
    val report: AssetReport? = null
) {
    val sizeMb: Double get() = sizeBytes / (1024.0 * 1024.0)
}

data class AssetReport(
    val assetName: String,
    val status: String, // PASSED, QUALITY_OVERRIDE, NEEDS_REVIEW, REJECTED
    val originalTriangles: Int,
    val lod0Triangles: Int,
    val lod1Triangles: Int,
    val lod2Triangles: Int,
    val hasBillboardLod3: Boolean,
    val vertexCount: Int,
    val materialCount: Int,
    val textureResolution: String,
    val hasUvMap: Boolean,
    val hasNormalMap: Boolean,
    val hasAnimations: Boolean,
    val fileSizeMb: Double,
    val qualityScore: Int,
    val notes: String,
    val manualApproval: String = "PENDING" // PENDING, APPROVED, REJECTED
)

data class WorkflowRunItem(
    val id: Long,
    val name: String,
    val workflowPath: String,
    val status: String, // queued, in_progress, completed
    val conclusion: String?, // success, failure, cancelled, null
    val updatedAt: String,
    val htmlUrl: String
)

data class ReleaseArtifact(
    val tagName: String,
    val releaseName: String,
    val fileName: String,
    val sizeBytes: Long,
    val downloadUrl: String,
    val updatedAt: String,
    val isApk: Boolean
)

data class BlueprintFile(
    val id: String,
    val path: String,
    val title: String,
    val phase: String,
    val language: String,
    val description: String,
    val content: String
)

data class ValidationCheckItem(
    val id: String,
    val title: String,
    val expected: String,
    val status: String // READY, PASSED, FAILED, RUNNING
)
