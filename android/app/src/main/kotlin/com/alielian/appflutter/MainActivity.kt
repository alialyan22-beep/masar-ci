package com.alielian.appflutter

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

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
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "إشعارات مسار",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "إشعارات الحصص والامتحانات والرسائل"
            enableVibration(true)
            setShowBadge(true)
        }
        manager.createNotificationChannel(channel)
    }

    companion object {
        private const val CHANNEL_ID = "masar_default"
    }
}
