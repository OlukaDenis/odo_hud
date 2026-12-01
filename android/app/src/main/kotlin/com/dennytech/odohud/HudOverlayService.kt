package com.dennytech.odohud

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.ImageView
import android.widget.TextView
import kotlin.math.abs

/**
 * Draggable floating HUD pill displayed over other applications when OdoHUD
 * goes to the background during an active trip.
 */
class HudOverlayService : Service() {

    companion object {
        const val ACTION_SHOW = "com.dennytech.odohud.OVERLAY_SHOW"
        const val ACTION_UPDATE = "com.dennytech.odohud.OVERLAY_UPDATE"
        const val ACTION_HIDE = "com.dennytech.odohud.OVERLAY_HIDE"

        const val EXTRA_SPEED = "speed"
        const val EXTRA_UNIT = "unit"
        const val EXTRA_TIME = "time"
        const val EXTRA_MODE = "mode"
        const val EXTRA_SPEED_COLOR = "speed_color"

        @Volatile
        var isOverlayShowing: Boolean = false
            private set

        @Volatile
        var wasDismissedByUser: Boolean = false

        fun showOrUpdate(
            context: Context,
            speed: String,
            unit: String,
            time: String,
            mode: String,
            speedColor: Int,
            forceShow: Boolean = false
        ) {
            if (!Settings.canDrawOverlays(context)) return
            if (forceShow) {
                wasDismissedByUser = false
            } else if (wasDismissedByUser) {
                return
            }

            val intent = Intent(context, HudOverlayService::class.java).apply {
                action = if (isOverlayShowing) ACTION_UPDATE else ACTION_SHOW
                putExtra(EXTRA_SPEED, speed)
                putExtra(EXTRA_UNIT, unit)
                putExtra(EXTRA_TIME, time)
                putExtra(EXTRA_MODE, mode)
                putExtra(EXTRA_SPEED_COLOR, speedColor)
            }
            context.startService(intent)
        }

        fun hide(context: Context) {
            wasDismissedByUser = false
            if (!isOverlayShowing) return
            val intent = Intent(context, HudOverlayService::class.java).apply {
                action = ACTION_HIDE
            }
            context.startService(intent)
        }
    }

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var layoutParams: WindowManager.LayoutParams? = null

    private var modeIconView: ImageView? = null
    private var speedTextView: TextView? = null
    private var unitTextView: TextView? = null
    private var timeTextView: TextView? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_HIDE -> {
                removeOverlayView()
                stopSelf()
            }
            ACTION_SHOW, ACTION_UPDATE -> {
                if (!Settings.canDrawOverlays(this)) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                ensureOverlayView()
                val speed = intent.getStringExtra(EXTRA_SPEED) ?: "0"
                val unit = intent.getStringExtra(EXTRA_UNIT) ?: "KM/H"
                val time = intent.getStringExtra(EXTRA_TIME) ?: "00:00:00"
                val mode = intent.getStringExtra(EXTRA_MODE) ?: "car"
                val speedColor = intent.getIntExtra(EXTRA_SPEED_COLOR, 0xFFFFFFFF.toInt())
                bindData(speed, unit, time, mode, speedColor)
            }
        }
        return START_NOT_STICKY
    }

    private fun ensureOverlayView() {
        if (overlayView != null) return

        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val inflater = LayoutInflater.from(this)
        val view = inflater.inflate(R.layout.overlay_hud_pill, null)

        modeIconView = view.findViewById(R.id.overlay_mode_icon)
        speedTextView = view.findViewById(R.id.overlay_speed_value)
        unitTextView = view.findViewById(R.id.overlay_speed_unit)
        timeTextView = view.findViewById(R.id.overlay_trip_time)

        val closeBtn = view.findViewById<View>(R.id.overlay_close_btn)
        closeBtn.setOnClickListener {
            wasDismissedByUser = true
            removeOverlayView()
            stopSelf()
        }

        val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 24
            y = 140
        }

        var initialX = 0
        var initialY = 0
        var initialTouchX = 0f
        var initialTouchY = 0f
        var isDragging = false

        view.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    initialTouchX = event.rawX
                    initialTouchY = event.rawY
                    isDragging = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - initialTouchX).toInt()
                    val dy = (event.rawY - initialTouchY).toInt()
                    if (abs(dx) > 10 || abs(dy) > 10) {
                        isDragging = true
                    }
                    if (isDragging) {
                        params.x = initialX + dx
                        params.y = initialY + dy
                        windowManager?.updateViewLayout(view, params)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!isDragging) {
                        openMainApp()
                    }
                    true
                }
                else -> false
            }
        }

        windowManager?.addView(view, params)
        overlayView = view
        layoutParams = params
        isOverlayShowing = true
    }

    private fun bindData(
        speed: String,
        unit: String,
        time: String,
        mode: String,
        speedColor: Int
    ) {
        speedTextView?.text = speed
        speedTextView?.setTextColor(speedColor)
        unitTextView?.text = unit
        timeTextView?.text = time
        modeIconView?.setImageResource(
            if (mode == "motorbike") R.drawable.ic_hud_motorbike else R.drawable.ic_hud_car
        )
    }

    private fun openMainApp() {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        if (launchIntent != null) {
            startActivity(launchIntent)
        }
    }

    private fun removeOverlayView() {
        overlayView?.let { view ->
            try {
                windowManager?.removeView(view)
            } catch (_: Exception) {}
        }
        overlayView = null
        isOverlayShowing = false
    }

    override fun onDestroy() {
        removeOverlayView()
        super.onDestroy()
    }
}
