import SwiftUI
import UIKit

private enum Key: Hashable {
    case digit(Int), point, clear, backspace, op(Character), equals
}

struct ContentView: View {
    @StateObject private var engine = CalculatorEngine()
    @AppStorage("theme") private var themeID = Theme.mistBlue.id
    @AppStorage("haptics") private var haptics = true
    @AppStorage("decimals") private var decimals = 8
    @AppStorage("historyExpanded") private var historyExpanded = true
    @State private var showSettings = false

    private var theme: Theme { Theme.named(themeID) }
    private let line: CGFloat = 1   // 按键之间的分隔线

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let fullH = geo.size.height
            let keypadH = fullH * 0.56
            let rowH = (keypadH - insets.bottom - line * 4) / 5
            let colW = (geo.size.width - line * 3) / 4

            VStack(spacing: 0) {
                display(topInset: insets.top)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(theme.displayBackground)

                keypad(colW: colW, rowH: rowH, bottomInset: insets.bottom)
                    .frame(height: keypadH)
            }
            .frame(width: geo.size.width, height: fullH)
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
        .background(theme.displayBackground.ignoresSafeArea())
        .preferredColorScheme(theme.isDarkDisplay ? .dark : .light)
        .onAppear { engine.decimalPlaces = decimals }
        .onChange(of: decimals) { engine.decimalPlaces = $0 }
        .sheet(isPresented: $showSettings) {
            SettingsView(engine: engine, themeID: $themeID, haptics: $haptics, decimals: $decimals)
        }
    }

    // MARK: - 显示区（历史 + 当前算式）

    private func display(topInset: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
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
            .padding(.top, topInset + 8)
            .padding(.bottom, 24)

            // 左上角设置
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(theme.secondaryText)
                    .frame(width: 48, height: 48)
            }
            .padding(.top, topInset + 4)
            .padding(.leading, 6)

            // 左下角收起 / 展开历史
            VStack {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { historyExpanded.toggle() }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 18, weight: .regular))
                        .rotationEffect(.degrees(historyExpanded ? 0 : 180))
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 48, height: 40)
                }
                .padding(.leading, 6)
                .padding(.bottom, 6)
            }
        }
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
        if let error = engine.errorMessage {
            Text(error)
                .font(.system(size: 30))
                .foregroundStyle(theme.secondaryText)
        } else if !engine.expression.isEmpty || engine.history.isEmpty {
            VStack(alignment: .trailing, spacing: 2) {
                Text(engine.expression.isEmpty ? "0" : engine.expression)
                    .font(.system(size: 38, weight: .medium))
                    .foregroundStyle(theme.displayText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                if let preview = engine.preview {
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

    private func keypad(colW: CGFloat, rowH: CGFloat, bottomInset: CGFloat) -> some View {
        let wide = colW * 2 + line
        let tall = rowH * 2 + line + bottomInset

        return VStack(spacing: line) {
            HStack(spacing: line) {
                key(.clear, colW, rowH)
                key(.op("÷"), colW, rowH)
                key(.op("×"), colW, rowH)
                key(.backspace, colW, rowH)
            }
            HStack(spacing: line) {
                key(.digit(7), colW, rowH); key(.digit(8), colW, rowH); key(.digit(9), colW, rowH)
                key(.op("-"), colW, rowH)
            }
            HStack(spacing: line) {
                key(.digit(4), colW, rowH); key(.digit(5), colW, rowH); key(.digit(6), colW, rowH)
                key(.op("+"), colW, rowH)
            }
            HStack(spacing: line) {
                VStack(spacing: line) {
                    HStack(spacing: line) {
                        key(.digit(1), colW, rowH); key(.digit(2), colW, rowH); key(.digit(3), colW, rowH)
                    }
                    HStack(spacing: line) {
                        key(.digit(0), wide, rowH + bottomInset, bottomInset: bottomInset)
                        key(.point, colW, rowH + bottomInset, bottomInset: bottomInset)
                    }
                }
                key(.equals, colW, tall, bottomInset: bottomInset)
            }
        }
        .background(theme.divider)
    }

    private func key(_ k: Key, _ w: CGFloat, _ h: CGFloat, bottomInset: CGFloat = 0) -> some View {
        let isOperator: Bool = {
            switch k {
            case .digit, .point: return false
            default: return true
            }
        }()

        return Button {
            press(k)
        } label: {
            label(for: k)
                .foregroundStyle(isOperator ? theme.operatorText : theme.digitText)
                .padding(.bottom, bottomInset)
                .frame(width: w, height: h)
                .background(isOperator ? theme.operatorKey : theme.digitKey)
        }
        .buttonStyle(KeyPressStyle())
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            // 长按退格：清空当前算式
            if k == .backspace {
                engine.clear()
                feedback(.medium)
            }
        })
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

/// 按下时盖一层半透明，松开淡出
private struct KeyPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(Color.black.opacity(configuration.isPressed ? 0.15 : 0))
            .animation(.easeOut(duration: configuration.isPressed ? 0 : 0.25), value: configuration.isPressed)
    }
}

#Preview {
    ContentView()
}
