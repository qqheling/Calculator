import Foundation

/// 倒数日
struct CountdownEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var date: Date
    var yearly: Bool

    /// 每年重复的算到下一次；不重复的就是原日期（可能已过）
    func next(from now: Date) -> Date {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: now), d = cal.startOfDay(for: date)
        guard yearly, d < today else { return d }
        var comps = cal.dateComponents([.month, .day], from: d)
        comps.year = cal.component(.year, from: today)
        var next = cal.date(from: comps) ?? d
        if next < today {
            comps.year! += 1
            next = cal.date(from: comps) ?? d
        }
        return next
    }

    /// 还没到的排前面、近的在前；已经过去的不要
    static func upcoming(_ list: [CountdownEvent], from now: Date) -> [(event: CountdownEvent, days: Int)] {
        list.map { ($0, TimeFlow.days(from: now, to: $0.next(from: now))) }
            .filter { $0.1 >= 0 }
            .sorted { $0.1 < $1.1 }
    }
}

/// 给小组件看的本月记账汇总
struct LedgerSummary: Codable, Equatable {
    struct Category: Codable, Equatable { var name: String; var total: Double }

    var month: String           // yyyy-MM
    var day: String             // yyyy-MM-dd，今日支出对应的日期
    var expense, income, today: Double
    var top: [Category]

    static func make(_ rows: [(date: Date, amount: Double, isIncome: Bool, category: String)], now: Date) -> LedgerSummary {
        let day = HolidayCalendar.key(now), month = String(day.prefix(7))
        let current = rows.filter { HolidayCalendar.key($0.date).hasPrefix(month) }
        let out = current.filter { !$0.isIncome }
        let top = Dictionary(grouping: out, by: { $0.category })
            .map { Category(name: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { ($0.total, $1.name) > ($1.total, $0.name) }
        return LedgerSummary(
            month: month, day: day,
            expense: out.reduce(0) { $0 + $1.amount },
            income: current.filter(\.isIncome).reduce(0) { $0 + $1.amount },
            today: out.filter { HolidayCalendar.key($0.date) == day }.reduce(0) { $0 + $1.amount },
            top: Array(top.prefix(3)))
    }

    /// 跨天、跨月后旧数据归零，不显示上个月的数
    func valid(at now: Date) -> LedgerSummary {
        let d = HolidayCalendar.key(now), m = String(d.prefix(7))
        if m != month { return LedgerSummary(month: m, day: d, expense: 0, income: 0, today: 0, top: []) }
        var s = self
        if d != day { s.day = d; s.today = 0 }
        return s
    }
}
