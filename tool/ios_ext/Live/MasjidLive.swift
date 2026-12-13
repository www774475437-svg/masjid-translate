import ActivityKit
import SwiftUI
import WidgetKit

/// نفس التعريف الموجود في التطبيق (masjid_live)، والاسم نفسه هو الذي يربطهما.
struct MasjidLiveAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var text: String
    var rtl: Bool
  }
  var title: String
}

@main
struct MasjidLiveBundle: WidgetBundle {
  var body: some Widget {
    MasjidLiveActivity()
  }
}

private let blue = Color(red: 0.31, green: 0.55, blue: 1.0)

/// الترجمة الحالية بخط كبير على شاشة القفل، وفي الجزيرة الديناميكية.
struct MasjidLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: MasjidLiveAttributes.self) { ctx in
      let align: HorizontalAlignment = ctx.state.rtl ? .trailing : .leading
      VStack(alignment: align, spacing: 6) {
        HStack(spacing: 6) {
          Circle().fill(Color.red).frame(width: 8, height: 8)
          Text(ctx.attributes.title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.white.opacity(0.7))
            .lineLimit(1)
          Spacer(minLength: 0)
          Image(systemName: "waveform").foregroundColor(blue)
        }
        Text(ctx.state.text.isEmpty ? "…" : ctx.state.text)
          .font(.system(size: 24, weight: .bold))
          .foregroundColor(.white)
          .lineLimit(3)
          .minimumScaleFactor(0.55)
          .multilineTextAlignment(ctx.state.rtl ? .trailing : .leading)
          .frame(maxWidth: .infinity, alignment: ctx.state.rtl ? .trailing : .leading)
      }
      .environment(\.layoutDirection, ctx.state.rtl ? .rightToLeft : .leftToRight)
      .padding(.horizontal, 16)
      .padding(.vertical, 14)
      .activityBackgroundTint(Color(red: 0.05, green: 0.10, blue: 0.20).opacity(0.88))
      .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { ctx in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: "waveform").foregroundColor(blue)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Circle().fill(Color.red).frame(width: 8, height: 8)
        }
        DynamicIslandExpandedRegion(.bottom) {
          Text(ctx.state.text.isEmpty ? "…" : ctx.state.text)
            .font(.system(size: 19, weight: .semibold))
            .lineLimit(3)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(ctx.state.rtl ? .trailing : .leading)
            .frame(maxWidth: .infinity, alignment: ctx.state.rtl ? .trailing : .leading)
            .environment(\.layoutDirection, ctx.state.rtl ? .rightToLeft : .leftToRight)
        }
      } compactLeading: {
        Image(systemName: "waveform").foregroundColor(blue)
      } compactTrailing: {
        Circle().fill(Color.red).frame(width: 8, height: 8)
      } minimal: {
        Image(systemName: "waveform").foregroundColor(blue)
      }
    }
  }
}
