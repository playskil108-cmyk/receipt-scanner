import SwiftUI

@main
struct UltimateFocusWatchApp: App {
    @StateObject private var model = WatchModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WatchTimerView()
                .environmentObject(model)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { model.tick() }
                }
        }
    }
}

struct WatchTimerView: View {
    @EnvironmentObject private var model: WatchModel
    @State private var confirmStop = false
    @State private var showToday = false

    var body: some View {
        let theme = model.theme
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                let now = ctx.date
                VStack(spacing: 4) {
                    ZStack {
                        DialView(
                            minutes: dialMinutes(now),
                            theme: theme,
                            clockwise: model.clockwise,
                            showKnob: model.running == nil,
                            labelStep: 15,
                            interactive: model.running == nil,
                            onDragChanged: { model.crownMinutes = Double($0) },
                            onDragEnded: { model.crownMinutes = Double($0) },
                            onTap: { if model.running != nil { confirmStop = true } }
                        )
                        if let banner = model.finishedBanner {
                            Text(banner)
                                .font(.system(.footnote, design: .rounded).weight(.semibold))
                                .multilineTextAlignment(.center)
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 10).fill(theme.background.opacity(0.92)))
                                .foregroundStyle(theme.accent)
                                .transition(.opacity)
                        }
                    }
                    .focusable(model.running == nil)
                    .digitalCrownRotation($model.crownMinutes, from: 0, through: 60, by: 1,
                                          sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)

                    HStack {
                        Text(timeText(now))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Button {
                            if model.running == nil { model.start() } else { confirmStop = true }
                        } label: {
                            Image(systemName: model.running == nil ? "play.fill" : "stop.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(theme.background)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(theme.accent))
                        }
                        .buttonStyle(.plain)
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 6)
                }
            }
            .background(theme.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if model.running == nil {
                        NavigationLink {
                            WatchCategoryList()
                        } label: {
                            titleLabel
                        }
                    } else {
                        titleLabel
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showToday = true } label: {
                        Image(systemName: "chart.bar.fill")
                    }
                }
            }
            .sheet(isPresented: $showToday) { WatchTodayView().environmentObject(model) }
            .confirmationDialog("타이머를 멈출까요?", isPresented: $confirmStop, titleVisibility: .visible) {
                Button("멈추기", role: .destructive) { model.stop() }
                Button("계속", role: .cancel) {}
            }
            .animation(.easeInOut, value: model.finishedBanner)
        }
        .tint(theme.accent)
    }

    private var titleLabel: some View {
        HStack(spacing: 5) {
            if let r = model.running, r.isBreak {
                Image(systemName: "cup.and.saucer.fill").font(.caption2)
                Text("휴식").font(.system(.footnote, design: .rounded).weight(.bold))
            } else {
                Circle().fill(Color(hex: model.displayedCategory.colorHex)).frame(width: 7, height: 7)
                Text(model.displayedCategory.name)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(model.theme.accent)
    }

    private func dialMinutes(_ now: Date) -> Double {
        if let r = model.running { return r.dialMinutes(at: now) }
        return model.crownMinutes.rounded()
    }

    private func timeText(_ now: Date) -> String {
        if let r = model.running {
            return r.isStopwatch ? TimeText.clockDown(r.elapsed(at: now)) : TimeText.clock(r.remaining(at: now))
        }
        let m = Int(model.crownMinutes.rounded())
        return m == 0 ? "누적" : "\(m)분"
    }
}

struct WatchCategoryList: View {
    @EnvironmentObject private var model: WatchModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(model.categories) { c in
            Button {
                model.selectedCategoryID = c.id
                dismiss()
            } label: {
                HStack {
                    Circle().fill(Color(hex: c.colorHex)).frame(width: 10, height: 10)
                    Text(c.name)
                    Spacer()
                    if c.id == model.selectedCategory.id { Image(systemName: "checkmark") }
                }
            }
        }
        .navigationTitle("세션")
    }
}

struct WatchTodayView: View {
    @EnvironmentObject private var model: WatchModel

    var body: some View {
        let theme = model.theme
        ScrollView {
            VStack(spacing: 10) {
                Text("오늘").font(.headline)
                Text(TimeText.hoursMinutes(model.todaySeconds(for: nil)))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                ForEach(model.categories) { c in
                    HStack {
                        Circle().fill(Color(hex: c.colorHex)).frame(width: 8, height: 8)
                        Text(c.name).lineLimit(1)
                        Spacer()
                        Text(TimeText.minutesLabel(model.todaySeconds(for: c.id))).monospacedDigit()
                    }
                    .font(.footnote)
                }
                if !model.phoneReachable {
                    Text("아이폰과 연결되면 기록이 자동으로 옮겨져요.")
                        .font(.caption2)
                        .opacity(0.6)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
            }
            .foregroundStyle(theme.accent)
            .padding(.horizontal, 4)
        }
        .background(theme.background.ignoresSafeArea())
    }
}
