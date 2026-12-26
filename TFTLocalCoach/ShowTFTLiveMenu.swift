import ActivityKit
import AppIntents
import Foundation

struct ShowTFTLiveMenu: AppIntent {
    static let title: LocalizedStringResource = "Xem menu TFT trực tiếp"
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let activity = Activity<CoachActivityAttributes>.activities.first { $0.activityState == .active }
        guard let content = activity?.content,
              content.staleDate.map({ $0 > .now }) ?? true else {
            return .result(value: "Chưa có gợi ý trực tiếp. Mở TFT Local Coach để bật cập nhật.")
        }
        return .result(value: content.state.text)
    }
}
