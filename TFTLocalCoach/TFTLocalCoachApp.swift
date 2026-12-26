import PhotosUI
import SwiftUI
import UIKit

@main
struct TFTLocalCoachApp: App {
    var body: some Scene {
        WindowGroup { CoachView() }
    }
}

private struct CoachView: View {
    @AppStorage(CoachPlan.championsKey) private var champions = ""
    @AppStorage(CoachPlan.targetLevelKey) private var targetLevel = CoachPlan.defaultLevel
    @AppStorage(CoachPlan.reserveKey) private var reserve = CoachPlan.defaultReserve
    @AppStorage(Calibration.storageKey) private var savedCalibration = Data()
    @AppStorage(CoachPlan.aiExplanationsKey) private var aiEnabled = true
    @State private var selection: PhotosPickerItem?
    @State private var screenshot: Data?
    @State private var preview: UIImage?
    @State private var calibration: Calibration?
    @State private var field: CoachRegion = .gold
    @State private var dragBox: CGRect?
    @State private var result = ""
    @State private var processing = false
    @State private var explanation: String?
    @State private var explaining = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Kế hoạch đội hình") {
                    TextField("Tướng ưu tiên, cách nhau bằng dấu phẩy", text: $champions)
                        .autocorrectionDisabled()
                    Stepper("Roll ở cấp \(targetLevel)", value: $targetLevel, in: 3...10)
                    Stepper("Chừa \(reserve) vàng", value: $reserve, in: 0...80, step: 5)
                }

                Section("Cập nhật trực tiếp") {
                    if #available(iOS 27.0, *) {
                        LiveCoachControls(calibration: Calibration.decode(savedCalibration), plan: plan, aiEnabled: aiEnabled)
                    } else {
                        Text("Chế độ trực tiếp cần iOS 27 trở lên. Bạn vẫn có thể phân tích ảnh hoặc dùng Phím tắt.")
                    }
                }

                if #available(iOS 26.0, *) {
                    Section("AI trên iPhone") {
                        Toggle("Giải thích gợi ý bằng AI", isOn: $aiEnabled)
                        if let message = LocalCoachModel.unavailableMessage {
                            Text(message).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Hiệu chỉnh ảnh TFT") {
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label("Chọn ảnh đã mở shop", systemImage: "photo")
                    }
                    .disabled(processing || explaining)
                    if let preview, let calibration {
                        Picker("Vùng cần đánh dấu", selection: $field) {
                            ForEach(CoachRegion.allCases) { region in
                                Text(region.title).tag(region)
                            }
                        }
                        screenshotView(preview, calibration: calibration)
                        Text("Kéo quanh số vàng, cấp, dòng XP và hàng tên tướng. Chọn từng vùng ở trên. Vùng XP có thể để trống.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button("Phân tích ảnh này", action: analyzePhoto)
                            .disabled(!ready || processing || explaining)
                    }
                    if processing { ProgressView("Đang đọc ảnh…") }
                    if !result.isEmpty {
                        Text(result).textSelection(.enabled)
                    }
                    if explaining { ProgressView("AI đang giải thích…") }
                    if let explanation {
                        Label(explanation, systemImage: "sparkles").textSelection(.enabled)
                    }
                }

                Section("Gọi nhanh từ Phím tắt") {
                    Text("Chụp ảnh màn hình → Phân tích ảnh TFT → Hiển thị kết quả. Gán phím tắt vào Chạm mặt sau hoặc Nút Tác vụ.")
                }
            }
            .navigationTitle("TFT Local Coach")
            .task(id: selection) { await loadPhoto() }
        }
    }

    private var ready: Bool {
        calibration?.isReady == true
    }

    private var plan: CoachPlan {
        CoachPlan(champions: champions, targetLevel: targetLevel, reserve: reserve)
    }

    private func screenshotView(_ preview: UIImage, calibration: Calibration) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            Image(uiImage: preview)
                .resizable()
                .frame(width: size.width, height: size.height)
                .overlay {
                    ForEach(CoachRegion.allCases) { region in
                        if let box = region == field ? (dragBox ?? calibration.regions[region]) : calibration.regions[region] {
                            Rectangle().strokeBorder(region == field ? Color.yellow : Color.cyan, lineWidth: 2)
                                .frame(width: box.width * size.width, height: box.height * size.height)
                                .position(x: box.midX * size.width, y: box.midY * size.height)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .contentShape(Rectangle())
                .highPriorityGesture(DragGesture(minimumDistance: 3)
                    .onChanged { dragBox = bounds(for: $0, size: size) }
                    .onEnded { drag in
                        let box = bounds(for: drag, size: size)
                        dragBox = nil
                        guard box.width > 0.015, box.height > 0.015 else { return }
                        var updated = calibration
                        updated.regions[field] = box
                        if let encoded = try? JSONEncoder().encode(updated) {
                            self.calibration = updated
                            savedCalibration = encoded
                        }
                    })
                .accessibilityLabel("Ảnh đánh dấu vùng \(field.title)")
        }
        .aspectRatio(CGFloat(calibration.aspectRatio), contentMode: .fit)
    }

    private func bounds(for drag: DragGesture.Value, size: CGSize) -> CGRect {
        let x1 = (drag.startLocation.x / size.width).clampedToUnitInterval
        let x2 = (drag.location.x / size.width).clampedToUnitInterval
        let y1 = (drag.startLocation.y / size.height).clampedToUnitInterval
        let y2 = (drag.location.y / size.height).clampedToUnitInterval
        return CGRect(x: min(x1, x2), y: min(y1, y2), width: abs(x1 - x2), height: abs(y1 - y2))
    }

    @MainActor
    private func loadPhoto() async {
        guard let selection else { return }
        do {
            guard let data = try await selection.loadTransferable(type: Data.self), !Task.isCancelled else { return }
            let image = try ScreenshotAnalysis.image(from: data)
            guard image.width > image.height else {
                result = "Chọn ảnh ngang chụp trong trận khi đang mở cửa hàng."
                return
            }
            let ratio = Double(image.width) / Double(image.height)
            if let saved = Calibration.decode(savedCalibration), abs(saved.aspectRatio / ratio - 1) < 0.04 {
                calibration = saved
            } else {
                calibration = Calibration(aspectRatio: ratio)
            }
            screenshot = data
            preview = UIImage(cgImage: image)
            result = ""
            explanation = nil
        } catch {
            if !Task.isCancelled { result = error.localizedDescription }
        }
    }

    private func analyzePhoto() {
        guard let screenshot, let calibration else { return }
        let plan = self.plan
        let useAI = aiEnabled
        processing = true
        explanation = nil
        Task { @MainActor in
            defer {
                processing = false
                explaining = false
            }
            do {
                let advice = try await Task.detached {
                    try ScreenshotAnalysis.recommendation(from: screenshot, calibration: calibration, plan: plan)
                }.value
                result = advice.text
                processing = false
                if #available(iOS 26.0, *), useAI, advice.cue != nil, LocalCoachModel.unavailableMessage == nil {
                    explaining = true
                    explanation = await LocalCoachModel.explain(advice)
                }
            } catch {
                result = error.localizedDescription
            }
        }
    }
}

private extension CGFloat {
    var clampedToUnitInterval: CGFloat { Swift.min(1, Swift.max(0, self)) }
}
