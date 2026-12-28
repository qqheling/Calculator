import Foundation

/// 「时光流年」的计算：今天、本周、本月、今年过了多少，下次休息和放假还有几天。App 和小组件共用
enum TimeFlow {
    /// 周一作为一周第一天
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }()

    enum Span: String, CaseIterable, Identifiable {
        case day = "今天", week = "本周", month = "本月", year = "今年"
        var id: String { rawValue }

        var component: Calendar.Component {
            switch self {
            case .day: return .day
            case .week: return .weekOfYear
            case .month: return .month
            case .year: return .year
            }
        }
    }

    static func fraction(_ span: Span, at now: Date, calendar: Calendar = TimeFlow.calendar) -> Double {
        guard let i = calendar.dateInterval(of: span.component, for: now), i.duration > 0 else { return 0 }
        return min(max(now.timeIntervalSince(i.start) / i.duration, 0), 1)
    }

    /// 向下取整，没走完就不会显示 100%
    static func percent(_ f: Double, digits: Int = 1) -> String {
        let k = pow(10, Double(digits))
        return String(format: "%.\(digits)f%%", (f * 100 * k + 1e-9).rounded(.down) / k)
    }

    static func days(from a: Date, to b: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
    }
}

/// 我的时光：生日和按多少岁计
struct LifeSpan: Codable, Equatable {
    static let defaultYears = 80
    var birth: Date
    var years: Int

    var end: Date { TimeFlow.calendar.date(byAdding: .year, value: years, to: birth) ?? birth }

    func fraction(at now: Date) -> Double {
        let total = end.timeIntervalSince(birth)
        return total > 0 ? min(max(now.timeIntervalSince(birth) / total, 0), 1) : 0
    }

    func weekendsLeft(at now: Date) -> Int { max(TimeFlow.days(from: now, to: end) / 7, 0) }
}

/// 法定节假日和调休
struct HolidayCalendar {
    /// yyyy-MM-dd → (节日名, 是否放假)
    var days: [String: (String, Bool)] = [:]

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(_ d: Date) -> String { formatter.string(from: d) }

    func isRest(_ d: Date) -> Bool {
        if let (_, off) = days[Self.key(d)] { return off }
        let w = TimeFlow.calendar.component(.weekday, from: d)
        return w == 1 || w == 7
    }

    private func day(_ n: Int, after d: Date) -> Date {
        TimeFlow.calendar.date(byAdding: .day, value: n, to: TimeFlow.calendar.startOfDay(for: d)) ?? d
    }

    /// 从今天算起还要上几天班才休息；今天休息返回 0
    func workdaysUntilRest(from now: Date) -> Int {
        (0..<30).first { isRest(day($0, after: now)) } ?? 0
    }

    var restText: String { restText(at: Date()) }
    func restText(at now: Date) -> String {
        let n = workdaysUntilRest(from: now)
        if n == 0 { return "今天休息" }
        return n == 1 ? "明天就休息" : "再上 \(n) 天班休息"
    }

    struct Holiday: Equatable {
        var name: String
        /// 离放假还有几天，0 表示正在放
        var daysAway: Int
        /// 还没放：总共放几天；正在放：含今天还剩几天
        var length: Int
    }

    /// 正在放或最近的下一个法定假期；没有数据返回 nil
    func holiday(at now: Date) -> Holiday? {
        guard let start = (0..<400).first(where: { days[Self.key(day($0, after: now))]?.1 == true }),
              let name = days[Self.key(day(start, after: now))]?.0 else { return nil }
        var length = 0
        while let d = days[Self.key(day(start + length, after: now))], d.1, d.0 == name { length += 1 }
        return Holiday(name: name, daysAway: start, length: length)
    }

    // MARK: 读取

    private struct YearFile: Decodable {
        struct Day: Decodable { let name, date: String; let isOffDay: Bool }
        let days: [Day]
    }

    mutating func merge(json: Data) -> Bool {
        guard let file = try? JSONDecoder().decode(YearFile.self, from: json) else { return false }
        for d in file.days { days[d.date] = (d.name, d.isOffDay) }
        return true
    }

    /// 小组件用：先读缓存，缺的年份再联网取。次年的安排一般 11 月公布，取不到就下次再试
    static func load(at now: Date) async -> HolidayCalendar {
        var result = HolidayCalendar()
        let year = TimeFlow.calendar.component(.year, from: now)
        for y in [year, year + 1] {
            let key = "holiday.cn.\(y)"
            if let cached = UserDefaults.standard.data(forKey: key), result.merge(json: cached) { continue }
            guard let url = URL(string: "https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(y).json"),
                  let (data, response) = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10)),
                  (response as? HTTPURLResponse)?.statusCode == 200, result.merge(json: data) else { continue }
            UserDefaults.standard.set(data, forKey: key)
        }
        return result
    }
}
