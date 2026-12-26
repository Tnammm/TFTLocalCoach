import ActivityKit
import AVFoundation
import Combine
import CoreImage
import Foundation
import ScreenCaptureKit
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@MainActor
final class LiveCoach: NSObject, ObservableObject, SCContentSharingPickerObserver, SCStreamDelegate {
    @Published private(set) var active = false
    @Published private(set) var busy = false
    @Published private(set) var status = ""
    @Published private(set) var result: CoachReading.Advice?
    @Published private(set) var explanation: String?

    private let picker = SCContentSharingPicker.shared
    private let voice = AVSpeechSynthesizer()
    private let queue = DispatchQueue(label: "TFTLocalCoach.screen", qos: .userInitiated)
    private var stream: SCStream?
    private var frames: LiveFrames?
    private var pendingPlan: CoachPlan?
    private var pendingCalibration: Calibration?
    private var session: UUID?
    private var previousCue: String?
    private var spokenCue: String?
    private var spokenAt = -Double.infinity
    private var activity: Activity<CoachActivityAttributes>?
    private var activityUpdate: Task<Void, Never>?
    private var lastCard: CoachActivityAttributes.ContentState?
    private var cardUpdatedAt = -Double.infinity
    private var usesLocalAI = false
    private var explainTask: Task<Void, Never>?
    private var requestedCue: String?
    private var requestedAt = -Double.infinity

    func present(calibration: Calibration, plan: CoachPlan, aiEnabled: Bool) {
        guard !active, !busy else { return }
        guard calibration.isReady, !plan.champions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            status = "Hiệu chỉnh ảnh và nhập tướng ưu tiên trước khi bật."
            return
        }
        pendingCalibration = calibration
        pendingPlan = plan
        result = nil
        explanation = nil
        usesLocalAI = aiEnabled
        startMenuCard()
        busy = true
        status = "Chờ bạn xác nhận chia sẻ màn hình."
        var configuration = SCContentSharingPickerConfiguration()
        configuration.showsMicrophoneControl = false
        picker.defaultConfiguration = configuration
        picker.add(self)
        picker.isActive = true
        picker.present()
    }

    private func start(filter: SCContentFilter) async {
        guard let calibration = pendingCalibration, let plan = pendingPlan, stream == nil else { return }
        pendingCalibration = nil
        pendingPlan = nil
        status = "Đang kết nối màn hình…"

        let id = UUID()
        session = id
        let output = LiveFrames(calibration: calibration, plan: plan) { [weak self] advice in
            Task { @MainActor in self?.show(advice, session: id) }
        }
        let newStream = SCStream(filter: filter, configuration: SCStreamConfiguration(), delegate: self)
        do {
            try newStream.addStreamOutput(output, type: .screen, sampleHandlerQueue: queue)
            frames = output
            stream = newStream
            try await newStream.startCapture()
            guard session == id else { return }
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            active = true
            busy = false
            status = "Đang đọc màn hình. Mở TFT và bật cửa hàng."
        } catch {
            guard session == id else { return }
            await stop(message: error.localizedDescription)
        }
    }

    func stop(message: String = "Đã dừng cập nhật trực tiếp.") async {
        let current = stream
        busy = true
        reset(message: message)
        if let current { try? await current.stopCapture() }
        busy = false
    }

    private func reset(message: String) {
        stream = nil
        frames = nil
        session = nil
        pendingPlan = nil
        pendingCalibration = nil
        active = false
        status = message
        previousCue = nil
        spokenCue = nil
        spokenAt = -.infinity
        result = nil
        explanation = nil
        requestedCue = nil
        requestedAt = -.infinity
        explainTask?.cancel()
        explainTask = nil
        activityUpdate?.cancel()
        activityUpdate = nil
        if let activity { Task { await activity.end(nil, dismissalPolicy: .immediate) } }
        activity = nil
        lastCard = nil
        cardUpdatedAt = -.infinity
        voice.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        picker.remove(self)
        picker.isActive = false
    }

    private func show(_ advice: CoachReading.Advice?, session id: UUID) {
        guard active, session == id else { return }
        guard let advice else {
            previousCue = nil
            result = nil
            explanation = nil
            requestedCue = nil
            status = "Đang chờ ảnh ngang đúng tỷ lệ."
            publishMenuCard(.waiting)
            return
        }
        status = "Đang cập nhật."
        if result?.cue != advice.cue {
            requestedCue = nil
            explanation = nil
        }
        result = advice
        let steadyCue = previousCue == advice.cue
        previousCue = advice.cue
        if steadyCue || advice.cue == nil {
            publishMenuCard(.init(summary: advice.summary, advice: advice.detail, explanation: explanation))
        }
        guard steadyCue, let cue = advice.cue else { return }
        requestExplanation(for: advice, cue: cue, session: id)
        let now = ProcessInfo.processInfo.systemUptime
        guard UIApplication.shared.applicationState == .background,
              cue != spokenCue, now - spokenAt >= 3 else { return }
        voice.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: cue)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN")
        voice.speak(utterance)
        spokenCue = cue
        spokenAt = now
    }

    private func requestExplanation(for advice: CoachReading.Advice, cue: String, session id: UUID) {
        let now = ProcessInfo.processInfo.systemUptime
        guard usesLocalAI, explainTask == nil, requestedCue != cue, now - requestedAt >= 10,
              LocalCoachModel.unavailableMessage == nil else { return }
        requestedCue = cue
        requestedAt = now
        explainTask = Task { [weak self] in
            let reason = await LocalCoachModel.explain(advice)
            guard let self, self.session == id else { return }
            explainTask = nil
            guard !Task.isCancelled, result?.cue == cue, let current = result, let reason else { return }
            explanation = reason
            publishMenuCard(.init(summary: current.summary, advice: current.detail, explanation: reason))
        }
    }

    private func startMenuCard() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let oldCards = Activity<CoachActivityAttributes>.activities
        Task {
            for card in oldCards { await card.end(nil, dismissalPolicy: .immediate) }
        }
        activity = try? Activity.request(attributes: CoachActivityAttributes(),
                                         content: .init(state: .waiting, staleDate: nil), pushType: nil)
    }

    private func publishMenuCard(_ card: CoachActivityAttributes.ContentState) {
        let now = ProcessInfo.processInfo.systemUptime
        guard let activity, activityUpdate == nil, now - cardUpdatedAt >= 1,
              lastCard != card || now - cardUpdatedAt >= 4 else { return }
        lastCard = card
        cardUpdatedAt = now
        let id = session
        activityUpdate = Task { [weak self] in
            await activity.update(.init(state: card, staleDate: Date.now.addingTimeInterval(8)))
            guard self?.session == id else { return }
            self?.activityUpdate = nil
        }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in await start(filter: filter) }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in
            guard pendingPlan != nil else { return }
            await stop(message: "Đã hủy chia sẻ màn hình.")
        }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: Error) {
        Task { @MainActor in
            guard pendingPlan != nil else { return }
            await stop(message: error.localizedDescription)
        }
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard self.stream === stream else { return }
            reset(message: "Chia sẻ màn hình đã dừng. \(error.localizedDescription)")
            busy = false
        }
    }
}

