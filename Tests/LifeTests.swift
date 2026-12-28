import Foundation

private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
    BirthMath.gregorian.date(from: DateComponents(year: y, month: m, day: d))!
}
private func text(_ d: Date?) -> String {
    guard let d else { return "nil" }
    let c = BirthMath.gregorian.dateComponents([.year, .month, .day], from: d)
    return "\(c.year!)-\(c.month!)-\(c.day!)"
}

func testLife() {
    // 存款
    near(DepositMath.fixed(principal: 10_000, ratePercent: 1.25, months: 36, times: 1), 10_375, "三年定期")
    near(DepositMath.fixed(principal: 10_000, ratePercent: 1, months: 12, times: 2), 10_201, "自动转存")
    near(DepositMath.demand(principal: 10_000, ratePercent: 0.05, months: 12), 10_005.0009, "活期")

    // 阶梯电价
    let tiers = [PowerTier(upTo: 240, price: 0.5), PowerTier(upTo: 400, price: 0.6), PowerTier(upTo: .infinity, price: 0.8)]
    near(PowerMath.bill(usage: 500, tiers: tiers).reduce(0) { $0 + $1.cost }, 120 + 96 + 80, "三档电费")
    near(PowerMath.bill(usage: 100, tiers: tiers).reduce(0) { $0 + $1.cost }, 50, "只到第一档")

    // 延迟退休：对照人社部公布的对照表
    func retire(_ y: Int, _ m: Int, _ g: RetireGroup) -> String {
        let r = RetireMath.calculate(birthYear: y, birthMonth: m, group: g)
        return "\(r.ageYears)岁\(r.ageMonths)月 \(r.year)-\(r.month)"
    }
    equal(retire(1964, 12, .male), "60岁0月 2024-12", "男 1964.12 不延迟")
    equal(retire(1965, 1, .male), "60岁1月 2025-2", "男 1965.1")
    equal(retire(1965, 5, .male), "60岁2月 2025-7", "男 1965.5")
    equal(retire(1976, 9, .male), "63岁0月 2039-9", "男 1976.9")
    equal(retire(1990, 6, .male), "63岁0月 2053-6", "男 1990.6")
    equal(retire(1981, 9, .female55), "58岁0月 2039-9", "女 55 档 1981.9")
    equal(retire(1975, 1, .female50), "50岁1月 2025-2", "女 50 档 1975.1")
    equal(retire(1984, 11, .female50), "55岁0月 2039-11", "女 50 档 1984.11")
    let r = RetireMath.calculate(birthYear: 1990, birthMonth: 6, group: .male)
    equal("\(r.earliestYear)-\(r.earliestMonth) \(r.latestYear)-\(r.latestMonth)", "2050-6 2056-6", "弹性退休区间")
    equal(r.minContributionMonths, 240, "最低缴费 20 年")
    equal(RetireMath.calculate(birthYear: 1969, birthMonth: 6, group: .male).minContributionMonths, 186, "2030 年缴费 15 年半")

    // 生肖按春节换，星座边界
    equal(BirthMath.zodiac(day(2024, 2, 9)), "兔", "2024 除夕")
    equal(BirthMath.zodiac(day(2024, 2, 10)), "龙", "2024 春节")
    equal(BirthMath.constellation(day(2000, 1, 19)), "摩羯座", "1.19")
    equal(BirthMath.constellation(day(2000, 1, 20)), "水瓶座", "1.20")
    equal(BirthMath.constellation(day(2000, 12, 22)), "摩羯座", "12.22")

    // 生日
    equal(text(BirthMath.nextSolar(birth: day(1990, 3, 5), from: day(2026, 3, 5))), "2026-3-5", "生日当天")
    equal(text(BirthMath.nextSolar(birth: day(1990, 3, 5), from: day(2026, 3, 6))), "2027-3-5", "过了算明年")
    equal(text(BirthMath.nextSolar(birth: day(2000, 2, 29), from: day(2026, 1, 1))), "2026-2-28", "2 月 29 日")
    equal(text(BirthMath.nextLunar(birth: day(2024, 2, 10), from: day(2025, 12, 28))), "2026-2-17", "农历正月初一")
    equal(text(BirthMath.nextLunar(birth: day(2024, 9, 17), from: day(2026, 1, 1))), "2026-9-25", "农历八月十五")
    equal(text(BirthMath.nextLunar(birth: day(2024, 2, 9), from: day(2026, 1, 1))), "2026-2-16", "生在年三十，次年只有二十九")
}
