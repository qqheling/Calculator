import SwiftUI
import UIKit
import AudioToolbox

private enum Key: Hashable {
    case digit(Int), point, clear, backspace, op(Character), equals
    case openParen, closeParen, percent, history

    var isOperator: Bool {
        switch self {
        case .digit, .point: return false
        default: return true
        }
    }
}

struct ContentView: View {
    @ObservedObject var engine: CalculatorEngine
    @Binding var tab: AppTab
    var openSettings: () -> Void
    @AppStorage("haptics") private var haptics = true
    @AppStorage("decimals") private var decimals = 8
    @AppStorage("glass") private var glass = true
    @AppStorage("historyExpanded") private var historyExpanded = true
    @State private var showHistory = false
    @State private var noteTarget: HistoryItem?
    @State private var noteText = ""
    @State private var ledgerDraft: LedgerEntry?
    @AppStorage("bigMode") private var bigMode = false

    @Environment(\.appTheme) private var theme

    var body: some View {
        GeometryReader { geo in
            // geo 在安全区内：上面让出状态栏/灵动岛，下面让出 Home 条
            let insets = geo.safeAreaInsets
            let fullH = geo.size.height + insets.top + insets.bottom
            let landscape = geo.size.width > geo.size.height

            if landscape && geo.size.height < 500 {
                // 手机横屏：科学计算器
                VStack(spacing: 0) {
                    TopBar(tab: $tab, openSettings: openSettings)
                    ScientificView(wide: true, seed: engine.expression) { expr, result in
                        engine.record(expression: expr, result: result)
                    }
                    .environment(\.colorScheme, theme.isDarkDisplay ? .dark : .light)
                }
            } else if landscape {
                // iPad 横屏：左边历史，右边键盘
                let keypadW = min(geo.size.width * 0.5, 620)
                HStack(spacing: 0) {
                    display.frame(maxWidth: .infinity, maxHeight: .infinity)
                    keypad(width: keypadW, height: geo.size.height, bottomExtension: 0)
                        .frame(width: keypadW, height: geo.size.height)
                }
            } else {
                portrait(geo.size.width, keypadH: fullH * (bigMode ? 0.62 : 0.56), bottomInset: insets.bottom)
            }
        }
        .ignoresSafeArea(.keyboard)      // 弹出键盘时不压缩页面，避免被误判成横屏
        .background(AppBackdrop(theme: theme, glass: glass).ignoresSafeArea())
        .onAppear {
            engine.decimalPlaces = decimals
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "debug.history") { showHistory = true }   // 截图用
            #endif
        }
        .onChange(of: decimals) { engine.decimalPlaces = $0 }
        .sheet(isPresented: $showHistory) {
            HistoryListView(engine: engine)
                .environment(\.appTheme, theme)
                .bigTextIfNeeded(bigMode)
        }
        .sheet(item: $ledgerDraft) { LedgerEditor(entry: $0) }
        .alert("备注", isPresented: Binding(get: { noteTarget != nil }, set: { if !$0 { noteTarget = nil } })) {
            TextField("例如：2 月电费", text: $noteText)
            Button("保存") { if let t = noteTarget { engine.setNote(noteText, for: t) } }
            Button("取消", role: .cancel) {}
        } message: {
            Text(noteTarget?.line ?? "")
        }
    }

    @ViewBuilder
    private func portrait(_ width: CGFloat, keypadH: CGFloat, bottomInset: CGFloat) -> some View {
        VStack(spacing: 0) {
            display
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(glass || theme.photo != nil ? Color.clear : theme.displayBackground)

            if glass {
                keypad(width: width, height: keypadH - bottomInset, bottomExtension: 0)
                    .frame(height: keypadH - bottomInset)
            } else {
                // 平铺风格：键盘一直铺到屏幕底边
                keypad(width: width, height: keypadH, bottomExtension: bottomInset)
                    .frame(height: keypadH)
                    .padding(.bottom, -bottomInset)
            }
        }
    }

    // MARK: - 显示区（历史 + 当前算式）

    private var display: some View {
        VStack(spacing: 0) {
            // 顶栏：设置按钮放在状态栏下面，留足点击区域
            TopBar(tab: $tab, openSettings: openSettings)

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
                    .onChange(of: visibleHistory.count) { _ in scrollToBottom(proxy) }
                    .onChange(of: engine.expression) { _ in scrollToBottom(proxy) }
                    .onChange(of: historyExpanded) { _ in scrollToBottom(proxy) }
                }
            }

            HStack {
                roundButton(systemName: "chevron.down", size: 16, rotation: historyExpanded && !screenWiped ? 0 : 180) {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if screenWiped {
                            // 清屏后点展开：把之前的历史找回来
                            engine.restoreScreen()
                            historyExpanded = true
                        } else {
                            historyExpanded.toggle()
                        }
                    }
                }
                .accessibilityLabel(historyExpanded && !screenWiped ? "收起历史" : "展开历史")
                Spacer()
                roundButton(systemName: "eraser", size: 17) {
                    withAnimation(.easeInOut(duration: 0.2)) { engine.clearScreen() }
                }
                .accessibilityLabel("清屏")
                .accessibilityHint("清空屏幕，历史记录不会删除")
                .padding(.trailing, 6)
                roundButton(systemName: "doc.on.clipboard", size: 16) { paste() }
                    .accessibilityLabel("粘贴算式")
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
        historyExpanded ? engine.screenHistory : Array(engine.screenHistory.suffix(1))
    }

    /// 清过屏，屏幕上没有历史，但历史记录里还有
    private var screenWiped: Bool { engine.screenHistory.isEmpty && !engine.history.isEmpty }

    private func historyRow(_ item: HistoryItem) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            if let note = item.note {
                Text(note)
                    .font(.system(size: bigMode ? 18 : 13))
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
            }
            Text(item.line)
                .font(.system(size: bigMode ? 38 : 30, weight: .regular))
                .foregroundStyle(theme.displayText)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
        }
            .contentShape(Rectangle())
            .onTapGesture {
                engine.use(item)
                feedback()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((item.note.map { $0 + "，" } ?? "") + SpeechText.expression(item.expression) + SpeechText.result(item.result))
            .accessibilityHint("轻点两下使用这个结果")
            .accessibilityAddTraits(.isButton)
            .contextMenu {
                Button {
                    UIPasteboard.general.string = item.result
                } label: { Label("复制结果", systemImage: "doc.on.doc") }
                Button {
                    UIPasteboard.general.string = item.line
                } label: { Label("复制整条算式", systemImage: "text.alignright") }
                Button {
                    engine.edit(item)
                } label: { Label("编辑算式", systemImage: "pencil") }
                Button {
                    noteText = item.note ?? ""
                    noteTarget = item
                } label: { Label(item.note == nil ? "添加备注" : "修改备注", systemImage: "note.text") }
                if let draft = LedgerEntry(from: item) {
                    Button { ledgerDraft = draft } label: { Label("记一笔", systemImage: "book.closed") }
                }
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
                    .font(.system(size: bigMode ? 54 : 38, weight: .medium))
                    .foregroundStyle(theme.displayText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                if let error = engine.errorMessage {
                    Text(error)
                        .font(.system(size: bigMode ? 26 : 20))
                        .foregroundStyle(Color(hex: 0xE5484D))
                } else if let preview = engine.preview {
                    Text("=" + preview)
                        .font(.system(size: bigMode ? 32 : 22))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
            .contentShape(Rectangle())
            .contextMenu {
                Button { paste() } label: { Label("粘贴算式", systemImage: "doc.on.clipboard") }
                if !engine.expression.isEmpty {
                    Button {
                        UIPasteboard.general.string = engine.expression
                    } label: { Label("复制算式", systemImage: "doc.on.doc") }
                    Button(role: .destructive) { engine.clear() } label: { Label("清空", systemImage: "trash") }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("当前算式")
            .accessibilityValue(currentSpoken)
        }
    }

    private var currentSpoken: String {
        let expr = engine.expression.isEmpty ? "0" : SpeechText.expression(engine.expression)
        if let e = engine.errorMessage { return expr + "，" + e }
        return expr + (engine.preview.map { "，" + SpeechText.result($0) } ?? "")
    }

    private func paste() {
        engine.paste(UIPasteboard.general.string ?? "")
        if let e = engine.errorMessage { Speaker.message(e) }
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
        // 5 排主键 + 1 排矮一些的功能键（括号、百分号、历史）
        let rowH = (height - bottomExtension - pad * 2 - gap * 5) / 5.6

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

        let funcH = rowH * 0.6

        return VStack(spacing: gap) {
            HStack(spacing: gap) {
                key(.openParen, colW, funcH)
                key(.closeParen, colW, funcH)
                key(.percent, colW, funcH)
                key(.history, colW, funcH)
            }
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
        .accessibilityLabel(spoken(k))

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
        case .digit(let d): Text("\(d)").font(keyFont(36))
        case .point: Text(".").font(keyFont(36))
        case .clear: Text("c").font(keyFont(36))
        case .backspace: Image(systemName: "arrow.left").font(keyFont(26))
        case .op(let op): Text(op == "-" ? "−" : String(op)).font(keyFont(38, .light))
        case .equals: Text("=").font(keyFont(38, .light))
        case .openParen: Text("(").font(keyFont(26, .light))
        case .closeParen: Text(")").font(keyFont(26, .light))
        case .percent: Text("%").font(keyFont(26, .light))
        case .history: Image(systemName: "clock.arrow.circlepath").font(keyFont(20))
        }
    }

    /// 长辈模式：按键字更大更粗
    private func keyFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: bigMode ? size * 1.3 : size, weight: bigMode ? .semibold : weight)
    }

    /// 按键的读法（旁白和朗读按键共用）
    private func spoken(_ k: Key) -> String {
        switch k {
        case .digit(let d): return "\(d)"
        case .point: return SpeechText.key(".")
        case .clear: return "清空"
        case .backspace: return "退格"
        case .op(let op): return SpeechText.key(String(op))
        case .equals: return "等于"
        case .openParen: return "左括号"
        case .closeParen: return "右括号"
        case .percent: return "百分号"
        case .history: return "历史记录"
        }
    }

    private func press(_ k: Key) {
        feedback()
        if k != .equals { Speaker.key(spoken(k)) }
        switch k {
        case .digit(let d): engine.inputDigit(d)
        case .point: engine.inputDecimalPoint()
        case .clear: engine.clear()
        case .backspace: engine.backspace()
        case .op(let op): engine.inputOperator(op)
        case .equals:
            let before = engine.history.last?.id
            engine.equals()
            if let e = engine.errorMessage {
                Speaker.message(e)
            } else if let last = engine.history.last, last.id != before {
                Speaker.result(last.result)
            }
        case .openParen: engine.inputParenthesis(open: true)
        case .closeParen: engine.inputParenthesis(open: false)
        case .percent: engine.inputPercent()
        case .history: showHistory = true
        }
    }

    private func feedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        KeyFeedback.tap(style)
    }
}

/// 按键反馈：震动 + 按键音，按设置开关
enum KeyFeedback {
    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let d = UserDefaults.standard
        if d.object(forKey: "haptics") == nil || d.bool(forKey: "haptics") {
            UIImpactFeedbackGenerator(style: style).impactOccurred()
        }
        if d.bool(forKey: "keySound") {
            AudioServicesPlaySystemSound(1104)   // 系统键盘「咔嗒」声，静音模式下不响
        }
    }
}

/// iOS 26+ 用系统的 Liquid Glass（按下时有弹性高光）；更早的系统退回毛玻璃
struct GlassIfEnabled<S: Shape>: ViewModifier {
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
    RootView()
}
