import ReplayKit
import AVFoundation

final class SampleHandler: RPBroadcastSampleHandler {
    private var writer: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioAppInput: AVAssetWriterInput?
    private var audioMicInput: AVAssetWriterInput?
    private var sessionStarted = false
    private var outputURL: URL?

    private let suiteName = "group.com.screenflow.shared"

    override func broadcastStarted(withSetupInfo setupInfo: [String : NSObject]?) {
        let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: suiteName
        )
        guard let directory = container?.appendingPathComponent("Recordings", isDirectory: true) else {
            finishBroadcastWithError(NSError(domain: "ScreenFlow", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "ScreenFlow shared storage is unavailable."
            ]))
            return
        }

        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("ScreenFlow_\(Int(Date().timeIntervalSince1970)).mp4")
            outputURL = url
            writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
            UserDefaults(suiteName: suiteName)?.set("recording", forKey: "broadcastState")
        } catch {
            finishBroadcastWithError(error)
        }
    }

    override func broadcastPaused() {
        UserDefaults(suiteName: suiteName)?.set("paused", forKey: "broadcastState")
    }

    override func broadcastResumed() {
        UserDefaults(suiteName: suiteName)?.set("recording", forKey: "broadcastState")
    }

    override func broadcastFinished() {
        finishWriter()
        UserDefaults(suiteName: suiteName)?.set("stopped", forKey: "broadcastState")
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard CMSampleBufferDataIsReady(sampleBuffer), let writer = writer else { return }

        if !sessionStarted, sampleBufferType == .video {
            let description = CMSampleBufferGetFormatDescription(sampleBuffer)!
            let dimensions = CMVideoFormatDescriptionGetDimensions(description)
            let settings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: Int(dimensions.width),
                AVVideoHeightKey: Int(dimensions.height)
            ]
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
            input.expectsMediaDataInRealTime = true
            if writer.canAdd(input) {
                writer.add(input)
                videoInput = input
            }
            do {
                try writer.startWriting()
                writer.startSession(atSourceTime: CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
                sessionStarted = true
            } catch {
                finishBroadcastWithError(error)
                return
            }
        }

        guard writer.status == .writing else { return }

        switch sampleBufferType {
        case .video:
            if let input = videoInput, input.isReadyForMoreMediaData { input.append(sampleBuffer) }
        case .audioApp:
            appendAudio(sampleBuffer, to: &audioAppInput, mediaType: .audio)
        case .audioMic:
            appendAudio(sampleBuffer, to: &audioMicInput, mediaType: .audio)
        @unknown default:
            break
        }
    }

    private func appendAudio(_ sampleBuffer: CMSampleBuffer, to input: inout AVAssetWriterInput?, mediaType: AVMediaType) {
        guard let writer = writer, sessionStarted else { return }
        if input == nil {
            let description = CMSampleBufferGetFormatDescription(sampleBuffer)
            let newInput = AVAssetWriterInput(mediaType: mediaType, outputSettings: nil, sourceFormatHint: description)
            newInput.expectsMediaDataInRealTime = true
            if writer.canAdd(newInput) {
                writer.add(newInput)
                input = newInput
            }
        }
        if let input = input, input.isReadyForMoreMediaData {
            input.append(sampleBuffer)
        }
    }

    private func finishWriter() {
        guard let writer = writer, writer.status == .writing else { return }
        videoInput?.markAsFinished()
        audioAppInput?.markAsFinished()
        audioMicInput?.markAsFinished()
        writer.finishWriting {
            if let url = self.outputURL {
                UserDefaults(suiteName: self.suiteName)?.set(url.lastPathComponent, forKey: "lastRecording")
            }
        }
    }
}
