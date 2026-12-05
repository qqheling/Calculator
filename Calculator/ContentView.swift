import SwiftUI
import UIKit

private enum Key: Hashable {
    case digit(Int), point, clear, sign, percent, op(Operation), equals

    var title: String {
        switch self {
        case .digit(let d): return "\(d)"
        case .point: return "."
        case .clear: return "AC"
        case .sign: return "+/−"
        case .percent: return "%"
        case .op(.add): return "+"
        case .op(.subtract): return "−"
        case .op(.multiply): return "×"
        case .op(.divide): return "÷"
        case .equals: return "="
        }
    }

    var isFunction: Bool {
        switch self {
        case .clear, .sign, .percent: return true
        default: return false
        }
    }

    var isOperator: Bool {
        switch self {
        case .op, .equals: return true
        default: return false
        }
    }
}

private let rows: [[Key]] = [
    [.clear, .sign, .percent, .op(.divide)],
    [.digit(7), .digit(8), .digit(9), .op(.multiply)],
    [.digit(4), .digit(5), .digit(6), .op(.subtract)],
    [.digit(1), .digit(2), .digit(3), .op(.add)],
    [.digit(0), .point, .equals],
]

private enum Palette {
    static let function = Color(white: 0.65)
    static let digit = Color(white: 0.2)
    static let accent = Color(red: 1.0, green: 0.62, blue: 0.04)
}

struct ContentView: View {
    @StateObject private var engine = CalculatorEngine()
    private let spacing: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            let side = (geo.size.width - spacing * 5) / 4

            VStack(spacing: spacing) {
                Spacer(minLength: 0)

                Text(engine.display)
                    .font(.system(size: 88, weight: .light))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, spacing + 6)
                    .contentShape(Rectangle())
                    // 在数字上左右滑动删除最后一位
                    .gesture(
                        DragGesture(minimumDistance: 20).onEnded { v in
                            if abs(v.translation.width) > abs(v.translation.height) {
                                engine.backspace()
                                tap()
                            }
                        }
                    )
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = engine.display.replacingOccurrences(of: ",", with: "")
                        } label: {
                            Label("拷贝", systemImage: "doc.on.doc")
                        }
                    }

                ForEach(rows.indices, id: \.self) { r in
                    HStack(spacing: spacing) {
                        ForEach(rows[r], id: \.self) { key in
                            button(for: key, side: side)
                        }
                    }
                }
            }
            .padding(.horizontal, spacing)
            .padding(.bottom, spacing)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color.black.ignoresSafeArea())
    }

    @ViewBuilder
    private func button(for key: Key, side: CGFloat) -> some View {
        let isActive: Bool = {
            if case .op(let op) = key { return engine.activeOperation == op }
            return false
        }()
        let wide = key == .digit(0)
        let title = key == .clear ? engine.clearLabel : key.title

        Button {
            press(key)
        } label: {
            Text(title)
                .font(.system(size: key.isFunction ? 32 : 40, weight: key.isOperator ? .medium : .regular))
                .padding(.leading, wide ? side * 0.38 : 0)
                .frame(width: wide ? side * 2 + spacing : side, height: side, alignment: wide ? .leading : .center)
                .foregroundStyle(foreground(key, active: isActive))
                .background(background(key, active: isActive))
                .clipShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }

    private func foreground(_ key: Key, active: Bool) -> Color {
        if active { return Palette.accent }
        return key.isFunction ? .black : .white
    }

    private func background(_ key: Key, active: Bool) -> Color {
        if active { return .white }
        if key.isOperator { return Palette.accent }
        if key.isFunction { return Palette.function }
        return Palette.digit
    }

    private func press(_ key: Key) {
        tap()
        switch key {
        case .digit(let d): engine.inputDigit(d)
        case .point: engine.inputDecimalPoint()
        case .clear: engine.clear()
        case .sign: engine.toggleSign()
        case .percent: engine.percent()
        case .op(let op): engine.setOperation(op)
        case .equals: engine.equals()
        }
    }

    private func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

/// 按下时变亮，模拟实体按键反馈
private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? 0.25 : 0)
            .animation(.easeOut(duration: configuration.isPressed ? 0 : 0.35), value: configuration.isPressed)
    }
}

#Preview {
    ContentView()
}
