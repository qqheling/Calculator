import Foundation

enum ChineseAmount {
    private static let digits = Array("零壹贰叁肆伍陆柒捌玖")
    private static let units = ["", "拾", "佰", "仟"]
    private static let bigUnits = ["", "万", "亿"]

    /// 数字转人民币大写，如 1001.5 → 壹仟零壹元伍角
    static func convert(_ input: String) -> String? {
        let s = input.replacingOccurrences(of: ",", with: "")
        guard let dec = Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")), dec >= 0 else { return nil }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count > 2 || (parts.count == 2 && parts[1].count > 2) { return nil }
        var rounded = Decimal(), d = dec
        NSDecimalRound(&rounded, &d, 2, .plain)
        let cents = NSDecimalNumber(decimal: rounded * 100).int64Value
        guard cents < 1_000_000_000_000_00 else { return nil }

        let yuan = cents / 100
        let jiao = Int((cents / 10) % 10)
        let fen = Int(cents % 10)

        var out = ""
        if yuan > 0 {
            out = integerPart(yuan) + "元"
        }
        if jiao == 0 && fen == 0 {
            return (out.isEmpty ? "零元" : out) + "整"
        }
        if jiao > 0 {
            out += String(digits[jiao]) + "角"
        } else if yuan > 0 {
            out += "零"
        }
        if fen > 0 { out += String(digits[fen]) + "分" }
        return out
    }

    private static func integerPart(_ n: Int64) -> String {
        // 按 4 位一组：个、万、亿
        var groups: [Int] = []
        var v = n
        while v > 0 { groups.append(Int(v % 10000)); v /= 10000 }

        var result = ""
        for i in stride(from: groups.count - 1, through: 0, by: -1) {
            let g = groups[i]
            if g == 0 { continue }
            // 不是最高组、且本组不满千位（或中间隔了全零组），要补「零」
            if !result.isEmpty && (g < 1000 || groups[i + 1] == 0) && !result.hasSuffix("零") {
                result += "零"
            }
            result += group(g) + bigUnits[i]
        }
        return result
    }

    private static func group(_ g: Int) -> String {
        var s = ""
        var zero = false
        let ds = [g / 1000, (g / 100) % 10, (g / 10) % 10, g % 10]
        for (i, d) in ds.enumerated() {
            if d == 0 {
                if !s.isEmpty { zero = true }
            } else {
                if zero { s += "零"; zero = false }
                s += String(digits[d]) + units[3 - i]
            }
        }
        return s
    }
}
