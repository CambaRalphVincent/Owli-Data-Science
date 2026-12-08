package com.example.owli

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Bundle
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min

class MainActivity : FlutterActivity() {
    private val pdfExecutor = Executors.newSingleThreadExecutor()
    private var processTextChannel: MethodChannel? = null
    private var pendingProcessText: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureProcessText(intent, notifyFlutter = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureProcessText(intent, notifyFlutter = true)
    }

    override fun onDestroy() {
        processTextChannel?.setMethodCallHandler(null)
        processTextChannel = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "owli/pdf_ocr",
        ).setMethodCallHandler { call, result ->
            if (call.method != "renderPdfPages") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val path = call.argument<String>("path")
            if (path.isNullOrBlank()) {
                result.error("invalid_pdf", "The selected PDF path is unavailable.", null)
                return@setMethodCallHandler
            }

            pdfExecutor.execute {
                try {
                    val paths = renderPdfPages(path)
                    runOnUiThread { result.success(paths) }
                } catch (error: Exception) {
                    runOnUiThread {
                        result.error(
                            "pdf_render_failed",
                            error.message ?: "Could not render this PDF.",
                            null,
                        )
                    }
                }
            }
        }

        processTextChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PROCESS_TEXT_CHANNEL,
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialProcessText" -> {
                        val text = pendingProcessText
                        pendingProcessText = null
                        result.success(text)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun captureProcessText(intent: Intent?, notifyFlutter: Boolean) {
        if (intent == null || intent.action != Intent.ACTION_PROCESS_TEXT) return
        val rawText = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)
            ?.toString()
            ?.trim()
        // Clear extra immediately to avoid replaying stale captures on relaunch.
        intent.removeExtra(Intent.EXTRA_PROCESS_TEXT)
        if (rawText.isNullOrEmpty()) return

        val boundedText = if (rawText.length > MAX_PROCESS_TEXT_LENGTH) {
            rawText.substring(0, MAX_PROCESS_TEXT_LENGTH)
        } else {
            rawText
        }

        val channel = processTextChannel
        if (notifyFlutter && channel != null) {
            pendingProcessText = null
            runOnUiThread {
                channel.invokeMethod("onProcessTextReceived", boundedText)
            }
        } else {
            pendingProcessText = boundedText
        }
    }

    private fun renderPdfPages(path: String): List<String> {
        val input = File(path).canonicalFile
        require(input.isFile) { "The selected PDF could not be found." }
        require(input.length() <= MAX_PDF_BYTES) { "PDF files must be 12 MB or smaller." }

        val descriptor = ParcelFileDescriptor.open(
            input,
            ParcelFileDescriptor.MODE_READ_ONLY,
        )
        val renderer = PdfRenderer(descriptor)
        val outputFiles = mutableListOf<File>()
        try {
            require(renderer.pageCount in 1..MAX_PAGES) {
                "Choose a PDF with 1 to $MAX_PAGES pages."
            }

            for (index in 0 until renderer.pageCount) {
                val page = renderer.openPage(index)
                try {
                    val longestSide = max(page.width, page.height).toFloat()
                    val scale = min(2f, MAX_BITMAP_SIDE / longestSide)
                    val width = max(1, (page.width * scale).toInt())
                    val height = max(1, (page.height * scale).toInt())
                    val bitmap = Bitmap.createBitmap(
                        width,
                        height,
                        Bitmap.Config.ARGB_8888,
                    )
                    try {
                        Canvas(bitmap).drawColor(Color.WHITE)
                        page.render(
                            bitmap,
                            null,
                            null,
                            PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY,
                        )
                        val output = File.createTempFile(
                            "owli_pdf_page_",
                            ".jpg",
                            cacheDir,
                        )
                        FileOutputStream(output).use { stream ->
                            check(bitmap.compress(Bitmap.CompressFormat.JPEG, 92, stream)) {
                                "Could not prepare a PDF page for text recognition."
                            }
                        }
                        outputFiles.add(output)
                    } finally {
                        bitmap.recycle()
                    }
                } finally {
                    page.close()
                }
            }
            return outputFiles.map { it.absolutePath }
        } catch (error: Exception) {
            outputFiles.forEach { it.delete() }
            throw error
        } finally {
            renderer.close()
            descriptor.close()
        }
    }

    companion object {
        private const val MAX_PDF_BYTES = 12L * 1024L * 1024L
        private const val MAX_PAGES = 30
        private const val MAX_BITMAP_SIDE = 1800f
        private const val PROCESS_TEXT_CHANNEL = "com.example.owli/process_text"
        private const val MAX_PROCESS_TEXT_LENGTH = 8000
    }
}
