package com.screenflow.screenflow

import android.app.Activity
import android.content.Context
import android.content.Intent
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
            ScreenRecordingService.emitState("error", "Screen capture permission was not granted.")
            return
        }

        val serviceIntent = Intent(this, ScreenRecordingService::class.java).apply {
            action = ScreenRecordingService.ACTION_START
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
