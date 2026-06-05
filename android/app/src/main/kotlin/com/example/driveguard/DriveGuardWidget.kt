package com.example.driveguard

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews

class DriveGuardWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == "com.driveguard.app.TOGGLE_MODE") {
            // Forward to MainActivity to handle MethodChannel communication
            val activityIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra("action", "toggle_ride_mode")
            }
            context.startActivity(activityIntent)
        } else if (intent.action == AppWidgetManager.ACTION_APPWIDGET_UPDATE) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val appWidgetIds = intent.getIntArrayExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS)
            if (appWidgetIds != null) {
                onUpdate(context, appWidgetManager, appWidgetIds)
            }
        }
    }

    companion object {
        fun updateAppWidget(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int) {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val isRideActive = prefs.getBoolean("flutter.widget_ride_active", false)

            val views = RemoteViews(context.packageName, R.layout.widget_driveguard)

            if (isRideActive) {
                views.setTextViewText(R.id.tv_status, "ON")
                views.setTextColor(R.id.tv_status, android.graphics.Color.parseColor("#448AFF"))
                views.setImageViewResource(R.id.btn_action, android.R.drawable.ic_media_pause)
            } else {
                views.setTextViewText(R.id.tv_status, "OFF")
                views.setTextColor(R.id.tv_status, android.graphics.Color.parseColor("#607D8B"))
                views.setImageViewResource(R.id.btn_action, android.R.drawable.ic_media_play)
            }

            // Setup click intent for both the button and the whole widget
            val intent = Intent(context, DriveGuardWidget::class.java).apply {
                action = "com.driveguard.app.TOGGLE_MODE"
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.btn_action, pendingIntent)
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
