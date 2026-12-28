import Foundation

/// 把复制来的文字整理成计算页能算的算式，如「128 + 56*3 =」→「128+56×3」
enum ExpressionPaste {
    private static let allowed = Set("0123456789.+-×÷%()")
    private static let words: [(String, String)] = [
        ("除以", "÷"), ("乘以", "×"), ("加上", "+"), ("减去", "-"),
        ("加", "+"), ("减", "-"), ("乘", "×"), ("除", "÷"),
        ("（", "("), ("）", ")"), ("【", "("), ("】", ")"), ("[", "("), ("]", ")"),
        ("＋", "+"), ("－", "-"), ("−", "-"), ("–", "-"), ("—", "-"),
        ("＊", "×"), ("*", "×"), ("✕", "×"), ("✖", "×"), ("·", "×"), ("x", "×"), ("X", "×"),
        ("／", "÷"), ("/", "÷"), ("％", "%"), ("．", "."), ("。", ""), ("｡", ""), ("＝", "="), ("？", ""), ("?", ""),
        ("人民币", ""), ("￥", ""), ("¥", ""), ("$", ""), ("元", ""), ("块", ""), ("个", ""),
        ("等于", "="), ("，", ","),
    ]

    /// 整段能算就用整段，否则用第一行能算的；都不行返回 nil
    static func normalize(_ text: String) -> String? {
        if let whole = single(text) { return whole }
        for line in text.components(separatedBy: .newlines) {
            if let one = single(line) { return one }
        }
        return nil
    }

    private static func single(_ text: String) -> String? {
        // 两个数字之间只隔着空白时不能直接拼在一起（「12 34」不是 1234）
        if text.range(of: #"[0-9.]\s+[0-9.]"#, options: .regularExpression) != nil { return nil }
        var s = text.applyingTransform(StringTransform("Fullwidth-Halfwidth"), reverse: false) ?? text
        for (a, b) in words { s = s.replacingOccurrences(of: a, with: b) }
        s = s.filter { !$0.isWhitespace }
        // 只取第一个等号左边
        if let eq = s.firstIndex(of: "=") { s = String(s[..<eq]) }
        // 千分位逗号
        s = s.replacingOccurrences(of: #"(?<=\d),(?=\d{3}(?!\d))"#, with: "", options: .regularExpression)
        // 前面的说明文字，如「合计：12+3」
        if let colon = s.lastIndex(where: { $0 == ":" || $0 == "：" }) {
            let head = s[..<colon]
            if !head.contains(where: \.isNumber) { s = String(s[s.index(after: colon)...]) }
        }
        if s.hasPrefix("+") { s.removeFirst() }
        // 省略的乘号：3(4+5)、(1+2)(3+4)
        s = s.replacingOccurrences(of: #"(?<=[\d)%])(?=\()|(?<=[)%])(?=\d)"#, with: "×", options: .regularExpression)

        guard !s.isEmpty, s.count <= 150, s.allSatisfy({ allowed.contains($0) }),
              s.contains(where: \.isNumber),
              s.filter({ $0 == ")" }).count <= s.filter({ $0 == "(" }).count,
              case .success = evaluated(s) else { return nil }
        return s
    }

    /// 除以 0 也算有效算式，交给计算页提示
    private static func evaluated(_ s: String) -> Result<Void, CalculatorEngine.CalcError> {
        switch CalculatorEngine.evaluate(s) {
        case .success, .failure(.divideByZero): return .success(())
        case .failure(let e): return .failure(e)
        }
    }
}
