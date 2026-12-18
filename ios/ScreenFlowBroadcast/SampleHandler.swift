import ReplayKit
import AVFoundation
import Photos

final class SampleHandler: RPBroadcastSampleHandler {
    private var writer: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioAppInput: AVAssetWriterInput?
    private var audioMicInput: AVAssetWriterInput?
    private var sessionStarted = false
    private var outputURL: URL?

    override func broadcastStarted(withSetupInfo setupInfo: [String : NSObject]?) {
        do {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("ScreenFlowRecordings", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("ScreenFlow_\(Int(Date().timeIntervalSince1970)).mp4")
            outputURL = url
            writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        } catch {
            finishBroadcastWithError(error)
        }
    }

    override func broadcastPaused() {}
    override func broadcastResumed() {}

    override func broadcastFinished() {
        finishWriter()
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard CMSampleBufferDataIsReady(sampleBuffer), let writer = writer else { return }

        if !sessionStarted, sampleBufferType == .video {
            guard let description = CMSampleBufferGetFormatDescription(sampleBuffer) else { return }
            let dimensions = CMVideoFormatDescriptionGetDimensions(description)
            let settings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: Int(dimensions.width),
                AVVideoHeightKey: Int(dimensions.height)
            ]
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
            input.expectsMediaDataInRealTime = true
            guard writer.canAdd(input) else {
                finishBroadcastWithError(NSError(domain: "ScreenFlow", code: 2, userInfo: [NSLocalizedDescriptionKey: "Unable to add video track."]))
                return
            }
            writer.add(input)
            videoInput = input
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
            appendAudio(sampleBuffer, to: &audioAppInput)
        case .audioMic:
            appendAudio(sampleBuffer, to: &audioMicInput)
        @unknown default:
            break
        }
    }

    private func appendAudio(_ sampleBuffer: CMSampleBuffer, to input: inout AVAssetWriterInput?) {
        guard let writer = writer, sessionStarted else { return }
        if input == nil {
            let newInput = AVAssetWriterInput(mediaType: .audio, outputSettings: nil, sourceFormatHint: CMSampleBufferGetFormatDescription(sampleBuffer))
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
        writer.finishWriting { [weak self] in
            guard let self = self, writer.status == .completed, let url = self.outputURL else { return }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { success, error in
                try? FileManager.default.removeItem(at: url)
                if !success {
                    let failure = error ?? NSError(domain: "ScreenFlow", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not save recording to Photos."])
                    self.finishBroadcastWithError(failure)
                }
            }
        }
    }
}
