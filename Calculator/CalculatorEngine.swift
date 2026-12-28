import Foundation

/// 一条历史记录，如 "6000÷22" = "272.72727273"
struct HistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var expression: String
    var result: String
    var date: Date? = Date()
    var note: String? = nil

    var line: String { "\(expression)=\(result)" }
}

/// 算式型计算器：输入整条算式，按 = 后写入历史。
/// 支持先乘除后加减、括号、百分号（200+10% = 220），用 Decimal 计算避免浮点误差。
final class CalculatorEngine: ObservableObject {
    static let operators: Set<Character> = ["+", "-", "×", "÷"]
    private static let maxDigitsPerNumber = 15
    private static let maxExpressionLength = 150
    private static let historyKey = "history.v1"
    private static let deletedKey = "history.deleted"
    private static let clearedKey = "history.clearedAt"
    private static let screenKey = "screen.clearedAt"
    private static let cloudKey = "history.sync.v1"
    private static let historyLimit = 300

    @Published private(set) var expression = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var history: [HistoryItem] = []

    /// 清屏时间：在这之前的历史不在计算页显示，但仍保留在历史记录里
    @Published private(set) var screenClearedAt: Date?

    /// 计算页上显示的历史
    var screenHistory: [HistoryItem] {
        guard let t = screenClearedAt else { return history }
        return history.filter { ($0.date ?? .distantPast) > t }
    }

    /// 小数位数（结果四舍五入），由设置页控制
    var decimalPlaces = 8 {
        didSet { objectWillChange.send() }
    }

    /// 刚按过 =：结果显示在历史最后一行，当前行留空
    @Published private(set) var justEvaluated = false
    /// 上一次 = 的结果，按 = 后直接按运算符时接着算
    private var lastResult: String?

    // 同步用：删除过的记录和清空时间，避免合并时被另一台设备「复活」
    private var deletedIDs: Set<UUID> = []
    private var clearedAt: Date?

    private var cloudEnabled: Bool { UserDefaults.standard.bool(forKey: "icloudSync") }

