# ScreenFlow

ScreenFlow is a cross-platform mobile screen recorder and screenshot app for Android and iOS.

## Current implementation

- Flutter dashboard with recording controls.
- Android screen recording foundation using Kotlin and MediaProjection.
- MP4 output saved to Movies/ScreenFlow.
- Optional microphone audio (permission required).
- Pause, resume and stop controls.
- Foreground notification while recording.
- Flutter/native event channel for recording status.

**Not implemented yet:** Android internal playback audio, floating overlay, screenshot capture, media-library browsing and the iOS ReplayKit implementation. Do not treat the dashboard placeholders as working features.

## Platform differences

Android can display an app-owned floating overlay after the user grants overlay permission. iOS does not allow ordinary third-party apps to place a persistent overlay above other apps. On iPhone, ScreenFlow will use ReplayKit's system broadcast flow and in-app controls instead.

Audio capture depends on OS version, device support, app policies and user permissions. Protected content may not be captured.

## Local development

Install the Flutter SDK, then generate the platform scaffolding with the same Android package namespace used by the native Kotlin code:

```sh
flutter create --org com.screenflow --project-name screenflow --platforms=android,ios .
flutter pub get
flutter run
```

Review generated platform files before committing them. iOS builds require macOS with Xcode.

## Android build checks

GitHub Actions runs Flutter analysis and creates a debug APK artifact on pushes to `main`. The APK is a development build and has not been tested on physical devices until a device test is completed.
