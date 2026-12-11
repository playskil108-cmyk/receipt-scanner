import SwiftUI

/// 60분 다이얼. 아이폰·워치 공용입니다.
struct DialView: View {
    /// 그릴 분 (0...60, 소수 가능)
    var minutes: Double
    var theme: AppTheme
    var clockwise: Bool = true
    var showKnob: Bool = true
    /// 숫자 라벨 간격 (5 → 0,5,10...; 15 → 0,15,30,45; 0 → 숫자 없음)
    var labelStep: Int = 5
    var interactive: Bool = true
    var onDragChanged: ((Int) -> Void)? = nil
    var onDragEnded: ((Int) -> Void)? = nil
    var onTap: (() -> Void)? = nil

    @State private var lastDragMinutes: Int?

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let hasLabels = labelStep > 0
            let sparse = labelStep >= 15     // 워치처럼 작은 화면
            let ringOuter = size * (hasLabels ? (sparse ? 0.37 : 0.40) : 0.48)
            let labelFont = size * (sparse ? 0.075 : 0.042)
            let labelOffset = size * (sparse ? 0.075 : 0.065)
            let wedgeR = ringOuter * 0.90
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

            ZStack {
                ticks(center: center, outer: ringOuter, size: size)

                Wedge(fraction: minutes / 60, clockwise: clockwise)
                    .fill(theme.accent)
                    .frame(width: wedgeR * 2, height: wedgeR * 2)
                    .position(center)

                if hasLabels {
                    ForEach(Array(stride(from: 0, to: 60, by: labelStep)), id: \.self) { m in
                        let p = point(center: center, radius: ringOuter + labelOffset, minutes: Double(m))
                        Text("\(m)")
                            .font(.system(size: labelFont, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.accent)
                            .position(p)
                    }
                }

                if showKnob {
                    let p = point(center: center, radius: wedgeR, minutes: minutes)
                    Circle()
                        .fill(theme.knob)
                        .overlay(Circle().stroke(Color.gray.opacity(0.7), lineWidth: max(1, size * 0.003)))
                        .frame(width: size * 0.065, height: size * 0.065)
                        .position(p)
                }
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(center: center), including: interactive ? .all : .subviews)
            .onTapGesture { onTap?() }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: 눈금

    private func ticks(center: CGPoint, outer: CGFloat, size: CGFloat) -> some View {
        Canvas { ctx, _ in
            for i in 0..<60 {
                let big = i % 5 == 0
                let inner = outer - size * (big ? 0.048 : 0.025)
                let a = angle(forMinutes: Double(i))
                var path = Path()
                path.move(to: CGPoint(x: center.x + inner * cos(a), y: center.y + inner * sin(a)))
                path.addLine(to: CGPoint(x: center.x + outer * cos(a), y: center.y + outer * sin(a)))
                ctx.stroke(path,
                           with: .color(big ? theme.accent : theme.faint),
                           style: StrokeStyle(lineWidth: size * (big ? 0.008 : 0.005), lineCap: .round))
            }
        }
    }

    // MARK: 계산

    /// 분 → 라디안 (12시 = 0분)
    private func angle(forMinutes m: Double) -> CGFloat {
        let deg = -90 + (clockwise ? 1.0 : -1.0) * m * 6
        return CGFloat(deg * Double.pi / 180)
    }

    private func point(center: CGPoint, radius: CGFloat, minutes m: Double) -> CGPoint {
        let a = angle(forMinutes: m)
        return CGPoint(x: center.x + radius * cos(a), y: center.y + radius * sin(a))
    }

    private func dragMinutes(at location: CGPoint, center: CGPoint) -> Int {
        let dx = location.x - center.x, dy = location.y - center.y
        var deg = Double(atan2(dy, dx)) * 180 / Double.pi + 90   // 12시 기준 시계방향 각도
        if deg < 0 { deg += 360 }
        if !clockwise { deg = 360 - deg }
        if deg >= 360 { deg -= 360 }
        var raw = Int((deg / 6).rounded())
        if raw == 60 { raw = 0 }
        // 12시를 넘어갈 때 0 ↔ 60 사이로 튀지 않게 고정
        if let last = lastDragMinutes {
            if last >= 45 && raw <= 15 { return 60 }
            if last <= 15 && raw >= 45 && last < 60 { return 0 }
        }
        return raw
    }

    private func dragGesture(center: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                let m = dragMinutes(at: value.location, center: center)
                if m != lastDragMinutes {
                    lastDragMinutes = m
                    onDragChanged?(m)
                }
            }
            .onEnded { value in
                let m = dragMinutes(at: value.location, center: center)
                lastDragMinutes = nil
                onDragEnded?(m)
            }
    }
}

/// 12시에서 시작하는 부채꼴
struct Wedge: Shape {
    var fraction: Double
    var clockwise: Bool

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let f = min(max(fraction, 0), 1)
        guard f > 0.0005 else { return p }
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        if f >= 0.9995 {
            p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            return p
        }
        let start = Angle.degrees(-90)
        let end = Angle.degrees(-90 + (clockwise ? 1 : -1) * 360 * f)
        p.move(to: c)
        // SwiftUI 좌표계(y 아래로)에서는 clockwise:false 가 화면상 시계방향입니다.
        p.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: !clockwise)
        p.closeSubpath()
        return p
    }
}
