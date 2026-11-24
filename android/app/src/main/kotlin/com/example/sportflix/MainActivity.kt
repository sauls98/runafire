package com.example.sportflix
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.onetv"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val preferences = getSharedPreferences("runa_local", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "runafire/local")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> result.success(preferences.getString("state", null))
                    "write" -> {
                        val saved = preferences.edit().putString("state", call.arguments as String).commit()
                        if (saved) result.success(null)
                        else result.error("STORAGE", "Local storage failed", null)
                    }
                    else -> result.notImplemented()
                }
            }


        // تسجيل القناة هنا
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "openVideoPlayer") {
                // معالجة الطلبات هنا
                result.success(null) // أو يمكنك إرجاع قيمة نجاح بشكل مناسب
            } else {
                result.notImplemented()
            }
        }
    }
}
