package com.alielian.appflutter

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import java.io.ByteArrayOutputStream
import java.io.File

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Blocks screenshots and screen recording on every screen of the app:
        // the flag sits on the activity window, so it covers all Flutter routes.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        createNotificationChannel()
    }

    /**
     * The channel the manifest names as the default one for Firebase messages.
     * Android 8 and later drop a notification whose channel does not exist, so
     * it is created here before any message can arrive.
     */
    /**
     * The phone's own PDF renderer. The Flutter plugin's renderer refuses the
     * lesson files (JPEG images with soft masks), while android.graphics.pdf
     * draws them, so the viewer asks here for the page count and for each page.
     */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "masar/pdf")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pageCount" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(pdfPageCount(path))
                    }
                    "renderPage" -> {
                        val path = call.argument<String>("path") ?: ""
                        val index = call.argument<Int>("index") ?: 0
                        val maxWidth = call.argument<Int>("maxWidth") ?: 1600
                        val bytes = renderPdfPage(path, index, maxWidth)
                        if (bytes == null) result.error("render", "تعذر رسم الصفحة", null)
                        else result.success(bytes)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openRenderer(path: String): Pair<PdfRenderer, ParcelFileDescriptor>? {
        return try {
            val file = File(path)
            if (!file.exists()) return null
            val pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            Pair(PdfRenderer(pfd), pfd)
        } catch (e: Throwable) {
            null
        }
    }

    private fun pdfPageCount(path: String): Int {
        val opened = openRenderer(path) ?: return 0
        return try {
            opened.first.pageCount
        } catch (e: Throwable) {
            0
        } finally {
            try { opened.first.close() } catch (e: Throwable) {}
            try { opened.second.close() } catch (e: Throwable) {}
        }
    }

    private fun renderPdfPage(path: String, index: Int, maxWidth: Int): ByteArray? {
        val opened = openRenderer(path) ?: return null
        val renderer = opened.first
        return try {
            if (index < 0 || index >= renderer.pageCount) return null
            val page = renderer.openPage(index)
            val scale = if (page.width > maxWidth) maxWidth.toFloat() / page.width else 1f
            val w = (page.width * scale).toInt().coerceAtLeast(1)
            val h = (page.height * scale).toInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            Canvas(bitmap).drawColor(Color.WHITE)
            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            page.close()
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            bitmap.recycle()
            out.toByteArray()
        } catch (e: Throwable) {
            null
        } finally {
            try { renderer.close() } catch (e: Throwable) {}
            try { opened.second.close() } catch (e: Throwable) {}
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "إشعارات مسار",
            NotificationManager.IMPORTANCE_MAX
        ).apply {
            description = "إشعارات الحصص والامتحانات والرسائل"
            enableVibration(true)
            setShowBadge(true)
        }
        manager.createNotificationChannel(channel)
    }

    companion object {
        private const val CHANNEL_ID = "masar_high_v2"
    }
}
