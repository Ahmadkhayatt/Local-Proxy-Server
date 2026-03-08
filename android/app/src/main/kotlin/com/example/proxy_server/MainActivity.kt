package com.example.proxy_server

import android.content.Intent
import android.os.Build
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.proxy_server/service"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startService" -> {
                    val port = call.argument<Int>("port") ?: 8080
                    val intent = Intent(this, ProxyForegroundService::class.java)
                    intent.putExtra("port", port)
                    
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }
                "stopService" -> {
                    val intent = Intent(this, ProxyForegroundService::class.java)
                    stopService(intent)
                    result.success(null)
                }
                "isServiceRunning" -> {
                    result.success(ProxyForegroundService.isRunning)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
