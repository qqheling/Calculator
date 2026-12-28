import Foundation

// MARK: - 数字解析与格式化

extension String {
    /// 宽松解析：去掉千分位逗号和空格
    var number: Double? {
        let s = replacingOccurrences(of: ",", with: "").replacingOccurrences(of: " ", with: "")
        guard !s.isEmpty else { return nil }
        return Double(s)
    }
}

enum Fmt {
    /// 千分位 + 最多 digits 位小数（去掉末尾 0）
    static func num(_ v: Double, _ digits: Int = 2, grouping: Bool = true) -> String {
        guard v.isFinite else { return "—" }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = grouping
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: v)) ?? "—"
    }

    /// 金额：固定两位小数
    static func money(_ v: Double) -> String {
        guard v.isFinite else { return "—" }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: v)) ?? "—"
    }

    /// 通用数值：有效数字最多 12 位，过大/过小用科学计数法
    static func smart(_ v: Double) -> String {
        guard v.isFinite else { return "—" }
        if v == 0 { return "0" }
        let a = abs(v)
        if a >= 1e15 || a < 1e-9 {
            let f = NumberFormatter()
            f.numberStyle = .scientific
            f.maximumSignificantDigits = 10
            f.exponentSymbol = "e"
            return f.string(from: NSNumber(value: v)) ?? "—"
        }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.usesSignificantDigits = true
        f.maximumSignificantDigits = 12
        f.usesGroupingSeparator = false
        return f.string(from: NSNumber(value: v)) ?? "—"
    }

    static func percent(_ v: Double, _ digits: Int = 2) -> String {
        num(v * 100, digits) + "%"
    }
}

/// 中文星期
func chineseWeekday(_ date: Date) -> String {
    let names = ["日", "一", "二", "三", "四", "五", "六"]
    let w = Calendar(identifier: .gregorian).component(.weekday, from: date)
    return "星期" + names[w - 1]
}
