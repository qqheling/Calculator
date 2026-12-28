import Foundation

// MARK: - 存款利息

enum DepositMath {
    /// 定期：单利，每次到期本息自动转存。返回到期本息
    static func fixed(principal: Double, ratePercent: Double, months: Int, times: Int) -> Double {
        (0..<max(times, 0)).reduce(principal) { sum, _ in sum * (1 + ratePercent / 100 * Double(months) / 12) }
    }

    /// 活期：按季结息，利息并入本金
    static func demand(principal: Double, ratePercent: Double, months: Int) -> Double {
        let quarter = ratePercent / 100 / 4
        let whole = pow(1 + quarter, Double(months / 3))
        return principal * whole * (1 + ratePercent / 100 * Double(months % 3) / 12)
    }
}

// MARK: - 阶梯电价

struct PowerTier: Equatable {
    /// 本档用电上限（度），最后一档为无穷大
    let upTo: Double
    let price: Double
}

enum PowerMath {
    /// 每档的 (用电量, 电费)
    static func bill(usage: Double, tiers: [PowerTier]) -> [(used: Double, cost: Double)] {
        var from = 0.0
        return tiers.map { t in
            let used = max(min(usage, t.upTo) - from, 0)
            from = max(from, t.upTo)
            return (used, used * t.price)
        }
    }
}

// MARK: - 单价比较

enum GoodsUnit: String, CaseIterable, Identifiable {
    case g = "克", kg = "千克", jin = "斤", ml = "毫升", l = "升", piece = "个"
    var id: String { rawValue }

    /// 折算到基准单位（克、毫升、个）的倍数
    var factor: Double {
        switch self {
        case .g, .ml, .piece: return 1
        case .kg, .l: return 1000
        case .jin: return 500
        }
    }

    enum Kind { case weight, volume, count }
    var kind: Kind {
        switch self {
        case .g, .kg, .jin: return .weight
        case .ml, .l: return .volume
        case .piece: return .count
        }
    }

    /// 单价按多少基准单位显示
    var displayBase: (Double, String) {
        switch kind {
        case .weight: return (500, "元/斤")
        case .volume: return (1000, "元/升")
        case .count: return (1, "元/个")
        }
    }
}

// MARK: - 退休年龄（2025 年 1 月起实施的渐进式延迟退休）

enum RetireGroup: String, CaseIterable {
    case male = "男职工", female55 = "女干部（原 55 岁）", female50 = "女工人（原 50 岁）"

    var originalAge: Int {
        switch self {
        case .male: return 60
        case .female55: return 55
        case .female50: return 50
        }
    }
    /// 每多少个月延迟 1 个月，最多延迟多少个月
    var pace: (every: Int, cap: Int) { self == .female50 ? (2, 60) : (4, 36) }
}

struct RetireResult: Equatable {
    var year, month: Int           // 法定退休年月
    var delayMonths: Int
    var ageYears, ageMonths: Int
    var earliestYear, earliestMonth: Int
    var latestYear, latestMonth: Int
    /// 退休当年的最低缴费年限（月）
    var minContributionMonths: Int
}

enum RetireMath {
    static func calculate(birthYear: Int, birthMonth: Int, group: RetireGroup) -> RetireResult {
        let birth = birthYear * 12 + birthMonth - 1
        let original = birth + group.originalAge * 12
        let start = 2025 * 12          // 2025 年 1 月
        let delay = original < start ? 0 : min((original - start) / group.pace.every + 1, group.pace.cap)
        let retire = original + delay
        // 弹性提前最多 3 年，且不早于原法定年龄；延后最多 3 年
        let earliest = max(retire - 36, original)
        let year = retire / 12
        let minYears = min(15 + max(Double(year - 2029), 0) * 0.5, 20)
        return RetireResult(
            year: year, month: retire % 12 + 1, delayMonths: delay,
            ageYears: (retire - birth) / 12, ageMonths: (retire - birth) % 12,
            earliestYear: earliest / 12, earliestMonth: earliest % 12 + 1,
            latestYear: (retire + 36) / 12, latestMonth: (retire + 36) % 12 + 1,
            minContributionMonths: Int(minYears * 12))
    }
}

// MARK: - 年龄、生肖、星座、农历生日

enum BirthMath {
    static let gregorian = Calendar(identifier: .gregorian)
    static let chinese = Calendar(identifier: .chinese)

    /// 取当天中午，避开夏令时和零点边界
    static func noon(_ d: Date) -> Date {
        gregorian.date(byAdding: .hour, value: 12, to: gregorian.startOfDay(for: d)) ?? d
    }

    /// 生肖按农历年（春节换属相）
    static func zodiac(_ d: Date) -> String {
        let y = chinese.component(.year, from: noon(d))      // 六十甲子中的第几年，1 = 甲子（鼠）
        return String(Array("鼠牛虎兔龙蛇马羊猴鸡狗猪")[(y - 1) % 12])
    }

    static func constellation(_ d: Date) -> String {
        let c = gregorian.dateComponents([.month, .day], from: d)
        let m = c.month!, day = c.day!
        let names = ["摩羯", "水瓶", "双鱼", "白羊", "金牛", "双子", "巨蟹", "狮子", "处女", "天秤", "天蝎", "射手"]
        let starts = [20, 19, 21, 20, 21, 22, 23, 23, 23, 24, 23, 22]     // 每月从这天起换到下一个星座
        return names[(day >= starts[m - 1] ? m : m - 1) % 12] + "座"
    }

    static func nextSolar(birth: Date, from today: Date) -> Date {
        let t = gregorian.startOfDay(for: today)
        let b = gregorian.dateComponents([.month, .day], from: birth)
        let year = gregorian.component(.year, from: t)
        for y in year...(year + 1) {
            // 2 月 29 日出生的，平年按 2 月 28 日过
            var day = b.day!
            if b.month == 2, day == 29, !isLeap(y) { day = 28 }
            if let d = gregorian.date(from: DateComponents(year: y, month: b.month, day: day)), d >= t { return d }
        }
        return t
    }

    private static func isLeap(_ y: Int) -> Bool { (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 }

    /// 下一个农历生日；生在三十而当月只有二十九天时，按二十九过
    static func nextLunar(birth: Date, from today: Date) -> Date? {
        let b = chinese.dateComponents([.month, .day], from: noon(birth))
        let t = gregorian.startOfDay(for: today)
        for offset in 0..<400 {
            guard let d = gregorian.date(byAdding: .day, value: offset, to: t),
                  let next = gregorian.date(byAdding: .day, value: 1, to: d) else { return nil }
            let c = chinese.dateComponents([.month, .day], from: noon(d))
            guard c.month == b.month, c.isLeapMonth != true else { continue }
            if c.day == b.day { return d }
            if b.day == 30, c.day == 29, chinese.component(.day, from: noon(next)) == 1 { return d }
        }
        return nil
    }
}
