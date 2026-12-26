import ActivityKit
import AppIntents
import Foundation
import SwiftUI

struct ShowTFTLiveMenu: AppIntent {
    static let title: LocalizedStringResource = "Xem menu TFT trực tiếp"
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ShowsSnippetView {
        let activity = Activity<CoachActivityAttributes>.activities.first { $0.activityState == .active }
        let card: CoachActivityAttributes.ContentState
        if let content = activity?.content, content.staleDate.map({ $0 > .now }) ?? true {
            card = content.state
        } else {
            card = .idle
        }
        return .result(value: card.text, view: CoachMenuResult(card: card).padding())
    }
}

struct CoachMenuResult: View {
    let card: CoachActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(card.summary, systemImage: "circle.grid.cross.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(card.advice).font(.headline)
            if let reason = card.explanation {
                Label(reason, systemImage: "sparkles").font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
