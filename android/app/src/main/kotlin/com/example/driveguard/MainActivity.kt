package com.example.driveguard

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.StatusBarManager
import java.util.concurrent.Executor
import android.appwidget.AppWidgetManager
import android.content.Context
class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.driveguard.app/quick_toggles"
    private var methodChannel: MethodChannel? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPinShortcut" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val shortcutManager = getSystemService(ShortcutManager::class.java)
                        if (shortcutManager!!.isRequestPinShortcutSupported) {
                            val intent = Intent(this, MainActivity::class.java)
                            intent.action = Intent.ACTION_VIEW
                            intent.putExtra("action", "toggle_ride_mode")
                            
                            val pinShortcutInfo = ShortcutInfo.Builder(context, "ride_mode_toggle")
                                .setShortLabel("Toggle Ride")
                                .setLongLabel("Toggle Ride Mode")
                                .setIcon(Icon.createWithResource(context, R.mipmap.ic_launcher))
                                .setIntent(intent)
                                .build()

                            shortcutManager.requestPinShortcut(pinShortcutInfo, null)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "requestAddTileService" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val statusBarManager = getSystemService(StatusBarManager::class.java)
                        val componentName = ComponentName(this, DriveGuardTileService::class.java)
                        statusBarManager.requestAddTileService(
                            componentName,
                            "Ride Mode",
                            Icon.createWithResource(context, R.mipmap.ic_launcher),
                            Executor { it.run() }
                        ) { resultCode ->
                            // Optional callback handling
                        }
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                "updateWidgetState" -> {
                    val isActive = call.argument<Boolean>("isActive") ?: false
                    
                    val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("flutter.widget_ride_active", isActive).apply()
                    
                    val appWidgetManager = AppWidgetManager.getInstance(this)
                    val componentName = ComponentName(this, DriveGuardWidget::class.java)
                    val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)
                    
                    val intent = Intent(this, DriveGuardWidget::class.java)
                    intent.action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    intent.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, appWidgetIds)
                    sendBroadcast(intent)
                    
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
        
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        if (intent?.getStringExtra("action") == "toggle_ride_mode") {
            methodChannel?.invokeMethod("toggleRideMode", null)
            intent.removeExtra("action") // consume it
        }
    }
}
