package com.screenflow.screenflow

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.ContentValues
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaRecorder
import android.media.ImageReader
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.provider.Settings
import android.util.DisplayMetrics
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class ScreenRecordingService : Service() {
    private var projection: MediaProjection? = null
    private var recorder: MediaRecorder? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var outputUri: Uri? = null
    private var outputDescriptor: ParcelFileDescriptor? = null
    private var microphoneEnabled = false
    private var stopping = false
    private var imageReader: ImageReader? = null
    private var screenshotDisplay: VirtualDisplay? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var floatingControls: FloatingControlsOverlay? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> startCapture(intent)
            ACTION_SCREENSHOT -> startScreenshot(intent)
            ACTION_PAUSE -> pauseCapture()
            ACTION_RESUME -> resumeCapture()
            ACTION_STOP -> stopCapture()
        }
        return START_NOT_STICKY
    }

    private fun startCapture(intent: Intent) {
        if (projection != null) return

        microphoneEnabled = intent.getBooleanExtra(EXTRA_MICROPHONE, false)
        createNotificationChannel()
        val notification = buildNotification("Preparing screen recording…")
        val foregroundType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            var types = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            if (microphoneEnabled && Build.VERSION.SDK_INT >= 34) {
                types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            types
        } else 0

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, foregroundType)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        try {
            val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
            val resultData = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(EXTRA_RESULT_DATA, Intent::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(EXTRA_RESULT_DATA)
            } ?: throw IllegalStateException("Missing screen-capture permission data.")

            val manager = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            projection = manager.getMediaProjection(resultCode, resultData)
                ?: throw IllegalStateException("Unable to create screen capture session.")

            projection?.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() {
                    stopCapture(fromProjection = true)
                }
            }, null)

            prepareRecorder()
        } catch (error: Exception) {
            emitState("error", error.message ?: "Could not start recording.")
            stopCapture(completed = false)
        }
    }

    private fun prepareRecorder() {
        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(metrics)

        val width = (metrics.widthPixels / 2) * 2
        val height = (metrics.heightPixels / 2) * 2
        val density = metrics.densityDpi

        val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, "ScreenFlow_$stamp.mp4")
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.Video.Media.RELATIVE_PATH, "Movies/ScreenFlow")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
        }
        outputUri = contentResolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("Could not create video file.")

        outputDescriptor = contentResolver.openFileDescriptor(outputUri!!, "w")
            ?: throw IllegalStateException("Could not open video file.")

        val mediaRecorder = if (Build.VERSION.SDK_INT >= 31) {
            MediaRecorder(this)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }
        recorder = mediaRecorder

        if (microphoneEnabled) mediaRecorder.setAudioSource(MediaRecorder.AudioSource.MIC)
        mediaRecorder.setVideoSource(MediaRecorder.VideoSource.SURFACE)
        mediaRecorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
        mediaRecorder.setOutputFile(outputDescriptor!!.fileDescriptor)
        mediaRecorder.setVideoEncoder(MediaRecorder.VideoEncoder.H264)
        mediaRecorder.setVideoSize(width, height)
        mediaRecorder.setVideoFrameRate(30)
        mediaRecorder.setVideoEncodingBitRate(6_000_000)
        if (microphoneEnabled) {
            mediaRecorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            mediaRecorder.setAudioSamplingRate(44100)
            mediaRecorder.setAudioEncodingBitRate(128000)
        }
        mediaRecorder.prepare()

        virtualDisplay = projection?.createVirtualDisplay(
            "ScreenFlowCapture",
            width,
            height,
            density,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            mediaRecorder.surface,
            null,
            null
        ) ?: throw IllegalStateException("Could not create screen display.")

        mediaRecorder.start()
        emitState("recording", "Screen recording is active.")
        updateNotification("ScreenFlow is recording your screen")
        showFloatingControlsIfEnabled()
    }


    private fun startScreenshot(intent: Intent) {
        createNotificationChannel()
        val notification = buildNotification("Preparing screenshot…")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        try {
            val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
            val resultData = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(EXTRA_RESULT_DATA, Intent::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(EXTRA_RESULT_DATA)
            } ?: throw IllegalStateException("Missing screenshot permission data.")

            val manager = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            projection = manager.getMediaProjection(resultCode, resultData)
                ?: throw IllegalStateException("Unable to start screenshot capture.")

            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(metrics)
            val width = metrics.widthPixels
            val height = metrics.heightPixels
            imageReader = ImageReader.newInstance(width, height, android.graphics.PixelFormat.RGBA_8888, 2)

            projection?.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() {
                    finishScreenshot()
                }
            }, mainHandler)

            imageReader?.setOnImageAvailableListener({ reader ->
                val image = reader.acquireLatestImage() ?: return@setOnImageAvailableListener
                try {
                    val plane = image.planes[0]
                    val pixelStride = plane.pixelStride
                    val rowStride = plane.rowStride
                    val rowPadding = rowStride - pixelStride * width
                    val paddedWidth = width + rowPadding / pixelStride
                    val source = Bitmap.createBitmap(paddedWidth, height, Bitmap.Config.ARGB_8888)
                    source.copyPixelsFromBuffer(plane.buffer)
                    val bitmap = Bitmap.createBitmap(source, 0, 0, width, height)
                    source.recycle()
                    saveScreenshot(bitmap)
                    bitmap.recycle()
                } catch (error: Exception) {
                    emitState("error", error.message ?: "Could not save screenshot.")
                    finishScreenshot()
                } finally {
                    image.close()
                }
            }, mainHandler)

            screenshotDisplay = projection?.createVirtualDisplay(
                "ScreenFlowScreenshot",
                width,
                height,
                metrics.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                imageReader?.surface,
                null,
                mainHandler
            ) ?: throw IllegalStateException("Could not capture the screen.")
        } catch (error: Exception) {
            emitState("error", error.message ?: "Screenshot capture failed.")
            finishScreenshot()
        }
    }

    private fun saveScreenshot(bitmap: Bitmap) {
        val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "ScreenFlow_$stamp.jpg")
            put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/ScreenFlow")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
        }
        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("Could not create screenshot file.")
        try {
            contentResolver.openOutputStream(uri)?.use { output ->
                if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 95, output)) {
                    throw IllegalStateException("Could not write screenshot image.")
                }
            } ?: throw IllegalStateException("Could not open screenshot file.")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentResolver.update(uri, ContentValues().apply {
                    put(MediaStore.Images.Media.IS_PENDING, 0)
                }, null, null)
            }
            emitState("screenshot_saved", "Screenshot saved to Pictures/ScreenFlow.")
        } catch (error: Exception) {
            contentResolver.delete(uri, null, null)
            throw error
        } finally {
            finishScreenshot()
        }
    }

    private fun finishScreenshot() {
        screenshotDisplay?.release()
        screenshotDisplay = null
        imageReader?.close()
        imageReader = null
        val activeProjection = projection
        projection = null
        try {
            activeProjection?.stop()
        } catch (_: Exception) {
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun pauseCapture() {
        try {
            if (Build.VERSION.SDK_INT >= 24 && recorder != null) {
                recorder?.pause()
                emitState("paused", "Recording paused.")
                updateNotification("ScreenFlow recording is paused")
                floatingControls?.update(true)
            }
        } catch (error: Exception) {
            emitState("error", error.message ?: "Unable to pause recording.")
        }
    }

    private fun resumeCapture() {
        try {
            if (Build.VERSION.SDK_INT >= 24 && recorder != null) {
                recorder?.resume()
                emitState("recording", "Recording resumed.")
                updateNotification("ScreenFlow is recording your screen")
                floatingControls?.update(false)
            }
        } catch (error: Exception) {
            emitState("error", error.message ?: "Unable to resume recording.")
        }
    }

    private fun stopCapture(fromProjection: Boolean = false, completed: Boolean = true) {
        if (stopping) return
        stopping = true

        try {
            floatingControls?.remove()
            floatingControls = null
            virtualDisplay?.release()
            virtualDisplay = null

            try {
                recorder?.stop()
            } catch (_: RuntimeException) {
                // A very short or interrupted capture may not contain a valid MP4.
            }
            recorder?.reset()
            recorder?.release()
            recorder = null
            outputDescriptor?.close()
            outputDescriptor = null

            outputUri?.let { uri ->
                if (completed) {
                    val values = ContentValues()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        values.put(MediaStore.Video.Media.IS_PENDING, 0)
                    }
                    contentResolver.update(uri, values, null, null)
                } else {
                    contentResolver.delete(uri, null, null)
                }
            }
            outputUri = null

            if (!fromProjection) projection?.stop()
            projection = null
            if (completed) emitState("stopped", "Recording saved to Movies/ScreenFlow.")
        } catch (error: Exception) {
            emitState("error", error.message ?: "Unable to finish recording.")
        } finally {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
            stopSelf()
            stopping = false
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "ScreenFlow recording",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun buildNotification(message: String): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("ScreenFlow")
            .setContentText(message)
            .setSmallIcon(android.R.drawable.presence_video_online)
            .setOngoing(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()

    private fun updateNotification(message: String) {
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID, buildNotification(message))
    }

    private fun showFloatingControlsIfEnabled() {
        val enabled = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .getBoolean("flutter.floating_controls_enabled", false)
        if (!enabled) {
            emitState("floating_controls_error", "Floating controls are disabled in ScreenFlow settings.")
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            emitState("floating_controls_error", "Android overlay permission is not active for ScreenFlow.")
            return
        }
        try {
            val overlay = FloatingControlsOverlay(
                this,
                { shouldPause -> if (shouldPause) pauseCapture() else resumeCapture() },
                { stopCapture() }
            )
            floatingControls = if (overlay.show()) overlay else null
        } catch (error: Exception) {
            floatingControls = null
            emitState("floating_controls_error", "Floating controls failed: ${error.message ?: error.javaClass.simpleName}")
        }
    }

    override fun onDestroy() {
        floatingControls?.remove()
        floatingControls = null
        if (projection != null && !stopping) stopCapture()
        super.onDestroy()
    }

    companion object {
        const val ACTION_START = "com.screenflow.action.START"
        const val ACTION_SCREENSHOT = "com.screenflow.action.SCREENSHOT"
        const val ACTION_PAUSE = "com.screenflow.action.PAUSE"
        const val ACTION_RESUME = "com.screenflow.action.RESUME"
        const val ACTION_STOP = "com.screenflow.action.STOP"
        const val EXTRA_RESULT_CODE = "screenflow.result_code"
        const val EXTRA_RESULT_DATA = "screenflow.result_data"
        const val EXTRA_MICROPHONE = "screenflow.microphone"

        private const val CHANNEL_ID = "screenflow_recording"
        private const val NOTIFICATION_ID = 7314

        @Volatile
        var eventSink: io.flutter.plugin.common.EventChannel.EventSink? = null

        fun emitState(state: String, message: String) {
            eventSink?.success(mapOf("state" to state, "message" to message))
        }
    }
}
