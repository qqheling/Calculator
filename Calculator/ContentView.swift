import SwiftUI
import UIKit

private enum Key: Hashable {
    case digit(Int), point, clear, backspace, op(Character), equals

    var isOperator: Bool {
        switch self {
        case .digit, .point: return false
        default: return true
        }
    }
}

struct ContentView: View {
    @StateObject private var engine = CalculatorEngine()
    @AppStorage("theme") private var themeID = Theme.mistBlue.id
    @AppStorage("haptics") private var haptics = true
    @AppStorage("decimals") private var decimals = 8
    @AppStorage("glass") private var glass = true
    @AppStorage("historyExpanded") private var historyExpanded = true
    @State private var showSettings = false

    private var theme: Theme { Theme.named(themeID) }

    var body: some View {
        GeometryReader { geo in
            // geo 在安全区内：上面让出状态栏/灵动岛，下面让出 Home 条
            let insets = geo.safeAreaInsets
            let fullH = geo.size.height + insets.top + insets.bottom
            let keypadH = fullH * 0.56

            VStack(spacing: 0) {
                display
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(glass ? Color.clear : theme.displayBackground)

                if glass {
                    keypad(width: geo.size.width, height: keypadH - insets.bottom, bottomExtension: 0)
                        .frame(height: keypadH - insets.bottom)
                } else {
                    // 平铺风格：键盘一直铺到屏幕底边
                    keypad(width: geo.size.width, height: keypadH, bottomExtension: insets.bottom)
                        .frame(height: keypadH)
                        .padding(.bottom, -insets.bottom)
                }
            }
        }
        .background(backdrop.ignoresSafeArea())
        .preferredColorScheme(theme.isDarkDisplay ? .dark : .light)
        .onAppear { engine.decimalPlaces = decimals }
        .onChange(of: decimals) { engine.decimalPlaces = $0 }
        .sheet(isPresented: $showSettings) {
            SettingsView(engine: engine, themeID: $themeID, haptics: $haptics,
                         decimals: $decimals, glass: $glass)
        }
    }

    // MARK: - 背景

