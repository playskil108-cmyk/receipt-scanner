import ActivityKit
import Foundation

/// 잠금화면 / 다이내믹 아일랜드 실시간 현황
@MainActor
final class LiveActivityService {
    static let shared = LiveActivityService()
    private var current: Activity<FocusActivityAttributes>?

    func show(running: RunningState, category: FocusCategory?, theme: AppTheme) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = FocusActivityAttributes.ContentState(
            categoryName: running.isBreak ? "휴식" : (category?.name ?? "집중"),
            colorHex: category?.colorHex ?? theme.accentHex,
            start: running.start,
            end: running.end,
            isBreak: running.isBreak
        )
        // 끝나는 시각 + 여유 1분 뒤에는 오래된 정보로 표시
        let stale = running.end?.addingTimeInterval(60)
        let content = ActivityContent(state: state, staleDate: stale)

        if let current, current.activityState == .active {
            Task { await current.update(content) }
            return
        }
        endAll()
        let attrs = FocusActivityAttributes(themeAccentHex: theme.accentHex, themeBackgroundHex: theme.backgroundHex)
        current = try? Activity.request(attributes: attrs, content: content, pushType: nil)
    }

    func endAll() {
        current = nil
        for a in Activity<FocusActivityAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
