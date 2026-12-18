# ScreenFlow architecture

## Shared Flutter layer
Flutter owns navigation, visual design, settings, media-library presentation and user-facing state. Platform-specific capture operations are exposed through typed platform-channel interfaces.

## Android capture layer
- Kotlin MediaProjection for user-approved screen capture.
- A foreground service with the required media-projection service type and persistent notification.
- A native overlay service for the draggable floating bubble, enabled only after the user grants overlay permission.
- AudioPlaybackCapture where supported and allowed, plus microphone capture with runtime permission.
- MediaStore for user-visible video and image output.

A fresh MediaProjection user-consent flow is required for each recording session under current Android rules. The app must stop capture when projection is revoked and release virtual displays, encoders and audio resources.

## iOS capture layer
- ReplayKit for screen broadcast capture.
- A Broadcast Upload Extension for supported broadcast workflows.
- In-app controls and Apple's system broadcast picker; no persistent third-party overlay over other apps.
- Photos permission and supported APIs for saving media.

## Platform channel contract
- requestCapturePermission()
- startRecording(options)
- pauseRecording()
- resumeRecording()
- stopRecording()
- takeScreenshot() (only on platforms and contexts where a supported capture API is available)
- setFloatingControlsEnabled(enabled) (Android only; return unsupported on iOS)

Return structured success/error results. Never report a recording as started until the native layer confirms it.

## Storage and privacy
Core recording works offline. Save media locally, request only permissions needed for the selected feature, and provide clear capture indicators. Do not upload user media by default.

## Quality and compatibility
Resolution, frame rate and audio options must be capability-checked. Internal audio capture differs by Android version, device vendor and target app policy. iOS capture is subject to ReplayKit and app/system restrictions. Secure surfaces and DRM-protected content may be blank or unavailable.

## Delivery sequence
1. Flutter dashboard and navigation.
2. Android MediaProjection recording and media saving.
3. Android floating overlay and compact controls.
4. Screenshot capture on supported contexts.
5. iOS ReplayKit broadcast extension.
6. Device testing, accessibility, lifecycle and failure recovery.
