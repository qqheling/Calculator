import SwiftUI

// MARK: - 表达式求值（递归下降）

/// 支持 + − × ÷ ^ ( ) ! %、sin cos tan asin acos atan ln log √、π e、隐式乘法（如 2π、3(4+5)）
struct ScientificParser {
    enum Token: Equatable {
        case number(Double)
        case op(Character)          // + - × ÷ ^
        case lparen, rparen
        case fn(String)
        case postfix(Character)     // ! %
    }

    enum ParseError: Error { case syntax, domain }

    static let functions = ["asin", "acos", "atan", "sin", "cos", "tan", "ln", "log", "√"]

    var degrees: Bool
    var ans: Double = 0

    func evaluate(_ expr: String) throws -> Double {
        var tokens = try tokenize(expr)
        // 自动补齐右括号（函数 token 自带一个左括号）
        let open = tokens.filter { t in
            if case .fn = t { return true }
            return t == .lparen
        }.count
        let close = tokens.filter { $0 == .rparen }.count
        if open > close { tokens += Array(repeating: .rparen, count: open - close) }
        var p = Parser(tokens: tokens, degrees: degrees)
        let v = try p.expression()
        guard p.index == tokens.count else { throw ParseError.syntax }
        guard v.isFinite else { throw ParseError.domain }
        return v
    }

    func tokenize(_ s: String) throws -> [Token] {
        var out: [Token] = []
        let chars = Array(s)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isNumber || c == "." {
                var j = i
                while j < chars.count, chars[j].isNumber || chars[j] == "." { j += 1 }
                guard let v = Double(String(chars[i..<j])) else { throw ParseError.syntax }
                out.append(.number(v))
                i = j
                continue
            }
            switch c {
            case "+", "-", "−", "×", "*", "÷", "/", "^":
                let map: [Character: Character] = ["−": "-", "*": "×", "/": "÷"]
                out.append(.op(map[c] ?? c))
            case "(": out.append(.lparen)
            case ")": out.append(.rparen)
            case "!", "%": out.append(.postfix(c))
            case "π": out.append(.number(.pi))
            case "e": out.append(.number(M_E))
            default:
                let rest = String(chars[i...])
                if rest.hasPrefix("Ans") {
                    out.append(.number(ans))
                    i += 3
                    continue
                }
                guard let name = Self.functions.first(where: { rest.hasPrefix($0) }) else { throw ParseError.syntax }
                i += name.count
                // 函数名后面的 ( 一并吃掉
                if i < chars.count, chars[i] == "(" { i += 1 }
                out.append(.fn(name))
                continue
            }
            i += 1
        }
        return out
    }

    private struct Parser {
        let tokens: [Token]
        let degrees: Bool
        var index = 0

        var peek: Token? { index < tokens.count ? tokens[index] : nil }

        mutating func next() -> Token? {
            defer { index += 1 }
            return peek
        }

        mutating func expression() throws -> Double {
            var v = try term()
            while case .op(let o)? = peek, o == "+" || o == "-" {
                index += 1
                let r = try term()
                v = o == "+" ? v + r : v - r
            }
            return v
        }

        mutating func term() throws -> Double {
            var v = try unary()
            while true {
                if case .op(let o)? = peek, o == "×" || o == "÷" {
                    index += 1
                    let r = try unary()
                    if o == "÷" && r == 0 { throw ParseError.domain }
                    v = o == "×" ? v * r : v / r
                } else if startsPrimary(peek) {
                    v *= try unary()          // 隐式乘法
                } else {
                    return v
                }
            }
        }

        func startsPrimary(_ t: Token?) -> Bool {
            switch t {
            case .number?, .lparen?, .fn?: return true
            default: return false
            }
        }

        mutating func unary() throws -> Double {
            if case .op("-")? = peek { index += 1; return -(try unary()) }
            if case .op("+")? = peek { index += 1; return try unary() }
            return try power()
        }

        mutating func power() throws -> Double {
            let base = try postfix()
            if case .op("^")? = peek {
                index += 1
                let exp = try unary()        // 右结合
                return pow(base, exp)
            }
            return base
        }

        mutating func postfix() throws -> Double {
            var v = try primary()
            while case .postfix(let p)? = peek {
                index += 1
                if p == "%" {
                    v /= 100
                } else {
                    guard v >= 0, v <= 170, v == v.rounded() else { throw ParseError.domain }
                    v = tgamma(v + 1)
                }
            }
            return v
        }

        mutating func primary() throws -> Double {
            switch next() {
            case .number(let v)?:
                return v
            case .lparen?:
                let v = try expression()
                guard case .rparen? = next() else { throw ParseError.syntax }
                return v
            case .fn(let name)?:
                let x = try expression()
                guard case .rparen? = next() else { throw ParseError.syntax }
                return try apply(name, x)
            default:
                throw ParseError.syntax
            }
        }

        func apply(_ name: String, _ x: Double) throws -> Double {
            let toRad = degrees ? Double.pi / 180 : 1
            switch name {
            case "sin": return clean(sin(x * toRad))
            case "cos": return clean(cos(x * toRad))
            case "tan":
                let c = cos(x * toRad)
                guard abs(c) > 1e-12 else { throw ParseError.domain }
                return clean(tan(x * toRad))
            case "asin", "acos":
                guard (-1...1).contains(x) else { throw ParseError.domain }
                return (name == "asin" ? asin(x) : acos(x)) / toRad
            case "atan": return atan(x) / toRad
            case "ln":
                guard x > 0 else { throw ParseError.domain }
                return log(x)
            case "log":
                guard x > 0 else { throw ParseError.domain }
                return log10(x)
            case "√":
                guard x >= 0 else { throw ParseError.domain }
                return x.squareRoot()
            default: throw ParseError.syntax
            }
        }

        /// 去掉 sin(180°) 这类浮点残差
        func clean(_ v: Double) -> Double { abs(v) < 1e-12 ? 0 : v }
    }
}

