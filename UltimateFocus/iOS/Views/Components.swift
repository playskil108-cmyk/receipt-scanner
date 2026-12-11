import SwiftUI

/// 테두리 카드
struct Card<Content: View>: View {
    @EnvironmentObject private var model: AppModel
    var padding: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(model.theme.background)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(model.theme.accent, lineWidth: 1.5)
            )
    }
}

/// 카드 안 줄 사이 구분선
struct RowDivider: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        Rectangle().fill(model.theme.faint).frame(height: 0.8).padding(.horizontal, 8)
    }
}

struct ColDivider: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        Rectangle().fill(model.theme.faint).frame(width: 0.8).padding(.vertical, 6)
    }
}

/// 섹션 제목
struct SectionTitle: View {
    @EnvironmentObject private var model: AppModel
    var title: String
    var body: some View {
        Text(title)
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(model.theme.accent)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 왼쪽 글자 + 오른쪽 스위치
struct ToggleRow: View {
    @EnvironmentObject private var model: AppModel
    var title: String
    @Binding var isOn: Bool
    var body: some View {
        HStack {
            Text(title).foregroundStyle(model.theme.accent)
            Spacer()
            Toggle("", isOn: $isOn).labelsHidden().tint(model.theme.accent)
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 64)
    }
}

/// 가운데 글자 버튼 줄
struct ButtonRow: View {
    @EnvironmentObject private var model: AppModel
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .foregroundStyle(model.theme.accent)
                .frame(maxWidth: .infinity, minHeight: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 세션 색 점 + 이름
struct CategoryLabel: View {
    @EnvironmentObject private var model: AppModel
    var category: FocusCategory
    var font: Font = .system(size: 34, weight: .bold, design: .rounded)
    var dot: CGFloat = 14

    var body: some View {
        HStack(spacing: dot * 1.4) {
            Circle().fill(Color(hex: category.colorHex)).frame(width: dot, height: dot)
            Text(category.name)
                .font(font)
                .foregroundStyle(model.theme.accent)
                .lineLimit(1)
        }
    }
}

/// 테마 배경 + 글자색을 한 번에
struct Themed: ViewModifier {
    @EnvironmentObject private var model: AppModel
    func body(content: Content) -> some View {
        content
            .foregroundStyle(model.theme.accent)
            .tint(model.theme.accent)
            .background(model.theme.background.ignoresSafeArea())
            .scrollContentBackground(.hidden)
    }
}

extension View {
    func themed() -> some View { modifier(Themed()) }
}

/// 닫기 버튼
struct CloseButton: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    var body: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(model.theme.accent)
                .padding(8)
        }
        .accessibilityLabel("닫기")
    }
}

extension Date {
    func ko(_ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = format
        return f.string(from: self)
    }
}
