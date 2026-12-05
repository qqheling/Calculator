import SwiftUI

// MARK: - 房贷

struct MortgageView: View {
    private enum Method: String, CaseIterable { case annuity = "等额本息", linear = "等额本金" }

    @AppStorage("loan.amount") private var amount = "100"      // 万元
    @AppStorage("loan.years") private var years = 30
    @AppStorage("loan.rate") private var rate = "3.05"          // 年利率 %
    @State private var method: Method = .annuity
    @State private var showSchedule = false

    private struct Row: Identifiable {
        let id: Int
        let payment, principal, interest, remaining: Double
    }

    private var schedule: [Row]? {
        guard let a = amount.number, a > 0, let r = rate.number, r >= 0, years > 0 else { return nil }
        let p = a * 10_000
        let n = years * 12
        let i = r / 100 / 12
        var rows: [Row] = []
        var remaining = p
        switch method {
        case .annuity:
            let m = i == 0 ? p / Double(n) : p * i * pow(1 + i, Double(n)) / (pow(1 + i, Double(n)) - 1)
            for k in 1...n {
                let interest = remaining * i
                let principal = m - interest
                remaining = max(remaining - principal, 0)
                rows.append(Row(id: k, payment: m, principal: principal, interest: interest, remaining: remaining))
            }
        case .linear:
            let principal = p / Double(n)
            for k in 1...n {
                let interest = remaining * i
                remaining = max(remaining - principal, 0)
                rows.append(Row(id: k, payment: principal + interest, principal: principal, interest: interest, remaining: remaining))
            }
        }
        return rows
    }

