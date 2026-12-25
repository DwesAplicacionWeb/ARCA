package com.refugiooffline.refugio_offline

import android.annotation.SuppressLint
import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import java.io.ByteArrayInputStream

/**
 * Visor nativo ligero de artículos ZIM sin servidor HTTP y 100 % sin conexión.
 *
 * Intercepta peticiones al host virtual `https://zim.local/<path>` y devuelve
 * directamente el flujo binario desde `libzim`. Bloquea tráfico externo.
 */
class ZimArticleActivity : Activity() {
    companion object {
        const val EXTRA_FILE_PATH = "file_path"
        const val EXTRA_ENTRY_PATH = "entry_path"
        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT_ZOOM = "text_zoom"
        private const val VIRTUAL_HOST = "zim.local"
    }

    private lateinit var webView: WebView
    private lateinit var titleView: TextView
    private var archiveId: String = ""
    private var textZoom: Int = 100

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val filePath = intent.getStringExtra(EXTRA_FILE_PATH) ?: run {
            finish()
            return
        }
        val initialEntryPath = intent.getStringExtra(EXTRA_ENTRY_PATH).orEmpty()
        val initialTitle = intent.getStringExtra(EXTRA_TITLE) ?: "Enciclopedia offline"
        textZoom = intent.getIntExtra(EXTRA_TEXT_ZOOM, 100).coerceIn(70, 200)

        val (id, archive) = try {
            ZimManager.ensureInitialized(applicationContext)
            ZimManager.getOrOpenByPath(filePath)
        } catch (e: Throwable) {
            Toast.makeText(
                this,
                "No se pudo abrir el archivo ZIM: ${e.message}",
                Toast.LENGTH_LONG
            ).show()
            finish()
            return
        }
        archiveId = id

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            setBackgroundColor(Color.WHITE)
        }

        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.parseColor("#2D5A3D"))
            setPadding(16, 12, 16, 12)
        }

        val backBtn = Button(this).apply {
            text = "←"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.TRANSPARENT)
            setOnClickListener {
                if (::webView.isInitialized && webView.canGoBack()) {
                    webView.goBack()
                } else {
                    finish()
                }
            }
        }

        titleView = TextView(this).apply {
            text = initialTitle
            setTextColor(Color.WHITE)
            textSize = 15f
            maxLines = 1
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            setPadding(8, 0, 8, 0)
        }

        val zoomOutBtn = Button(this).apply {
            text = "A-"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.TRANSPARENT)
            setOnClickListener {
                textZoom = (textZoom - 10).coerceIn(70, 200)
                webView.settings.textZoom = textZoom
            }
        }

        val zoomInBtn = Button(this).apply {
            text = "A+"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.TRANSPARENT)
            setOnClickListener {
                textZoom = (textZoom + 10).coerceIn(70, 200)
                webView.settings.textZoom = textZoom
            }
        }

        topBar.addView(backBtn)
        topBar.addView(titleView)
        topBar.addView(zoomOutBtn)
        topBar.addView(zoomInBtn)

        webView = WebView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            settings.apply {
                javaScriptEnabled = true
                domStorageEnabled = false
                allowFileAccess = false
                allowContentAccess = false
                textZoom = this@ZimArticleActivity.textZoom
                blockNetworkLoads = true
            }
            webViewClient = object : WebViewClient() {
                override fun shouldInterceptRequest(
                    view: WebView?,
                    request: WebResourceRequest?
                ): WebResourceResponse? {
                    val uri = request?.url ?: return null
                    if (uri.host != VIRTUAL_HOST) {
                        return WebResourceResponse(
                            "text/plain",
                            "UTF-8",
                            403,
                            "Offline",
                            emptyMap(),
                            ByteArrayInputStream(ByteArray(0))
                        )
                    }
                    val currentArchive = ZimManager.getById(archiveId) ?: return null
                    val entryPath = uri.encodedPath ?: return null
                    val resolved = ZimManager.readEntryBytes(currentArchive, entryPath)
                        ?: return WebResourceResponse(
                            "text/html",
                            "UTF-8",
                            404,
                            "Not Found",
                            emptyMap(),
                            ByteArrayInputStream(
                                "<html><body><h3>Entrada no encontrada</h3></body></html>".toByteArray()
                            )
                        )
                    return WebResourceResponse(
                        resolved.first,
                        "UTF-8",
                        ByteArrayInputStream(resolved.second)
                    )
                }

                override fun shouldOverrideUrlLoading(
                    view: WebView?,
                    request: WebResourceRequest?
                ): Boolean {
                    val uri = request?.url ?: return true
                    // Bloquea enlaces externos cuando se navega sin conexión.
                    if (uri.host != VIRTUAL_HOST) {
                        Toast.makeText(
                            this@ZimArticleActivity,
                            "Enlace externo bloqueado (modo offline).",
                            Toast.LENGTH_SHORT
                        ).show()
                        return true
                    }
                    return false
                }

                override fun onPageFinished(view: WebView?, url: String?) {
                    super.onPageFinished(view, url)
                    val pageTitle = view?.title
                    if (!pageTitle.isNullOrBlank()) {
                        titleView.text = pageTitle
                    }
                }
            }
        }

        root.addView(topBar)
        root.addView(webView)
        setContentView(root)

        val targetPath = if (initialEntryPath.isNotBlank()) {
            initialEntryPath.trimStart('/')
        } else {
            try {
                if (archive.hasMainEntry()) archive.mainEntry.getItem(true).path else ""
            } catch (_: Exception) {
                ""
            }
        }
        if (targetPath.isBlank()) {
            webView.loadData(
                "<html><body><h3>Este archivo ZIM no tiene página principal definida.</h3></body></html>",
                "text/html",
                "UTF-8"
            )
        } else {
            webView.loadUrl("https://$VIRTUAL_HOST/$targetPath")
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (::webView.isInitialized && webView.canGoBack()) {
            webView.goBack()
        } else {
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        if (::webView.isInitialized) {
            webView.stopLoading()
            webView.destroy()
        }
        super.onDestroy()
    }
}
