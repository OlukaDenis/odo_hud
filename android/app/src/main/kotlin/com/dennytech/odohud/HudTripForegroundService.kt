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
        const val ACTION_REPOST_IF_ACTIVE = "com.dennytech.odohud.action.TRIP_FG_REPOST_IF_ACTIVE"
        const val ACTION_STOP = "com.dennytech.odohud.action.TRIP_FG_STOP"

        const val EXTRA_SPEED_TEXT = "speed_text"
        const val EXTRA_DISTANCE_TEXT = "distance_text"
        const val EXTRA_TIME_TEXT = "time_text"
        const val EXTRA_RIDE_MODE = "ride_mode"
        const val EXTRA_IS_PAUSED = "is_paused"

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile private var lastSpeedText: String = "0 km/h"
        @Volatile private var lastDistanceText: String = "0.0 km"
        @Volatile private var lastTimeText: String = "00:00"
        @Volatile private var lastRideMode: String = "car"
        @Volatile private var lastIsPaused: Boolean = false

        fun startOrUpdate(
            context: Context,
            speedText: String,
            distanceText: String,
            timeText: String,
            rideMode: String,
            isPaused: Boolean
        ) {
            lastSpeedText = speedText
            lastDistanceText = distanceText
            lastTimeText = timeText
            lastRideMode = rideMode
            lastIsPaused = isPaused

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

        if (intent?.action == ACTION_REPOST_IF_ACTIVE) {
            val notification = HudNotificationHelper.buildTripNotification(
                context = this,
                speedText = lastSpeedText,
                distanceText = lastDistanceText,
                timeText = lastTimeText,
                rideMode = lastRideMode,
                isPaused = lastIsPaused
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
            if (!isRunning) {
                ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
                HudNotificationHelper.cancelTripNotification(this)
                stopSelf()
                return START_NOT_STICKY
            }
            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(HudNotificationHelper.TRIP_NOTIFICATION_ID, notification)
            return START_STICKY
        }

        val speedText = intent?.getStringExtra(EXTRA_SPEED_TEXT) ?: lastSpeedText
        val distanceText = intent?.getStringExtra(EXTRA_DISTANCE_TEXT) ?: lastDistanceText
        val timeText = intent?.getStringExtra(EXTRA_TIME_TEXT) ?: lastTimeText
        val rideMode = intent?.getStringExtra(EXTRA_RIDE_MODE) ?: lastRideMode
        val isPaused = intent?.getBooleanExtra(EXTRA_IS_PAUSED, lastIsPaused) ?: lastIsPaused

        lastSpeedText = speedText
        lastDistanceText = distanceText
        lastTimeText = timeText
        lastRideMode = rideMode
        lastIsPaused = isPaused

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
