package com.refugiooffline.refugio_offline

import android.content.Context
import org.kiwix.libkiwix.JNIKiwix
import org.kiwix.libzim.Archive
import org.kiwix.libzim.EntryNotFoundException
import org.kiwix.libzim.Query
import org.kiwix.libzim.Searcher
import org.kiwix.libzim.SuggestionSearcher
import java.io.File
import java.net.URLDecoder
import java.util.concurrent.ConcurrentHashMap

/**
 * Gestiona instancias abiertas de archivos `.zim` usando `org.kiwix:libkiwix` / `libzim`.
 *
 * No descomprime los archivos ni abre servidores HTTP locales.
 */
object ZimManager {
    private val openArchives = ConcurrentHashMap<String, Archive>()
    private val archivePaths = ConcurrentHashMap<String, String>()

    @Volatile
    private var jniInitialized = false

    @Volatile
    private var appContext: Context? = null

    /**
     * Carga las librerías nativas de `libkiwix` / `libzim` en el orden requerido
     * mediante `JNIKiwix` (`ReLinker`). Debe invocarse antes de instanciar `Archive`.
     */
    @Synchronized
    fun ensureInitialized(context: Context? = null) {
        if (context != null) {
            appContext = context.applicationContext
        }
        if (jniInitialized) return
        val ctx = appContext
        if (ctx != null) {
            JNIKiwix(ctx)
        } else {
            System.loadLibrary("c++_shared")
            System.loadLibrary("kiwix")
            System.loadLibrary("zim")
            System.loadLibrary("kiwix_wrapper")
            System.loadLibrary("zim_wrapper")
        }
        jniInitialized = true
    }

    @Synchronized
    fun openArchive(filePath: String, context: Context? = null): Map<String, Any?> {
        ensureInitialized(context)
        val file = File(filePath)
        if (!file.exists() || !file.isFile) {
            throw IllegalArgumentException("El archivo ZIM no existe: $filePath")
        }

        val archive = Archive(file.absolutePath)
        // Limitar cachés para mantener bajo el consumo de RAM en dispositivos de 2 GB.
        archive.setDirentCacheMaxSize(512L)
        archive.setClusterCacheMaxSize(4L * 1024L * 1024L)

        val uuid = archive.uuid.ifBlank { file.absolutePath.hashCode().toString() }
        openArchives[uuid]?.let { old ->
            if (old !== archive) {
                try {
                    old.dispose()
                } catch (_: Exception) {
                }
            }
        }
        openArchives[uuid] = archive
        archivePaths[uuid] = file.absolutePath

        val mainPath = try {
            if (archive.hasMainEntry()) {
                archive.mainEntry.getItem(true).path
            } else {
                ""
            }
        } catch (_: Exception) {
            ""
        }

        return mapOf(
            "archiveId" to uuid,
            "filePath" to file.absolutePath,
            "title" to safeMetadata(archive, "Title").ifBlank { file.nameWithoutExtension },
            "description" to safeMetadata(archive, "Description"),
            "language" to safeMetadata(archive, "Language"),
            "date" to safeMetadata(archive, "Date"),
            "creator" to safeMetadata(archive, "Creator"),
            "articleCount" to archive.articleCount,
            "mediaCount" to archive.mediaCount,
            "fileSize" to archive.filesize,
            "mainPath" to mainPath,
            "hasFulltextIndex" to archive.hasFulltextIndex(),
        )
    }

    @Synchronized
    fun getOrOpenByPath(filePath: String): Pair<String, Archive> {
        val existingId = archivePaths.entries.firstOrNull { it.value == filePath }?.key
        if (existingId != null) {
            openArchives[existingId]?.let { return existingId to it }
        }
        val meta = openArchive(filePath)
        val id = meta["archiveId"] as String
        return id to openArchives[id]!!
    }

    @Synchronized
    fun getById(archiveId: String): Archive? = openArchives[archiveId]

    @Synchronized
    fun closeArchive(archiveId: String) {
        archivePaths.remove(archiveId)
        val archive = openArchives.remove(archiveId) ?: return
        try {
            archive.dispose()
        } catch (_: Exception) {
        }
    }