// MARK: - 界面

struct ScientificView: View {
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
    }

    private var rows: [[String]] {
        [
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
                                .font(.system(size: isDigit(k) ? 22 : 17, weight: isDigit(k) ? .regular : .medium))
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .foregroundStyle(k == "=" ? Color.white : (isOperator(k) ? Color.accentColor : Color.primary))
                                .background(background(for: k), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func isDigit(_ k: String) -> Bool { k.count == 1 && (k.first!.isNumber || k == ".") }
    private func isOperator(_ k: String) -> Bool { ["+", "−", "×", "÷", "^", "AC", "⌫"].contains(k) }

    private func background(for k: String) -> Color {
        if k == "=" { return .accentColor }
        if k == "2nd" && inverse { return Color.accentColor.opacity(0.3) }
        if isDigit(k) { return Color(.secondarySystemBackground) }
        return Color(.tertiarySystemFill)
    }

    private func press(_ k: String) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
            ans = v
            result = Fmt.smart(v)
            justEvaluated = true
        } catch ScientificParser.ParseError.domain {
            error = "超出定义域或结果无效"
        } catch {
            self.error = "算式有误"
        }
    }
}

// MARK: - 分数

struct Fraction: Equatable {
    var n: Int
    var d: Int

    /// 约分并把负号放到分子上；溢出或分母为 0 返回 nil
    static func make(_ n: Int, _ d: Int) -> Fraction? {
        guard d != 0 else { return nil }
        let g = gcd(abs(n), abs(d))
        var nn = n / max(g, 1), dd = d / max(g, 1)
        if dd < 0 { nn = -nn; dd = -dd }
        return Fraction(n: nn, d: dd)
    }

    static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }

    private static func mul(_ a: Int, _ b: Int) -> Int? {
        let (r, o) = a.multipliedReportingOverflow(by: b); return o ? nil : r
    }
    private static func add(_ a: Int, _ b: Int) -> Int? {
        let (r, o) = a.addingReportingOverflow(b); return o ? nil : r
    }

    static func + (a: Fraction, b: Fraction) -> Fraction? {
        guard let x = mul(a.n, b.d), let y = mul(b.n, a.d), let s = add(x, y), let d = mul(a.d, b.d) else { return nil }
        return make(s, d)
    }
    static func - (a: Fraction, b: Fraction) -> Fraction? { a + Fraction(n: -b.n, d: b.d) }
    static func * (a: Fraction, b: Fraction) -> Fraction? {
        guard let n = mul(a.n, b.n), let d = mul(a.d, b.d) else { return nil }
        return make(n, d)
    }
    static func / (a: Fraction, b: Fraction) -> Fraction? {
        guard b.n != 0 else { return nil }
        return a * Fraction(n: b.d, d: b.n)
    }

    var text: String { d == 1 ? "\(n)" : "\(n)/\(d)" }

    var mixed: String {
        guard abs(n) >= d, d != 1 else { return text }
        let whole = n / d
        let rest = abs(n % d)
        return rest == 0 ? "\(whole)" : "\(whole) \(rest)/\(d)"
    }

    var decimal: Double { Double(n) / Double(d) }
}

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
