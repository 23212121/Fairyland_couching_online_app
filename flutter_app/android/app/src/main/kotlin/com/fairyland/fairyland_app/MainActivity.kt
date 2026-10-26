package com.fairyland.fairyland_app

import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Keep Flutter layout in the full window (avoids content clipped to the top half on Android 15+).
        WindowCompat.setDecorFitsSystemWindows(window, true)
    }
}
