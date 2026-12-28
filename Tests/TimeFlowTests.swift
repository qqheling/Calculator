import Foundation

private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
    TimeFlow.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

func testTimeFlow() {
    near(TimeFlow.fraction(.day, at: at(2026, 12, 28, 6)), 0.25, "今天早上 6 点", tolerance: 1e-9)
    near(TimeFlow.fraction(.week, at: at(2026, 12, 28)), 0, "周一零点是一周开始", tolerance: 1e-9)
    near(TimeFlow.fraction(.week, at: at(2026, 12, 27, 12)), 6.5 / 7, "周日中午", tolerance: 1e-9)
    near(TimeFlow.fraction(.month, at: at(2026, 12, 16, 12)), 0.5, "12 月过半", tolerance: 1e-9)
    near(TimeFlow.fraction(.year, at: at(2027, 1, 1)), 0, "元旦归零", tolerance: 1e-9)
    equal(TimeFlow.percent(0.99999), "99.9%", "没走完不显示 100%")
    equal(TimeFlow.percent(0.29), "29.0%", "浮点不多减")
    equal(TimeFlow.percent(1, digits: 0), "100%", "走完")

    let life = LifeSpan(birth: at(2000, 1, 1), years: 80)
    near(life.fraction(at: at(2040, 1, 1)), 0.5, "一半", tolerance: 0.001)
    near(life.fraction(at: at(2090, 1, 1)), 1, "超过不溢出")
    equal(life.weekendsLeft(at: at(2090, 1, 1)), 0, "周末不为负")

    var h = HolidayCalendar()
    expect(h.merge(json: Data("""
    {"days":[{"name":"元旦","date":"2027-01-01","isOffDay":true},{"name":"元旦","date":"2027-01-02","isOffDay":true},
    {"name":"元旦","date":"2027-01-03","isOffDay":true},{"name":"春节","date":"2027-01-31","isOffDay":false},
    {"name":"春节","date":"2027-02-05","isOffDay":true}]}
    """.utf8)), "解析放假安排")
    equal(h.holiday(at: at(2026, 12, 28, 15)), .init(name: "元旦", daysAway: 4, length: 3), "离元旦 4 天")
    equal(h.holiday(at: at(2027, 1, 2)), .init(name: "元旦", daysAway: 0, length: 2), "假期中还剩 2 天")
    equal(h.holiday(at: at(2027, 1, 4))?.name, "春节", "元旦后是春节")
    equal(HolidayCalendar().holiday(at: at(2027, 1, 1)), nil, "没有数据")
    equal(h.workdaysUntilRest(from: at(2026, 12, 28)), 4, "周一到元旦上 4 天班")
    equal(h.workdaysUntilRest(from: at(2027, 1, 31)), 6 - 1, "周日调休上班，到周五放假")
    equal(h.restText(at: at(2027, 1, 2)), "今天休息", "假期休息")

    let events = [
        CountdownEvent(name: "生日", date: at(1990, 1, 5), yearly: true),
        CountdownEvent(name: "考试", date: at(2026, 12, 30), yearly: false),
        CountdownEvent(name: "过去的", date: at(2026, 12, 1), yearly: false),
        CountdownEvent(name: "今天", date: at(2026, 12, 28, 20), yearly: false),
    ]
    let up = CountdownEvent.upcoming(events, from: at(2026, 12, 28, 23))
    equal(up.map(\.event.name), ["今天", "考试", "生日"], "倒数日排序，过去的不显示")
    equal(up.map(\.days), [0, 2, 8], "倒数日天数")

    let s = LedgerSummary.make([
        (at(2026, 12, 28, 9), 20, false, "餐饮"), (at(2026, 12, 3), 100, false, "购物"), (at(2026, 12, 4), 15, false, "餐饮"),
        (at(2026, 12, 5), 5000, true, "工资"), (at(2026, 11, 30), 999, false, "购物"),
    ], now: at(2026, 12, 28, 10))
    near(s.expense, 135, "本月支出"); near(s.income, 5000, "本月收入"); near(s.today, 20, "今日支出")
    equal(s.top.map(\.name), ["购物", "餐饮"], "支出最多的分类")
    near(s.valid(at: at(2026, 12, 29)).today, 0, "第二天今日归零")
    near(s.valid(at: at(2026, 12, 29)).expense, 135, "第二天本月不变")
    near(s.valid(at: at(2027, 1, 1)).expense, 0, "跨月清零")
}