    init() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: Self.historyKey),
           let saved = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            history = saved
        }
        if let data = d.data(forKey: Self.deletedKey),
           let ids = try? JSONDecoder().decode(Set<UUID>.self, from: data) {
            deletedIDs = ids
        }
        clearedAt = d.object(forKey: Self.clearedKey) as? Date
        screenClearedAt = d.object(forKey: Self.screenKey) as? Date

        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default, queue: .main
        ) { [weak self] _ in
            self?.pullFromCloud()
        }
    }

    /// 输入过程中的实时结果预览
    var preview: String? {
        guard errorMessage == nil, !expression.isEmpty,
              expression.dropFirst().contains(where: { "+-×÷%(".contains($0) }),
              let last = expression.last, !Self.operators.contains(last), last != "(",
              case .success(let v) = Self.evaluate(expression) else { return nil }
        return format(v)
    }

    private var openParens: Int {
        expression.filter { $0 == "(" }.count - expression.filter { $0 == ")" }.count
    }

    /// 末尾是一个「完整的值」（数字、右括号或百分号）
    private var endsWithValue: Bool {
        guard let last = expression.last else { return false }
        return last.isNumber || last == ")" || last == "%" || last == "."
    }

    // MARK: - 按键

    func inputDigit(_ d: Int) {
        startFreshIfNeeded()
        if let last = expression.last, last == ")" || last == "%" { expression.append("×") }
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
        if let last = expression.last, last == ")" || last == "%" { expression.append("×") }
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
        guard expression.count < Self.maxExpressionLength else { return }

        guard let last = expression.last else {
            if op == "-" { expression = "-" }
            return
        }
        if last == "(" {
            if op == "-" { expression.append("-") }    // 括号里的负数
            return
        }
        if last == "." { expression.removeLast() }

        if let l = expression.last, Self.operators.contains(l) {
            let beforeLast = expression.dropLast().last
            // 「×-」这类：运算符后面跟的负号
            if l == "-", let b = beforeLast, Self.operators.contains(b) || b == "(" {
                if b == "(" { return }
                expression.removeLast(2)
            } else if expression.count == 1 {
                return                                 // 只有一个负号
            } else if (l == "×" || l == "÷") && op == "-" {
                expression.append("-")                 // 5×-3
                return
            } else {
                expression.removeLast()                // 连按运算符：替换
            }
        }
        expression.append(op)
    }

    func inputParenthesis(open: Bool) {
        if open {
            startFreshIfNeeded()
            guard expression.count < Self.maxExpressionLength else { return }
            if endsWithValue {
                if expression.last == "." { expression.removeLast() }
                expression.append("×")
            }
            expression.append("(")
        } else {
            if errorMessage != nil { errorMessage = nil }
            guard !justEvaluated, openParens > 0, endsWithValue else { return }
            if expression.last == "." { expression.removeLast() }
            expression.append(")")
        }
    }

    func inputPercent() {
        if errorMessage != nil { errorMessage = nil }
        if justEvaluated {
            justEvaluated = false
            if let r = lastResult { expression = r }
        }
        guard let last = expression.last, last.isNumber || last == ")" || last == "." else { return }
        if last == "." { expression.removeLast() }
        expression.append("%")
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

    /// 一键清屏：算式和屏幕上的历史都清掉，历史记录不删除
    func clearScreen() {
        clear()
        setScreenCleared(Date())
    }

    /// 把清屏前的历史重新显示出来
    func restoreScreen() { setScreenCleared(nil) }

    private func setScreenCleared(_ t: Date?) {
        screenClearedAt = t
        UserDefaults.standard.set(t, forKey: Self.screenKey)
    }

    func equals() {
        guard errorMessage == nil else { return }
        var expr = expression
        while let last = expr.last, Self.operators.contains(last) || last == "." || last == "(" { expr.removeLast() }
        // 补齐右括号
        let missing = expr.filter { $0 == "(" }.count - expr.filter { $0 == ")" }.count
        if missing > 0 { expr += String(repeating: ")", count: missing) }
        // 只有一个数时不记历史
        guard !expr.isEmpty, expr.dropFirst().contains(where: { "+-×÷%()".contains($0) }) else { return }

        let value: Decimal
        switch Self.evaluate(expr) {
        case .success(let v): value = v
        case .failure(let e):
            errorMessage = e.message
            return
        }
        let result = format(value)
        append(HistoryItem(expression: expr, result: result))
        lastResult = result
        expression = ""
        justEvaluated = true
    }

    /// 从外部（草稿本、扫描求和等）把一个数填进来
    func load(number: String) {
        errorMessage = nil
        justEvaluated = false
        expression = number
    }

    /// 粘贴外面复制来的算式；认不出来时给出提示并返回 false，原算式不变
    @discardableResult
    func paste(_ text: String) -> Bool {
        guard let expr = ExpressionPaste.normalize(text) else {
            errorMessage = "剪贴板里没有能计算的算式"
            return false
        }
        load(number: expr)
        return true
    }

    // MARK: - 历史

    /// 其他页面（横屏科学计算）算出的结果也记进历史
    func record(expression: String, result: String) {
        append(HistoryItem(expression: expression, result: result))
    }

    private func append(_ item: HistoryItem) {
        history.append(item)
        if history.count > Self.historyLimit { history.removeFirst(history.count - Self.historyLimit) }
        saveHistory()
        WidgetBridge.saveLast(expression: item.expression, result: item.result)
    }

    /// 点历史记录：把结果接到当前算式里
    func use(_ item: HistoryItem) {
        if errorMessage != nil { errorMessage = nil }
        if justEvaluated {
            justEvaluated = false
            expression = ""
        }
        if expression == "-" { expression = "" }
        // 正在输入一个数时，用结果替换它
        if let last = expression.last, last.isNumber || last == "." {
            expression.removeLast(currentNumber.count)
        } else if let last = expression.last, last == ")" || last == "%" {
            expression.append("×")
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
        let magnitude = String(r.dropFirst())
        switch last {
        case "+": expression.removeLast(); expression += "-" + magnitude
        case "-": expression.removeLast(); expression += "+" + magnitude
        default: expression += r          // ×-5、÷-5、(-5 都合法
        }
    }

    /// 把整条算式拿回来修改
    func edit(_ item: HistoryItem) {
        errorMessage = nil
        justEvaluated = false
        // 横屏科学计算的算式（含函数等）这里编辑不了，改为取它的结果
        if case .failure(.malformed) = Self.evaluate(item.expression) {
            expression = item.result
        } else {
            expression = item.expression
        }
    }

    func setNote(_ note: String, for item: HistoryItem) {
        guard let i = history.firstIndex(where: { $0.id == item.id }) else { return }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        history[i].note = trimmed.isEmpty ? nil : trimmed
        saveHistory()
    }

    func delete(_ item: HistoryItem) {
        history.removeAll { $0.id == item.id }
        deletedIDs.insert(item.id)
        saveHistory()
    }

    func clearHistory() {
        history.removeAll()
        justEvaluated = false
        lastResult = nil
        clearedAt = Date()
        deletedIDs = []
        saveHistory()
    }

    private func saveHistory() {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(history) { d.set(data, forKey: Self.historyKey) }
        if let data = try? JSONEncoder().encode(deletedIDs) { d.set(data, forKey: Self.deletedKey) }
        d.set(clearedAt, forKey: Self.clearedKey)
        pushToCloud()
    }

    // MARK: - iCloud 同步（Key-Value 存储）

    private struct SyncPayload: Codable {
        var items: [HistoryItem]
        var deleted: Set<UUID>
        var clearedAt: Date?
    }

    func syncNow() {
        guard cloudEnabled else { return }
        NSUbiquitousKeyValueStore.default.synchronize()
        pullFromCloud()
    }

    private func pushToCloud() {
        guard cloudEnabled else { return }
        // 删除记录只留最近 500 条，避免超出 iCloud KV 的 1MB 限制
        let payload = SyncPayload(items: history, deleted: Set(deletedIDs.prefix(500)), clearedAt: clearedAt)
        if let data = try? JSONEncoder().encode(payload) {
            NSUbiquitousKeyValueStore.default.set(data, forKey: Self.cloudKey)
        }
    }

    private func pullFromCloud() {
        guard cloudEnabled,
              let data = NSUbiquitousKeyValueStore.default.data(forKey: Self.cloudKey),
              let remote = try? JSONDecoder().decode(SyncPayload.self, from: data) else { return }

        deletedIDs.formUnion(remote.deleted)
        if let r = remote.clearedAt, r > (clearedAt ?? .distantPast) { clearedAt = r }

        var byID: [UUID: HistoryItem] = [:]
        for item in remote.items { byID[item.id] = item }
        for item in history {
            // 同一条记录：本地有备注就以本地为准
            if let other = byID[item.id], item.note == nil, other.note != nil { continue }
            byID[item.id] = item
        }
        let cutoff = clearedAt ?? .distantPast
        var merged = byID.values.filter {
            !deletedIDs.contains($0.id) && ($0.date ?? .distantFuture) > cutoff
        }
        merged.sort { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        if merged.count > Self.historyLimit { merged.removeFirst(merged.count - Self.historyLimit) }

        if merged != history {
            history = merged
            saveHistory()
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

    /// 算式末尾正在输入的那个数（含一元负号）
    private var currentNumber: String {
        var s = ""
        let chars = Array(expression)
        var i = chars.count - 1
        while i >= 0, chars[i].isNumber || chars[i] == "." {
            s.insert(chars[i], at: s.startIndex)
            i -= 1
        }
        if i >= 0, chars[i] == "-" {
            let isUnary = i == 0 || Self.operators.contains(chars[i - 1]) || chars[i - 1] == "("
            if isUnary { s.insert("-", at: s.startIndex) }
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

    // MARK: - 求值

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

    static func evaluate(_ expr: String) -> Result<Decimal, CalcError> {
        var p = DecimalParser(chars: Array(expr))
        do {
            let (v, _) = try p.expression()
            // 允许末尾缺右括号
            while p.peek == ")" { p.i += 1 }
            guard p.i == p.chars.count else { return .failure(.malformed) }
            return v.isNaN ? .failure(.overflow) : .success(v)
        } catch let e as CalcError {
            return .failure(e)
        } catch {
            return .failure(.malformed)
        }
    }

    /// 递归下降：expr = term (± term)*；term = factor ((×|÷) factor)*；
    /// factor = -factor | primary %*；primary = 数字 | ( expr )
    private struct DecimalParser {
        let chars: [Character]
        var i = 0

        var peek: Character? { i < chars.count ? chars[i] : nil }

        /// 返回值和「是否是单独的百分数」（用于 a ± b% = a × (1 ± b%)）
        mutating func expression() throws -> (Decimal, Bool) {
            var (v, pct) = try term()
            while let c = peek, c == "+" || c == "-" {
                i += 1
                let (r, rPct) = try term()
                let rhs = rPct ? v * r : r
                v = c == "+" ? v + rhs : v - rhs
                pct = false
            }
            return (v, pct)
        }

        mutating func term() throws -> (Decimal, Bool) {
            var (v, pct) = try factor()
            while let c = peek, c == "×" || c == "÷" {
                i += 1
                let (r, _) = try factor()
                if c == "÷" {
                    if r.isZero { throw CalcError.divideByZero }
                    v /= r
                } else {
                    v *= r
                }
                pct = false
            }
            return (v, pct)
        }

        mutating func factor() throws -> (Decimal, Bool) {
            if peek == "-" {
                i += 1
                let (v, pct) = try factor()
                return (-v, pct)
            }
            var v = try primary()
            var pct = false
            while peek == "%" {
                i += 1
                v /= 100
                pct = true
            }
            return (v, pct)
        }

        mutating func primary() throws -> Decimal {
            if peek == "(" {
                i += 1
                let (v, _) = try expression()
                if peek == ")" { i += 1 }        // 缺右括号时自动补齐
                return v
            }
            let start = i
            while let c = peek, c.isNumber || c == "." { i += 1 }
            guard i > start,
                  let v = Decimal(string: String(chars[start..<i]), locale: Locale(identifier: "en_US_POSIX"))
            else { throw CalcError.malformed }
            return v
        }
    }
}
