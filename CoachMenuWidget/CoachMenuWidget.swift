import ActivityKit
import SwiftUI
import WidgetKit

@main
struct CoachMenuWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CoachActivityAttributes.self) { context in
            CoachMenuCard(context: context)
                .padding(14)
                .activityBackgroundTint(Color(red: 0.10, green: 0.13, blue: 0.21))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    CoachMenuCard(context: context)
                        .padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: "circle.grid.cross.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("TFT Local Coach")
            } compactTrailing: {
                Text(context.isStale ? "Chờ" : "TFT")
                    .font(.caption2.weight(.semibold))
            } minimal: {
                Image(systemName: "circle.grid.cross.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("TFT Local Coach")
            }
        }
    }
}

private struct CoachMenuCard: View {
    let context: ActivityViewContext<CoachActivityAttributes>

    var body: some View {
        let card = context.isStale ? CoachActivityAttributes.ContentState.waiting : context.state
        VStack(alignment: .leading, spacing: 5) {
            Label(card.summary, systemImage: "circle.grid.cross.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.yellow)
            Text(card.advice)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(3)
            if let explanation = card.explanation {
                Label(explanation, systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
