package com.dennytech.odohud

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import java.io.File

/**
 * Native Android notification & Downloads helper providing:
 * 1. Sleek custom RemoteViews foreground trip notification with vector icons.
 * 2. Background Export / Import job progress & completion notifications
 *    (tapping an Export completion notification opens the Android Share sheet).
 * 3. Saving exported CSV files cleanly into Downloads/OdoHUD/ via MediaStore.
 */
object HudNotificationHelper {

    private const val CHANNEL_TRIP_ID = "odo_hud_trip_sleek_v3"
    private const val CHANNEL_JOBS_ID = "odo_hud_jobs_v1"

    const val TRIP_NOTIFICATION_ID = 2560

    private fun ensureChannels(context: Context): NotificationManager {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val tripChannel = NotificationChannel(
                CHANNEL_TRIP_ID,
                "Active Trip HUD",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Live speed, distance, and time during active trips"
                setShowBadge(false)
                enableVibration(false)
                setSound(null, null)
            }
            manager.createNotificationChannel(tripChannel)

            val jobsChannel = NotificationChannel(
                CHANNEL_JOBS_ID,
                "Export & Import Jobs",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Background CSV export and import progress & completion alerts"
            }
            manager.createNotificationChannel(jobsChannel)
        }

        return manager
    }

    fun buildTripNotification(
        context: Context,
        speedText: String,
        distanceText: String,
        timeText: String,
        rideMode: String,
        isPaused: Boolean
    ): Notification {
        ensureChannels(context)
        val isNightMode = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val primaryTextColor = if (isNightMode) 0xFFF4F6FA.toInt() else 0xFF12161E.toInt()
        val secondaryTextColor = if (isNightMode) 0xFFA8B3C7.toInt() else 0xFF5A6475.toInt()

        val iconRes =
            if (rideMode == "motorbike") R.drawable.ic_hud_motorbike else R.drawable.ic_hud_car
        val modeLabel =
            if (rideMode == "motorbike") {
                if (isPaused) "Motorbike Trip Paused" else "Motorbike Trip Active"
            } else {
                if (isPaused) "Car Trip Paused" else "Car Trip Active"
            }
        val statusText = if (isPaused) "PAUSED" else "LIVE"
        val statusColor = if (isPaused) 0xFFFFB800.toInt() else 0xFF00C853.toInt()

        val compact = RemoteViews(context.packageName, R.layout.notification_trip_compact).apply {
            setImageViewResource(R.id.notif_mode_icon, iconRes)
            setTextViewText(R.id.notif_speed, speedText)
            setTextColor(R.id.notif_speed, primaryTextColor)
            setTextColor(R.id.notif_dot_1, secondaryTextColor)
            setTextViewText(R.id.notif_distance, distanceText)
            setTextColor(R.id.notif_distance, secondaryTextColor)
            setTextColor(R.id.notif_dot_2, secondaryTextColor)
            setTextViewText(R.id.notif_time, timeText)
            setTextColor(R.id.notif_time, secondaryTextColor)
            setTextViewText(R.id.notif_status, statusText)
            setTextColor(R.id.notif_status, statusColor)
        }

        val expanded = RemoteViews(context.packageName, R.layout.notification_trip_expanded).apply {
            setImageViewResource(R.id.notif_exp_mode_icon, iconRes)
            setTextViewText(R.id.notif_exp_mode_label, modeLabel)
            setTextColor(R.id.notif_exp_mode_label, primaryTextColor)
            setTextViewText(R.id.notif_exp_status, statusText)
            setTextColor(R.id.notif_exp_status, statusColor)
            setTextViewText(R.id.notif_exp_speed, speedText)
            setTextColor(R.id.notif_exp_speed, primaryTextColor)
            setTextViewText(R.id.notif_exp_distance, distanceText)
            setTextColor(R.id.notif_exp_distance, primaryTextColor)
            setTextViewText(R.id.notif_exp_time, timeText)
            setTextColor(R.id.notif_exp_time, primaryTextColor)
        }

        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val contentIntent = PendingIntent.getActivity(
            context,
            TRIP_NOTIFICATION_ID,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val deleteIntent = Intent(context, HudTripForegroundService::class.java).apply {
            action = HudTripForegroundService.ACTION_REPOST_IF_ACTIVE
        }
        val deletePendingIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            PendingIntent.getForegroundService(
                context,
                TRIP_NOTIFICATION_ID + 1,
                deleteIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        } else {
            PendingIntent.getService(
                context,
                TRIP_NOTIFICATION_ID + 1,
                deleteIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_TRIP_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_NAVIGATION)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomContentView(compact)
            .setCustomBigContentView(expanded)
            .setContentIntent(contentIntent)
            .setDeleteIntent(deletePendingIntent)
            .build()

        notification.flags = notification.flags or
            Notification.FLAG_NO_CLEAR or
            Notification.FLAG_ONGOING_EVENT

        return notification
    }

    fun showTripNotification(
        context: Context,
        speedText: String,
        distanceText: String,
        timeText: String,
        rideMode: String,
        isPaused: Boolean
    ) {
        val manager = ensureChannels(context)
        val notification = buildTripNotification(
            context = context,
            speedText = speedText,
            distanceText = distanceText,
            timeText = timeText,
            rideMode = rideMode,
            isPaused = isPaused
        )
        manager.notify(TRIP_NOTIFICATION_ID, notification)
    }

    fun cancelTripNotification(context: Context) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(TRIP_NOTIFICATION_ID)
    }

    fun showJobProgressNotification(
        context: Context,
        notificationId: Int,
        title: String,
        body: String
    ) {
        val manager = ensureChannels(context)
        val notification = NotificationCompat.Builder(context, CHANNEL_JOBS_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(0, 0, true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()

        manager.notify(notificationId, notification)
    }

    fun showJobCompleteNotification(
        context: Context,
        notificationId: Int,
        title: String,
        body: String,
        shareFilePath: String?,
        shareUriString: String?
    ) {
        val manager = ensureChannels(context)

        val pendingIntent: PendingIntent = if (!shareUriString.isNullOrEmpty() || !shareFilePath.isNullOrEmpty()) {
            val contentUri: Uri? = try {
                when {
                    !shareUriString.isNullOrEmpty() -> Uri.parse(shareUriString)
                    !shareFilePath.isNullOrEmpty() -> FileProvider.getUriForFile(
                        context,
                        "${context.packageName}.fileprovider",
                        File(shareFilePath)
                    )
                    else -> null
                }
            } catch (_: Exception) {
                null
            }

            if (contentUri != null) {
                val shareIntent = Intent(Intent.ACTION_SEND).apply {
                    type = "text/csv"
                    putExtra(Intent.EXTRA_STREAM, contentUri)
                    putExtra(Intent.EXTRA_SUBJECT, title)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                val chooser = Intent.createChooser(shareIntent, "Share OdoHUD CSV").apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                PendingIntent.getActivity(
                    context,
                    notificationId,
                    chooser,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            } else {
                buildAppLaunchPendingIntent(context, notificationId)
            }
        } else {
            buildAppLaunchPendingIntent(context, notificationId)
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_JOBS_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setOngoing(false)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(pendingIntent)
            .build()

        manager.notify(notificationId, notification)
    }

    private fun buildAppLaunchPendingIntent(context: Context, requestCode: Int): PendingIntent {
        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            context,
            requestCode,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /**
     * Saves CSV content to Downloads/OdoHUD/ (using MediaStore.Downloads on API 29+)
     * and returns a map with `displayPath`, `filePath`, and `contentUri`.
     */
    fun saveCsvToDownloads(
        context: Context,
        fileName: String,
        csvContent: String
    ): Map<String, String> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, "text/csv")
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/OdoHUD"
                )
            }
            val resolver = context.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            if (uri != null) {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(csvContent.toByteArray(Charsets.UTF_8))
                    stream.flush()
                }
                return mapOf(
                    "displayPath" to "Downloads/OdoHUD/$fileName",
                    "contentUri" to uri.toString(),
                    "filePath" to ""
                )
            }
        }

        // Fallback for Android 9 and below (or if MediaStore insert returned null)
        val dir = File(
            context.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS),
            "OdoHUD"
        )
        if (!dir.exists()) dir.mkdirs()
        val file = File(dir, fileName)
        file.writeText(csvContent, Charsets.UTF_8)
        return mapOf(
            "displayPath" to "Downloads/OdoHUD/$fileName",
            "contentUri" to "",
            "filePath" to file.absolutePath
        )
    }

    /**
     * Saves PNG image bytes into Pictures/OdoHUD/ via MediaStore.Images (API 29+)
     * or app external pictures fallback.
     */
    fun saveImageToGallery(
        context: Context,
        fileName: String,
        pngBytes: ByteArray
    ): Map<String, String> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(
                    MediaStore.Images.Media.RELATIVE_PATH,
                    "${Environment.DIRECTORY_PICTURES}/OdoHUD"
                )
            }
            val resolver = context.contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            if (uri != null) {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(pngBytes)
                    stream.flush()
                }
                return mapOf(
                    "displayPath" to "Pictures/OdoHUD/$fileName",
                    "contentUri" to uri.toString()
                )
            }
        }

        val dir = File(
            context.getExternalFilesDir(Environment.DIRECTORY_PICTURES),
            "OdoHUD"
        )
        if (!dir.exists()) dir.mkdirs()
        val file = File(dir, fileName)
        file.writeBytes(pngBytes)
        return mapOf(
            "displayPath" to "Pictures/OdoHUD/$fileName",
            "filePath" to file.absolutePath
        )
    }
}