@available(iOS 27.0, *)
private final class LiveFrames: NSObject, SCStreamOutput {
    private let calibration: Calibration
    private let plan: CoachPlan
    private let deliver: @Sendable (CoachReading.Advice?) -> Void
    private let context = CIContext(options: [.cacheIntermediates: false])
    // ScreenCaptureKit delivers this output on the session's serial frame queue.
    private var analyzedAt = -Double.infinity

    init(calibration: Calibration, plan: CoachPlan, deliver: @escaping @Sendable (CoachReading.Advice?) -> Void) {
        self.calibration = calibration
        self.plan = plan
        self.deliver = deliver
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        let now = ProcessInfo.processInfo.systemUptime
        guard type == .screen, now - analyzedAt >= 1, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let info = (CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first
        if let status = info?[.status] as? Int, status != SCFrameStatus.complete.rawValue { return }
        analyzedAt = now

        autoreleasepool {
            var image = CIImage(cvPixelBuffer: buffer)
            if image.extent.width < image.extent.height,
               let raw = info?[.videoOrientation] as? UInt32,
               let orientation = CGImagePropertyOrientation(rawValue: raw) {
                image = image.oriented(orientation)
            }
            let ratio = image.extent.width / image.extent.height
            guard abs(Double(ratio) / calibration.aspectRatio - 1) < 0.04,
                  let raster = context.createCGImage(image, from: image.extent),
                  let reading = try? ScreenshotAnalysis.reading(raster, calibration: calibration, plan: plan) else {
                deliver(nil)
                return
            }
            deliver(reading.recommendation(for: plan))
        }
    }
}

@available(iOS 27.0, *)
struct LiveCoachControls: View {
    @StateObject private var coach = LiveCoach()
    let calibration: Calibration?
    let plan: CoachPlan
    let aiEnabled: Bool
    @Binding var menuCard: CoachActivityAttributes.ContentState?

    private var currentCard: CoachActivityAttributes.ContentState? {
        coach.result.map { .init(summary: $0.summary, advice: $0.detail, explanation: coach.explanation) }
    }

    var body: some View {
        if coach.active {
            Button("Dừng cập nhật", role: .destructive) { Task { await coach.stop() } }
        } else {
            Button("Bật cập nhật trực tiếp") {
                if let calibration { coach.present(calibration: calibration, plan: plan, aiEnabled: aiEnabled) }
            }
            .disabled(coach.busy || calibration?.isReady != true)
        }
        if !coach.status.isEmpty { Text(coach.status).foregroundStyle(.secondary) }
        if let result = coach.result {
            VStack(alignment: .leading, spacing: 8) {
                Label(result.summary, systemImage: "circle.grid.cross.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.indigo)
                Text(result.detail).font(.headline)
                if let reason = coach.explanation {
                    Label(reason, systemImage: "sparkles").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 6)
        }
        Text("Cấp quyền chia sẻ rồi mở TFT cùng chiều với ảnh hiệu chỉnh. Nhấn giữ thẻ trên Dynamic Island để xem chi tiết khi iOS hiển thị thẻ.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .onChange(of: currentCard, initial: true) { _, newCard in menuCard = newCard }
    }
}