    fun readEntryBytes(archive: Archive, rawPath: String): Pair<String, ByteArray>? {
        val cleaned = try {
            URLDecoder.decode(rawPath, "UTF-8")
        } catch (_: Exception) {
            rawPath
        }.trimStart('/')

        val candidates = listOf(cleaned, rawPath.trimStart('/'))
        for (candidate in candidates) {
            if (candidate.isEmpty()) continue
            try {
                val entry = archive.getEntryByPath(candidate)
                val item = entry.getItem(true)
                val blob = item.data
                val bytes = blob.data ?: ByteArray(0)
                val mime = normalizeMimeType(item.mimetype)
                blob.dispose()
                return mime to bytes
            } catch (_: EntryNotFoundException) {
            } catch (_: Exception) {
            }
        }
        return null
    }

    fun searchArchive(
        archive: Archive,
        archiveId: String,
        archiveTitle: String,
        queryText: String,
        limit: Int,
    ): List<Map<String, Any?>> {
        val trimmed = queryText.trim()
        if (trimmed.isEmpty()) return emptyList()
        val results = mutableListOf<Map<String, Any?>>()

        if (archive.hasFulltextIndex()) {
            var searcher: Searcher? = null
            var queryObj: Query? = null
            var search: org.kiwix.libzim.Search? = null
            var iterator: org.kiwix.libzim.SearchIterator? = null
            try {
                searcher = Searcher(archive)
                queryObj = Query(trimmed)
                search = searcher.search(queryObj)
                iterator = search.getResults(0, limit)
                while (iterator.hasNext() && results.size < limit) {
                    val path = iterator.path
                    val title = iterator.title
                    val snippet = iterator.snippet ?: ""
                    val score = iterator.score
                    iterator.next()
                    results.add(
                        mapOf(
                            "archiveId" to archiveId,
                            "archiveTitle" to archiveTitle,
                            "path" to path,
                            "title" to title,
                            "snippet" to stripHtmlTags(snippet),
                            "score" to score.toDouble(),
                        )
                    )
                }
            } catch (_: Exception) {
                // Si falla el índice full-text, se intenta búsqueda por sugerencias.
            } finally {
                try {
                    iterator?.dispose()
                } catch (_: Exception) {
                }
                try {
                    search?.dispose()
                } catch (_: Exception) {
                }
                try {
                    queryObj?.dispose()
                } catch (_: Exception) {
                }
                try {
                    searcher?.dispose()
                } catch (_: Exception) {
                }
            }
        }

        if (results.isEmpty()) {
            var suggestionSearcher: SuggestionSearcher? = null
            var suggestionSearch: org.kiwix.libzim.SuggestionSearch? = null
            var iter: org.kiwix.libzim.SuggestionIterator? = null
            try {
                suggestionSearcher = SuggestionSearcher(archive)
                suggestionSearch = suggestionSearcher.suggest(trimmed)
                iter = suggestionSearch.getResults(0, limit)
                var rank = 100
                while (iter.hasNext() && results.size < limit) {
                    val item = iter.next()
                    results.add(
                        mapOf(
                            "archiveId" to archiveId,
                            "archiveTitle" to archiveTitle,
                            "path" to item.path,
                            "title" to item.title,
                            "snippet" to if (item.hasSnippet()) stripHtmlTags(item.snippet ?: "") else "",
                            "score" to rank.toDouble(),
                        )
                    )
                    rank--
                }
            } catch (_: Exception) {
            } finally {
                try {
                    iter?.dispose()
                } catch (_: Exception) {
                }
                try {
                    suggestionSearch?.dispose()
                } catch (_: Exception) {
                }
                try {
                    suggestionSearcher?.dispose()
                } catch (_: Exception) {
                }
            }
        }

        return results
    }

    private fun safeMetadata(archive: Archive, key: String): String {
        return try {
            archive.getMetadata(key) ?: ""
        } catch (_: Exception) {
            ""
        }
    }

    private fun normalizeMimeType(rawMime: String?): String {
        if (rawMime.isNullOrBlank()) return "application/octet-stream"
        return rawMime.split(";").first().trim()
    }

    private fun stripHtmlTags(raw: String): String {
        return raw
            .replace(Regex("<[^>]*>"), "")
            .replace("&nbsp;", " ")
            .replace("&amp;", "&")
            .replace("&lt;", "<")
            .replace("&gt;", ">")
            .replace(Regex("\\s+"), " ")
            .trim()
    }
}
