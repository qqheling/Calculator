import SwiftUI

// MARK: - 房贷（商业 / 公积金 / 组合 + 提前还款）

enum RepayMethod: String, CaseIterable { case annuity = "等额本息", linear = "等额本金" }

struct LoanRow: Identifiable {
    let id: Int
    var payment, principal, interest, remaining: Double
}

enum LoanMath {
    /// 生成还款计划。linearPrincipal：等额本金时每月固定还的本金（缩短年限时沿用原值）
    static func schedule(principal p: Double, monthlyRate i: Double, months n: Int,
                         method: RepayMethod, linearPrincipal: Double? = nil) -> [LoanRow] {
        guard p > 0, n > 0 else { return [] }
        var rows: [LoanRow] = []
        var remaining = p
        switch method {
        case .annuity:
            let m = i == 0 ? p / Double(n) : p * i * pow(1 + i, Double(n)) / (pow(1 + i, Double(n)) - 1)
            for k in 1...n {
                let interest = remaining * i
                let principal = min(m - interest, remaining)
                remaining = max(remaining - principal, 0)
                rows.append(LoanRow(id: k, payment: principal + interest, principal: principal, interest: interest, remaining: remaining))
            }
        case .linear:
            let pp = linearPrincipal ?? p / Double(n)
            var k = 0
            while remaining > 0.005 && k < 1200 {
                k += 1
                let interest = remaining * i
                let principal = min(pp, remaining)
                remaining -= principal
                rows.append(LoanRow(id: k, payment: principal + interest, principal: principal, interest: interest, remaining: max(remaining, 0)))
            }
        }
        return rows
    }

    /// 等额本息保持月供不变时，还清 p 需要的期数
    static func monthsToRepay(principal p: Double, monthlyRate i: Double, payment m: Double) -> Int? {
        guard p > 0 else { return 0 }
        if i == 0 { return Int((p / m).rounded(.up)) }
        let x = 1 - p * i / m
        guard x > 0 else { return nil }
        return Int((-log(x) / log(1 + i)).rounded(.up))
    }

    /// 把几笔贷款的计划按期相加（组合贷）
    static func combine(_ a: [LoanRow], _ b: [LoanRow]) -> [LoanRow] {
        let n = max(a.count, b.count)
        return (0..<n).map { k in
            let x = k < a.count ? a[k] : LoanRow(id: k + 1, payment: 0, principal: 0, interest: 0, remaining: 0)
            let y = k < b.count ? b[k] : LoanRow(id: k + 1, payment: 0, principal: 0, interest: 0, remaining: 0)
            return LoanRow(id: k + 1, payment: x.payment + y.payment, principal: x.principal + y.principal,
                           interest: x.interest + y.interest, remaining: x.remaining + y.remaining)
        }
    }
}

struct MortgageView: View {
    private enum Kind: String, CaseIterable { case commercial = "商业贷款", fund = "公积金", combo = "组合贷款" }
    private enum PrepayMode: String, CaseIterable { case shorten = "缩短年限", reduce = "减少月供" }

    @AppStorage("loan.kind") private var kindRaw = Kind.commercial.rawValue
    @AppStorage("loan.amount") private var amount = "100"          // 商业，万元
    @AppStorage("loan.rate") private var rate = "3.05"
    @AppStorage("loan.fundAmount") private var fundAmount = "60"   // 公积金，万元
    @AppStorage("loan.fundRate") private var fundRate = "2.6"
    @AppStorage("loan.years") private var years = 30
    @State private var method: RepayMethod = .annuity
    @State private var showSchedule = false

    @State private var showPrepay = false
    @State private var paidMonths = "24"
    @State private var prepayAmount = "20"     // 万元
    @State private var prepayMode: PrepayMode = .shorten

    private var kind: Kind { Kind(rawValue: kindRaw) ?? .commercial }
    private var months: Int { years * 12 }

    /// 参与计算的贷款：(本金, 月利率)
    private var loans: [(Double, Double)] {
        var out: [(Double, Double)] = []
        if kind != .fund, let a = amount.number, a > 0, let r = rate.number { out.append((a * 10_000, r / 1200)) }
        if kind != .commercial, let a = fundAmount.number, a > 0, let r = fundRate.number { out.append((a * 10_000, r / 1200)) }
        return out
    }

    private var schedule: [LoanRow] {
        loans.map { LoanMath.schedule(principal: $0.0, monthlyRate: $0.1, months: months, method: method) }
            .reduce([]) { $0.isEmpty ? $1 : LoanMath.combine($0, $1) }
    }

