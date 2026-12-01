package com.dennytech.odohud

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.dennytech.odohud/native_hud"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersion" -> {
                        val versionName = try {
                            packageManager.getPackageInfo(packageName, 0).versionName ?: "1.0.14"
                        } catch (_: Exception) {
                            "1.0.14"
                        }
                        result.success(versionName)
                    }
                    "hasOverlayPermission" -> {
                        result.success(Settings.canDrawOverlays(this))
                    }
                    "requestOverlayPermission" -> {
                        if (Settings.canDrawOverlays(this)) {
                            result.success(true)
                        } else {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(false)
                        }
                    }
                    "showOverlay" -> {
                        HudOverlayService.showOrUpdate(
                            context = this,
                            speed = call.argument<String>("speed") ?: "0",
                            unit = call.argument<String>("unit") ?: "KM/H",
                            time = call.argument<String>("time") ?: "00:00",
                            mode = call.argument<String>("mode") ?: "car",
                            speedColor = (call.argument<Number>("speedColor")?.toInt())
                                ?: 0xFFFFFFFF.toInt(),
                            forceShow = true
                        )
                        result.success(true)
                    }
                    "updateOverlay" -> {
                        if (HudOverlayService.isOverlayShowing) {
                            HudOverlayService.showOrUpdate(
                                context = this,
                                speed = call.argument<String>("speed") ?: "0",
                                unit = call.argument<String>("unit") ?: "KM/H",
                                time = call.argument<String>("time") ?: "00:00",
                                mode = call.argument<String>("mode") ?: "car",
                                speedColor = (call.argument<Number>("speedColor")?.toInt())
                                    ?: 0xFFFFFFFF.toInt(),
                                forceShow = false
                            )
                        }
                        result.success(true)
                    }
                    "hideOverlay" -> {
                        HudOverlayService.hide(this)
                        result.success(true)
                    }
                    "updateHomeWidget" -> {
                        OdoHudWidgetProvider.saveSnapshotAndUpdate(
                            context = this,
                            isRecording = call.argument<Boolean>("isRecording") ?: false,
                            isPaused = call.argument<Boolean>("isPaused") ?: false,
                            rideMode = call.argument<String>("rideMode") ?: "car",
                            primaryValue = call.argument<String>("primaryValue") ?: "0",
                            primaryUnit = call.argument<String>("primaryUnit") ?: "KM/H",
                            metricLeft = call.argument<String>("metricLeft") ?: "0.0 km",
                            metricRight = call.argument<String>("metricRight") ?: "00:00",
                            speedColor = (call.argument<Number>("speedColor")?.toInt())
                                ?: 0xFFFFFFFF.toInt()
                        )
                        result.success(true)
                    }
                    "showTripNotification" -> {
                        HudTripForegroundService.startOrUpdate(
                            context = this,
                            speedText = call.argument<String>("speedText") ?: "0 km/h",
                            distanceText = call.argument<String>("distanceText") ?: "0.0 km",
                            timeText = call.argument<String>("timeText") ?: "00:00",
                            rideMode = call.argument<String>("rideMode") ?: "car",
                            isPaused = call.argument<Boolean>("isPaused") ?: false
                        )
                        result.success(true)
                    }
                    "cancelTripNotification" -> {
                        HudTripForegroundService.stop(this)
                        result.success(true)
                    }
                    "showJobProgressNotification" -> {
                        HudNotificationHelper.showJobProgressNotification(
                            context = this,
                            notificationId = call.argument<Int>("id") ?: 3001,
                            title = call.argument<String>("title") ?: "OdoHUD",
                            body = call.argument<String>("body") ?: "Working..."
                        )
                        result.success(true)
                    }
                    "showJobCompleteNotification" -> {
                        HudNotificationHelper.showJobCompleteNotification(
                            context = this,
                            notificationId = call.argument<Int>("id") ?: 3001,
                            title = call.argument<String>("title") ?: "OdoHUD",
                            body = call.argument<String>("body") ?: "Done",
                            shareFilePath = call.argument<String>("filePath"),
                            shareUriString = call.argument<String>("contentUri")
                        )
                        result.success(true)
                    }
                    "saveCsvToDownloads" -> {
                        val fileName = call.argument<String>("fileName") ?: "odohud_trips.csv"
                        val csvContent = call.argument<String>("csvContent") ?: ""
                        try {
                            val saved = HudNotificationHelper.saveCsvToDownloads(
                                this,
                                fileName,
                                csvContent
                            )
                            result.success(saved)
                        } catch (e: Exception) {
                            result.error("SAVE_CSV_ERROR", e.message, null)
                        }
                    }
                    "saveImageToGallery" -> {
                        val fileName = call.argument<String>("fileName") ?: "odohud_trip.png"
                        val pngBytes = call.argument<ByteArray>("pngBytes")
                        if (pngBytes == null) {
                            result.error("SAVE_IMAGE_ERROR", "Missing image bytes", null)
                        } else {
                            try {
                                val saved = HudNotificationHelper.saveImageToGallery(
                                    this,
                                    fileName,
                                    pngBytes
                                )
                                result.success(saved)
                            } catch (e: Exception) {
                                result.error("SAVE_IMAGE_ERROR", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
