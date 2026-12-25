package com.refugiooffline.refugio_offline

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val storageChannel = "com.refugiooffline.app/storage"
    private val zimChannel = "com.refugiooffline.app/zim"
    private val zimExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDiskSpace" -> {
                        val pathArg = call.argument<String>("path")
                        val targetDir = if (!pathArg.isNullOrBlank()) {
                            File(pathArg)
                        } else {
                            filesDir
                        }
                        try {
                            if (!targetDir.exists()) {
                                targetDir.mkdirs()
                            }
                            val statFs = StatFs(targetDir.absolutePath)
                            val response = mapOf(
                                "totalBytes" to statFs.totalBytes,
                                "availableBytes" to statFs.availableBytes
                            )
                            result.success(response)
                        } catch (e: Exception) {
                            result.error(
                                "STATFS_ERROR",
                                "No se pudo consultar el espacio disponible: ${e.message}",
                                null
                            )
                        }
                    }

                    "getGlEsVersion" -> {
                        try {
                            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                            val config = am.deviceConfigurationInfo
                            val major = config.reqGlEsVersion ushr 16
                            val minor = config.reqGlEsVersion and 0xFFFF
                            result.success(
                                mapOf(
                                    "raw" to config.reqGlEsVersion,
                                    "major" to major,
                                    "minor" to minor,
                                    "label" to config.glEsVersion
                                )
                            )
                        } catch (e: Exception) {
                            result.error(
                                "GLES_ERROR",
                                "No se pudo comprobar OpenGL ES: ${e.message}",
                                null
                            )
                        }
                    }

                    "getAppInfo" -> {
                        try {
                            val pkgInfo = packageManager.getPackageInfo(packageName, 0)
                            val primaryAbi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                            result.success(
                                mapOf(
                                    "versionName" to (pkgInfo.versionName ?: "1.0.0"),
                                    "primaryAbi" to primaryAbi,
                                    "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                                )
                            )
                        } catch (e: Exception) {
                            result.error(
                                "APP_INFO_ERROR",
                                "No se pudo leer la información de la app: ${e.message}",
                                null
                            )
                        }
                    }

                    "installApk" -> {
                        val filePath = call.argument<String>("filePath").orEmpty()
                        val apkFile = File(filePath)
                        if (!apkFile.exists() || !apkFile.isFile) {
                            result.error("APK_MISSING", "Archivo APK no encontrado.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val authority = "$packageName.fileprovider"
                            val apkUri = FileProvider.getUriForFile(this, authority, apkFile)
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "INSTALL_ERROR",
                                "No se pudo abrir el instalador de Android: ${e.message}",
                                null
                            )
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, zimChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openArchive" -> {
                        val filePath = call.argument<String>("filePath").orEmpty()
                        val appCtx = applicationContext
                        zimExecutor.execute {
                            try {
                                val meta = ZimManager.openArchive(filePath, appCtx)
                                mainHandler.post { result.success(meta) }
                            } catch (e: Throwable) {
                                mainHandler.post {
                                    result.error(
                                        "ZIM_OPEN_ERROR",
                                        e.message ?: "No se pudo abrir el archivo ZIM.",
                                        null
                                    )
                                }
                            }
                        }
                    }

                    "closeArchive" -> {
                        val archiveId = call.argument<String>("archiveId").orEmpty()
                        zimExecutor.execute {
                            ZimManager.closeArchive(archiveId)
                            mainHandler.post { result.success(null) }
                        }
                    }

                    "search" -> {
                        val filePath = call.argument<String>("filePath").orEmpty()
                        val title = call.argument<String>("archiveTitle").orEmpty()
                        val query = call.argument<String>("query").orEmpty()
                        val limit = call.argument<Int>("limit") ?: 20
                        val appCtx = applicationContext
                        zimExecutor.execute {
                            try {
                                ZimManager.ensureInitialized(appCtx)
                                val (id, archive) = ZimManager.getOrOpenByPath(filePath)
                                val hits = ZimManager.searchArchive(archive, id, title, query, limit)
                                mainHandler.post { result.success(hits) }
                            } catch (e: Throwable) {
                                mainHandler.post {
                                    result.error(
                                        "ZIM_SEARCH_ERROR",
                                        e.message ?: "Error al buscar en el archivo ZIM.",
                                        null
                                    )
                                }
                            }
                        }
                    }

                    "openArticle" -> {
                        val filePath = call.argument<String>("filePath").orEmpty()
                        val entryPath = call.argument<String>("entryPath").orEmpty()
                        val title = call.argument<String>("title").orEmpty()
                        val textZoom = call.argument<Int>("textZoom") ?: 100
                        val intent = Intent(this, ZimArticleActivity::class.java).apply {
                            putExtra(ZimArticleActivity.EXTRA_FILE_PATH, filePath)
                            putExtra(ZimArticleActivity.EXTRA_ENTRY_PATH, entryPath)
                            putExtra(ZimArticleActivity.EXTRA_TITLE, title)
                            putExtra(ZimArticleActivity.EXTRA_TEXT_ZOOM, textZoom)
                        }
                        startActivity(intent)
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        zimExecutor.shutdownNow()
        super.onDestroy()
    }
}
