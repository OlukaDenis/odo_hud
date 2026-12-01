package com.dennytech.odohud

import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.ServiceCompat

/**
 * Single foreground service (`foregroundServiceType="location"`) that hosts the
 * sleek vector-icon trip notification and keeps GPS tracking alive in the background.
 */
class HudTripForegroundService : Service() {

    companion object {
        const val ACTION_START_OR_UPDATE = "com.dennytech.odohud.action.TRIP_FG_START_OR_UPDATE"
        const val ACTION_STOP = "com.dennytech.odohud.action.TRIP_FG_STOP"

        const val EXTRA_SPEED_TEXT = "speed_text"
        const val EXTRA_DISTANCE_TEXT = "distance_text"
        const val EXTRA_TIME_TEXT = "time_text"
        const val EXTRA_RIDE_MODE = "ride_mode"
        const val EXTRA_IS_PAUSED = "is_paused"

        @Volatile
        var isRunning: Boolean = false
            private set

        fun startOrUpdate(
            context: Context,
            speedText: String,
            distanceText: String,
            timeText: String,
            rideMode: String,
            isPaused: Boolean
        ) {
            if (isRunning) {
                val notification = HudNotificationHelper.buildTripNotification(
                    context = context,
                    speedText = speedText,
                    distanceText = distanceText,
                    timeText = timeText,
                    rideMode = rideMode,
                    isPaused = isPaused
                )
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.notify(HudNotificationHelper.TRIP_NOTIFICATION_ID, notification)
                return
            }

            val intent = Intent(context, HudTripForegroundService::class.java).apply {
                action = ACTION_START_OR_UPDATE
                putExtra(EXTRA_SPEED_TEXT, speedText)
                putExtra(EXTRA_DISTANCE_TEXT, distanceText)
                putExtra(EXTRA_TIME_TEXT, timeText)
                putExtra(EXTRA_RIDE_MODE, rideMode)
                putExtra(EXTRA_IS_PAUSED, isPaused)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            if (!isRunning) {
                HudNotificationHelper.cancelTripNotification(context)
                return
            }
            val intent = Intent(context, HudTripForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            context.startService(intent)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            isRunning = false
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            HudNotificationHelper.cancelTripNotification(this)
            stopSelf()
            return START_NOT_STICKY
        }

        val speedText = intent?.getStringExtra(EXTRA_SPEED_TEXT) ?: "0 km/h"
        val distanceText = intent?.getStringExtra(EXTRA_DISTANCE_TEXT) ?: "0.0 km"
        val timeText = intent?.getStringExtra(EXTRA_TIME_TEXT) ?: "00:00"
        val rideMode = intent?.getStringExtra(EXTRA_RIDE_MODE) ?: "car"
        val isPaused = intent?.getBooleanExtra(EXTRA_IS_PAUSED, false) ?: false

        val notification = HudNotificationHelper.buildTripNotification(
            context = this,
            speedText = speedText,
            distanceText = distanceText,
            timeText = timeText,
            rideMode = rideMode,
            isPaused = isPaused
        )

        val fgType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        } else {
            0
        }
        ServiceCompat.startForeground(
            this,
            HudNotificationHelper.TRIP_NOTIFICATION_ID,
            notification,
            fgType
        )
        isRunning = true

        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        super.onDestroy()
    }
}