    @ViewBuilder
    private var backdrop: some View {
        if glass {
            // 玻璃需要身后有色彩变化才看得出折射，用几团柔和的主题色光斑
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                ZStack {
                    theme.displayBackground
                    Circle().fill(theme.operatorKey)
                        .frame(width: w * 1.1).blur(radius: 90).opacity(0.75)
                        .offset(x: -w * 0.35, y: h * 0.22)
                    Circle().fill(theme.digitKey)
                        .frame(width: w * 0.9).blur(radius: 100).opacity(0.3)
                        .offset(x: w * 0.4, y: h * 0.38)
                    Circle().fill(theme.operatorKey)
                        .frame(width: w * 0.75).blur(radius: 90).opacity(0.4)
                        .offset(x: w * 0.35, y: -h * 0.28)
                }
                .frame(width: w, height: h)
            }
        } else {
            theme.displayBackground
        }
    }

    // MARK: - 显示区（历史 + 当前算式）

    private var display: some View {
        VStack(spacing: 0) {
            // 顶栏：设置按钮放在状态栏下面，留足点击区域
            HStack {
                roundButton(systemName: "gearshape", size: 20) { showSettings = true }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            GeometryReader { box in
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .trailing, spacing: 10) {
                            Spacer(minLength: 0)
                            ForEach(visibleHistory) { item in
                                historyRow(item)
                            }
                            currentLine
                            Color.clear.frame(height: 1).id("bottom")
                        }
                        .frame(maxWidth: .infinity, minHeight: box.size.height, alignment: .bottomTrailing)
                        .padding(.horizontal, 22)
                    }
                    .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
                    .onChange(of: engine.history.count) { _ in scrollToBottom(proxy) }
                    .onChange(of: engine.expression) { _ in scrollToBottom(proxy) }
                    .onChange(of: historyExpanded) { _ in scrollToBottom(proxy) }
                }
            }

            HStack {
                roundButton(systemName: "chevron.down", size: 16, rotation: historyExpanded ? 0 : 180) {
                    withAnimation(.easeInOut(duration: 0.2)) { historyExpanded.toggle() }
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private func roundButton(systemName: String, size: CGFloat, rotation: Double = 0,
                             action: @escaping () -> Void) -> some View {
        Button {
            feedback()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .medium))
                .rotationEffect(.degrees(rotation))
                .foregroundStyle(glass ? theme.displayText : theme.secondaryText)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .modifier(GlassIfEnabled(enabled: glass, tint: nil, shape: Circle()))
    }

    private var visibleHistory: [HistoryItem] {
        historyExpanded ? engine.history : Array(engine.history.suffix(1))
    }

    private func historyRow(_ item: HistoryItem) -> some View {
        Text(item.line)
            .font(.system(size: 30, weight: .regular))
            .foregroundStyle(theme.displayText)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .contentShape(Rectangle())
            .onTapGesture {
                engine.use(item)
                feedback()
            }
            .contextMenu {
                Button {
                    UIPasteboard.general.string = item.result
                } label: { Label("复制结果", systemImage: "doc.on.doc") }
                Button {
                    UIPasteboard.general.string = item.line
                } label: { Label("复制整条算式", systemImage: "text.alignright") }
                Button(role: .destructive) {
                    withAnimation { engine.delete(item) }
                } label: { Label("删除这条", systemImage: "trash") }
            }
    }

    @ViewBuilder
    private var currentLine: some View {
        // 刚按过 = 时结果已在历史最后一行，当前行留空
        if !engine.justEvaluated || engine.errorMessage != nil {
            VStack(alignment: .trailing, spacing: 2) {
                Text(engine.expression.isEmpty ? "0" : engine.expression)
                    .font(.system(size: 38, weight: .medium))
                    .foregroundStyle(theme.displayText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                if let error = engine.errorMessage {
                    Text(error)
                        .font(.system(size: 20))
                        .foregroundStyle(Color(hex: 0xE5484D))
                } else if let preview = engine.preview {
                    Text("=" + preview)
                        .font(.system(size: 22))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo("bottom", anchor: .bottom) }
    }

    // MARK: - 键盘

    /// bottomExtension：平铺风格下最后一排向下延伸进 Home 条区域的高度
    @ViewBuilder
    private func keypad(width: CGFloat, height: CGFloat, bottomExtension: CGFloat) -> some View {
        let gap: CGFloat = glass ? 8 : 1
        let pad: CGFloat = glass ? 10 : 0
        let colW = (width - pad * 2 - gap * 3) / 4
        let rowH = (height - bottomExtension - pad * 2 - gap * 4) / 5

        let grid = keyGrid(colW: colW, rowH: rowH, gap: gap, ext: bottomExtension)
            .padding(pad)
            .background(glass ? Color.clear : theme.divider)

        if glass {
            if #available(iOS 26, *) {
                GlassEffectContainer(spacing: gap) { grid }
            } else {
                grid
            }
        } else {
            grid
        }
    }

    private func keyGrid(colW: CGFloat, rowH: CGFloat, gap: CGFloat, ext: CGFloat) -> some View {
        let wide = colW * 2 + gap
        let tall = rowH * 2 + gap + ext

        return VStack(spacing: gap) {
            HStack(spacing: gap) {
                key(.clear, colW, rowH)
                key(.op("÷"), colW, rowH)
                key(.op("×"), colW, rowH)
                key(.backspace, colW, rowH)
            }
            HStack(spacing: gap) {
                key(.digit(7), colW, rowH); key(.digit(8), colW, rowH); key(.digit(9), colW, rowH)
                key(.op("-"), colW, rowH)
            }
            HStack(spacing: gap) {
                key(.digit(4), colW, rowH); key(.digit(5), colW, rowH); key(.digit(6), colW, rowH)
                key(.op("+"), colW, rowH)
            }
            HStack(spacing: gap) {
                VStack(spacing: gap) {
                    HStack(spacing: gap) {
                        key(.digit(1), colW, rowH); key(.digit(2), colW, rowH); key(.digit(3), colW, rowH)
                    }
                    HStack(spacing: gap) {
                        key(.digit(0), wide, rowH + ext, ext: ext)
                        key(.point, colW, rowH + ext, ext: ext)
                    }
                }
                key(.equals, colW, tall, ext: ext)
            }
        }
    }

    @ViewBuilder
    private func key(_ k: Key, _ w: CGFloat, _ h: CGFloat, ext: CGFloat = 0) -> some View {
        let button = Button {
            press(k)
        } label: {
            label(for: k)
                .foregroundStyle(glass ? theme.displayText : (k.isOperator ? theme.operatorText : theme.digitText))
                .padding(.bottom, ext)
                .frame(width: w, height: h)
                .background(glass ? Color.clear : (k.isOperator ? theme.operatorKey : theme.digitKey))
                .contentShape(Rectangle())
        }
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            // 长按退格：清空当前算式
            if k == .backspace {
                engine.clear()
                feedback(.medium)
            }
        })

        if glass {
            let tint = k.isOperator ? theme.operatorKey.opacity(0.6) : theme.digitKey.opacity(0.12)
            button
                .buttonStyle(.plain)
                .modifier(GlassIfEnabled(enabled: true, tint: tint,
                                         shape: RoundedRectangle(cornerRadius: min(w, h) * 0.3, style: .continuous)))
        } else {
            button.buttonStyle(FlatPressStyle())
        }
    }

    @ViewBuilder
    private func label(for k: Key) -> some View {
        switch k {
        case .digit(let d): Text("\(d)").font(.system(size: 36))
        case .point: Text(".").font(.system(size: 36))
        case .clear: Text("c").font(.system(size: 36))
        case .backspace: Image(systemName: "arrow.left").font(.system(size: 26, weight: .regular))
        case .op(let op): Text(op == "-" ? "−" : String(op)).font(.system(size: 38, weight: .light))
        case .equals: Text("=").font(.system(size: 38, weight: .light))
        }
    }

    private func press(_ k: Key) {
        feedback()
        switch k {
        case .digit(let d): engine.inputDigit(d)
        case .point: engine.inputDecimalPoint()
        case .clear: engine.clear()
        case .backspace: engine.backspace()
        case .op(let op): engine.inputOperator(op)
        case .equals: engine.equals()
        }
    }

    private func feedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard haptics else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

/// iOS 26+ 用系统的 Liquid Glass（按下时有弹性高光）；更早的系统退回毛玻璃
private struct GlassIfEnabled<S: Shape>: ViewModifier {
    let enabled: Bool
    let tint: Color?
    let shape: S

    func body(content: Content) -> some View {
        if enabled {
            if #available(iOS 26, *) {
                content.glassEffect(glass, in: shape)
            } else {
                content
                    .background(tint ?? .clear, in: shape)
                    .background(.ultraThinMaterial, in: shape)
            }
        } else {
            content
        }
    }

    @available(iOS 26, *)
    private var glass: Glass {
        var g = Glass.regular.interactive()
        if let tint { g = g.tint(tint) }
        return g
    }
}

/// 平铺风格：按下时盖一层半透明，松开淡出
private struct FlatPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(Color.black.opacity(configuration.isPressed ? 0.15 : 0))
            .animation(.easeOut(duration: configuration.isPressed ? 0 : 0.25), value: configuration.isPressed)
    }
}

#Preview {
    ContentView()
}
