import SwiftUI

/// 메인 타이머 화면
struct TimerScreen: View {
    @EnvironmentObject private var model: AppModel
    @Binding var showStats: Bool
    @Binding var showSettings: Bool
    @State private var showCategoryPicker = false
    @State private var confirmStop = false

    var body: some View {
        let theme = model.theme
        let running = model.running

        VStack(spacing: 0) {
            // 세션 이름
            Button {
                if running == nil { showCategoryPicker = true }
            } label: {
                if let r = running, r.isBreak {
                    HStack(spacing: 14) {
                        Image(systemName: "cup.and.saucer.fill").font(.system(size: 24))
                        Text("휴식").font(.system(size: 34, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(theme.accent)
                } else {
                    CategoryLabel(category: model.displayedCategory)
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 70)

            if let r = running, r.pomodoroIndex > 0 {
                Text(r.isBreak ? "뽀모도로 \(r.pomodoroIndex)회차 휴식" : "뽀모도로 \(r.pomodoroIndex)회차")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.accent.opacity(0.6))
                    .padding(.top, 6)
            }

            Spacer(minLength: 20)

            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                let now = context.date
                VStack(spacing: 0) {
                    DialView(
                        minutes: dialMinutes(now: now),
                        theme: theme,
                        clockwise: model.settings.timerClockwise,
                        showKnob: running == nil,
                        labelStep: 5,
                        interactive: running == nil,
                        onDragChanged: { model.dialChanged($0) },
                        onDragEnded: { model.dialReleased($0) },
                        onTap: {
                            if running != nil { confirmStop = true }
                            else if (model.dragMinutes ?? 0) == 0 { model.zeroTap() }
                        }
                    )
                    .padding(.horizontal, 8)

                    Spacer(minLength: 24)

                    Text(bigText(now: now))
                        .font(.system(size: model.settings.largeNumbers ? 96 : 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(theme.accent)
                        .opacity(running != nil && model.settings.hideTextWhileRunning ? 0 : 1)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                        .onTapGesture {
                            if running != nil { confirmStop = true }
                        }

                    Text(hintText)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(theme.accent.opacity(0.55))
                        .padding(.top, 6)
                        .opacity(running == nil && model.dragMinutes == nil ? 1 : 0)
                }
            }

            Spacer(minLength: 16)

            // 하단 버튼 (집중 중에는 숨김)
            HStack {
                Button { showStats = true } label: {
                    Image(systemName: "chart.bar.xaxis").font(.system(size: 22, weight: .semibold))
                        .frame(width: 52, height: 52)
                }
                .accessibilityLabel("통계")
                Spacer()
                if model.watchReachable {
                    Image(systemName: "applewatch").font(.system(size: 16)).opacity(0.5)
                }
                Spacer()
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape.fill").font(.system(size: 22, weight: .semibold))
                        .frame(width: 52, height: 52)
                }
                .accessibilityLabel("설정")
            }
            .foregroundStyle(theme.accent)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
            .opacity(running == nil ? 1 : 0)
            .allowsHitTesting(running == nil)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
        .sheet(isPresented: $showCategoryPicker) {
            CategoryPickerView().environmentObject(model)
        }
        .confirmationDialog("타이머를 멈출까요?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button(model.running?.isBreak == true ? "휴식 끝내기" : "멈추기", role: .destructive) { model.stop() }
            Button("계속하기", role: .cancel) {}
        } message: {
            if let r = model.running, !r.isBreak {
                Text(r.elapsed(at: Date()) >= 60 ? "지금까지 집중한 시간은 기록돼요." : "1분이 안 돼서 기록되지 않아요.")
            }
        }
    }

    private var hintText: String {
        switch model.settings.zeroStartAction {
        case .quickStart: return "돌려서 시작 · 탭하면 \(model.quickStartMinutes)분"
        case .stopwatch: return "돌려서 시작 · 탭하면 누적 타이머"
        }
    }

    private func dialMinutes(now: Date) -> Double {
        if let r = model.running { return r.dialMinutes(at: now) }
        return Double(model.dragMinutes ?? 0)
    }

    private func bigText(now: Date) -> String {
        if let r = model.running {
            return r.isStopwatch ? TimeText.clockDown(r.elapsed(at: now)) : TimeText.clock(r.remaining(at: now))
        }
        return "\(model.dragMinutes ?? 0)"
    }
}
