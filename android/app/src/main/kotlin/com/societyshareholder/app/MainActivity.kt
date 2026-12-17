package com.societyshareholder.app

import android.Manifest
import android.annotation.SuppressLint
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.ProgressBar
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    companion object {
        private const val GALLERY_CHANNEL = "com.societyshareholder.app/gallery"
        private const val SESSION_CHANNEL = "com.societyshareholder.app/session"
        private const val APP_INFO_CHANNEL = "com.societyshareholder.app/app_info"
        private const val CERTIFICATE_CHANNEL = "com.societyshareholder.app/certificate"
        private const val CERTIFICATE_WEBVIEW_TYPE = "com.societyshareholder.app/certificate_webview"
        private const val SESSION_PREFS_NAME = "society_auth_session"
        private const val SESSION_USER_KEY = "login_user"
        private const val STORAGE_PERMISSION_REQUEST_CODE = 4201
    }

    private var pendingBytes: ByteArray? = null
    private var pendingFileName: String? = null
    private var pendingMimeType: String? = null
    private var pendingIsPdfDownload: Boolean = false
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GALLERY_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "saveImageToGallery") {
                val bytes = call.argument<ByteArray>("bytes")
                val fileName = call.argument<String>("fileName") ?: "qr_code.jpg"
                val mimeType = call.argument<String>("mimeType") ?: "image/jpeg"
                if (bytes == null || bytes.isEmpty()) {
                    result.error("INVALID_ARGS", "Image bytes are empty", null)
                    return@setMethodCallHandler
                }
                handleSaveImage(bytes, fileName, mimeType, result)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SESSION_CHANNEL
        ).setMethodCallHandler { call, result ->
            val prefs = applicationContext.getSharedPreferences(
                SESSION_PREFS_NAME,
                Context.MODE_PRIVATE
            )
            when (call.method) {
                "saveSession" -> {
                    val json = call.argument<String>("sessionJson")
                    val userId = call.argument<String>("userId") ?: ""
                    if (json.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "sessionJson is empty", null)
                    } else {
                        val editor = prefs.edit().putString(SESSION_USER_KEY, json)
                        if (userId.isNotEmpty()) {
                            editor.putString("user_$userId", json)
                        }
                        editor.commit()
                        result.success(true)
                    }
                }
                "loadSession" -> {
                    result.success(prefs.getString(SESSION_USER_KEY, null))
                }
                "loadUserById" -> {
                    val userId = call.argument<String>("userId") ?: ""
                    val raw = if (userId.isNotEmpty()) {
                        prefs.getString("user_$userId", null)
                    } else {
                        null
                    }
                    result.success(raw)
                }
                "clearSession" -> {
                    prefs.edit().remove(SESSION_USER_KEY).commit()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_INFO_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        result.success(pkgInfo.versionName ?: "1.0.0")
                    } catch (e: Exception) {
                        result.error("VERSION_ERROR", e.message, null)
                    }
                }
                "openUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    if (url.isBlank()) {
                        result.error("INVALID_URL", "URL is empty", null)
                    } else {
                        try {
                            val chromeIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                setPackage("com.android.chrome")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            try {
                                startActivity(chromeIntent)
                            } catch (_: Exception) {
                                val fallbackIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(fallbackIntent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("OPEN_URL_FAILED", e.message ?: "Unable to open URL", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CERTIFICATE_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "renderUrlToImage" -> {
                    val url = call.argument<String>("url") ?: ""
                    if (url.isBlank()) {
                        result.error("INVALID_URL", "URL is empty", null)
                    } else {
                        renderUrlToImage(url, result)
                    }
                }
                "renderPdfPages" -> {
                    val pdfBytes = call.argument<ByteArray>("pdfBytes")
                    if (pdfBytes == null || pdfBytes.isEmpty()) {
                        result.error("INVALID_PDF", "PDF bytes are empty", null)
                    } else {
                        renderPdfPages(pdfBytes, result)
                    }
                }
                "shareCertificate" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "share_certificate.png"
                    val mimeType = call.argument<String>("mimeType") ?: "image/png"
                    val text = call.argument<String>("text") ?: ""
                    shareCertificateNative(bytes, fileName, mimeType, text, result)
                }
                "savePdfToDownloads" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "share_certificate.pdf"
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("INVALID_ARGS", "PDF bytes are empty", null)
                    } else {
                        handleSaveMediaFile(
                            bytes = bytes,
                            fileName = fileName,
                            mimeType = "application/pdf",
                            isPdfDownload = true,
                            result = result
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }

        flutterEngine
            .platformViewsController
            .registry
            .registerViewFactory(
                CERTIFICATE_WEBVIEW_TYPE,
                CertificateWebViewFactory()
            )
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun renderUrlToImage(url: String, result: MethodChannel.Result) {
        val mainHandler = Handler(Looper.getMainLooper())
        val completed = AtomicBoolean(false)

        mainHandler.post {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    WebView.enableSlowWholeDocumentDraw()
                }
            } catch (_: Exception) {
                // Ignore if already initialized.
            }

            val widthPx = 1080
            val initialHeightPx = 1528
            val rootContent = findViewById<ViewGroup>(android.R.id.content)
            val webView = WebView(this)
            webView.setLayerType(View.LAYER_TYPE_SOFTWARE, null)
            webView.setBackgroundColor(Color.WHITE)
            webView.alpha = 0.01f
            webView.translationX = 10000f
            webView.settings.apply {
                javaScriptEnabled = true
                domStorageEnabled = true
                loadWithOverviewMode = true
                useWideViewPort = true
                mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
                setSupportZoom(false)
            }
            rootContent?.addView(
                webView,
                ViewGroup.LayoutParams(widthPx, initialHeightPx)
            )

            fun cleanupAndFinish(onFinish: () -> Unit) {
                if (completed.compareAndSet(false, true)) {
                    onFinish()
                    mainHandler.post {
                        try {
                            (webView.parent as? ViewGroup)?.removeView(webView)
                            webView.stopLoading()
                            webView.destroy()
                        } catch (_: Exception) {
                        }
                    }
                }
            }

            val timeoutRunnable = Runnable {
                cleanupAndFinish {
                    result.error("RENDER_TIMEOUT", "Timed out rendering certificate", null)
                }
            }
            mainHandler.postDelayed(timeoutRunnable, 12_000L)

            webView.webViewClient = object : WebViewClient() {
                override fun onPageFinished(view: WebView, finishedUrl: String) {
                    mainHandler.postDelayed({
                        if (completed.get()) return@postDelayed
                        try {
                            val measuredContentHeight =
                                (view.contentHeight * view.scale).toInt()
                            val captureHeight = measuredContentHeight.coerceIn(720, 2800)
                            val lp = view.layoutParams
                            if (lp != null) {
                                lp.width = widthPx
                                lp.height = captureHeight
                                view.layoutParams = lp
                            }
                            view.measure(
                                View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                                View.MeasureSpec.makeMeasureSpec(captureHeight, View.MeasureSpec.EXACTLY)
                            )
                            view.layout(0, 0, widthPx, captureHeight)

                            val bitmap = Bitmap.createBitmap(
                                widthPx,
                                captureHeight,
                                Bitmap.Config.ARGB_8888
                            )
                            val canvas = Canvas(bitmap)
                            canvas.drawColor(Color.WHITE)
                            view.alpha = 1f
                            view.draw(canvas)

                            val out = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                            bitmap.recycle()
                            val pngBytes = out.toByteArray()

                            mainHandler.removeCallbacks(timeoutRunnable)
                            cleanupAndFinish {
                                result.success(pngBytes)
                            }
                        } catch (e: Exception) {
                            mainHandler.removeCallbacks(timeoutRunnable)
                            cleanupAndFinish {
                                result.error("RENDER_FAILED", e.message ?: "Capture failed", null)
                            }
                        }
                    }, 600L)
                }

                override fun onReceivedError(
                    view: WebView,
                    request: WebResourceRequest,
                    error: WebResourceError
                ) {
                    if (request.isForMainFrame) {
                        mainHandler.removeCallbacks(timeoutRunnable)
                        cleanupAndFinish {
                            result.error(
                                "RENDER_ERROR",
                                error.description?.toString() ?: "Page load error",
                                null
                            )
                        }
                    }
                }
            }

            webView.loadUrl(url)
        }
    }

    private fun renderPdfPages(pdfBytes: ByteArray, result: MethodChannel.Result) {
        Thread {
            var tempFile: File? = null
            var pfd: ParcelFileDescriptor? = null
            var renderer: PdfRenderer? = null
            try {
                val cacheFolder = File(cacheDir, "shared_certificates")
                if (!cacheFolder.exists()) {
                    cacheFolder.mkdirs()
                }
                tempFile = File.createTempFile("cert_", ".pdf", cacheFolder)
                FileOutputStream(tempFile).use { stream ->
                    stream.write(pdfBytes)
                    stream.flush()
                }

                pfd = ParcelFileDescriptor.open(
                    tempFile,
                    ParcelFileDescriptor.MODE_READ_ONLY
                )
                renderer = PdfRenderer(pfd)

                val totalPages = renderer.pageCount.coerceAtMost(10)
                val renderedPages = ArrayList<ByteArray>(totalPages)
                val targetWidthPx = 1240

                for (index in 0 until totalPages) {
                    val page = renderer.openPage(index)
                    try {
                        val pageWidth = page.width.coerceAtLeast(1)
                        val pageHeight = page.height.coerceAtLeast(1)
                        val targetHeightPx =
                            ((pageHeight.toFloat() / pageWidth.toFloat()) * targetWidthPx)
                                .toInt()
                                .coerceAtLeast(1)

                        val bitmap = Bitmap.createBitmap(
                            targetWidthPx,
                            targetHeightPx,
                            Bitmap.Config.ARGB_8888
                        )
                        val canvas = Canvas(bitmap)
                        canvas.drawColor(Color.WHITE)
                        page.render(
                            bitmap,
                            null,
                            null,
                            PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY
                        )

                        val out = ByteArrayOutputStream()
                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                        bitmap.recycle()
                        renderedPages.add(out.toByteArray())
                    } finally {
                        page.close()
                    }
                }

                runOnUiThread { result.success(renderedPages) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("PDF_RENDER_FAILED", e.message ?: "Failed to render PDF", null)
                }
            } finally {
                try {
                    renderer?.close()
                } catch (_: Exception) {
                }
                try {
                    pfd?.close()
                } catch (_: Exception) {
                }
                try {
                    tempFile?.delete()
                } catch (_: Exception) {
                }
            }
        }.start()
    }

    private fun shareCertificateNative(
        bytes: ByteArray?,
        fileName: String,
        mimeType: String,
        text: String,
        result: MethodChannel.Result
    ) {
        try {
            val sendIntent = Intent(Intent.ACTION_SEND)
            if (bytes != null && bytes.isNotEmpty()) {
                val shareDir = File(cacheDir, "shared_certificates")
                if (!shareDir.exists()) {
                    shareDir.mkdirs()
                }
                val targetFile = File(shareDir, fileName)
                FileOutputStream(targetFile).use { stream ->
                    stream.write(bytes)
                    stream.flush()
                }
                val contentUri = FileProvider.getUriForFile(
                    this,
                    "${packageName}.fileprovider",
                    targetFile
                )
                sendIntent.type = mimeType
                sendIntent.putExtra(Intent.EXTRA_STREAM, contentUri)
                sendIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                if (text.isNotBlank()) {
                    sendIntent.putExtra(Intent.EXTRA_TEXT, text)
                }
            } else {
                sendIntent.type = "text/plain"
                sendIntent.putExtra(Intent.EXTRA_TEXT, text)
            }
            val chooser = Intent.createChooser(sendIntent, "Share Certificate").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(chooser)
            result.success(true)
        } catch (e: Exception) {
            result.error("SHARE_FAILED", e.message ?: "Unable to share certificate", null)
        }
    }

    private fun handleSaveImage(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        result: MethodChannel.Result
    ) {
        handleSaveMediaFile(
            bytes = bytes,
            fileName = fileName,
            mimeType = mimeType,
            isPdfDownload = false,
            result = result
        )
    }

    private fun handleSaveMediaFile(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        isPdfDownload: Boolean,
        result: MethodChannel.Result
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            Build.VERSION.SDK_INT < Build.VERSION_CODES.Q
        ) {
            val granted = checkSelfPermission(
                Manifest.permission.WRITE_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                pendingBytes = bytes
                pendingFileName = fileName
                pendingMimeType = mimeType
                pendingIsPdfDownload = isPdfDownload
                pendingResult = result
                requestPermissions(
                    arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                    STORAGE_PERMISSION_REQUEST_CODE
                )
                return
            }
        }
        saveBytesAsync(bytes, fileName, mimeType, isPdfDownload, result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == STORAGE_PERMISSION_REQUEST_CODE) {
            val res = pendingResult
            val bytes = pendingBytes
            val fileName = pendingFileName
            val mimeType = pendingMimeType
            val isPdf = pendingIsPdfDownload
            pendingResult = null
            pendingBytes = null
            pendingFileName = null
            pendingMimeType = null
            pendingIsPdfDownload = false

            if (res != null && bytes != null && fileName != null && mimeType != null) {
                if (grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                ) {
                    saveBytesAsync(bytes, fileName, mimeType, isPdf, res)
                } else {
                    res.error("PERMISSION_DENIED", "Storage permission denied", null)
                }
            }
        }
    }

    private fun saveBytesAsync(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        isPdfDownload: Boolean = false,
        result: MethodChannel.Result
    ) {
        Thread {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val resolver = applicationContext.contentResolver
                    val collectionUri = if (isPdfDownload) {
                        MediaStore.Downloads.EXTERNAL_CONTENT_URI
                    } else {
                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                    }
                    val values = ContentValues().apply {
                        put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                        put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                        put(
                            MediaStore.MediaColumns.RELATIVE_PATH,
                            if (isPdfDownload) Environment.DIRECTORY_DOWNLOADS else "${Environment.DIRECTORY_PICTURES}/SocietyQR"
                        )
                        put(MediaStore.MediaColumns.IS_PENDING, 1)
                    }
                    var uri = resolver.insert(collectionUri, values)
                    if (uri == null && !isPdfDownload) {
                        values.put(
                            MediaStore.MediaColumns.RELATIVE_PATH,
                            Environment.DIRECTORY_PICTURES
                        )
                        uri = resolver.insert(collectionUri, values)
                    }
                    val targetUri = uri
                        ?: throw IllegalStateException("Failed to create MediaStore record")

                    resolver.openOutputStream(targetUri)?.use { stream ->
                        stream.write(bytes)
                        stream.flush()
                    } ?: throw IllegalStateException("Failed to open output stream")

                    values.clear()
                    values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                    resolver.update(targetUri, values, null, null)
                } else {
                    @Suppress("DEPRECATION")
                    val rootDir = Environment.getExternalStoragePublicDirectory(
                        if (isPdfDownload) Environment.DIRECTORY_DOWNLOADS else Environment.DIRECTORY_PICTURES
                    )
                    val targetDir = if (isPdfDownload) rootDir else File(rootDir, "SocietyQR")
                    if (!targetDir.exists()) {
                        targetDir.mkdirs()
                    }
                    val targetFile = File(targetDir, fileName)
                    FileOutputStream(targetFile).use { stream ->
                        stream.write(bytes)
                        stream.flush()
                    }
                    MediaScannerConnection.scanFile(
                        applicationContext,
                        arrayOf(targetFile.absolutePath),
                        arrayOf(mimeType),
                        null
                    )
                }
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("SAVE_FAILED", e.message ?: "Failed to save file", null)
                }
            }
        }.start()
    }

    private class CertificateWebViewFactory :
        PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
            val params = args as? Map<*, *>
            val url = params?.get("url") as? String ?: ""
            return CertificatePlatformView(context, url)
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private class CertificatePlatformView(
        context: Context,
        url: String
    ) : PlatformView {
        private val container = FrameLayout(context).apply {
            setBackgroundColor(Color.WHITE)
        }
        private val progressBar = ProgressBar(context).apply {
            isIndeterminate = true
        }
        private val webView = WebView(context).apply {
            setBackgroundColor(Color.WHITE)
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.loadWithOverviewMode = true
            settings.useWideViewPort = true
            settings.builtInZoomControls = true
            settings.displayZoomControls = false
            settings.mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
            webChromeClient = WebChromeClient()
            webViewClient = object : WebViewClient() {
                override fun onPageFinished(view: WebView?, url: String?) {
                    progressBar.visibility = View.GONE
                }

                override fun onReceivedError(
                    view: WebView?,
                    request: WebResourceRequest?,
                    error: WebResourceError?
                ) {
                    if (request?.isForMainFrame == true) {
                        progressBar.visibility = View.GONE
                    }
                }
            }
        }

        init {
            container.addView(
                webView,
                FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT
                )
            )
            container.addView(
                progressBar,
                FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER
                )
            )
            if (url.isNotBlank()) {
                webView.loadUrl(url)
            } else {
                progressBar.visibility = View.GONE
            }
        }

        override fun getView(): View = container

        override fun dispose() {
            webView.stopLoading()
            webView.destroy()
        }
    }
}
