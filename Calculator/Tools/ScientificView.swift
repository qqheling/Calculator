import SwiftUI

// MARK: - 界面

struct ScientificView: View {
    /// 横屏版：键盘改成 4 行 9 列
    var wide = false
    /// 从竖屏带过来的算式
    var seed = ""
    /// 按 = 后回调（算式, 结果）
    var onResult: ((String, String) -> Void)?

    @AppStorage("bigMode") private var bigMode = false
    @Environment(\.appTheme) private var theme
    @AppStorage("sci.degrees") private var degrees = true
    @State private var pieces: [String] = []
    @State private var result: String?
    @State private var error: String?
    @State private var ans: Double = 0
    @State private var justEvaluated = false
    @State private var inverse = false

    private var expression: String { pieces.joined() }

    private var preview: String? {
        guard !justEvaluated, !pieces.isEmpty,
              let v = try? ScientificParser(degrees: degrees, ans: ans).evaluate(expression) else { return nil }
        return Fmt.smart(v)
    }

    var body: some View {
        VStack(spacing: 0) {
            // 显示区
            VStack(alignment: .trailing, spacing: 8) {
                Spacer(minLength: 0)
                Text(expression.isEmpty ? "0" : expression)
                    .font(.system(size: justEvaluated ? 24 : 34, weight: .regular))
                    .foregroundStyle(justEvaluated ? .secondary : .primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.4)
                    .multilineTextAlignment(.trailing)
                if let error {
                    Text(error).font(.system(size: 20)).foregroundStyle(.red)
                } else if justEvaluated, let result {
                    Text("=" + result)
                        .font(.system(size: 44, weight: .medium))
                        .lineLimit(1).minimumScaleFactor(0.3)
                        .textSelection(.enabled)
                } else if let preview {
                    Text("=" + preview)
                        .font(.system(size: 22)).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            keypad
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
        .onAppear {
            guard pieces.isEmpty, !seed.isEmpty else { return }
            pieces = seed.map { $0 == "-" ? "−" : String($0) }
        }
    }

    private var rows: [[String]] {
        if wide {
            return [
                [degrees ? "Deg" : "Rad", "2nd", "(", ")", "7", "8", "9", "÷", "⌫"],
                [inverse ? "asin" : "sin", inverse ? "acos" : "cos", inverse ? "atan" : "tan", "^", "4", "5", "6", "×", "AC"],
                ["ln", "log", "√", "x²", "1", "2", "3", "−", "%"],
                ["π", "e", "n!", "Ans", "00", "0", ".", "+", "="],
            ]
        }
        return [
            [degrees ? "Deg" : "Rad", "2nd", "(", ")", "AC"],
            [inverse ? "asin" : "sin", inverse ? "acos" : "cos", inverse ? "atan" : "tan", "^", "⌫"],
            ["ln", "log", "√", "x²", "÷"],
            ["π", "7", "8", "9", "×"],
            ["e", "4", "5", "6", "−"],
            ["n!", "1", "2", "3", "+"],
            ["%", "Ans", "0", ".", "="],
        ]
    }

    private var keypad: some View {
        VStack(spacing: 6) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { k in
                        Button {
                            press(k)
                        } label: {
                            Text(k)
                                .font(.system(size: (isDigit(k) ? 22 : 17) * (bigMode ? 1.3 : 1), weight: isDigit(k) ? .regular : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(maxWidth: .infinity, minHeight: wide ? 40 : 46)
                                .foregroundStyle(k == "=" ? theme.operatorText : (isOperator(k) ? theme.tint : Color.primary))
                                .background(background(for: k), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(SpeechText.key(k))
                    }
                }
            }
        }
    }

    private func isDigit(_ k: String) -> Bool { k == "00" || k.count == 1 && (k.first!.isNumber || k == ".") }
    private func isOperator(_ k: String) -> Bool { ["+", "−", "×", "÷", "^", "AC", "⌫"].contains(k) }

    private func background(for k: String) -> Color {
        if k == "=" { return theme.operatorKey }
        if k == "2nd" && inverse { return theme.tint.opacity(0.3) }
        if isDigit(k) { return Color(.secondarySystemBackground) }
        return Color(.tertiarySystemFill)
    }

    private func press(_ k: String) {
        KeyFeedback.tap()
        if k != "=" { Speaker.key(k) }
        error = nil
        switch k {
        case "Deg", "Rad":
            degrees.toggle()
            return
        case "2nd":
            inverse.toggle()
            return
        case "AC":
            pieces = []; result = nil; justEvaluated = false
            return
        case "⌫":
            if justEvaluated { justEvaluated = false; return }
            if !pieces.isEmpty { pieces.removeLast() }
            return
        case "=":
            evaluate()
            return
        default:
            break
        }

        let isContinuation = ["+", "−", "×", "÷", "^", "x²", "n!", "%"].contains(k)
        if justEvaluated {
            justEvaluated = false
            // 按 = 后：接运算符则接着结果算，否则重新开始
            pieces = isContinuation ? ["Ans"] : []
        }

        switch k {
        case "sin", "cos", "tan", "asin", "acos", "atan", "ln", "log", "√":
            pieces.append(k + "(")
        case "x²": pieces.append("^2")
        case "n!": pieces.append("!")
        case "Ans": pieces.append("Ans")
        default: pieces.append(k)
        }
    }

    private func evaluate() {
        guard !pieces.isEmpty else { return }
        do {
            let v = try ScientificParser(degrees: degrees, ans: ans).evaluate(expression)
            let text = Fmt.smart(v)
            // 历史里不留 Ans，换成当时的数；特别大或特别小、只能用科学计数法的结果，竖屏接不上，不记
            if !text.contains("e") {
                let last = ans < 0 ? "(\(Fmt.smart(ans)))" : Fmt.smart(ans)
                onResult?(expression.replacingOccurrences(of: "Ans", with: last).replacingOccurrences(of: "−", with: "-"), text)
            }
            ans = v
            result = text
            justEvaluated = true
            Speaker.result(text)
        } catch ScientificParser.ParseError.domain {
            error = "超出定义域或结果无效"
            Speaker.message("超出定义域或结果无效")
        } catch {
            self.error = "算式有误"
            Speaker.message("算式有误")
        }
    }
}

// MARK: - 分数

struct FractionView: View {
    private enum Op: String, CaseIterable { case add = "+", sub = "−", mul = "×", div = "÷" }

    @State private var aWhole = ""
    @State private var aNum = "1"
    @State private var aDen = "2"
    @State private var bWhole = ""
    @State private var bNum = "1"
    @State private var bDen = "3"
    @State private var op: Op = .add

    private func parse(_ w: String, _ n: String, _ d: String) -> Fraction? {
        let whole = Int(w) ?? 0
        let num = Int(n) ?? 0
        guard let den = Int(d), den != 0 else { return nil }
        // 带分数：负的整数部分时分数部分也取负，如 -1 1/2 = -3/2
        let (t, o1) = whole.multipliedReportingOverflow(by: den)
        if o1 { return nil }
        let (s, o2) = t.addingReportingOverflow(whole < 0 ? -num : num)
        if o2 { return nil }
        return Fraction.make(s, den)
    }

    var body: some View {
        Form {
            fractionSection("分数 A", whole: $aWhole, num: $aNum, den: $aDen)
            Section {
                Picker("运算", selection: $op) {
                    ForEach(Op.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            fractionSection("分数 B", whole: $bWhole, num: $bNum, den: $bDen)

            Section("结果") {
                if let a = parse(aWhole, aNum, aDen), let b = parse(bWhole, bNum, bDen) {
                    let r: Fraction? = {
                        switch op {
                        case .add: return a + b
                        case .sub: return a - b
                        case .mul: return a * b
                        case .div: return a / b
                        }
                    }()
                    if let r {
                        ResultRow(title: "\(a.text) \(op.rawValue) \(b.text)", value: r.text, emphasized: true)
                        if r.mixed != r.text { ResultRow(title: "带分数", value: r.mixed) }
                        ResultRow(title: "小数", value: Fmt.smart(r.decimal))
                    } else {
                        Text(op == .div && b.n == 0 ? "不能除以 0" : "数字太大，无法计算").foregroundStyle(.red)
                    }
                } else {
                    Text("分母不能为空或 0").foregroundStyle(.secondary)
                }
            }
        }
        .keyboardDoneButton()
    }

    private func fractionSection(_ title: String, whole: Binding<String>, num: Binding<String>, den: Binding<String>) -> some View {
        Section(title) {
            HStack(spacing: 16) {
                TextField("整数", text: whole)
                    .keyboardType(.numbersAndPunctuation)
                    .multilineTextAlignment(.center)
                    .frame(width: 70)
                    .padding(.vertical, 8)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                VStack(spacing: 6) {
                    TextField("分子", text: num)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 6)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                    Rectangle().frame(height: 1.5)
                    TextField("分母", text: den)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 6)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .font(.title3.monospacedDigit())
            .padding(.vertical, 4)
        }
    }
}
