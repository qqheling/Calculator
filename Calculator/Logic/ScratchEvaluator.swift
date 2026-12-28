import Foundation

struct ScratchLine: Identifiable, Codable, Equatable {
    var id = UUID()
    var text = ""
}

// MARK: - 逐行求值

/// 规则：
/// - 每行可以以文字开头当说明（如「房租 3500」），文字后面的部分按算式计算
/// - 「名字 = 算式」定义变量，后面的行可以直接用这个名字
/// - 「上行」引用上一行结果；「合计 / 总计」求上一个空行以来的和
/// - # 或 // 开头的是注释
enum ScratchEvaluator {
    static let sumWords: Set<String> = ["合计", "总计", "小计", "sum", "total"]

    static func evaluate(_ lines: [ScratchLine]) -> [Double?] {
        analyze(lines).values
    }

    /// 页面合计：只加「原始数据」行，不加合计行和引用了上行/变量的行，避免重复计算
    static func total(_ lines: [ScratchLine]) -> Double? {
        let a = analyze(lines)
        let picked = zip(a.values, a.isDerived).compactMap { v, derived in derived ? nil : v }
        return picked.isEmpty ? nil : picked.reduce(0, +)
    }

    static func analyze(_ lines: [ScratchLine]) -> (values: [Double?], isDerived: [Bool]) {
        var vars: [String: Double] = [:]
        var results: [Double?] = []
        var derived: [Bool] = []
        var block: Double = 0
        var previous: Double?

        for line in lines {
            var text = normalize(line.text)
            if text.isEmpty {
                results.append(nil)
                derived.append(false)
                block = 0
                continue
            }
            if text.hasPrefix("#") || text.hasPrefix("//") {
                results.append(nil)
                derived.append(false)
                continue
            }

            // 变量赋值：左边是纯名字
            var assign: String?
            if let eq = text.firstIndex(of: "=") {
                let name = text[..<eq].trimmingCharacters(in: .whitespaces)
                if !name.isEmpty, name.allSatisfy({ !"+-×÷^()%.".contains($0) && !$0.isNumber }) {
                    assign = name
                    text = String(text[text.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                }
            }

            let value: Double?
            let isSum = sumWords.contains(text.lowercased())
                || sumWords.contains(where: { text.hasPrefix($0) && text.count <= $0.count + 1 })
            let refs = ["上行", "上一行", "prev"].contains(where: text.contains)
                || vars.keys.contains(where: text.contains)
            if isSum {
                value = block
            } else {
                value = compute(text, vars: vars, previous: previous)
            }

            results.append(value)
            derived.append(isSum || refs)
            if let v = value {
                if let a = assign { vars[a] = v }
                if !isSum { block += v }
                previous = v
            }
        }
        return (results, derived)
    }

    private static func normalize(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("//") { return t }
        var out = t
        let map: [String: String] = ["（": "(", "）": ")", "＋": "+", "－": "-", "＊": "×", "*": "×",
                                     "／": "÷", "/": "÷", "，": "", ",": "", "＝": "=", "％": "%", "。": "."]
        for (a, b) in map { out = out.replacingOccurrences(of: a, with: b) }
        // 数字之间的 x 当乘号：3x4、3 x 4
        out = out.replacingOccurrences(of: #"(?<=[0-9)])\s*[xX]\s*(?=[0-9(])"#, with: "×", options: .regularExpression)
        return out
    }

    private static func plain(_ v: Double) -> String {
        // 不用科学计数法，避免 e 被当成常数
        String(format: "%.12f", v)
    }

    static func compute(_ raw: String, vars: [String: Double], previous: Double?) -> Double? {
        var s = raw
        if let p = previous {
            for w in ["上行", "上一行", "prev"] { s = s.replacingOccurrences(of: w, with: "(\(plain(p)))") }
        }
        for name in vars.keys.sorted(by: { $0.count > $1.count }) {
            s = s.replacingOccurrences(of: name, with: "(\(plain(vars[name]!)))")
        }
        // 去掉结尾的单位文字，如「3500 元」
        let tailChars = Set("0123456789.)%!π")
        while let last = s.last, !tailChars.contains(last) { s.removeLast() }

        // 说明文字在前面：从左往右逐段丢掉，直到剩下的部分能算出结果
        // 例如「2月电费 120+86.5」→ 先试整行，再试「120+86.5」
        let parts = s.split(separator: " ", omittingEmptySubsequences: true)
        let funcs = ["sin", "cos", "tan", "asin", "acos", "atan", "ln", "log"]
        for k in parts.indices {
            var candidate = parts[k...].joined()
            // 同一段里文字和数字挨着（如「房租3500」），去掉开头的文字
            while let first = candidate.first,
                  !(first.isNumber || "(-.√π".contains(first)),
                  !funcs.contains(where: { candidate.hasPrefix($0) }) {
                candidate.removeFirst()
            }
            guard !candidate.isEmpty else { continue }
            if let v = try? ScientificParser(degrees: true).evaluate(candidate) { return v }
        }
        return nil
    }
}
