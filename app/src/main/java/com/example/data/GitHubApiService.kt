package com.example.data

import com.squareup.moshi.Json
import com.squareup.moshi.JsonClass
import okhttp3.ResponseBody
import retrofit2.Response
import retrofit2.http.Body
import retrofit2.http.GET
import retrofit2.http.Header
import retrofit2.http.POST
import retrofit2.http.PUT
import retrofit2.http.Path
import retrofit2.http.Query

@JsonClass(generateAdapter = true)
data class GitHubRepoResponse(
    @Json(name = "full_name") val fullName: String,
    @Json(name = "default_branch") val defaultBranch: String = "main",
    @Json(name = "private") val isPrivate: Boolean = false
)

@JsonClass(generateAdapter = true)
data class GitHubContentDto(
    val name: String,
    val path: String,
    val sha: String = "",
    val size: Long = 0L,
    val type: String = "file",
    @Json(name = "download_url") val downloadUrl: String? = null,
    val content: String? = null
)

@JsonClass(generateAdapter = true)
data class PutContentRequest(
    val message: String,
    val content: String,
    val branch: String,
    val sha: String? = null
)

@JsonClass(generateAdapter = true)
data class WorkflowRunsEnvelope(
    @Json(name = "workflow_runs") val workflowRuns: List<WorkflowRunDto> = emptyList()
)

@JsonClass(generateAdapter = true)
data class WorkflowRunDto(
    val id: Long,
    val name: String? = null,
    val path: String? = null,
    val status: String = "unknown",
    val conclusion: String? = null,
    @Json(name = "updated_at") val updatedAt: String = "",
    @Json(name = "html_url") val htmlUrl: String = ""
)

@JsonClass(generateAdapter = true)
data class WorkflowDispatchRequest(
    val ref: String
)

@JsonClass(generateAdapter = true)
data class GitHubReleaseDto(
    val id: Long,
    @Json(name = "tag_name") val tagName: String,
    val name: String? = null,
    @Json(name = "upload_url") val uploadUrl: String = "",
    val assets: List<GitHubReleaseAssetDto> = emptyList()
)

@JsonClass(generateAdapter = true)
data class GitHubReleaseAssetDto(
    val id: Long,
    val name: String,
    val size: Long = 0L,
    @Json(name = "browser_download_url") val browserDownloadUrl: String = "",
    @Json(name = "updated_at") val updatedAt: String = ""
)

@JsonClass(generateAdapter = true)
data class CreateReleaseRequest(
    @Json(name = "tag_name") val tagName: String,
    val name: String,
    val body: String,
    val draft: Boolean = false,
    val prerelease: Boolean = false
)

interface GitHubApiService {

    @GET("repos/{owner}/{repo}")
    suspend fun getRepository(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String
    ): Response<GitHubRepoResponse>

    @GET("repos/{owner}/{repo}/contents/{path}")
    suspend fun listDirectory(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String,
        @Path("path", encoded = true) path: String,
        @Query("ref") ref: String
    ): Response<List<GitHubContentDto>>

    @GET("repos/{owner}/{repo}/contents/{path}")
    suspend fun getFile(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String,
        @Path("path", encoded = true) path: String,
        @Query("ref") ref: String
    ): Response<GitHubContentDto>

    @PUT("repos/{owner}/{repo}/contents/{path}")
    suspend fun putFile(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String,
        @Path("path", encoded = true) path: String,
        @Body body: PutContentRequest
    ): Response<ResponseBody>

    @GET("repos/{owner}/{repo}/actions/runs")
    suspend fun getWorkflowRuns(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String,
        @Query("per_page") perPage: Int = 20
    ): Response<WorkflowRunsEnvelope>

    @POST("repos/{owner}/{repo}/actions/workflows/{workflowId}/dispatches")
    suspend fun dispatchWorkflow(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String,
        @Path("workflowId") workflowId: String,
        @Body body: WorkflowDispatchRequest
    ): Response<ResponseBody>

    @GET("repos/{owner}/{repo}/releases")
    suspend fun getReleases(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String
    ): Response<List<GitHubReleaseDto>>

    @POST("repos/{owner}/{repo}/releases")
    suspend fun createRelease(
        @Header("Authorization") auth: String,
        @Path("owner") owner: String,
        @Path("repo") repo: String,
        @Body body: CreateReleaseRequest
    ): Response<GitHubReleaseDto>
}
