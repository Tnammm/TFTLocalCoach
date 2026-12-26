import AppIntents
import Foundation
import ImageIO
import Vision

enum ScreenshotError: LocalizedError {
    case invalidImage, differentLayout

    var errorDescription: String? {
        switch self {
        case .invalidImage: "Không mở được ảnh. Hãy thử ảnh chụp màn hình PNG."
        case .differentLayout: "Ảnh khác tỷ lệ với ảnh hiệu chỉnh. Hãy dùng ảnh ngang cùng thiết bị."
        }
    }
}

enum ScreenshotAnalysis {
    static func image(from data: Data) throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3200
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ScreenshotError.invalidImage
        }
        return image
    }

    static func recommendation(from data: Data, calibration: Calibration, plan: CoachPlan) throws -> CoachReading.Advice {
        try reading(image(from: data), calibration: calibration, plan: plan).recommendation(for: plan)
    }

    static func reading(_ image: CGImage, calibration: Calibration, plan: CoachPlan) throws -> CoachReading {
        let aspectRatio = Double(image.width) / Double(image.height)
        guard abs(aspectRatio / calibration.aspectRatio - 1) < 0.04 else { throw ScreenshotError.differentLayout }

        var text: [CoachRegion: [String]] = [:]
        for (field, region) in calibration.regions {
            let width = CGFloat(image.width)
            let height = CGFloat(image.height)
            let crop = CGRect(x: region.minX * width, y: region.minY * height,
                              width: region.width * width, height: region.height * height).integral
            guard let part = image.cropping(to: crop) else { continue }

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            if field == .shop {
                request.customWords = plan.champions.split(whereSeparator: { $0 == "," || $0.isNewline })
                    .map { $0.trimmingCharacters(in: .whitespaces) }
            }
            try VNImageRequestHandler(cgImage: part, options: [:]).perform([request])
            text[field] = (request.results ?? []).compactMap { observation in
                guard let result = observation.topCandidates(1).first, result.confidence >= 0.45 else { return nil }
                return result.string
            }
        }
        return CoachReading(text: text)
    }
}

struct AnalyzeTFTScreenshot: AppIntent {
    static let title: LocalizedStringResource = "Phân tích ảnh TFT"
    static let openAppWhenRun = false

    @Parameter(title: "Ảnh màn hình", supportedTypeIdentifiers: ["public.image"])
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Phân tích \(\.$screenshot)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let data = UserDefaults.standard.data(forKey: Calibration.storageKey) ?? Data()
        guard let calibration = Calibration.decode(data), calibration.isReady else {
            return .result(value: "Mở TFT Local Coach để đánh dấu vùng vàng, cấp và cửa hàng trước.")
        }
        let advice = try ScreenshotAnalysis.recommendation(from: screenshot.data, calibration: calibration, plan: .saved())
        return .result(value: advice.text)
    }
}
