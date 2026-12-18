import UIKit
import Flutter
import ReplayKit
import Photos

@main
@objc class AppDelegate: FlutterAppDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)
        guard let controller = window?.rootViewController as? FlutterViewController else {
            return super.application(application, didFinishLaunchingWithOptions: launchOptions)
        }

        let methodChannel = FlutterMethodChannel(name: "screenflow/recorder", binaryMessenger: controller.binaryMessenger)
        methodChannel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { return }
            switch call.method {
            case "startRecording":
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                    DispatchQueue.main.async {
                        guard status == .authorized || status == .limited else {
                            result(FlutterError(code: "PHOTOS_PERMISSION", message: "Allow ScreenFlow access to Photos before recording.", details: nil))
                            return
                        }
                        self.showBroadcastPicker(from: controller)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            RecordingEventStreamHandler.emit(["state": "recording", "message": "Use the iOS red recording indicator or Control Center to stop the broadcast."])
                        }
                        result(nil)
                    }
                }
            case "stopRecording":
                result(FlutterError(code: "USE_SYSTEM_CONTROLS", message: "Stop the broadcast using the red recording indicator or Control Center. Your video will then be saved to Photos.", details: nil))
            case "pauseRecording", "resumeRecording":
                result(FlutterError(code: "USE_SYSTEM_CONTROLS", message: "Pause or resume using the iOS broadcast controls.", details: nil))
            case "getRecordings":
                self.listRecordings(result: result)
            case "deleteRecording":
                let args = call.arguments as? [String: Any]
                self.deleteRecording(args?["uri"] as? String ?? "", result: result)
            case "openRecording":
                result(FlutterError(code: "OPEN_IN_PHOTOS", message: "Open this recording in the Photos app for playback.", details: nil))
            case "captureScreenshot":
                result(FlutterError(code: "IOS_RESTRICTION", message: "iOS does not allow apps to capture another app's screen as a screenshot.", details: nil))
            case "canDrawOverlays":
                result(false)
            case "requestOverlayPermission", "setFloatingControlsEnabled":
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }

        let eventChannel = FlutterEventChannel(name: "screenflow/recorder_events", binaryMessenger: controller.binaryMessenger)
        eventChannel.setStreamHandler(RecordingEventStreamHandler())
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    private func showBroadcastPicker(from controller: FlutterViewController) {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        picker.preferredExtension = "com.screenflow.screenflow.broadcast"
        picker.showsMicrophoneButton = true
        controller.view.addSubview(picker)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let button = picker.subviews.compactMap({ $0 as? UIButton }).first {
                button.sendActions(for: .allEvents)
            } else {
                picker.removeFromSuperview()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { picker.removeFromSuperview() }
        }
    }

    private func listRecordings(result: @escaping FlutterResult) {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async {
                    guard newStatus == .authorized || newStatus == .limited else { result([]); return }
                    self.fetchRecordings(result: result)
                }
            }
            return
        }
        fetchRecordings(result: result)
    }

    private func fetchRecordings(result: @escaping FlutterResult) {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let assets = PHAsset.fetchAssets(with: .video, options: options)
        var recordings: [[String: Any]] = []
        assets.enumerateObjects { asset, _, _ in
            guard let resource = PHAssetResource.assetResources(for: asset).first,
                  resource.originalFilename.hasPrefix("ScreenFlow_") else { return }
            recordings.append([
                "name": resource.originalFilename,
                "uri": asset.localIdentifier,
                "type": "video",
                "size": 0,
                "duration": Int(asset.duration * 1000)
            ])
        }
        result(recordings)
    }

    private func deleteRecording(_ identifier: String, result: @escaping FlutterResult) {
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
        guard assets.count > 0 else { result(false); return }
        PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.deleteAssets(assets)
        }) { success, error in
            DispatchQueue.main.async {
                if let error = error { result(FlutterError(code: "DELETE_FAILED", message: error.localizedDescription, details: nil)) }
                else { result(success) }
            }
        }
    }
}

private final class RecordingEventStreamHandler: NSObject, FlutterStreamHandler {
    private static var sharedEventSink: FlutterEventSink?
    private var eventSink: FlutterEventSink?

    static func emit(_ event: [String: Any]) { sharedEventSink?(event) }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        Self.sharedEventSink = events
        events(["state": "idle", "message": "Ready when you are."])
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        Self.sharedEventSink = nil
        return nil
    }
}