    var body: some View {
        Form {
            Section {
                Picker("贷款类型", selection: $kindRaw) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                if kind != .fund {
                    NumberField(title: kind == .combo ? "商业贷款" : "贷款金额", text: $amount, unit: "万元")
                    NumberField(title: "商贷年利率", text: $rate, unit: "%")
                }
                if kind != .commercial {
                    NumberField(title: kind == .combo ? "公积金贷款" : "贷款金额", text: $fundAmount, unit: "万元")
                    NumberField(title: "公积金年利率", text: $fundRate, unit: "%")
                }
                Stepper(value: $years, in: 1...40) {
                    HStack {
                        Text("贷款年限")
                        Spacer()
                        Text("\(years) 年（\(months) 期）").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                Picker("还款方式", selection: $method) {
                    ForEach(RepayMethod.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("利率请按合同填写。公积金利率默认 2.6%（首套 5 年以上），各地可能不同。")
            }

            let rows = schedule
            if let first = rows.first, let last = rows.last {
                let totalInterest = rows.reduce(0) { $0 + $1.interest }
                let principal = loans.reduce(0) { $0 + $1.0 }
                Section("结果") {
                    if method == .annuity {
                        ResultRow(title: "每月月供", value: Fmt.money(first.payment), emphasized: true)
                    } else {
                        ResultRow(title: "首月月供", value: Fmt.money(first.payment), emphasized: true)
                        ResultRow(title: "末月月供", value: Fmt.money(last.payment))
                        ResultRow(title: "每月递减", value: Fmt.money(rows.count > 1 ? rows[0].payment - rows[1].payment : 0))
                    }
                    ResultRow(title: "贷款总额", value: Fmt.money(principal))
                    ResultRow(title: "支付利息", value: Fmt.money(totalInterest))
                    ResultRow(title: "还款总额", value: Fmt.money(principal + totalInterest))
                }

                prepaySection

                Section {
                    DisclosureGroup("还款明细（\(rows.count) 期）", isExpanded: $showSchedule) {
                        ForEach(rows) { row in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("第 \(row.id) 期").bold()
                                    Text("（第 \((row.id - 1) / 12 + 1) 年）").foregroundStyle(.secondary)
                                    Spacer()
                                    Text(Fmt.money(row.payment)).bold()
                                }
                                HStack {
                                    Text("本金 \(Fmt.money(row.principal))")
                                    Spacer()
                                    Text("利息 \(Fmt.money(row.interest))")
                                }
                                .font(.caption).foregroundStyle(.secondary)
                                Text("剩余本金 \(Fmt.money(row.remaining))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .monospacedDigit()
                        }
                    }
                }
            }
        }
        .keyboardDoneButton()
    }

    // MARK: 提前还款

    @ViewBuilder
    private var prepaySection: some View {
        Section {
            DisclosureGroup("提前还款计算", isExpanded: $showPrepay) {
                NumberField(title: "已还期数", text: $paidMonths, unit: "期", keyboard: .numberPad)
                NumberField(title: "提前还款", text: $prepayAmount, unit: "万元")
                Picker("还款后", selection: $prepayMode) {
                    ForEach(PrepayMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if let r = prepayResult {
                    if let err = r.error {
                        Text(err).foregroundStyle(.red)
                    } else {
                        ResultRow(title: "当前剩余本金", value: Fmt.money(r.remainingBefore))
                        ResultRow(title: "原剩余利息", value: Fmt.money(r.interestBefore))
                        ResultRow(title: "还款后剩余利息", value: Fmt.money(r.interestAfter))
                        ResultRow(title: "节省利息", value: Fmt.money(r.interestBefore - r.interestAfter), emphasized: true)
                        ResultRow(title: "新月供", value: Fmt.money(r.newPayment))
                        ResultRow(title: "剩余期数", value: "\(r.monthsBefore) 期 → \(r.monthsAfter) 期")
                        if r.monthsBefore > r.monthsAfter {
                            let d = r.monthsBefore - r.monthsAfter
                            ResultRow(title: "缩短", value: "\(d / 12) 年 \(d % 12) 个月")
                        }
                    }
                }
            }
        } footer: {
            if showPrepay {
                Text(kind == .combo ? "组合贷款的提前还款按先还商业贷款计算。" : "按提前还款后从下一期开始重新计算。")
            }
        }
    }

    private struct PrepayResult {
        var error: String?
        var remainingBefore = 0.0, interestBefore = 0.0, interestAfter = 0.0, newPayment = 0.0
        var monthsBefore = 0, monthsAfter = 0
    }

    private var prepayResult: PrepayResult? {
        guard showPrepay, let k = Int(paidMonths), let pre = prepayAmount.number else { return nil }
        guard k >= 0, k < months else { return PrepayResult(error: "已还期数需小于 \(months)") }
        guard let target = loans.first else { return nil }   // 组合贷时第一笔是商贷
        let (p, i) = target
        let full = LoanMath.schedule(principal: p, monthlyRate: i, months: months, method: method)
        let remaining = k == 0 ? p : full[k - 1].remaining
        let rest = Array(full.dropFirst(k))
        let interestBefore = rest.reduce(0) { $0 + $1.interest }
        let prepay = pre * 10_000
        guard prepay < remaining else { return PrepayResult(error: "提前还款金额不少于剩余本金，相当于一次还清") }
        let newP = remaining - prepay
        let left = months - k

        var after: [LoanRow]
        switch (prepayMode, method) {
        case (.reduce, _):
            after = LoanMath.schedule(principal: newP, monthlyRate: i, months: left, method: method)
        case (.shorten, .annuity):
            let m = rest.first?.payment ?? 0
            let n2 = LoanMath.monthsToRepay(principal: newP, monthlyRate: i, payment: m) ?? left
            after = LoanMath.schedule(principal: newP, monthlyRate: i, months: max(n2, 1), method: .annuity)
        case (.shorten, .linear):
            after = LoanMath.schedule(principal: newP, monthlyRate: i, months: left, method: .linear,
                                      linearPrincipal: p / Double(months))
        }
        var r = PrepayResult()
        r.remainingBefore = remaining
        r.interestBefore = interestBefore
        r.interestAfter = after.reduce(0) { $0 + $1.interest }
        r.newPayment = after.first?.payment ?? 0
        r.monthsBefore = left
        r.monthsAfter = after.count
        return r
    }
}

// MARK: - 个税（中国居民工资薪金，累计预扣法 + 年终奖）

struct TaxView: View {
    @AppStorage("tax.salary") private var salary = ""
    @AppStorage("tax.insurance") private var insurance = ""
    @AppStorage("tax.special") private var special = ""
    @AppStorage("tax.other") private var other = ""
    @AppStorage("tax.bonus") private var bonus = ""

    // 五险一金按比例
    @AppStorage("tax.byRatio") private var byRatio = false
    @AppStorage("tax.base") private var base = ""
    @AppStorage("tax.pension") private var pension = "8"
    @AppStorage("tax.medical") private var medical = "2"
    @AppStorage("tax.unemploy") private var unemploy = "0.5"
    @AppStorage("tax.fund") private var fund = "12"

    private static let threshold = 5000.0
    /// 年度综合所得税率表：(累计应纳税所得额上限, 税率, 速算扣除数)
    private static let annualBrackets: [(Double, Double, Double)] = [
        (36_000, 0.03, 0), (144_000, 0.10, 2_520), (300_000, 0.20, 16_920), (420_000, 0.25, 31_920),
        (660_000, 0.30, 52_920), (960_000, 0.35, 85_920), (.infinity, 0.45, 181_920),
    ]
    /// 年终奖单独计税用的月度税率表（按 奖金 ÷ 12 找税率）
    private static let monthlyBrackets: [(Double, Double, Double)] = [
        (3_000, 0.03, 0), (12_000, 0.10, 210), (25_000, 0.20, 1_410), (35_000, 0.25, 2_660),
        (55_000, 0.30, 4_410), (80_000, 0.35, 7_160), (.infinity, 0.45, 15_160),
    ]

    static func annualTax(_ taxable: Double) -> Double {
        guard taxable > 0 else { return 0 }
        let b = annualBrackets.first { taxable <= $0.0 }!
        return taxable * b.1 - b.2
    }

    static func bonusTaxSeparate(_ bonus: Double) -> Double {
        guard bonus > 0 else { return 0 }
        let b = monthlyBrackets.first { bonus / 12 <= $0.0 }!
        return bonus * b.1 - b.2
    }

    private var insuranceAmount: Double {
        if byRatio {
            let b = base.number ?? salary.number ?? 0
            let ratio = [pension, medical, unemploy, fund].compactMap(\.number).reduce(0, +)
            return b * ratio / 100
        }
        return insurance.number ?? 0
    }

    private struct Month: Identifiable {
        let id: Int
        let tax: Double
        let net: Double
    }

    private var monthlyDeduction: Double {
        Self.threshold + insuranceAmount + (special.number ?? 0) + (other.number ?? 0)
    }

    private var months: [Month]? {
        guard let s = salary.number, s > 0 else { return nil }
        let ins = insuranceAmount
        var paid = 0.0
        return (1...12).map { k in
            let cumulative = max(Double(k) * (s - monthlyDeduction), 0)
            let due = max(Self.annualTax(cumulative) - paid, 0)
            paid += due
            return Month(id: k, tax: due, net: s - ins - due)
        }
    }

    var body: some View {
        Form {
            Section {
                NumberField(title: "税前月薪", text: $salary, unit: "元")
                Toggle("五险一金按比例计算", isOn: $byRatio.animation())
                if byRatio {
                    NumberField(title: "缴费基数", text: $base, unit: "元", placeholder: "默认同月薪")
                    NumberField(title: "养老保险", text: $pension, unit: "%")
                    NumberField(title: "医疗保险", text: $medical, unit: "%")
                    NumberField(title: "失业保险", text: $unemploy, unit: "%")
                    NumberField(title: "住房公积金", text: $fund, unit: "%")
                    ResultRow(title: "个人缴纳合计", value: Fmt.money(insuranceAmount))
                } else {
                    NumberField(title: "五险一金（个人）", text: $insurance, unit: "元/月")
                }
                NumberField(title: "专项附加扣除", text: $special, unit: "元/月")
                NumberField(title: "其他扣除", text: $other, unit: "元/月")
            } footer: {
                Text(byRatio
                     ? "个人缴费比例常见为养老 8%、医疗 2%（部分城市另加大病保险）、失业 0.5%、公积金 5%–12%。缴费基数有当地上下限，请按工资条填写。"
                     : "起征点 5000 元/月，按累计预扣法计算。专项附加扣除包括子女教育、房贷利息、住房租金、赡养老人等。")
            }

            if let ms = months, let first = ms.first {
                let totalTax = ms.reduce(0) { $0 + $1.tax }
                let totalNet = ms.reduce(0) { $0 + $1.net }
                Section("工资结果") {
                    ResultRow(title: "1 月个税", value: Fmt.money(first.tax))
                    ResultRow(title: "1 月到手", value: Fmt.money(first.net), emphasized: true)
                    ResultRow(title: "全年个税", value: Fmt.money(totalTax))
                    ResultRow(title: "全年到手", value: Fmt.money(totalNet), emphasized: true)
                    ResultRow(title: "月均到手", value: Fmt.money(totalNet / 12))
                }
                Section("每月明细（税率随累计收入升档，后几个月个税可能变多）") {
                    ForEach(ms) { m in
                        HStack {
                            Text("\(m.id) 月")
                            Spacer()
                            Text("个税 \(Fmt.money(m.tax))").foregroundStyle(.secondary)
                            Text(Fmt.money(m.net)).bold().frame(minWidth: 96, alignment: .trailing)
                        }
                        .monospacedDigit()
                    }
                }
            }

            Section {
                NumberField(title: "全年一次性奖金", text: $bonus, unit: "元")
                if let b = bonus.number, b > 0 {
                    let annualTaxable = max(((salary.number ?? 0) - monthlyDeduction) * 12, 0)
                    let separate = Self.bonusTaxSeparate(b)
                    let merged = Self.annualTax(annualTaxable + b) - Self.annualTax(annualTaxable)
                    ResultRow(title: "单独计税", value: Fmt.money(separate))
                    ResultRow(title: "并入综合所得", value: Fmt.money(merged))
                    ResultRow(title: separate <= merged ? "推荐：单独计税" : "推荐：并入综合所得",
                              value: "省 \(Fmt.money(abs(separate - merged)))", emphasized: true)
                    ResultRow(title: "奖金到手（按推荐方式）", value: Fmt.money(b - min(separate, merged)))
                }
            } header: {
                Text("年终奖")
            } footer: {
                Text("单独计税：奖金 ÷ 12 找月度税率。并入综合所得：按上面的月薪与扣除，计算奖金带来的全年个税增加额。年度汇算时可自选方式。单独计税政策执行至 2027 年底。")
            }
        }
        .keyboardDoneButton()
    }
}
