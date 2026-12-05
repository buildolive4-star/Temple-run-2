package com.example.data

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.example.model.GitHubConfig
import com.example.model.SmartAssetConfig
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.assetForgeDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "asset_forge_preferences"
)

class SettingsStore(private val context: Context) {

    private object Keys {
        val GH_OWNER = stringPreferencesKey("gh_owner")
        val GH_REPO = stringPreferencesKey("gh_repo")
        val GH_BRANCH = stringPreferencesKey("gh_branch")
        val GH_TOKEN = stringPreferencesKey("gh_token")
        val GH_CONNECTED = booleanPreferencesKey("gh_connected")
        val GH_LAST_SYNC = stringPreferencesKey("gh_last_sync")

        val PRESERVE_ORIGINALS = booleanPreferencesKey("preserve_originals")
        val QUALITY_OVERRIDE = booleanPreferencesKey("quality_override")
        val AUTO_ADD_LIBRARY_ONLY = booleanPreferencesKey("auto_add_library_only")
        val TREE_TRIS = intPreferencesKey("tree_tris")
        val CHAR_TRIS = intPreferencesKey("char_tris")
        val BLDG_TRIS = intPreferencesKey("bldg_tris")
        val VEH_TRIS = intPreferencesKey("veh_tris")
        val PROP_TRIS = intPreferencesKey("prop_tris")
        val OVERRIDE_CAP_TRIS = intPreferencesKey("override_cap_tris")
        val TARGET_FPS = intPreferencesKey("target_fps")
        val AUTO_DISTANT_LOD = booleanPreferencesKey("auto_distant_lod")
        val DYNAMIC_CULLING = booleanPreferencesKey("dynamic_culling")
        val ADAPTIVE_SHADOWS = booleanPreferencesKey("adaptive_shadows")
        val ADAPTIVE_PARTICLES = booleanPreferencesKey("adaptive_particles")
        val PRESERVE_HERO = booleanPreferencesKey("preserve_hero")
        val ASTC_COMPRESSION = booleanPreferencesKey("astc_compression")
        val PRESERVE_NORMALS = booleanPreferencesKey("preserve_normals")
    }

    val gitHubConfigFlow: Flow<GitHubConfig> = context.assetForgeDataStore.data.map { prefs ->
        GitHubConfig(
            owner = prefs[Keys.GH_OWNER] ?: "buildolive4-star",
            repo = prefs[Keys.GH_REPO] ?: "Temple-run-2",
            branch = prefs[Keys.GH_BRANCH] ?: "main",
            token = prefs[Keys.GH_TOKEN].orEmpty(),
            isConnected = prefs[Keys.GH_CONNECTED] ?: false,
            lastSyncedLabel = prefs[Keys.GH_LAST_SYNC] ?: "Not synced yet"
        )
    }

    val smartAssetConfigFlow: Flow<SmartAssetConfig> = context.assetForgeDataStore.data.map { prefs ->
        SmartAssetConfig(
            targetFps = prefs[Keys.TARGET_FPS] ?: 60,
            preserveOriginalModels = prefs[Keys.PRESERVE_ORIGINALS] ?: true,
            allowQualityOverrideAbove100k = prefs[Keys.QUALITY_OVERRIDE] ?: true,
            autoAddToLibraryOnly = prefs[Keys.AUTO_ADD_LIBRARY_ONLY] ?: true,
            treeTargetTriangles = prefs[Keys.TREE_TRIS] ?: 100_000,
            characterTargetTriangles = prefs[Keys.CHAR_TRIS] ?: 100_000,
            buildingTargetTriangles = prefs[Keys.BLDG_TRIS] ?: 100_000,
            vehicleTargetTriangles = prefs[Keys.VEH_TRIS] ?: 80_000,
            rockPropTargetTriangles = prefs[Keys.PROP_TRIS] ?: 40_000,
            qualityOverrideCapTriangles = prefs[Keys.OVERRIDE_CAP_TRIS] ?: 150_000,
            autoDistantLod = prefs[Keys.AUTO_DISTANT_LOD] ?: true,
            dynamicObjectCulling = prefs[Keys.DYNAMIC_CULLING] ?: true,
            adaptiveShadowDistance = prefs[Keys.ADAPTIVE_SHADOWS] ?: true,
            adaptiveParticleDensity = prefs[Keys.ADAPTIVE_PARTICLES] ?: true,
            preserveHeroQuality = prefs[Keys.PRESERVE_HERO] ?: true,
            astcTextureCompression = prefs[Keys.ASTC_COMPRESSION] ?: true,
            preserveNormalMaps = prefs[Keys.PRESERVE_NORMALS] ?: true
        )
    }

    suspend fun saveGitHubConfig(config: GitHubConfig) {
        context.assetForgeDataStore.edit { prefs ->
            prefs[Keys.GH_OWNER] = config.owner.trim()
            prefs[Keys.GH_REPO] = config.repo.trim()
            prefs[Keys.GH_BRANCH] = config.branch.trim().ifEmpty { "main" }
            prefs[Keys.GH_TOKEN] = config.token.trim()
            prefs[Keys.GH_CONNECTED] = config.isConnected
            prefs[Keys.GH_LAST_SYNC] = config.lastSyncedLabel
        }
    }

    suspend fun saveSmartAssetConfig(config: SmartAssetConfig) {
        context.assetForgeDataStore.edit { prefs ->
            prefs[Keys.TARGET_FPS] = config.targetFps
            prefs[Keys.PRESERVE_ORIGINALS] = config.preserveOriginalModels
            prefs[Keys.QUALITY_OVERRIDE] = config.allowQualityOverrideAbove100k
            prefs[Keys.AUTO_ADD_LIBRARY_ONLY] = config.autoAddToLibraryOnly
            prefs[Keys.TREE_TRIS] = config.treeTargetTriangles
            prefs[Keys.CHAR_TRIS] = config.characterTargetTriangles
            prefs[Keys.BLDG_TRIS] = config.buildingTargetTriangles
            prefs[Keys.VEH_TRIS] = config.vehicleTargetTriangles
            prefs[Keys.PROP_TRIS] = config.rockPropTargetTriangles
            prefs[Keys.OVERRIDE_CAP_TRIS] = config.qualityOverrideCapTriangles
            prefs[Keys.AUTO_DISTANT_LOD] = config.autoDistantLod
            prefs[Keys.DYNAMIC_CULLING] = config.dynamicObjectCulling
            prefs[Keys.ADAPTIVE_SHADOWS] = config.adaptiveShadowDistance
            prefs[Keys.ADAPTIVE_PARTICLES] = config.adaptiveParticleDensity
            prefs[Keys.PRESERVE_HERO] = config.preserveHeroQuality
            prefs[Keys.ASTC_COMPRESSION] = config.astcTextureCompression
            prefs[Keys.PRESERVE_NORMALS] = config.preserveNormalMaps
        }
    }
}
