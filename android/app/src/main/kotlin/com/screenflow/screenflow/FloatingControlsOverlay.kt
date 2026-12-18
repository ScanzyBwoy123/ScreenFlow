package com.screenflow.screenflow

import android.content.Context
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

class FloatingControlsOverlay(
    private val context: Context,
    private val onPauseResume: (Boolean) -> Unit,
    private val onStop: () -> Unit
) {
    private val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val root = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setPadding(dp(10), dp(8), dp(10), dp(8))
        background = GradientDrawable().apply {
            setColor(0xEE111820.toInt())
            cornerRadius = dp(28).toFloat()
            setStroke(dp(1), 0xFF77E4D2.toInt())
        }
        elevation = dp(10).toFloat()
    }
    private val stateLabel = TextView(context).apply {
        text = "REC"
        setTextColor(0xFFFF7777.toInt())
        textSize = 12f
        setPadding(dp(5), 0, dp(8), 0)
    }
    private val pauseButton = makeButton("Ⅱ")
    private val stopButton = makeButton("■")
    private var paused = false
    private var attached = false

    private val layoutParams = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else
            WindowManager.LayoutParams.TYPE_PHONE,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
        PixelFormat.TRANSLUCENT
    ).apply {
        gravity = Gravity.TOP or Gravity.END
        x = dp(16)
        y = dp(180)
    }

    init {
        val dragHandle = TextView(context).apply {
            text = "⠿"
            textSize = 20f
            setTextColor(0xFF9AA6B2.toInt())
            setPadding(dp(3), 0, dp(9), 0)
        }
        root.addView(dragHandle)
        root.addView(stateLabel)
        root.addView(pauseButton)
        root.addView(stopButton)
        dragHandle.setOnTouchListener { _, event -> handleDrag(event) }
        pauseButton.setOnClickListener {
            paused = !paused
            updateState()
            onPauseResume(paused)
        }
        stopButton.setOnClickListener { onStop() }
    }

    fun show(): Boolean {
        if (attached) return true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            !android.provider.Settings.canDrawOverlays(context)
        ) {
            ScreenRecordingService.emitState("floating_controls_error", "ScreenFlow does not have permission to display its floating controls.")
            return false
        }
        return try {
            windowManager.addView(root, layoutParams)
            attached = true
            ScreenRecordingService.emitState("floating_controls_shown", "Floating recording controls are now visible.")
            true
        } catch (error: Exception) {
            ScreenRecordingService.emitState("floating_controls_error", "Android could not display the floating controls: ${error.message ?: error.javaClass.simpleName}")
            false
        }
    }

    fun update(pausedNow: Boolean) {
        paused = pausedNow
        updateState()
    }

    fun remove() {
        if (!attached) return
        try {
            windowManager.removeView(root)
        } catch (_: Exception) {
        }
        attached = false
    }

    private fun updateState() {
        stateLabel.text = if (paused) "PAUSED" else "REC"
        stateLabel.setTextColor(if (paused) 0xFF77E4D2.toInt() else 0xFFFF7777.toInt())
        pauseButton.text = if (paused) "▶" else "Ⅱ"
    }

    private fun makeButton(label: String) = TextView(context).apply {
        text = label
        textSize = 16f
        gravity = Gravity.CENTER
        setTextColor(0xFFFFFFFF.toInt())
        setPadding(dp(12), dp(7), dp(12), dp(7))
        background = GradientDrawable().apply {
            setColor(0xFF26343D.toInt())
            cornerRadius = dp(20).toFloat()
        }
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { marginStart = dp(5) }
    }

    private fun handleDrag(event: MotionEvent): Boolean {
        when (event.action) {
            MotionEvent.ACTION_DOWN -> {
                dragStartX = event.rawX
                dragStartY = event.rawY
                startX = layoutParams.x
                startY = layoutParams.y
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                layoutParams.x = (startX - (event.rawX - dragStartX)).toInt().coerceAtLeast(0)
                layoutParams.y = (startY + (event.rawY - dragStartY)).toInt().coerceAtLeast(0)
                if (attached) {
                    try { windowManager.updateViewLayout(root, layoutParams) } catch (_: Exception) {}
                }
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> return true
        }
        return false
    }

    private var dragStartX = 0f
    private var dragStartY = 0f
    private var startX = 0
    private var startY = 0

    private fun dp(value: Int): Int =
        (value * context.resources.displayMetrics.density).toInt()
}