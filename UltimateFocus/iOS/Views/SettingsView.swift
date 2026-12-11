import CoreTransferable
import EventKit
import SwiftUI
import UniformTypeIdentifiers

enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case session = "세션"
    case theme = "테마"
    case alarm = "알림음"
    case music = "배경음악"
    case timer = "타이머"
    case habit = "습관"
    case pomodoro = "뽀모도로"
    case calendar = "캘린더"
    case stats = "통계"
    case etc = "기타"
    case watch = "애플워치"
    case data = "데이터"

    var id: String { rawValue }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var current: SettingsSection? = .session
    @State private var editingCategory: FocusCategory?
    @State private var showCategories = false
    @State private var importingMusic = false
    @State private var calendars: [EKCalendar] = []
    @State private var calendarMessage: String?
    @State private var confirmWipe = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                tabBar
                ScrollView {
                    VStack(spacing: 40) {
                        ForEach(SettingsSection.allCases) { s in
                            VStack(spacing: 14) {
                                SectionTitle(title: s.rawValue)
                                content(for: s)
                            }
                            .id(s)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .padding(.bottom, 200)
                }
                .scrollPosition(id: $current, anchor: .top)
            }
            .themed()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editingCategory) { c in
                CategoryEditor(category: c).environmentObject(model)
            }
            .sheet(isPresented: $showCategories) {
                CategoryPickerView().environmentObject(model)
            }
            .fileImporter(isPresented: $importingMusic, allowedContentTypes: [.audio]) { result in
                if case .success(let url) = result { model.importMusic(from: url) }
            }
            .alert("캘린더", isPresented: Binding(get: { calendarMessage != nil }, set: { if !$0 { calendarMessage = nil } })) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(calendarMessage ?? "")
            }
            .onAppear { calendars = CalendarService.shared.writableCalendars() }
            .onDisappear { AudioService.shared.stopPreview() }
        }
    }

    // MARK: 위쪽 탭

    private var tabBar: some View {
        HStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 26) {
                        ForEach(SettingsSection.allCases) { s in
                            Button {
                                withAnimation(.easeInOut) { current = s }
                            } label: {
                                VStack(spacing: 8) {
                                    Text(s.rawValue)
                                        .font(.system(.title3, design: .rounded).weight(.semibold))
                                        .opacity(current == s ? 1 : 0.35)
                                    Capsule()
                                        .fill(model.theme.accent)
                                        .frame(height: 4)
                                        .opacity(current == s ? 1 : 0)
                                }
                                .fixedSize()
                            }
                            .buttonStyle(.plain)
                            .id(s)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                }
                .onChange(of: current) { _, s in
                    if let s { withAnimation { proxy.scrollTo(s, anchor: .center) } }
                }
            }
            CloseButton().padding(.trailing, 8).padding(.top, 6)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(model.theme.faint).frame(height: 0.8)
        }
    }

    // MARK: 섹션 내용

    @ViewBuilder
    private func content(for s: SettingsSection) -> some View {
        switch s {
        case .session: sessionSection
        case .theme: themeSection
        case .alarm: alarmSection
        case .music: musicSection
        case .timer: timerSection
        case .habit: habitSection
        case .pomodoro: pomodoroSection
        case .calendar: calendarSection
        case .stats: statsSection
        case .etc: etcSection
        case .watch: watchSection
        case .data: dataSection
        }
    }

    private var sessionSection: some View {
        Card {
            HStack {
                CategoryLabel(category: model.selectedCategory, font: .system(.title3, design: .rounded).weight(.semibold), dot: 12)
                Spacer()
                Button { editingCategory = model.selectedCategory } label: {
                    Image(systemName: "gearshape.fill").font(.title3)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 22)
            .frame(minHeight: 72)
            RowDivider()
            ButtonRow(title: "세션 목록 · 추가") { showCategories = true }
        }
    }

    private var themeSection: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
            ForEach(AppTheme.all) { t in
                ThemeSwatch(theme: t, selected: t.id == model.settings.themeID)
                    .onTapGesture { withAnimation { model.data.settings.themeID = t.id } }
            }
        }
    }

    private var alarmSection: some View {
        Card {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)], spacing: 0) {
                ForEach(AlarmSound.all) { a in
                    let selected = model.settings.alarmSound == a.id
                    Button {
                        model.data.settings.alarmSound = a.id
                        AudioService.shared.preview(a.id)
                    } label: {
                        Text(a.title)
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(selected ? model.theme.background : model.theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 62)
                            .background(selected ? model.theme.accent : Color.clear)
                            .overlay(Rectangle().stroke(model.theme.faint, lineWidth: 0.5))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var musicSection: some View {
        let customs = model.data.customMusic.map { AmbientSound(id: "file:\($0)", title: ($0 as NSString).deletingPathExtension) }
        let all = AmbientSound.builtIn + customs
        return Card {
            ForEach(Array(all.enumerated()), id: \.element.id) { i, m in
                if i > 0 { RowDivider() }
                let selected = model.settings.ambientSound == m.id
                Button {
                    model.data.settings.ambientSound = m.id
                    if m.id != "none" { AudioService.shared.preview(m.id, volume: model.settings.ambientVolume) }
                    else { AudioService.shared.stopPreview() }
                } label: {
                    Text(m.title)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(selected ? model.theme.background : model.theme.accent)
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(selected ? model.theme.accent : Color.clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if m.id.hasPrefix("file:") {
                        Button("삭제", role: .destructive) { model.deleteMusic(String(m.id.dropFirst(5))) }
                    }
                }
            }
            RowDivider()
            HStack(spacing: 12) {
                Image(systemName: "speaker.fill").font(.footnote)
                Slider(value: $model.data.settings.ambientVolume, in: 0...1)
                Image(systemName: "speaker.wave.3.fill").font(.footnote)
            }
            .padding(.horizontal, 22)
            .frame(minHeight: 60)
            RowDivider()
            Button { importingMusic = true } label: {
                Image(systemName: "plus").font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var timerSection: some View {
        Card {
            HStack(spacing: 0) {
                styleTile(clockwise: true)
                styleTile(clockwise: false)
            }
            .frame(height: 170)
            RowDivider()
            ToggleRow(title: "실행 중 텍스트 숨기기", isOn: $model.data.settings.hideTextWhileRunning)
            RowDivider()
            pickerRow("0분 시작 동작") {
                Picker("", selection: $model.data.settings.zeroStartAction) {
                    ForEach(ZeroStartAction.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if model.settings.zeroStartAction == .quickStart {
                RowDivider()
                Stepper(value: $model.data.lastMinutes, in: 1...60) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("빠른 시작 시간  \(model.quickStartMinutes)분")
                        Text("다이얼로 시작할 때마다 그 시간으로 바뀌어요").font(.caption).opacity(0.6)
                    }
                }
                .padding(.horizontal, 22)
                .frame(minHeight: 60)
            }
            RowDivider()
            pickerRow("숫자 크기") {
                Picker("", selection: $model.data.settings.largeNumbers) {
                    Text("기본").tag(false)
                    Text("크게").tag(true)
                }
                .pickerStyle(.segmented)
            }
            RowDivider()
            pickerRow("햅틱 강도") {
                Picker("", selection: $model.data.settings.hapticLevel) {
                    ForEach(HapticLevel.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private func styleTile(clockwise: Bool) -> some View {
        let selected = model.settings.timerClockwise == clockwise
        return Button {
            model.data.settings.timerClockwise = clockwise
        } label: {
            ZStack {
                (selected ? model.theme.accent : Color.clear)
                Wedge(fraction: 0.62, clockwise: clockwise)
                    .fill(selected ? model.theme.background : model.theme.accent)
                    .padding(36)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(clockwise ? "시계 방향" : "반시계 방향")
    }

    private func pickerRow<P: View>(_ title: String, @ViewBuilder picker: () -> P) -> some View {
        HStack(spacing: 16) {
            Text(title).fixedSize()
            Spacer(minLength: 0)
            picker().frame(maxWidth: 190)
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 64)
    }

    private var habitSection: some View {
        Card {
            ToggleRow(title: "습관 알림 허용", isOn: $model.data.settings.habitNotificationsEnabled)
            RowDivider()
            NavigationLink {
                HabitListView().environmentObject(model)
            } label: {
                Text("습관 목록 (\(model.data.habits.count))")
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var pomodoroSection: some View {
        Card {
            ToggleRow(title: "뽀모도로 모드", isOn: $model.data.settings.pomodoroEnabled)
            if model.settings.pomodoroEnabled {
                RowDivider()
                stepperRow("짧은 휴식", value: $model.data.settings.pomodoroBreakMinutes, range: 1...30, unit: "분")
                RowDivider()
                stepperRow("긴 휴식", value: $model.data.settings.pomodoroLongBreakMinutes, range: 1...60, unit: "분")
                RowDivider()
                stepperRow("긴 휴식 간격", value: $model.data.settings.pomodoroLongBreakEvery, range: 2...8, unit: "회마다")
            }
        }
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String) -> some View {
        Stepper(value: value, in: range) {
            HStack {
                Text(title)
                Spacer()
                Text("\(value.wrappedValue)\(unit)").monospacedDigit().fontWeight(.semibold)
            }
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 60)
    }

    private var calendarSection: some View {
        let syncOn = Binding<Bool>(
            get: { model.settings.calendarSyncEnabled },
            set: { on in
                if on {
                    Task {
                        let ok = await CalendarService.shared.requestAccess()
                        model.data.settings.calendarSyncEnabled = ok
                        calendars = CalendarService.shared.writableCalendars()
                        if !ok { calendarMessage = "설정 앱 > 개인정보 보호 > 캘린더에서 '전체 접근'을 허용해 주세요." }
                    }
                } else {
                    model.data.settings.calendarSyncEnabled = false
                }
            }
        )
        let selectedCal = calendars.first { $0.calendarIdentifier == model.settings.calendarID }
            ?? CalendarService.shared.calendar(id: nil)

        return Card {
            ToggleRow(title: "캘린더 동기화", isOn: syncOn)
            if model.settings.calendarSyncEnabled {
                RowDivider()
                HStack {
                    Text("기본 캘린더")
                    Spacer()
                    Menu {
                        ForEach(calendars, id: \.calendarIdentifier) { c in
                            Button(c.title) { model.data.settings.calendarID = c.calendarIdentifier }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Circle().fill(Color(cgColor: selectedCal?.cgColor ?? CGColor(gray: 0.5, alpha: 1)))
                                .frame(width: 10, height: 10)
                            Text(selectedCal?.title ?? "선택")
                        }
                    }
                }
                .padding(.horizontal, 22)
                .frame(minHeight: 64)
                RowDivider()
                ButtonRow(title: "현재 세션 동기화") {
                    Task {
                        let n = await model.syncRecordsToCalendar(categoryID: model.selectedCategory.id)
                        calendarMessage = "\(n)개의 기록을 캘린더에 넣었어요."
                    }
                }
                RowDivider()
                ButtonRow(title: "모든 세션 동기화") {
                    Task {
                        let n = await model.syncRecordsToCalendar(categoryID: nil)
                        calendarMessage = "\(n)개의 기록을 캘린더에 넣었어요."
                    }
                }
            }
        }
    }

    private var statsSection: some View {
        Card {
            pickerRow("하루 시작 시간") {
                Picker("", selection: $model.data.settings.dayStartHour) {
                    ForEach(0..<24, id: \.self) { Text("\($0)시").tag($0) }
                }
                .pickerStyle(.menu)
            }
            RowDivider()
            pickerRow("한 주의 첫째 날") {
                Picker("", selection: $model.data.settings.weekStartsMonday) {
                    Text("일요일").tag(false)
                    Text("월요일").tag(true)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var etcSection: some View {
        Card {
            ToggleRow(title: "실시간 현황 (잠금화면)", isOn: $model.data.settings.liveActivityEnabled)
            RowDivider()
            ToggleRow(title: "회고 자동 팝업", isOn: $model.data.settings.reviewPopupEnabled)
            RowDivider()
            ToggleRow(title: "화면 꺼짐 방지", isOn: $model.data.settings.keepScreenOn)
            RowDivider()
            ToggleRow(title: "상태 막대 숨기기", isOn: $model.data.settings.hideStatusBar)
        }
    }

    private var watchSection: some View {
        Card {
            HStack {
                Image(systemName: "applewatch")
                Text(model.watchReachable ? "워치 앱과 연결됨" : "워치 앱이 열려 있지 않아요")
                Spacer()
                Circle().fill(model.watchReachable ? Color.green : Color.gray).frame(width: 8, height: 8)
            }
            .padding(.horizontal, 22)
            .frame(minHeight: 64)
            RowDivider()
            ButtonRow(title: "워치로 세션·테마 다시 보내기") { model.pushContext() }
        }
    }

    private var dataSection: some View {
        Card {
            ShareLink(item: RecordsCSV(text: csvText()), preview: SharePreview("얼티밋 포커스 기록.csv")) {
                Text("기록 내보내기 (CSV)")
                    .frame(maxWidth: .infinity, minHeight: 64)
            }
            RowDivider()
            Button(role: .destructive) { confirmWipe = true } label: {
                Text("모든 기록 지우기")
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, minHeight: 64)
            }
            .confirmationDialog("모든 집중 기록을 지울까요? 되돌릴 수 없어요.", isPresented: $confirmWipe, titleVisibility: .visible) {
                Button("모두 지우기", role: .destructive) { model.data.records.removeAll() }
            }
        }
    }

    private func csvText() -> String {
        var lines = ["날짜,시작,끝,세션,분,완료,평점,메모"]
        for r in model.data.records {
            let name = model.category(r.categoryID)?.name ?? "삭제된 세션"
            let note = r.note.replacingOccurrences(of: "\"", with: "\"\"")
            lines.append("\(r.start.ko("yyyy-MM-dd")),\(r.start.ko("HH:mm")),\(r.end.ko("HH:mm")),\(name),\(r.seconds / 60),\(r.completed ? "Y" : "N"),\(r.rating),\"\(note)\"")
        }
        return lines.joined(separator: "\n")
    }
}

struct RecordsCSV: Transferable {
    var text: String
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            Data(("\u{FEFF}" + csv.text).utf8)   // 엑셀에서 한글이 깨지지 않게 BOM
        }
        .suggestedFileName("ultimate-focus.csv")
    }
}

/// 테마 견본 (대각선 반반)
struct ThemeSwatch: View {
    var theme: AppTheme
    var selected: Bool

    var body: some View {
        ZStack {
            theme.background
            DiagonalHalf().fill(theme.accent)
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(selected ? Color.blue.opacity(0.7) : Color.clear, lineWidth: 2.5)
        )
        .contentShape(Rectangle())
    }
}

struct DiagonalHalf: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
