import SwiftUI

/// 세션 고르기
struct CategoryPickerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var editing: FocusCategory?
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(model.data.categories) { c in
                    HStack {
                        Button {
                            model.select(c.id)
                            dismiss()
                        } label: {
                            HStack(spacing: 14) {
                                Circle().fill(Color(hex: c.colorHex)).frame(width: 14, height: 14)
                                Text(c.name).font(.system(.title3, design: .rounded).weight(.semibold))
                                Spacer()
                                if c.id == model.selectedCategory.id {
                                    Image(systemName: "checkmark").fontWeight(.bold)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button { editing = c } label: {
                            Image(systemName: "gearshape.fill").padding(.leading, 12)
                        }
                        .buttonStyle(.plain)
                    }
                    .foregroundStyle(model.theme.accent)
                    .padding(.vertical, 6)
                    .listRowBackground(model.theme.accent.opacity(0.06))
                }
                .onMove { from, to in model.data.categories.move(fromOffsets: from, toOffset: to) }

                Button { creating = true } label: {
                    Label("새 세션", systemImage: "plus")
                        .foregroundStyle(model.theme.accent)
                }
                .listRowBackground(model.theme.accent.opacity(0.06))
            }
            .themed()
            .navigationTitle("세션")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) { CloseButton() }
            }
            .sheet(item: $editing) { c in
                CategoryEditor(category: c).environmentObject(model)
            }
            .sheet(isPresented: $creating) {
                CategoryEditor(category: nil).environmentObject(model)
            }
        }
    }
}

/// 세션 만들기/고치기
struct CategoryEditor: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var category: FocusCategory?

    @State private var name = ""
    @State private var colorHex = FocusCategory.palette[0]
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("이름") {
                    TextField("예: 묵상, 공부, 독서", text: $name)
                }
                Section("색") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                        ForEach(FocusCategory.palette, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 36, height: 36)
                                .overlay(Circle().stroke(model.theme.accent, lineWidth: colorHex == hex ? 3 : 0).padding(-4))
                                .onTapGesture { colorHex = hex }
                        }
                    }
                    .padding(.vertical, 8)
                }
                if let category, model.data.categories.count > 1 {
                    Section {
                        Button("세션 삭제", role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text("세션을 지워도 지금까지의 기록은 남아요.")
                    }
                    .confirmationDialog("‘\(category.name)’ 세션을 삭제할까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("삭제", role: .destructive) {
                            model.deleteCategory(category.id)
                            dismiss()
                        }
                    }
                }
            }
            .themed()
            .navigationTitle(category == nil ? "새 세션" : "세션 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        let trimmed = name.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        if var c = category {
                            c.name = trimmed
                            c.colorHex = colorHex
                            model.updateCategory(c)
                        } else {
                            model.addCategory(name: trimmed, colorHex: colorHex)
                        }
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let category {
                    name = category.name
                    colorHex = category.colorHex
                } else {
                    let used = Set(model.data.categories.map(\.colorHex))
                    colorHex = FocusCategory.palette.first { !used.contains($0) } ?? FocusCategory.palette[0]
                }
            }
        }
    }
}
