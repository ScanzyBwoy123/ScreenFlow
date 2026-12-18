import UIKit
import Flutter
import ReplayKit

@main
@objc class AppDelegate: FlutterAppDelegate {
    private let methods = FlutterMethodChannel(name: "screenflow/recorder", binaryMessenger: nil)
    private let events = FlutterEventChannel(name: "screenflow/recorder_events", binaryMessenger: nil)
    private let appGroup = "group.com.screenflow.shared"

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
                self.showBroadcastPicker(from: controller, result: result)
            case "stopRecording":
                CFNotificationCenterPostNotification(
                    CFNotificationCenterGetDarwinNotifyCenter(),
                    CFNotificationName("group.com.screenflow.shared.stopBroadcast" as CFString),
                    nil, nil, true
                )
                result(nil)
            case "pauseRecording", "resumeRecording":
                result(FlutterError(code: "SYSTEM_CONTROL", message: "Use the iOS broadcast controls to pause or resume.", details: nil))
            case "getRecordings":
                result(self.listRecordings())
            case "deleteRecording":
                let args = call.arguments as? [String: Any]
                let name = args?["uri"] as? String ?? ""
                result(self.deleteRecording(name))
            case "openRecording":
                result(FlutterError(code: "OPEN_UNAVAILABLE", message: "Video preview will be enabled in the next iOS stage.", details: nil))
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
        eventChannel.setStreamHandler(RecordingEventStreamHandler(appGroup: appGroup))
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    private func showBroadcastPicker(from controller: FlutterViewController, result: FlutterResult) {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        picker.preferredExtension = "com.screenflow.screenflow.broadcast"
        picker.showsMicrophoneButton = true
        controller.view.addSubview(picker)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let button = picker.subviews.compactMap({ $0 as? UIButton }).first {
                button.sendActions(for: .allEvents)
                result(nil)
            } else {
                picker.removeFromSuperview()
                result(FlutterError(code: "PICKER_FAILED", message: "Could not open Apple's screen broadcast control.", details: nil))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { picker.removeFromSuperview() }
        }
    }

    private func recordingsDirectory() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("Recordings", isDirectory: true)
    }

    private func listRecordings() -> [[String: Any]] {
        guard let directory = recordingsDirectory(),
              let urls = try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.fileSize, .creationDate]
              ) else { return [] }
        return urls.filter { $0.pathExtension.lowercased() == "mp4" }.map { url in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            return [
                "name": url.lastPathComponent,
                "uri": url.lastPathComponent,
                "type": "video",
                "size": values?.fileSize ?? 0,
                "duration": 0
            ]
        }.sorted { ($0["name"] as? String ?? "") > ($1["name"] as? String ?? "") }
    }

    private func deleteRecording(_ name: String) -> Bool {
        guard !name.contains("/"), let directory = recordingsDirectory() else { return false }
        let url = directory.appendingPathComponent(name)
        do {
            try FileManager.default.removeItem(at: url)
            return true
        } catch {
            return false
        }
    }
}

private final class RecordingEventStreamHandler: NSObject, FlutterStreamHandler {
    private let appGroup: String
    private var timer: Timer?
    private var lastState = ""

    init(appGroup: String) { self.appGroup = appGroup }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let state = UserDefaults(suiteName: self.appGroup)?.string(forKey: "broadcastState") ?? "idle"
            if state != self.lastState {
                self.lastState = state
                events(["state": state, "message": self.message(for: state)])
            }
        }
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        timer?.invalidate()
        timer = nil
        return nil
    }

    private func message(for state: String) -> String {
        switch state {
        case "recording": return "Screen broadcast is recording."
        case "paused": return "Screen broadcast is paused."
        case "stopped": return "Recording saved to your library."
        default: return "Ready when you are."
        }
    }
}
