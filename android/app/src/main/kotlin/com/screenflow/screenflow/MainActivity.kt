package com.screenflow.screenflow

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.provider.MediaStore
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import android.Manifest
import android.content.pm.PackageManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var methods: MethodChannel
    private var microphoneRequested = true
    private var waitingForMicrophonePermission = false
    private var screenshotRequested = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methods = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    ScreenRecordingService.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    ScreenRecordingService.eventSink = null
                }
            })

        methods.setMethodCallHandler { call, result ->
            when (call.method) {
                "getRecordings" -> result.success(getRecordings())
                "canDrawOverlays" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this))
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
                    }
                    result.success(null)
                }
                "setFloatingControlsEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                        .edit().putBoolean("flutter.floating_controls_enabled", enabled).apply()
                    result.success(null)
                }
                "captureScreenshot" -> {
                    screenshotRequested = true
                    requestScreenCapture()
                    result.success("permission_requested")
                }
                "openRecording" -> {
                    val uri = call.argument<String>("uri")?.let(Uri::parse)
                    if (uri == null) result.error("INVALID_URI", "Recording URI is missing.", null)
                    else try {
                        val view = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, contentResolver.getType(uri) ?: "video/mp4")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(view)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("OPEN_FAILED", error.message, null)
                    }
                }
                "deleteRecording" -> {
                    val uri = call.argument<String>("uri")?.let(Uri::parse)
                    if (uri == null) result.error("INVALID_URI", "Recording URI is missing.", null)
                    else try {
                        result.success(contentResolver.delete(uri, null, null) > 0)
                    } catch (error: Exception) {
                        result.error("DELETE_FAILED", error.message, null)
                    }
                }
                "startRecording" -> {
                    microphoneRequested = call.argument<Boolean>("microphone") ?: true
                    if (microphoneRequested &&
                        ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED
                    ) {
                        waitingForMicrophonePermission = true
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            REQUEST_MICROPHONE
                        )
                    } else {
                        requestScreenCapture()
                    }
                    result.success("permission_requested")
                }
                "pauseRecording" -> {
                    startService(Intent(this, ScreenRecordingService::class.java).setAction(ScreenRecordingService.ACTION_PAUSE))
                    result.success(null)
                }
                "resumeRecording" -> {
                    startService(Intent(this, ScreenRecordingService::class.java).setAction(ScreenRecordingService.ACTION_RESUME))
                    result.success(null)
                }
                "stopRecording" -> {
                    startService(Intent(this, ScreenRecordingService::class.java).setAction(ScreenRecordingService.ACTION_STOP))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }


    private fun getRecordings(): List<Map<String, Any?>> {
        val recordings = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.Video.Media._ID,
            MediaStore.Video.Media.DISPLAY_NAME,
            MediaStore.Video.Media.DATE_ADDED,
            MediaStore.Video.Media.DURATION,
            MediaStore.Video.Media.SIZE
        )
        val selection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            "${MediaStore.Video.Media.RELATIVE_PATH} LIKE ?"
        } else {
            "${MediaStore.Video.Media.DATA} LIKE ?"
        }
        contentResolver.query(
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            arrayOf("%Movies/ScreenFlow%"),
            "${MediaStore.Video.Media.DATE_ADDED} DESC"
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media._ID)
            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DISPLAY_NAME)
            val dateCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DATE_ADDED)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DURATION)
            val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.SIZE)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val uri = Uri.withAppendedPath(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id.toString())
                recordings.add(mapOf(
                    "uri" to uri.toString(),
                    "name" to cursor.getString(nameCol),
                    "dateAdded" to cursor.getLong(dateCol),
                    "duration" to cursor.getLong(durationCol),
                    "size" to cursor.getLong(sizeCol),
                    "type" to "video"
                ))
            }
        }
        val imageProjection = arrayOf(
            MediaStore.Images.Media._ID,
            MediaStore.Images.Media.DISPLAY_NAME,
            MediaStore.Images.Media.DATE_ADDED,
            MediaStore.Images.Media.SIZE
        )
        val imageSelection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            "${MediaStore.Images.Media.RELATIVE_PATH} LIKE ?"
        } else {
            "${MediaStore.Images.Media.DATA} LIKE ?"
        }
        contentResolver.query(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            imageProjection,
            imageSelection,
            arrayOf("%Pictures/ScreenFlow%"),
            "${MediaStore.Images.Media.DATE_ADDED} DESC"
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID)
            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DISPLAY_NAME)
            val dateCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DATE_ADDED)
            val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.SIZE)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val uri = Uri.withAppendedPath(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id.toString())
                recordings.add(mapOf(
                    "uri" to uri.toString(),
                    "name" to cursor.getString(nameCol),
                    "dateAdded" to cursor.getLong(dateCol),
                    "duration" to 0L,
                    "size" to cursor.getLong(sizeCol),
                    "type" to "image"
                ))
            }
        }
        return recordings.sortedByDescending { it["dateAdded"] as? Long ?: 0L }
    }

    private fun requestScreenCapture() {
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        startActivityForResult(manager.createScreenCaptureIntent(), REQUEST_SCREEN_CAPTURE)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_MICROPHONE && waitingForMicrophonePermission) {
            waitingForMicrophonePermission = false
            microphoneRequested = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            requestScreenCapture()
        }
    }

    @Deprecated("Deprecated in Android API; retained for broad device compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_SCREEN_CAPTURE) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            screenshotRequested = false
            ScreenRecordingService.emitState("error", "Screen capture permission was not granted.")
            return
        }

        val isScreenshot = screenshotRequested
        screenshotRequested = false
        val serviceIntent = Intent(this, ScreenRecordingService::class.java).apply {
            action = if (isScreenshot) ScreenRecordingService.ACTION_SCREENSHOT else ScreenRecordingService.ACTION_START
            putExtra(ScreenRecordingService.EXTRA_RESULT_CODE, resultCode)
            putExtra(ScreenRecordingService.EXTRA_RESULT_DATA, data)
            putExtra(ScreenRecordingService.EXTRA_MICROPHONE, microphoneRequested)
        }
        ContextCompat.startForegroundService(this, serviceIntent)
    }

    companion object {
        private const val METHOD_CHANNEL = "screenflow/recorder"
        private const val EVENT_CHANNEL = "screenflow/recorder_events"
        private const val REQUEST_MICROPHONE = 4101
        private const val REQUEST_SCREEN_CAPTURE = 4102
    }
}
