import ActivityKit
import SwiftUI
import WidgetKit

@main
struct FocusWidgetBundle: WidgetBundle {
    var body: some Widget {
        FocusLiveActivity()
    }
}

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            LockScreenView(context: context)
                .activityBackgroundTint(Color(hex: context.attributes.themeBackgroundHex))
                .activitySystemActionForegroundColor(Color(hex: context.attributes.themeAccentHex))
        } dynamicIsland: { context in
            let dot = Color(hex: context.state.colorHex)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Circle().fill(dot).frame(width: 10, height: 10)
                        Text(context.state.categoryName).font(.headline).lineLimit(1)
                    }
                    .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TimeLabel(state: context.state)
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressBar(state: context.state, tint: dot)
                        .padding(.horizontal, 6)
                }
            } compactLeading: {
                Circle().fill(dot).frame(width: 12, height: 12)
            } compactTrailing: {
                TimeLabel(state: context.state)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .frame(maxWidth: 52)
            } minimal: {
                Circle().fill(dot).frame(width: 12, height: 12)
            }
        }
    }
}

private struct LockScreenView: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        let accent = Color(hex: context.attributes.themeAccentHex)
        HStack(spacing: 16) {
            PieView(state: context.state, accent: accent)
                .frame(width: 54, height: 54)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle().fill(Color(hex: context.state.colorHex)).frame(width: 9, height: 9)
                    Text(context.state.categoryName).font(.headline)
                }
                Text(context.state.isBreak ? "휴식 중" : (context.state.end == nil ? "누적 집중 중" : "집중 중"))
                    .font(.caption)
                    .opacity(0.7)
            }
            Spacer()
            TimeLabel(state: context.state)
                .font(.system(size: 36, weight: .bold, design: .rounded))
        }
        .foregroundStyle(accent)
        .padding(18)
    }
}

/// 남은 시간 (또는 누적 시간) — 시스템이 알아서 1초마다 갱신
private struct TimeLabel: View {
    let state: FocusActivityAttributes.ContentState
    var body: some View {
        if let end = state.end {
            Text(timerInterval: state.start...max(end, state.start.addingTimeInterval(1)), countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        } else {
            Text(state.start, style: .timer)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct ProgressBar: View {
    let state: FocusActivityAttributes.ContentState
    let tint: Color
    var body: some View {
        if let end = state.end {
            ProgressView(timerInterval: state.start...max(end, state.start.addingTimeInterval(1)), countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(tint)
        }
    }
}

/// 잠금화면 작은 원형 진행 표시
private struct PieView: View {
    let state: FocusActivityAttributes.ContentState
    let accent: Color
    var body: some View {
        ZStack {
            Circle().stroke(accent.opacity(0.25), lineWidth: 5)
            if let end = state.end {
                ProgressView(timerInterval: state.start...max(end, state.start.addingTimeInterval(1)), countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(accent)
            } else {
                Image(systemName: "infinity").font(.title3.weight(.bold))
            }
        }
    }
}