    var body: some View {
        Form {
            Section {
                NumberField(title: "贷款金额", text: $amount, unit: "万元")
                Stepper(value: $years, in: 1...40) {
                    HStack {
                        Text("贷款年限")
                        Spacer()
                        Text("\(years) 年（\(years * 12) 期）").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                NumberField(title: "年利率", text: $rate, unit: "%")
                Picker("还款方式", selection: $method) {
                    ForEach(Method.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("年利率请按合同填写（如 LPR 加减点后的利率）。")
            }

            if let rows = schedule, let first = rows.first, let last = rows.last {
                let totalInterest = rows.reduce(0) { $0 + $1.interest }
                let principal = (amount.number ?? 0) * 10_000
                Section("结果") {
                    if method == .annuity {
                        ResultRow(title: "每月月供", value: Fmt.money(first.payment), emphasized: true)
                    } else {
                        ResultRow(title: "首月月供", value: Fmt.money(first.payment), emphasized: true)
                        ResultRow(title: "末月月供", value: Fmt.money(last.payment))
                        ResultRow(title: "每月递减", value: Fmt.money(rows.count > 1 ? rows[0].payment - rows[1].payment : 0))
                    }
                    ResultRow(title: "支付利息", value: Fmt.money(totalInterest))
                    ResultRow(title: "还款总额", value: Fmt.money(principal + totalInterest))
                }

                Section {
                    DisclosureGroup("还款明细（\(rows.count) 期）", isExpanded: $showSchedule) {
                        ForEach(rows) { row in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("第 \(row.id) 期").bold()
                                    Text("（第 \((row.id - 1) / 12 + 1) 年）").foregroundStyle(.secondary)
                                    Spacer()
                                    Text(Fmt.money(row.payment)).monospacedDigit().bold()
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
}

// MARK: - 个税（中国居民工资薪金，累计预扣法）

struct TaxView: View {
    @AppStorage("tax.salary") private var salary = ""
    @AppStorage("tax.insurance") private var insurance = ""
    @AppStorage("tax.special") private var special = ""
    @AppStorage("tax.other") private var other = ""

    private static let threshold = 5000.0
    /// 年度综合所得税率表：(累计应纳税所得额上限, 税率, 速算扣除数)
    private static let brackets: [(Double, Double, Double)] = [
        (36_000, 0.03, 0),
        (144_000, 0.10, 2_520),
        (300_000, 0.20, 16_920),
        (420_000, 0.25, 31_920),
        (660_000, 0.30, 52_920),
        (960_000, 0.35, 85_920),
        (.infinity, 0.45, 181_920),
    ]

    static func annualTax(_ taxable: Double) -> Double {
        guard taxable > 0 else { return 0 }
        let b = brackets.first { taxable <= $0.0 }!
        return taxable * b.1 - b.2
    }

    private struct Month: Identifiable {
        let id: Int
        let tax: Double
        let net: Double
    }

    private var months: [Month]? {
        guard let s = salary.number, s > 0 else { return nil }
        let ins = insurance.number ?? 0
        let deduction = Self.threshold + ins + (special.number ?? 0) + (other.number ?? 0)
        var paid = 0.0
        return (1...12).map { k in
            let cumulative = max(Double(k) * (s - deduction), 0)
            let due = max(Self.annualTax(cumulative) - paid, 0)
            paid += due
            return Month(id: k, tax: due, net: s - ins - due)
        }
    }

    var body: some View {
        Form {
            Section {
                NumberField(title: "税前月薪", text: $salary, unit: "元")
                NumberField(title: "五险一金（个人）", text: $insurance, unit: "元/月")
                NumberField(title: "专项附加扣除", text: $special, unit: "元/月")
                NumberField(title: "其他扣除", text: $other, unit: "元/月")
            } footer: {
                Text("起征点 5000 元/月，按累计预扣法计算。专项附加扣除包括子女教育、房贷利息、住房租金、赡养老人等。")
            }

            if let ms = months, let first = ms.first {
                let totalTax = ms.reduce(0) { $0 + $1.tax }
                let totalNet = ms.reduce(0) { $0 + $1.net }
                Section("结果") {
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
        }
        .keyboardDoneButton()
    }
}

// MARK: - 理财（复利 + 定投）

struct InvestView: View {
    @AppStorage("invest.principal") private var principal = "10000"
    @AppStorage("invest.monthly") private var monthly = ""
    @AppStorage("invest.rate") private var rate = "3"
    @AppStorage("invest.years") private var years = 10

    private struct YearRow: Identifiable {
        let id: Int
        let invested, value: Double
    }

    private var rows: [YearRow]? {
        let p = principal.number ?? 0
        let c = monthly.number ?? 0
        guard let r = rate.number, p > 0 || c > 0 else { return nil }
        let i = r / 100 / 12
        var value = p
        var invested = p
        var out: [YearRow] = []
        for y in 1...years {
            for _ in 0..<12 {
                value = value * (1 + i) + c   // 按月复利，月末定投
                invested += c
            }
            out.append(YearRow(id: y, invested: invested, value: value))
        }
        return out
    }

    var body: some View {
        Form {
            Section {
                NumberField(title: "初始本金", text: $principal, unit: "元")
                NumberField(title: "每月定投", text: $monthly, unit: "元")
                NumberField(title: "年化收益率", text: $rate, unit: "%")
                Stepper(value: $years, in: 1...60) {
                    HStack {
                        Text("投资年限")
                        Spacer()
                        Text("\(years) 年").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("按月复利计算，定投在每月末投入。收益率为假设值，不代表实际收益。")
            }

            if let rows, let last = rows.last {
                Section("结果") {
                    ResultRow(title: "累计投入", value: Fmt.money(last.invested))
                    ResultRow(title: "收益", value: Fmt.money(last.value - last.invested))
                    ResultRow(title: "最终金额", value: Fmt.money(last.value), emphasized: true)
                    if last.invested > 0 {
                        ResultRow(title: "总收益率", value: Fmt.percent((last.value - last.invested) / last.invested))
                    }
                }
                Section("逐年") {
                    ForEach(rows) { r in
                        HStack {
                            Text("第 \(r.id) 年")
                            Spacer()
                            Text("投入 \(Fmt.money(r.invested))").font(.caption).foregroundStyle(.secondary)
                            Text(Fmt.money(r.value)).bold().frame(minWidth: 110, alignment: .trailing)
                        }
                        .monospacedDigit()
                    }
                }
            }
        }
        .keyboardDoneButton()
    }
}

// MARK: - 货币

struct CurrencyInfo: Identifiable, Hashable {
    let code: String
    let name: String
    var id: String { code }

    static let all: [CurrencyInfo] = [
        .init(code: "CNY", name: "人民币"), .init(code: "USD", name: "美元"),
        .init(code: "EUR", name: "欧元"), .init(code: "JPY", name: "日元"),
        .init(code: "HKD", name: "港币"), .init(code: "TWD", name: "新台币"),
        .init(code: "MOP", name: "澳门元"), .init(code: "GBP", name: "英镑"),
        .init(code: "KRW", name: "韩元"), .init(code: "SGD", name: "新加坡元"),
        .init(code: "AUD", name: "澳大利亚元"), .init(code: "CAD", name: "加拿大元"),
        .init(code: "NZD", name: "新西兰元"), .init(code: "CHF", name: "瑞士法郎"),
        .init(code: "THB", name: "泰铢"), .init(code: "MYR", name: "马来西亚林吉特"),
        .init(code: "VND", name: "越南盾"), .init(code: "PHP", name: "菲律宾比索"),
        .init(code: "IDR", name: "印尼盾"), .init(code: "INR", name: "印度卢比"),
        .init(code: "RUB", name: "俄罗斯卢布"), .init(code: "AED", name: "阿联酋迪拉姆"),
        .init(code: "SAR", name: "沙特里亚尔"), .init(code: "SEK", name: "瑞典克朗"),
        .init(code: "NOK", name: "挪威克朗"), .init(code: "DKK", name: "丹麦克朗"),
        .init(code: "BRL", name: "巴西雷亚尔"), .init(code: "MXN", name: "墨西哥比索"),
        .init(code: "TRY", name: "土耳其里拉"), .init(code: "ZAR", name: "南非兰特"),
    ]
}

@MainActor
final class RateStore: ObservableObject {
    @Published private(set) var rates: [String: Double] = [:]   // 以 USD 为基准
    @Published private(set) var updated: Date?
    @Published private(set) var loading = false
    @Published private(set) var error: String?

    private let cacheKey = "fx.cache.v1"

    private struct Response: Decodable {
        let result: String
        let time_last_update_unix: TimeInterval?
        let rates: [String: Double]?
    }

    private struct Cache: Codable {
        let rates: [String: Double]
        let updated: Date
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let c = try? JSONDecoder().decode(Cache.self, from: data) {
            rates = c.rates
            updated = c.updated
        }
    }

    /// 缓存超过 6 小时才重新拉取
    func refreshIfStale() async {
        if let updated, Date().timeIntervalSince(updated) < 6 * 3600, !rates.isEmpty { return }
        await refresh()
    }

    func refresh() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            let url = URL(string: "https://open.er-api.com/v6/latest/USD")!
            let (data, _) = try await URLSession.shared.data(from: url)
            let r = try JSONDecoder().decode(Response.self, from: data)
            guard r.result == "success", let rates = r.rates else { throw URLError(.badServerResponse) }
            self.rates = rates
            self.updated = r.time_last_update_unix.map(Date.init(timeIntervalSince1970:)) ?? Date()
            if let data = try? JSONEncoder().encode(Cache(rates: rates, updated: updated!)) {
                UserDefaults.standard.set(data, forKey: cacheKey)
            }
        } catch {
            self.error = rates.isEmpty ? "获取汇率失败，请检查网络后重试" : "更新失败，显示的是上次缓存的汇率"
        }
    }

    func convert(_ amount: Double, from: String, to: String) -> Double? {
        guard let a = rates[from], let b = rates[to], a > 0 else { return nil }
        return amount / a * b
    }
}

struct CurrencyView: View {
    @StateObject private var store = RateStore()
    @State private var amount = "100"
    @AppStorage("fx.from") private var from = "CNY"
    @AppStorage("fx.to") private var to = "USD"

    var body: some View {
        Form {
            Section {
                NumberField(title: "金额", text: $amount)
                currencyPicker("从", selection: $from)
                HStack {
                    Spacer()
                    Button {
                        let t = from; from = to; to = t
                    } label: {
                        Label("互换", systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                }
                currencyPicker("到", selection: $to)
            }

            if let a = amount.number, let result = store.convert(a, from: from, to: to) {
                Section("结果") {
                    ResultRow(title: "\(name(to))", value: Fmt.num(result, 4), emphasized: true)
                    if let one = store.convert(1, from: from, to: to) {
                        ResultRow(title: "汇率", value: "1 \(from) = \(Fmt.num(one, 6)) \(to)")
                    }
                    if let back = store.convert(1, from: to, to: from) {
                        ResultRow(title: "反向", value: "1 \(to) = \(Fmt.num(back, 6)) \(from)")
                    }
                }
                Section("其他货币") {
                    ForEach(CurrencyInfo.all.filter { $0.code != from && $0.code != to }) { c in
                        if let v = store.convert(a, from: from, to: c.code) {
                            HStack {
                                Text(c.name)
                                Text(c.code).font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text(Fmt.num(v, 4)).monospacedDigit()
                            }
                        }
                    }
                }
            }

            Section {
                HStack {
                    if let updated = store.updated {
                        Text("汇率更新于 \(updated.formatted(date: .abbreviated, time: .shortened))")
                    } else {
                        Text("尚未获取汇率")
                    }
                    Spacer()
                    if store.loading {
                        ProgressView()
                    } else {
                        Button("刷新") { Task { await store.refresh() } }
                            .buttonStyle(.borderless)
                    }
                }
                .font(.footnote)
                if let e = store.error {
                    Text(e).font(.footnote).foregroundStyle(.red)
                }
            } footer: {
                Link("汇率数据来自 ExchangeRate-API", destination: URL(string: "https://www.exchangerate-api.com")!)
                    .font(.footnote)
            }
        }
        .keyboardDoneButton()
        .task { await store.refreshIfStale() }
        .refreshable { await store.refresh() }
    }

    private func name(_ code: String) -> String {
        CurrencyInfo.all.first { $0.code == code }?.name ?? code
    }

    private func currencyPicker(_ title: String, selection: Binding<String>) -> some View {
        Picker(title, selection: selection) {
            ForEach(CurrencyInfo.all) { c in
                Text("\(c.name) \(c.code)").tag(c.code)
            }
        }
    }
}
