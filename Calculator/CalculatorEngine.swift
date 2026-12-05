import Foundation

enum Operation: Hashable {
    case add, subtract, multiply, divide

    var isHighPrecedence: Bool { self == .multiply || self == .divide }

    func apply(_ lhs: Decimal, _ rhs: Decimal) -> Decimal? {
        switch self {
        case .add: return lhs + rhs
        case .subtract: return lhs - rhs
        case .multiply: return lhs * rhs
        case .divide: return rhs == 0 ? nil : lhs / rhs
        }
    }
}

/// 计算器状态机：支持先乘除后加减、连按等号重复上一步、AC/C、±、%、退格。
final class CalculatorEngine: ObservableObject {
    @Published private(set) var display = "0"
    /// 当前高亮的运算符（刚按下、还没输入下一个数）
    @Published private(set) var activeOperation: Operation?

    private static let maxDigits = 9

    private var entry = "0"            // 正在输入的原始字符串
    private var isTyping = false
    private var hasError = false
    private var pendingLow: (Decimal, Operation)?   // + −
    private var pendingHigh: (Decimal, Operation)?  // × ÷
    private var lastOperation: (Operation, Decimal)? // 用于连按 =

    var clearLabel: String { (isTyping && entry != "0") || hasError ? "C" : "AC" }

    private var currentValue: Decimal {
        Decimal(string: entry, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }

    // MARK: - 输入

    func inputDigit(_ d: Int) {
        if hasError { allClear() }
        if !isTyping {
            entry = "0"
            isTyping = true
        }
        let digitCount = entry.filter(\.isNumber).count
        guard digitCount < Self.maxDigits else { return }
        if entry == "0" { entry = "\(d)" }
        else if entry == "-0" { entry = "-\(d)" }
        else { entry += "\(d)" }
        activeOperation = nil
        refresh()
    }

    func inputDecimalPoint() {
        if hasError { allClear() }
        if !isTyping {
            entry = "0"
            isTyping = true
        }
        if !entry.contains(".") { entry += "." }
        activeOperation = nil
        refresh()
    }

    func backspace() {
        guard isTyping, !hasError else { return }
        entry.removeLast()
        if entry.isEmpty || entry == "-" { entry = "0" }
        refresh()
    }

    func toggleSign() {
        if hasError { return }
        if !isTyping {
            // 对结果取反，变成可继续编辑的输入
            entry = Self.plainString(currentValueFromDisplay())
            isTyping = true
        }
        if entry.hasPrefix("-") { entry.removeFirst() } else { entry = "-" + entry }
        activeOperation = nil
        refresh()
    }

    func percent() {
        if hasError { return }
        let v = isTyping ? currentValue : currentValueFromDisplay()
        let result: Decimal
        if let low = pendingLow, pendingHigh == nil {
            result = low.0 * v / 100      // 200 + 10% → 20
        } else {
            result = v / 100
        }
        show(result)
    }

    func clear() {
        if clearLabel == "C" && !hasError {
            entry = "0"
            refresh()
            // 保留运算符，恢复高亮
            activeOperation = pendingHigh?.1 ?? pendingLow?.1
        } else {
            allClear()
        }
    }

    func allClear() {
        entry = "0"
        isTyping = false
        hasError = false
        pendingLow = nil
        pendingHigh = nil
        lastOperation = nil
        activeOperation = nil
        refresh()
    }

    // MARK: - 运算

    func setOperation(_ op: Operation) {
        if hasError { return }
        var value: Decimal

        if !isTyping, activeOperation != nil {
            // 连按运算符：撤回上一个，换成新的
            if let high = pendingHigh {
                value = high.0
                pendingHigh = nil
            } else if let low = pendingLow {
                value = low.0
                pendingLow = nil
            } else {
                value = currentValueFromDisplay()
            }
        } else {
            value = isTyping ? currentValue : currentValueFromDisplay()
        }

        if let high = pendingHigh {
            guard let r = high.1.apply(high.0, value) else { return fail() }
            value = r
            pendingHigh = nil
        }

        if op.isHighPrecedence {
            pendingHigh = (value, op)
        } else {
            if let low = pendingLow {
                guard let r = low.1.apply(low.0, value) else { return fail() }
                value = r
            }
            pendingLow = (value, op)
        }

        lastOperation = nil
        isTyping = false
        activeOperation = op
        showValue(value)
    }

    func equals() {
        if hasError { return }
        var value = isTyping ? currentValue : currentValueFromDisplay()

        if pendingHigh == nil && pendingLow == nil {
            // 连按 =：重复上一步
            guard let last = lastOperation else { return }
            guard let r = last.0.apply(value, last.1) else { return fail() }
            isTyping = false
            show(r)
            return
        }

        let operand = value
        var innermost: Operation?
        if let high = pendingHigh {
            guard let r = high.1.apply(high.0, value) else { return fail() }
            value = r
            innermost = high.1
            pendingHigh = nil
        }
        if let low = pendingLow {
            guard let r = low.1.apply(low.0, value) else { return fail() }
            value = r
            innermost = innermost ?? low.1
            pendingLow = nil
        }
        if let op = innermost { lastOperation = (op, operand) }

        isTyping = false
        activeOperation = nil
        showValue(value)
    }

    // MARK: - 显示

    private func show(_ value: Decimal) {
        isTyping = false
        activeOperation = nil
        showValue(value)
    }

    private func showValue(_ value: Decimal) {
        entry = Self.plainString(value)
        display = Self.format(value)
    }

    private func refresh() {
        display = Self.formatTyping(entry)
    }

    private func fail() {
        allClear()
        hasError = true
        display = "错误"
    }

    private func currentValueFromDisplay() -> Decimal { currentValue }

    private static func plainString(_ v: Decimal) -> String {
        NSDecimalNumber(decimal: v).stringValue
    }

    /// 输入中：保留用户输入的小数点和末尾 0，只给整数部分加千分位
    private static func formatTyping(_ s: String) -> String {
        let negative = s.hasPrefix("-")
        let body = negative ? String(s.dropFirst()) : s
        let parts = body.split(separator: ".", omittingEmptySubsequences: false)
        var intPart = String(parts[0])
        if let n = Int(intPart) {
            let f = NumberFormatter()
            f.numberStyle = .decimal
            f.locale = Locale(identifier: "en_US")
            intPart = f.string(from: NSNumber(value: n)) ?? intPart
        }
        var out = (negative ? "-" : "") + intPart
        if parts.count > 1 { out += "." + parts[1] }
        return out
    }

    /// 结果：最多 9 位有效数字，过大或过小时用科学计数法
    private static func format(_ v: Decimal) -> String {
        let n = NSDecimalNumber(decimal: v)
        let absD = abs(n.doubleValue)
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        if absD != 0 && (absD >= 1e9 || absD < 1e-8) {
            f.numberStyle = .scientific
            f.maximumSignificantDigits = 6
            f.exponentSymbol = "e"
        } else {
            f.numberStyle = .decimal
            f.usesSignificantDigits = true
            f.maximumSignificantDigits = maxDigits
        }
        return f.string(from: n) ?? "错误"
    }
}
