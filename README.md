# ScreenFlow

ScreenFlow is a cross-platform mobile screen recorder and screenshot app for Android and iOS.

## Product direction
- Flutter mobile interface.
- Android recording through Kotlin and MediaProjection.
- Android floating controls through a native overlay service with explicit permission.
- iOS recording through ReplayKit and a Broadcast Upload Extension.
- Local-first media storage. No account or backend is required for core features.

## Platform differences
Android can display an app-owned floating overlay after permission is granted. iOS does not allow ordinary third-party apps to place a persistent overlay above other apps. On iPhone, ScreenFlow will use ReplayKit's system broadcast flow and in-app controls instead.

Audio capture depends on OS version, device support, app policies and user permissions. Protected content may not be captured.

## Current status
The repository is at the Flutter foundation stage. The first implementation establishes product architecture and dashboard UI. Native recording, screenshot capture and floating overlay services are separate stages and must not be presented as working until implemented and tested on real devices.

## Local development
Install Flutter, then run:

```sh
flutter pub get
flutter run
```

Generate native platform scaffolding if it is not present:

```sh
flutter create --platforms=android,ios .
```

Review generated platform files before committing them. iOS builds require macOS with Xcode.
