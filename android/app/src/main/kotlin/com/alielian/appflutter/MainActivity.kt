package com.alielian.appflutter

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Blocks screenshots and screen recording on every screen of the app:
        // the flag sits on the activity window, so it covers all Flutter routes.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
}
