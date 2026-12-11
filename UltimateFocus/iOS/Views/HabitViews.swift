import SwiftUI

private let weekdayNames = ["일", "월", "화", "수", "목", "금", "토"]

/// 습관 알림 목록
struct HabitListView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editing: Habit?
    @State private var creating = false

    var body: some View {
        List {
            if model.data.habits.isEmpty {
                Text("정해진 시간에 집중을 시작하도록\n알림을 받아 보세요.")
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            ForEach($model.data.habits) { $h in
                HStack {
                    Button { editing = h } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(String(format: "%02d:%02d", h.hour, h.minute))
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text(summary(h)).font(.footnote).opacity(0.75)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Toggle("", isOn: $h.enabled).labelsHidden().tint(model.theme.accent)
                }
                .foregroundStyle(model.theme.accent)
                .listRowBackground(model.theme.accent.opacity(0.06))
            }
            .onDelete { model.data.habits.remove(atOffsets: $0) }
        }
        .themed()
        .navigationTitle("습관")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { creating = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editing) { h in HabitEditor(habit: h).environmentObject(model) }
        .sheet(isPresented: $creating) { HabitEditor(habit: nil).environmentObject(model) }
    }

    private func summary(_ h: Habit) -> String {
        let days: String
        let sorted = h.weekdays.sorted()
        if sorted.count == 7 { days = "매일" }
        else if sorted == [2, 3, 4, 5, 6] { days = "평일" }
        else if sorted == [1, 7] { days = "주말" }
        else { days = sorted.map { weekdayNames[$0 - 1] }.joined(separator: " ") }
        let cat = model.category(h.categoryID)?.name
        return [h.title.isEmpty ? nil : h.title, cat, days].compactMap { $0 }.joined(separator: " · ")
    }
}

struct HabitEditor: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var habit: Habit?

    @State private var title = ""
    @State private var time = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var weekdays: Set<Int> = Set(1...7)
    @State private var categoryID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Section("알림 문구") {
                    TextField("예: 아침 묵상 시간", text: $title)
                }
                Section("시간") {
                    DatePicker("시간", selection: $time, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                }
                Section("요일") {
                    HStack(spacing: 6) {
                        ForEach(1...7, id: \.self) { d in
                            let on = weekdays.contains(d)
                            Text(weekdayNames[d - 1])
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(on ? model.theme.accent : Color.clear))
                                .overlay(Circle().stroke(model.theme.accent, lineWidth: 1))
                                .foregroundStyle(on ? model.theme.background : model.theme.accent)
                                .onTapGesture {
                                    if on { weekdays.remove(d) } else { weekdays.insert(d) }
                                }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                Section("세션") {
                    Picker("세션", selection: $categoryID) {
                        Text("없음").tag(UUID?.none)
                        ForEach(model.data.categories) { c in
                            Text(c.name).tag(UUID?.some(c.id))
                        }
                    }
                }
            }
            .themed()
            .navigationTitle(habit == nil ? "새 습관" : "습관 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { save() }
                        .fontWeight(.bold)
                        .disabled(weekdays.isEmpty)
                }
            }
            .onAppear {
                if let h = habit {
                    title = h.title
                    time = Calendar.current.date(bySettingHour: h.hour, minute: h.minute, second: 0, of: Date()) ?? Date()
                    weekdays = Set(h.weekdays)
                    categoryID = h.categoryID
                } else {
                    categoryID = model.selectedCategory.id
                }
            }
        }
    }

    private func save() {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
        var h = habit ?? Habit(title: "", hour: 0, minute: 0, weekdays: [])
        h.title = title.trimmingCharacters(in: .whitespaces)
        h.hour = comps.hour ?? 7
        h.minute = comps.minute ?? 0
        h.weekdays = weekdays.sorted()
        h.categoryID = categoryID
        if let i = model.data.habits.firstIndex(where: { $0.id == h.id }) {
            model.data.habits[i] = h
        } else {
            model.data.habits.append(h)
        }
        NotificationService.shared.requestAuthorization()
        dismiss()
    }
}
