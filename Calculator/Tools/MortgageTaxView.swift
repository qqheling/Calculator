import Charts
import SwiftUI

// MARK: - 房贷（商业 / 公积金 / 组合 + 提前还款）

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
    @State private var exported: ExportedFile?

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

                Section("每年还的本金和利息") { yearChart(rows) }

                prepaySection

                Section {
                    Button {
                        exported = ExportedFile.csv(
                            name: "还款明细", header: ["期数", "月供", "本金", "利息", "剩余本金"],
                            rows: rows.map { r in
                                ["\(r.id)"] + [r.payment, r.principal, r.interest, r.remaining].map { String(format: "%.2f", $0) }
                            })
                    } label: { Label("导出还款明细表格", systemImage: "square.and.arrow.up") }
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
        .shareSheet($exported)
    }

    private struct YearBar: Identifiable {
        let year: Int
        let kind: String
        let amount: Double
        var id: String { "\(year)\(kind)" }
    }

    private func yearChart(_ rows: [LoanRow]) -> some View {
        var bars: [YearBar] = []
        for start in stride(from: 0, to: rows.count, by: 12) {
            let part = rows[start..<min(start + 12, rows.count)]
            let year = start / 12 + 1
            bars.append(YearBar(year: year, kind: "本金", amount: part.reduce(0) { $0 + $1.principal } / 10_000))
            bars.append(YearBar(year: year, kind: "利息", amount: part.reduce(0) { $0 + $1.interest } / 10_000))
        }
        return Chart(bars) { b in
            BarMark(x: .value("年", b.year), y: .value("万元", b.amount))
                .foregroundStyle(by: .value("类型", b.kind))
        }
        .chartForegroundStyleScale(["本金": Color.blue, "利息": Color.orange])
        .chartXAxisLabel("第几年")
        .chartYAxisLabel("万元")
        .frame(height: 200)
        .padding(.vertical, 6)
        .accessibilityLabel("每年还款的本金和利息柱状图")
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
        TaxMath.threshold + insuranceAmount + (special.number ?? 0) + (other.number ?? 0)
    }

    private var months: [Month]? {
        guard let s = salary.number, s > 0 else { return nil }
        let ins = insuranceAmount
        var paid = 0.0
        return (1...12).map { k in
            let cumulative = max(Double(k) * (s - monthlyDeduction), 0)
            let due = max(TaxMath.annualTax(cumulative) - paid, 0)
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
                    let separate = TaxMath.bonusTaxSeparate(b)
                    let merged = TaxMath.annualTax(annualTaxable + b) - TaxMath.annualTax(annualTaxable)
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
