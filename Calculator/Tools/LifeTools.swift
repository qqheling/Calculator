import SwiftUI

// MARK: - 存款利息

struct DepositView: View {
    @AppStorage("deposit.principal") private var principal = "10000"
    @AppStorage("deposit.term") private var term = 12
    @AppStorage("deposit.rate") private var rate = "0.95"
    @AppStorage("deposit.times") private var times = 1
    @AppStorage("deposit.demandRate") private var demandRate = "0.05"

    /// (月数, 名称, 参考年利率)
    private static let terms: [(Int, String, String)] = [
        (3, "3 个月", "0.65"), (6, "6 个月", "0.85"), (12, "1 年", "0.95"),
        (24, "2 年", "1.05"), (36, "3 年", "1.25"), (60, "5 年", "1.3"),
    ]

    var body: some View {
        Form {
            Section {
                NumberField(title: "存款金额", text: $principal, unit: "元")
                Picker("定期期限", selection: $term) {
                    ForEach(Self.terms, id: \.0) { Text($0.1).tag($0.0) }
                }
                NumberField(title: "定期年利率", text: $rate, unit: "%")
                Stepper(value: $times, in: 1...20) {
                    HStack {
                        Text("连续存")
                        Spacer()
                        Text("\(times) 期").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                NumberField(title: "活期年利率", text: $demandRate, unit: "%")
            } footer: {
                Text("切换期限会填入参考利率（2025 年 5 月国有大行挂牌价）。各银行不同且会调整，请按实际填写。")
            }
            .onChange(of: term) { t in
                if let r = Self.terms.first(where: { $0.0 == t }) { rate = r.2 }
            }

            if let p = principal.number, p > 0, let r = rate.number, r >= 0 {
                let total = DepositMath.fixed(principal: p, ratePercent: r, months: term, times: times)
                let months = term * times
                let demand = DepositMath.demand(principal: p, ratePercent: demandRate.number ?? 0, months: months)
                Section("存满 \(duration(months))") {
                    ResultRow(title: "到期能拿", value: Fmt.money(total), emphasized: true)
                    ResultRow(title: "定期利息", value: Fmt.money(total - p))
                    ResultRow(title: "平均每月利息", value: Fmt.money((total - p) / Double(months)))
                    ResultRow(title: "活期利息", value: Fmt.money(demand - p))
                    ResultRow(title: "定期比活期多", value: Fmt.money(total - demand))
                }
                Section {
                    Text("提前支取时，取出的部分通常全部按活期计息：存到一半取出，大约只有 \(Fmt.money(DepositMath.demand(principal: p, ratePercent: demandRate.number ?? 0, months: term / 2) - p)) 元利息。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .keyboardDoneButton()
    }

    private func duration(_ m: Int) -> String {
        let y = m / 12, r = m % 12
        return (y > 0 ? "\(y) 年" : "") + (y > 0 && r > 0 ? " " : "") + (r > 0 ? "\(r) 个月" : "")
    }
}

// MARK: - 油耗电费

struct EnergyView: View {
    private enum Mode: String, CaseIterable { case fuel = "油车", ev = "电车", home = "家庭电费" }

    @AppStorage("energy.mode") private var modeRaw = Mode.fuel.rawValue
    @AppStorage("energy.km") private var km = ""
    @AppStorage("energy.liters") private var liters = ""
    @AppStorage("energy.oilPrice") private var oilPrice = "7.5"
    @AppStorage("energy.kwh") private var kwh = ""
    @AppStorage("energy.evPrice") private var evPrice = "0.6"
    @AppStorage("energy.trip") private var trip = ""

    @AppStorage("energy.usage") private var usage = ""
    @AppStorage("energy.limit1") private var limit1 = "240"
    @AppStorage("energy.limit2") private var limit2 = "400"
    @AppStorage("energy.price1") private var price1 = "0.4883"
    @AppStorage("energy.price2") private var price2 = "0.5383"
    @AppStorage("energy.price3") private var price3 = "0.7883"

    var body: some View {
        Form {
            Picker("类型", selection: $modeRaw) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            switch Mode(rawValue: modeRaw) ?? .fuel {
            case .fuel: car(amountTitle: "加油量", amount: $liters, unit: "升", priceTitle: "油价", price: $oilPrice, result: "百公里油耗")
            case .ev: car(amountTitle: "充电量", amount: $kwh, unit: "度", priceTitle: "电价", price: $evPrice, result: "百公里电耗")
            case .home: home
            }
        }
        .keyboardDoneButton()
    }

    @ViewBuilder
    private func car(amountTitle: String, amount: Binding<String>, unit: String,
                     priceTitle: String, price: Binding<String>, result: String) -> some View {
        Section {
            NumberField(title: "行驶里程", text: $km, unit: "公里")
            NumberField(title: amountTitle, text: amount, unit: unit)
            NumberField(title: priceTitle, text: price, unit: "元/\(unit)")
            NumberField(title: "打算再开", text: $trip, unit: "公里")
        } footer: {
            Text("最准的办法：加满（充满）后清零里程，下次再加满（充满）时，填这段里程和这次加的量。")
        }
        if let k = km.number, k > 0, let a = amount.wrappedValue.number, a > 0 {
            let perKm = a / k
            Section("结果") {
                ResultRow(title: result, value: "\(Fmt.num(perKm * 100)) \(unit)", emphasized: true)
                if let p = price.wrappedValue.number {
                    ResultRow(title: "每公里花费", value: "\(Fmt.num(perKm * p, 3)) 元")
                    ResultRow(title: "这段路花费", value: "\(Fmt.money(a * p)) 元")
                    if let t = trip.number, t > 0 {
                        ResultRow(title: "再开 \(Fmt.num(t)) 公里", value: "\(Fmt.num(perKm * t)) \(unit)，\(Fmt.money(perKm * t * p)) 元")
                    }
                }
            }
        }
    }

    private var tiers: [PowerTier]? {
        guard let a = limit1.number, let b = limit2.number, b >= a, a >= 0,
              let p1 = price1.number, let p2 = price2.number, let p3 = price3.number else { return nil }
        return [PowerTier(upTo: a, price: p1), PowerTier(upTo: b, price: p2), PowerTier(upTo: .infinity, price: p3)]
    }

    @ViewBuilder
    private var home: some View {
        Section {
            NumberField(title: "本月用电", text: $usage, unit: "度")
        }
        Section {
            NumberField(title: "第一档到", text: $limit1, unit: "度")
            NumberField(title: "第一档电价", text: $price1, unit: "元")
            NumberField(title: "第二档到", text: $limit2, unit: "度")
            NumberField(title: "第二档电价", text: $price2, unit: "元")
            NumberField(title: "第三档电价", text: $price3, unit: "元")
        } header: {
            Text("阶梯电价")
        } footer: {
            Text("各地标准不同，有的按年累计分档。默认值仅作示例，请按当地电费单修改，改完会记住。")
        }
        if let u = usage.number, u > 0 {
            if let tiers {
                let bill = PowerMath.bill(usage: u, tiers: tiers)
                let total = bill.reduce(0) { $0 + $1.cost }
                Section("结果") {
                    ResultRow(title: "电费", value: "\(Fmt.money(total)) 元", emphasized: true)
                    ResultRow(title: "平均每度", value: "\(Fmt.num(total / u, 4)) 元")
                    ForEach(bill.indices, id: \.self) { i in
                        if bill[i].used > 0 {
                            ResultRow(title: "第\(["一", "二", "三"][i])档 \(Fmt.num(bill[i].used)) 度", value: "\(Fmt.money(bill[i].cost)) 元")
                        }
                    }
                }
            } else {
                Text("请填好各档上限和电价，第二档上限不能小于第一档").foregroundStyle(.red)
            }
        }
    }
}

// MARK: - 单价比较

struct UnitPriceView: View {
    private struct Item: Identifiable {
        let id = UUID()
        var price = ""
        var amount = ""
        var unit: GoodsUnit = .g
        var count = "1"

        /// 每基准单位（克、毫升、个）的价格
        var perBase: Double? {
            guard let p = price.number, p > 0, let a = amount.number, a > 0, let c = count.number, c > 0 else { return nil }
            return p / (a * unit.factor * c)
        }
    }

    @State private var items = [Item(), Item()]

    var body: some View {
        let kinds = Set(items.filter { $0.perBase != nil }.map(\.unit.kind))
        let comparable = kinds.count == 1
        let best = comparable ? items.compactMap(\.perBase).min() : nil

        Form {
            ForEach($items) { $item in
                let i = items.firstIndex { $0.id == item.id } ?? 0
                Section("商品 \(i + 1)") {
                    NumberField(title: "总价", text: $item.price, unit: "元")
                    HStack {
                        NumberField(title: "每件净含量", text: $item.amount)
                        Picker("单位", selection: $item.unit) {
                            ForEach(GoodsUnit.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                    }
                    NumberField(title: "件数", text: $item.count, unit: "件")
                    if let u = item.perBase {
                        let (base, label) = item.unit.displayBase
                        let isBest = best.map { u <= $0 * 1.000001 } ?? false
                        ResultRow(title: isBest && items.compactMap(\.perBase).count > 1 ? "✅ 最划算" : "单价",
                                  value: "\(Fmt.num(u * base, 3)) \(label)", emphasized: isBest)
                        if let best, !isBest {
                            Text("比最划算的贵 \(Fmt.percent(u / best - 1, 1))").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    if items.count > 2 {
                        Button("删除这个商品", role: .destructive) { items.removeAll { $0.id == item.id } }
                    }
                }
            }
            Section {
                Button {
                    // 单位跟着上一个走，少选一次
                    items.append(Item(unit: items.last?.unit ?? .g))
                } label: { Label("再加一个商品", systemImage: "plus") }
                    .disabled(items.count >= 10)
            } footer: {
                Text(kinds.count > 1 ? "重量、容量和个数之间不能直接比较，请选同一类单位。"
                                     : "例：一箱 24 盒、每盒 250 毫升，净含量填 250 毫升，件数填 24，总价填整箱价格。")
            }
        }
        .keyboardDoneButton()
    }
}

// MARK: - 退休年龄

struct RetireView: View {
    @AppStorage("retire.group") private var groupRaw = RetireGroup.male.rawValue
    @AppStorage("retire.year") private var year = 1985
    @AppStorage("retire.month") private var month = 1

    var body: some View {
        let group = RetireGroup(rawValue: groupRaw) ?? .male
        let r = RetireMath.calculate(birthYear: year, birthMonth: month, group: group)
        let now = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: Date())
        let left = (r.year * 12 + r.month) - ((now.year ?? 0) * 12 + (now.month ?? 0))

        Form {
            Section {
                Picker("类型", selection: $groupRaw) {
                    ForEach(RetireGroup.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
                }
                Picker("出生年份", selection: $year) {
                    ForEach((1950...2010).reversed(), id: \.self) { Text(verbatim: "\($0) 年").tag($0) }
                }
                Picker("出生月份", selection: $month) {
                    ForEach(1...12, id: \.self) { Text("\($0) 月").tag($0) }
                }
            }
            Section("结果") {
                ResultRow(title: "退休时间", value: "\(r.year) 年 \(r.month) 月", emphasized: true)
                ResultRow(title: "退休年龄", value: age(r.ageYears, r.ageMonths))
                ResultRow(title: "比原来延迟", value: r.delayMonths == 0 ? "不延迟" : "\(r.delayMonths) 个月")
                ResultRow(title: left > 0 ? "还有" : "状态", value: left > 0 ? span(left) : "已到退休时间")
            }
            Section {
                ResultRow(title: "最早可以", value: "\(r.earliestYear) 年 \(r.earliestMonth) 月")
                ResultRow(title: "最晚可以", value: "\(r.latestYear) 年 \(r.latestMonth) 月")
                ResultRow(title: "养老金最低缴费", value: age(r.minContributionMonths / 12, r.minContributionMonths % 12).replacingOccurrences(of: "岁", with: "年"))
            } header: {
                Text("弹性退休")
            } footer: {
                Text("按 2025 年 1 月 1 日起施行的渐进式延迟退休办法计算。提前退休最多 3 年且不早于原退休年龄，还要达到最低缴费年限；延后最多 3 年，需与单位协商一致。最低缴费年限按法定退休当年计算。特殊工种、病退等情况不适用，以当地人社部门为准。")
            }
        }
    }

    private func age(_ y: Int, _ m: Int) -> String { m == 0 ? "\(y) 岁" : "\(y) 岁 \(m) 个月" }
    private func span(_ m: Int) -> String { m >= 12 ? "\(m / 12) 年 \(m % 12) 个月" : "\(m) 个月" }
}

// MARK: - 年龄生日

struct BirthdayView: View {
    @AppStorage("birthday.date") private var stored = BirthMath.gregorian
        .date(from: DateComponents(year: 1995, month: 1, day: 1))!.timeIntervalSince1970

    private static let lunarFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = BirthMath.chinese
        f.locale = Locale(identifier: "zh_CN")
        f.dateStyle = .long
        return f
    }()

    var body: some View {
        let cal = BirthMath.gregorian
        let birth = Date(timeIntervalSince1970: stored)
        let today = cal.startOfDay(for: Date())
        let from = cal.startOfDay(for: birth)
        let age = cal.dateComponents([.year, .month, .day], from: from, to: today)
        let lived = cal.dateComponents([.day], from: from, to: today).day ?? 0

        Form {
            Section {
                DatePicker("出生日期", selection: Binding(get: { birth }, set: { stored = $0.timeIntervalSince1970 }),
                           in: ...Date(), displayedComponents: .date)
            }
            Section("年龄") {
                ResultRow(title: "周岁", value: "\(age.year ?? 0) 岁", emphasized: true)
                ResultRow(title: "精确年龄", value: "\(age.year ?? 0) 年 \(age.month ?? 0) 个月 \(age.day ?? 0) 天")
                ResultRow(title: "来到世界", value: "第 \(Fmt.num(Double(lived + 1), 0)) 天")
                ResultRow(title: "生肖", value: BirthMath.zodiac(birth))
                ResultRow(title: "星座", value: BirthMath.constellation(birth))
                ResultRow(title: "农历生日", value: Self.lunarFormatter.string(from: BirthMath.noon(birth)))
            }
            Section {
                next("下次公历生日", BirthMath.nextSolar(birth: birth, from: today), today)
                if let lunar = BirthMath.nextLunar(birth: birth, from: today) {
                    next("下次农历生日", lunar, today)
                }
                let milestone = (lived + 1000) / 1000 * 1000
                if let d = cal.date(byAdding: .day, value: milestone - 1, to: from) {
                    next("第 \(milestone) 天", d, today)
                }
            } header: {
                Text("纪念日")
            } footer: {
                Text("生肖按农历年划分。生在农历三十而当月没有三十的，按二十九算；闰月生日按同名的平月算。想随时看倒计时，可以到「日期 → 倒数日」添加。")
            }
        }
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }

    private func next(_ title: String, _ date: Date, _ today: Date) -> some View {
        let d = BirthMath.gregorian.dateComponents([.day], from: today, to: date).day ?? 0
        let text = date.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN")))
        return ResultRow(title: title, value: d == 0 ? "\(text)（今天）" : d < 0 ? text : "\(text)（还有 \(d) 天）")
    }
}
