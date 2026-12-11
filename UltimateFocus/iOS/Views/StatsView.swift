import Charts
import SwiftUI

/// 통계 (추세 · 회고 · 차트)
struct StatsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showAll = false
    @State private var chartDays = 14
    @State private var editing: ReviewTarget?

    private var category: FocusCategory { model.displayedCategory }

    private var records: [FocusRecord] {
        showAll ? model.data.records : model.data.records.filter { $0.categoryID == category.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    header
                    trendSection
                    reviewSection
                    chartSection
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .themed()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { CloseButton() }
            }
            .navigationDestination(for: String.self) { _ in
                HistoryView(categoryID: showAll ? nil : category.id)
            }
            .sheet(item: $editing) { t in
                ReviewSheet(recordID: t.id, isNew: false).environmentObject(model)
            }
        }
    }

    // MARK: 머리글

    private var header: some View {
        Group {
            if showAll {
                Text("종합")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(model.theme.accent)
            } else {
                CategoryLabel(category: category)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: 추세

    private var trendSection: some View {
        let t = model.stats.trend(records)
        return VStack(spacing: 12) {
            HStack {
                SectionTitle(title: "추세")
                Spacer()
                Button {
                    withAnimation { showAll.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Text(showAll ? category.name : "종합")
                        Image(systemName: "arrow.left.arrow.right")
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .fixedSize()
                }
            }
            Card {
                HStack(spacing: 0) {
                    trendCell("오늘", t.today)
                    ColDivider()
                    trendCell("이번 주", t.week)
                    ColDivider()
                    trendCell("이번 달", t.month)
                }
                RowDivider()
                HStack(spacing: 0) {
                    trendCell("최근 7일", t.last7)
                    ColDivider()
                    trendCell("최근 28일", t.last28)
                }
            }
        }
    }

    private func trendCell(_ title: String, _ seconds: Int) -> some View {
        VStack(spacing: 16) {
            Text(title).font(.system(.subheadline, design: .rounded))
            Text(TimeText.hoursMinutes(seconds))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(model.theme.accent)
        .frame(maxWidth: .infinity, minHeight: 120)
    }

    // MARK: 회고

    private var reviewSection: some View {
        let recent = Array(records.prefix(3))
        return VStack(spacing: 12) {
            NavigationLink(value: "history") {
                HStack(spacing: 14) {
                    Text("회고").font(.system(.headline, design: .rounded).weight(.bold))
                    Image(systemName: "arrow.right").font(.subheadline.weight(.semibold))
                    Spacer()
                }
                .foregroundStyle(model.theme.accent)
            }
            Card {
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { i in
                        if i > 0 { ColDivider() }
                        if i < recent.count {
                            recentCell(recent[i])
                        } else {
                            Text("-").font(.title2.weight(.bold))
                                .foregroundStyle(model.theme.faint)
                                .frame(maxWidth: .infinity, minHeight: 120)
                        }
                    }
                }
            }
        }
    }

    private func recentCell(_ r: FocusRecord) -> some View {
        Button { editing = ReviewTarget(id: r.id) } label: {
            VStack(spacing: 14) {
                Text(r.start.ko("M월 d일")).font(.system(.subheadline, design: .rounded))
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(Int((Double(r.seconds) / 60).rounded()))")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("분").font(.system(.footnote, design: .rounded).weight(.semibold))
                }
                Text(r.start.ko("HH:mm")).font(.system(.subheadline, design: .rounded)).monospacedDigit()
            }
            .foregroundStyle(model.theme.accent)
            .frame(maxWidth: .infinity, minHeight: 120)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 차트

    private var chartSection: some View {
        let bars = model.stats.daily(records, days: chartDays)
        let total = bars.reduce(0) { $0 + $1.seconds }
        let count = bars.reduce(0) { $0 + $1.count }
        let accent = model.theme.accent

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle(title: "차트")
                Spacer()
                Picker("기간", selection: $chartDays) {
                    Text("7일").tag(7)
                    Text("14일").tag(14)
                    Text("30일").tag(30)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }

            Chart(bars) { b in
                BarMark(
                    x: .value("날짜", b.day, unit: .day),
                    y: .value("분", b.minutes)
                )
                .foregroundStyle(accent)
                .cornerRadius(2)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: chartDays > 14 ? 5 : (chartDays > 7 ? 2 : 1))) { v in
                    AxisValueLabel {
                        if let d = v.as(Date.self) { Text(d.ko("d")).foregroundStyle(accent) }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { v in
                    AxisGridLine().foregroundStyle(accent.opacity(0.35))
                    AxisValueLabel {
                        if let m = v.as(Double.self) { Text("\(Int(m))").foregroundStyle(accent) }
                    }
                }
            }
            .chartYAxisLabel("분", position: .topLeading)
            .frame(height: 240)

            if let last = bars.last {
                Text(last.day.ko("yyyy년 M월"))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text("집중 횟수")
                    Text("\(count)회").fontWeight(.semibold)
                }
                VStack(spacing: 4) {
                    Text("합계")
                    Text(TimeText.minutesLabel(total)).fontWeight(.semibold)
                }
            }
            .font(.system(.body, design: .rounded))
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
        .foregroundStyle(accent)
    }
}

/// 전체 기록 목록
struct HistoryView: View {
    @EnvironmentObject private var model: AppModel
    var categoryID: UUID?
    @State private var editing: ReviewTarget?

    private var records: [FocusRecord] {
        guard let categoryID else { return model.data.records }
        return model.data.records.filter { $0.categoryID == categoryID }
    }

    struct DayGroup: Identifiable {
        var day: Date
        var items: [FocusRecord]
        var id: Date { day }
    }

    private var grouped: [DayGroup] {
        let stats = model.stats
        let dict = Dictionary(grouping: records) { stats.dayKey($0.start) }
        return dict.keys.sorted(by: >).map { key in
            DayGroup(day: key, items: (dict[key] ?? []).sorted { $0.start > $1.start })
        }
    }

    var body: some View {
        List {
            if records.isEmpty {
                Text("아직 기록이 없어요.\n타이머를 돌려 첫 집중을 기록해 보세요.")
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            ForEach(grouped) { group in
                Section {
                    ForEach(group.items) { r in
                        Button { editing = ReviewTarget(id: r.id) } label: { row(r) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { idx in
                        model.deleteRecords(ids: Set(idx.map { group.items[$0].id }))
                    }
                } header: {
                    HStack {
                        Text(group.day.ko("M월 d일 (E)"))
                        Spacer()
                        Text(TimeText.minutesLabel(group.items.reduce(0) { $0 + $1.seconds }))
                    }
                    .foregroundStyle(model.theme.accent)
                }
                .listRowBackground(model.theme.accent.opacity(0.06))
            }
        }
        .themed()
        .navigationTitle("회고")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { t in
            ReviewSheet(recordID: t.id, isNew: false).environmentObject(model)
        }
    }

    private func row(_ r: FocusRecord) -> some View {
        let cat = model.category(r.categoryID)
        return HStack(alignment: .top, spacing: 12) {
            Circle().fill(Color(hex: cat?.colorHex ?? "#999999")).frame(width: 10, height: 10).padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(cat?.name ?? "삭제된 세션").fontWeight(.semibold)
                    Spacer()
                    Text(TimeText.minutesLabel(r.seconds)).fontWeight(.bold).monospacedDigit()
                }
                HStack(spacing: 6) {
                    Text("\(r.start.ko("HH:mm")) – \(r.end.ko("HH:mm"))").monospacedDigit()
                    if !r.completed && r.plannedSeconds > 0 {
                        Text("· 중간에 멈춤")
                    }
                    if r.rating > 0 { Text("· " + ReviewSheet.moods[r.rating - 1]) }
                }
                .font(.footnote)
                .opacity(0.75)
                if !r.note.isEmpty {
                    Text(r.note).font(.callout).lineLimit(2).opacity(0.9)
                }
            }
        }
        .foregroundStyle(model.theme.accent)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// 회고 작성/수정
struct ReviewSheet: View {
    static let moods = ["😣", "😕", "🙂", "😊", "🤩"]

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var recordID: UUID
    var isNew: Bool

    @State private var note = ""
    @State private var rating = 0
    @State private var loaded = false
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            if let r = model.record(recordID) {
                ScrollView {
                    VStack(spacing: 22) {
                        VStack(spacing: 8) {
                            if let c = model.category(r.categoryID) {
                                CategoryLabel(category: c, font: .system(size: 24, weight: .bold, design: .rounded), dot: 10)
                            }
                            Text(isNew ? "\(TimeText.minutesLabel(r.seconds)) 집중했어요. 수고했어요!" :
                                    "\(r.start.ko("M월 d일 HH:mm")) · \(TimeText.minutesLabel(r.seconds))")
                                .font(.system(.body, design: .rounded))
                        }
                        .padding(.top, 8)

                        VStack(spacing: 10) {
                            Text("집중은 어땠나요?").font(.system(.subheadline, design: .rounded).weight(.semibold))
                            HStack(spacing: 14) {
                                ForEach(1...5, id: \.self) { i in
                                    Button { rating = (rating == i ? 0 : i) } label: {
                                        Text(Self.moods[i - 1])
                                            .font(.system(size: 34))
                                            .opacity(rating == 0 || rating == i ? 1 : 0.3)
                                            .scaleEffect(rating == i ? 1.15 : 1)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("메모").font(.system(.subheadline, design: .rounded).weight(.semibold))
                            TextEditor(text: $note)
                                .frame(minHeight: 120)
                                .padding(8)
                                .scrollContentBackground(.hidden)
                                .background(model.theme.accent.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(model.theme.faint))
                        }

                        if !isNew {
                            Button("기록 삭제", role: .destructive) { confirmDelete = true }
                                .padding(.top, 8)
                        }
                    }
                    .padding(24)
                }
                .themed()
                .navigationTitle("회고")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(isNew ? "건너뛰기" : "취소") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("저장") {
                            var u = r
                            u.note = note
                            u.rating = rating
                            model.updateRecord(u)
                            dismiss()
                        }
                        .fontWeight(.bold)
                    }
                }
                .onAppear {
                    if !loaded { note = r.note; rating = r.rating; loaded = true }
                }
                .confirmationDialog("이 기록을 삭제할까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("삭제", role: .destructive) {
                        model.deleteRecords(ids: [r.id])
                        dismiss()
                    }
                }
            } else {
                Text("기록을 찾을 수 없어요").themed()
            }
        }
    }
}
