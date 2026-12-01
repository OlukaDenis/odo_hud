package com.dennytech.odohud

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * 4×2 Android Home-Screen Launcher Widget showing live OdoHUD trip telemetry
 * (Speed, Distance, Moving Time, Ride Mode) or Ready / Lifetime Odometer state.
 */
class OdoHudWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val PREFS_NAME = "odo_hud_widget_prefs"

        fun saveSnapshotAndUpdate(
            context: Context,
            isRecording: Boolean,
            isPaused: Boolean,
            rideMode: String,
            primaryValue: String,
            primaryUnit: String,
            metricLeft: String,
            metricRight: String,
            speedColor: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean("is_recording", isRecording)
                .putBoolean("is_paused", isPaused)
                .putString("ride_mode", rideMode)
                .putString("primary_value", primaryValue)
                .putString("primary_unit", primaryUnit)
                .putString("metric_left", metricLeft)
                .putString("metric_right", metricRight)
                .putInt("speed_color", speedColor)
                .apply()

            updateAllWidgets(context)
        }

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, OdoHudWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            for (appWidgetId in ids) {
                updateAppWidget(context, manager, appWidgetId)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val isRecording = prefs.getBoolean("is_recording", false)
            val isPaused = prefs.getBoolean("is_paused", false)
            val rideMode = prefs.getString("ride_mode", "car") ?: "car"
            val primaryValue = prefs.getString("primary_value", "0") ?: "0"
            val primaryUnit = prefs.getString("primary_unit", "KM/H") ?: "KM/H"
            val metricLeft = prefs.getString("metric_left", "0.0 km") ?: "0.0 km"
            val metricRight = prefs.getString("metric_right", "00:00:00") ?: "00:00:00"
            val speedColor = prefs.getInt("speed_color", 0xFFFFFFFF.toInt())

            val views = RemoteViews(context.packageName, R.layout.widget_odo_hud)

            views.setImageViewResource(
                R.id.widget_mode_icon,
                if (rideMode == "motorbike") R.drawable.ic_hud_motorbike else R.drawable.ic_hud_car
            )

            val modeTitle = if (rideMode == "motorbike") "OdoHUD · Motorbike" else "OdoHUD · Car"
            views.setTextViewText(R.id.widget_title, modeTitle)

            val statusText = when {
                isRecording && isPaused -> "PAUSED"
                isRecording -> "LIVE"
                else -> "READY"
            }
            val statusColor = when {
                isRecording && isPaused -> 0xFFFFB800.toInt()
                isRecording -> 0xFF00FF66.toInt()
                else -> 0xAAFFFFFF.toInt()
            }
            views.setTextViewText(R.id.widget_status_badge, statusText)
            views.setTextColor(R.id.widget_status_badge, statusColor)

            views.setTextViewText(R.id.widget_primary_value, primaryValue)
            views.setTextColor(
                R.id.widget_primary_value,
                if (isRecording) speedColor else 0xFFFFFFFF.toInt()
            )
            views.setTextViewText(R.id.widget_primary_unit, primaryUnit)
            views.setTextViewText(R.id.widget_metric_left, metricLeft)
            views.setTextViewText(R.id.widget_metric_right, metricRight)

            // Tap anywhere on the widget to launch OdoHUD
            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }
}
