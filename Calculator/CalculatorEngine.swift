import Foundation

/// 一条历史记录，如 "6000÷22" = "272.72727273"
struct HistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var expression: String
    var result: String

    var line: String { "\(expression)=\(result)" }
}

/// 算式型计算器：输入整条算式，按 = 后写入历史；先乘除后加减。
final class CalculatorEngine: ObservableObject {
    static let operators: Set<Character> = ["+", "-", "×", "÷"]
    private static let maxDigitsPerNumber = 15
    private static let maxExpressionLength = 120
    private static let historyKey = "history.v1"
    private static let historyLimit = 300

    @Published private(set) var expression = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var history: [HistoryItem] = []

    /// 小数位数（结果四舍五入），由设置页控制
    var decimalPlaces = 8 {
        didSet { objectWillChange.send() }
    }

    /// 刚按过 =：结果显示在历史最后一行，当前行留空
    @Published private(set) var justEvaluated = false
    /// 上一次 = 的结果，按 = 后直接按运算符时接着算
    private var lastResult: String?

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.historyKey),
           let saved = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            history = saved
        }
    }

    /// 输入过程中的实时结果预览（算式里有运算符时才显示）
    var preview: String? {
        guard errorMessage == nil,
              expression.dropFirst().contains(where: { Self.operators.contains($0) }),
              let last = expression.last, !Self.operators.contains(last),
              case .success(let v) = Self.evaluate(expression) else { return nil }
        return format(v)
    }

    // MARK: - 按键

    func inputDigit(_ d: Int) {
        startFreshIfNeeded()
        let number = currentNumber
        let digits = number.filter(\.isNumber).count
        guard digits < Self.maxDigitsPerNumber, expression.count < Self.maxExpressionLength else { return }
        if number == "0" || number == "-0" {
            expression.removeLast()          // 去掉无意义的前导 0
        }
        expression.append(Character("\(d)"))
    }

    func inputDecimalPoint() {
        startFreshIfNeeded()
        let number = currentNumber
        guard !number.contains("."), expression.count < Self.maxExpressionLength else { return }
        if number.isEmpty || number == "-" { expression += "0" }
        expression += "."
    }

    func inputOperator(_ op: Character) {
        if errorMessage != nil { errorMessage = nil }
        if justEvaluated {
            // 按 = 后直接按运算符：接着上一个结果算
            justEvaluated = false
            if let r = lastResult { expression = r }
        }

        if expression.isEmpty {
            if op == "-" { expression = "-" }
            return
        }
        if expression == "-" { return }

        if let last = expression.last, Self.operators.contains(last) {
            expression.removeLast()          // 连按运算符：替换
        } else if expression.last == "." {
            expression.removeLast()
        }
        guard expression.count < Self.maxExpressionLength else { return }
        expression.append(op)
    }

    func backspace() {
        errorMessage = nil
        justEvaluated = false
        if !expression.isEmpty { expression.removeLast() }
    }

    func clear() {
        expression = ""
        errorMessage = nil
        justEvaluated = false
    }

    func equals() {
        guard errorMessage == nil else { return }
        var expr = expression
        while let last = expr.last, Self.operators.contains(last) || last == "." { expr.removeLast() }
        // 只有一个数时不记历史
        guard !expr.isEmpty, expr.dropFirst().contains(where: { Self.operators.contains($0) }) else { return }

        let value: Decimal
        switch Self.evaluate(expr) {
        case .success(let v): value = v
        case .failure(let e):
            errorMessage = e.message
            return
        }
        let result = format(value)
        history.append(HistoryItem(expression: expr, result: result))
        lastResult = result
        if history.count > Self.historyLimit { history.removeFirst(history.count - Self.historyLimit) }
        saveHistory()
        expression = ""
        justEvaluated = true
    }

    // MARK: - 历史

    /// 点历史记录：把结果接到当前算式里
    func use(_ item: HistoryItem) {
        if errorMessage != nil { errorMessage = nil }
        if justEvaluated {
            justEvaluated = false
            expression = ""
        }
        if expression == "-" { expression = "" }
        // 正在输入一个数时，用结果替换它
        if let last = expression.last, !Self.operators.contains(last) {
            expression.removeLast(currentNumber.count)
        }
        guard let last = expression.last else {
            expression = item.result
            return
        }
        let r = item.result
        guard r.hasPrefix("-") else {
            expression += r
            return
        }
        // 负数结果接在运算符后面：+ 变 -，- 变 +；乘除没有括号无法表达，忽略
        let magnitude = String(r.dropFirst())
        switch last {
        case "+": expression.removeLast(); expression += "-" + magnitude
        case "-": expression.removeLast(); expression += "+" + magnitude
        default: break
        }
    }

    func delete(_ item: HistoryItem) {
        history.removeAll { $0.id == item.id }
        saveHistory()
    }

    func clearHistory() {
        history.removeAll()
        justEvaluated = false
        lastResult = nil
        saveHistory()
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Self.historyKey)
        }
    }

    // MARK: - 内部

    private func startFreshIfNeeded() {
        if errorMessage != nil { errorMessage = nil }
        if justEvaluated {
            justEvaluated = false
            expression = ""
        }
    }

    /// 算式末尾正在输入的那个数（含开头的负号）
    private var currentNumber: String {
        var s = ""
        for (i, ch) in expression.enumerated().reversed() {
            if Self.operators.contains(ch) {
                if ch == "-" && i == 0 { s.insert(ch, at: s.startIndex) }
                break
            }
            s.insert(ch, at: s.startIndex)
        }
        return s
    }

    func format(_ v: Decimal) -> String {
        var input = v
        var rounded = Decimal()
        NSDecimalRound(&rounded, &input, decimalPlaces, .plain)
        if rounded.isZero { return "0" }
        return NSDecimalNumber(decimal: rounded).stringValue
    }

    enum CalcError: Error {
        case divideByZero, overflow, malformed

        var message: String {
            switch self {
            case .divideByZero: return "不能除以 0"
            case .overflow: return "数值太大，无法计算"
            case .malformed: return "算式有误"
            }
        }
    }

    /// 计算算式
    static func evaluate(_ expr: String) -> Result<Decimal, CalcError> {
        var numbers: [Decimal] = []
        var ops: [Character] = []
        var buf = ""
        let posix = Locale(identifier: "en_US_POSIX")

        for (i, ch) in expr.enumerated() {
            if operators.contains(ch) && !(ch == "-" && i == 0) {
                guard let n = Decimal(string: buf, locale: posix) else { return .failure(.malformed) }
                numbers.append(n)
                ops.append(ch)
                buf = ""
            } else {
                buf.append(ch)
            }
        }
        guard let tail = Decimal(string: buf, locale: posix) else { return .failure(.malformed) }
        numbers.append(tail)

        // 先乘除
        var terms: [Decimal] = [numbers[0]]
        var addOps: [Character] = []
        for (i, op) in ops.enumerated() {
            let rhs = numbers[i + 1]
            switch op {
            case "×": terms[terms.count - 1] *= rhs
            case "÷":
                if rhs.isZero { return .failure(.divideByZero) }
                terms[terms.count - 1] /= rhs
            default:
                terms.append(rhs)
                addOps.append(op)
            }
        }
        // 再加减
        var result = terms[0]
        for (i, op) in addOps.enumerated() {
            result = op == "+" ? result + terms[i + 1] : result - terms[i + 1]
        }
        return result.isNaN ? .failure(.overflow) : .success(result)
    }
}
