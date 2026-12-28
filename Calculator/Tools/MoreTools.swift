import SwiftUI

// MARK: - 时间计算（时长加减 + 时区换算）

struct TimeCalcView: View {
    private enum Mode: String, CaseIterable { case duration = "时长加减", zone = "时区换算" }

    private struct Entry: Identifiable {
        let id = UUID()
        var plus = true
        var h = "", m = "", s = ""
        var seconds: Int { (Int(h) ?? 0) * 3600 + (Int(m) ?? 0) * 60 + (Int(s) ?? 0) }
    }

    @State private var mode: Mode = .duration
    @State private var entries: [Entry] = [Entry(), Entry()]
    @State private var time = Date()
    @AppStorage("tz.from") private var fromZone = "Asia/Shanghai"

    private static let zones: [(String, String)] = [
        ("北京", "Asia/Shanghai"), ("香港", "Asia/Hong_Kong"), ("台北", "Asia/Taipei"),
        ("东京", "Asia/Tokyo"), ("首尔", "Asia/Seoul"), ("新加坡", "Asia/Singapore"),
        ("曼谷", "Asia/Bangkok"), ("迪拜", "Asia/Dubai"), ("莫斯科", "Europe/Moscow"),
        ("伦敦", "Europe/London"), ("巴黎", "Europe/Paris"), ("柏林", "Europe/Berlin"),
        ("纽约", "America/New_York"), ("芝加哥", "America/Chicago"), ("洛杉矶", "America/Los_Angeles"),
        ("温哥华", "America/Vancouver"), ("悉尼", "Australia/Sydney"), ("奥克兰", "Pacific/Auckland"),
    ]

    var body: some View {
        Form {
            Picker("模式", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            if mode == .duration { durationSections } else { zoneSections }
        }
        .keyboardDoneButton()
    }

    @ViewBuilder
    private var durationSections: some View {
        Section {
            ForEach($entries) { $e in
                HStack(spacing: 8) {
                    Button(e.plus ? "+" : "−") { e.plus.toggle() }
                        .font(.title3.bold())
                        .frame(width: 30)
                        .buttonStyle(.borderless)
                    field("时", $e.h)
                    Text(":")
                    field("分", $e.m)
                    Text(":")
                    field("秒", $e.s)
                }
            }
            .onDelete { entries.remove(atOffsets: $0) }
            Button { entries.append(Entry()) } label: { Label("添加一行", systemImage: "plus") }
        } footer: {
            Text("点 +/− 切换加减；左滑删除一行。适合算累计工时、视频总时长等。")
        }
        let total = entries.reduce(0) { $0 + ($1.plus ? $1.seconds : -$1.seconds) }
        let a = abs(total)
        Section("结果") {
            ResultRow(title: "合计", value: "\(total < 0 ? "-" : "")\(a / 3600) 小时 \(a % 3600 / 60) 分 \(a % 60) 秒", emphasized: true)
            ResultRow(title: "折合小时", value: Fmt.num(Double(total) / 3600, 4))
            ResultRow(title: "折合分钟", value: Fmt.num(Double(total) / 60, 2))
            ResultRow(title: "折合天", value: Fmt.num(Double(total) / 86400, 4))
        }
    }

    private func field(_ placeholder: String, _ text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .padding(.vertical, 6)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
            .monospacedDigit()
    }

    @ViewBuilder
    private var zoneSections: some View {
        Section {
            Picker("所在城市", selection: $fromZone) {
                ForEach(Self.zones, id: \.1) { Text($0.0).tag($0.1) }
            }
            DatePicker("当地时间", selection: $time)
                .environment(\.timeZone, TimeZone(identifier: fromZone) ?? .current)
            Button("现在") { time = Date() }
        }
        Section("各地时间") {
            ForEach(Self.zones.filter { $0.1 != fromZone }, id: \.1) { name, id in
                let tz = TimeZone(identifier: id) ?? .current
                let diff = Double(tz.secondsFromGMT(for: time) - (TimeZone(identifier: fromZone)?.secondsFromGMT(for: time) ?? 0)) / 3600
                HStack {
                    Text(name)
                    Text(diff == 0 ? "同一时间" : (diff > 0 ? "快 " : "慢 ") + Fmt.num(abs(diff), 1) + " 小时")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(format(time, in: tz)).monospacedDigit()
                }
            }
        }
    }

    private func format(_ d: Date, in tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.timeZone = tz
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: d)
    }
}

// MARK: - AA 分账

struct AASplitView: View {
    private struct Person: Identifiable {
        let id = UUID()
        var name: String
        var paid = ""
    }

    @State private var people: [Person] = [Person(name: "我"), Person(name: "小明"), Person(name: "小红")]

    @State private var exported: ExportedFile?

    private var total: Double { people.compactMap { $0.paid.number }.reduce(0, +) }

    /// 贪心配对：欠钱最多的先转给垫付最多的
    private var transfers: [(String, String, Double)] {
        guard !people.isEmpty else { return [] }
        let share = total / Double(people.count)
        var debtors = people.map { ($0.name, share - ($0.paid.number ?? 0)) }.filter { $0.1 > 0.005 }
        var creditors = people.map { ($0.name, ($0.paid.number ?? 0) - share) }.filter { $0.1 > 0.005 }
        var out: [(String, String, Double)] = []
        debtors.sort { $0.1 > $1.1 }
        creditors.sort { $0.1 > $1.1 }
        var i = 0, j = 0
        while i < debtors.count && j < creditors.count {
            let amt = min(debtors[i].1, creditors[j].1)
            out.append((debtors[i].0, creditors[j].0, amt))
            debtors[i].1 -= amt
            creditors[j].1 -= amt
            if debtors[i].1 < 0.005 { i += 1 }
            if creditors[j].1 < 0.005 { j += 1 }
        }
        return out
    }

    var body: some View {
        Form {
            Section {
                ForEach($people) { $p in
                    HStack {
                        TextField("名字", text: $p.name).frame(maxWidth: 110)
                        Spacer()
                        TextField("垫付 0", text: $p.paid)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                        Text("元").foregroundStyle(.secondary)
                    }
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }
                .onDelete { people.remove(atOffsets: $0) }
                Button {
                    people.append(Person(name: "朋友\(people.count)"))
                } label: { Label("添加一人", systemImage: "person.badge.plus") }
            } header: {
                Text("每人垫付了多少")
            } footer: {
                Text("没付钱的留空。左滑删除。")
            }

            if total > 0, !people.isEmpty {
                Section("结果") {
                    ResultRow(title: "总花费", value: Fmt.money(total))
                    ResultRow(title: "每人应摊", value: Fmt.money(total / Double(people.count)), emphasized: true)
                }
                Section("转账方案（最少笔数）") {
                    if transfers.isEmpty {
                        Text("已经平了，不用转账").foregroundStyle(.secondary)
                    }
                    ForEach(Array(transfers.enumerated()), id: \.offset) { _, t in
                        HStack {
                            Text(t.0).bold()
                            Image(systemName: "arrow.right").foregroundStyle(.secondary)
                            Text(t.1).bold()
                            Spacer()
                            Text(Fmt.money(t.2)).monospacedDigit()
                        }
                    }
                    if !transfers.isEmpty {
                        Button {
                            UIPasteboard.general.string = transfers.map { "\($0.0) 转给 \($0.1) \(Fmt.money($0.2)) 元" }
                                .joined(separator: "\n")
                        } label: { Label("复制转账方案", systemImage: "doc.on.doc") }
                    }
                    Button {
                        exported = ExportedFile.image(name: "AA账单", billCard)
                    } label: { Label("生成账单图片", systemImage: "photo") }
                }
            }
        }
        .keyboardDoneButton()
        .shareSheet($exported)
    }

    /// 发到群里的账单图，固定浅色
    private var billCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("AA 账单").font(.system(size: 24, weight: .bold))
            Text(Date().formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN"))))
                .font(.system(size: 13)).foregroundColor(.gray)
            Divider()
            ForEach(people) { p in
                HStack {
                    Text(p.name)
                    Spacer()
                    Text("垫付 \(Fmt.money(p.paid.number ?? 0))").foregroundColor(.gray)
                }
            }
            Divider()
            HStack {
                Text("总花费 \(Fmt.money(total))")
                Spacer()
                Text("每人 \(Fmt.money(total / Double(max(people.count, 1))))").bold()
            }
            Divider()
            if transfers.isEmpty { Text("已经平了，不用转账") }
            ForEach(Array(transfers.enumerated()), id: \.offset) { _, t in
                HStack {
                    Text("\(t.0) → \(t.1)").bold()
                    Spacer()
                    Text("\(Fmt.money(t.2)) 元").bold().foregroundColor(.blue)
                }
            }
            Text("荷凌计算器").font(.system(size: 11)).foregroundColor(.gray)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 16))
        .foregroundColor(.black)
        .padding(22)
        .frame(width: 340)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

// MARK: - 折扣叠加

struct DiscountView: View {
    @State private var price = ""
    @State private var rate = ""              // 几折，如 8.5
    @State private var fullA = ""             // 满 A
    @State private var fullB = ""             // 减 B
    @State private var everyFull = false      // 每满减
    @State private var coupon = ""            // 券面额
    @State private var couponMin = ""         // 券门槛

    private struct Result {
        var afterRate = 0.0, fullCut = 0.0, couponCut = 0.0, final = 0.0
        var nextHint: String?
    }

    private var result: Result? {
        guard let p = price.number, p > 0 else { return nil }
        var r = Result()
        let k = rate.number.map { $0 > 10 ? $0 / 100 : $0 / 10 } ?? 1   // 85 也当 8.5 折
        r.afterRate = p * k
        var x = r.afterRate
        if let a = fullA.number, let b = fullB.number, a > 0 {
            if x >= a {
                r.fullCut = everyFull ? floor(x / a) * b : b
            }
            // 凑单提示
            let next = everyFull ? (floor(x / a) + 1) * a : a
            if x < next { r.nextHint = "再买 \(Fmt.money(next - x)) 元可\(everyFull ? "多" : "")减 \(Fmt.money(b)) 元" }
            x -= r.fullCut
        }
        if let c = coupon.number, c > 0, x >= (couponMin.number ?? 0) {
            r.couponCut = min(c, x)
            x -= r.couponCut
        }
        r.final = max(x, 0)
        return r
    }

    var body: some View {
        Form {
            Section {
                NumberField(title: "原价", text: $price, unit: "元")
                NumberField(title: "打几折", text: $rate, unit: "折", placeholder: "不打折留空")
            }
            Section {
                NumberField(title: "满", text: $fullA, unit: "元")
                NumberField(title: "减", text: $fullB, unit: "元")
                Toggle("每满减（可叠加）", isOn: $everyFull)
            } header: {
                Text("满减")
            }
            Section {
                NumberField(title: "优惠券", text: $coupon, unit: "元")
                NumberField(title: "使用门槛", text: $couponMin, unit: "元", placeholder: "无门槛留空")
            } header: {
                Text("优惠券")
            } footer: {
                Text("按 打折 → 满减 → 优惠券 的顺序计算，实际以平台规则为准。")
            }

            if let r = result, let p = price.number {
                Section("结果") {
                    if r.afterRate != p { ResultRow(title: "打折后", value: Fmt.money(r.afterRate)) }
                    if r.fullCut > 0 { ResultRow(title: "满减", value: "-" + Fmt.money(r.fullCut)) }
                    if r.couponCut > 0 { ResultRow(title: "优惠券", value: "-" + Fmt.money(r.couponCut)) }
                    ResultRow(title: "到手价", value: Fmt.money(r.final), emphasized: true)
                    ResultRow(title: "共省", value: Fmt.money(p - r.final))
                    ResultRow(title: "相当于打", value: Fmt.num(r.final / p * 10, 2) + " 折")
                    if let hint = r.nextHint {
                        Label(hint, systemImage: "lightbulb").font(.footnote).foregroundStyle(.orange)
                    }
                }
            }
        }
        .keyboardDoneButton()
    }
}

// MARK: - 尺码对照

struct SizeChartView: View {
    private struct Chart: Identifiable {
        let id: String
        let name: String
        let headers: [String]
        let rows: [[String]]
        let note: String
    }

    private static let mshoeRows: [[String]] = [
            ["24.0", "38", "38", "6", "5.5"], ["24.5", "39", "39", "6.5", "6"], ["25.0", "40", "40", "7", "6.5"],
            ["25.5", "41", "41", "8", "7.5"], ["26.0", "42", "42", "8.5", "8"], ["26.5", "43", "43", "9.5", "9"],
            ["27.0", "44", "44", "10", "9.5"], ["27.5", "45", "45", "11", "10.5"], ["28.0", "46", "46", "12", "11.5"],
    ]
    private static let wshoeRows: [[String]] = [
            ["22.0", "34", "35", "4.5", "2.5"], ["22.5", "35", "35.5", "5", "3"], ["23.0", "36", "36.5", "5.5", "3.5"],
            ["23.5", "37", "37.5", "6.5", "4.5"], ["24.0", "38", "38.5", "7", "5"], ["24.5", "39", "39", "7.5", "5.5"],
            ["25.0", "40", "40", "8.5", "6.5"], ["25.5", "41", "41", "9", "7"],
    ]
    private static let mtopRows: [[String]] = [
            ["S", "165/84A", "84–88", "44", "34"], ["M", "170/88A", "88–92", "46", "36"],
            ["L", "175/92A", "92–96", "48", "38"], ["XL", "180/96A", "96–100", "50", "40"],
            ["XXL", "185/100A", "100–104", "52", "42"], ["XXXL", "190/104A", "104–108", "54", "44"],
    ]
    private static let wtopRows: [[String]] = [
            ["XS", "155/80A", "78–81", "34", "2"], ["S", "160/84A", "82–85", "36", "4"],
            ["M", "165/88A", "86–89", "38", "6"], ["L", "170/92A", "90–93", "40", "8"],
            ["XL", "175/96A", "94–97", "42", "10"], ["XXL", "180/100A", "98–102", "44", "12"],
    ]
    private static func waistRows() -> [[String]] {
        var rows: [[String]] = []
        for n in 26...38 where n % 2 == 0 || n < 34 {
            let cm: Double = Double(n) * 2.54
            rows.append([String(n), String(n), Fmt.num(cm, 1), Fmt.num(cm / 33.333, 2) + " 尺"])
        }
        return rows
    }
    private static let shoeHeaders = ["脚长 cm", "中国", "欧码", "美码", "英码"]
    private static let topHeaders = ["国际", "中国号型", "胸围 cm", "欧码", "美码"]
    private static let shoeNote = "不同品牌楦型差异较大，建议以品牌官方尺码表为准。"

    private static let charts: [Chart] = [
        Chart(id: "mshoe", name: "男鞋", headers: shoeHeaders, rows: mshoeRows, note: shoeNote),
        Chart(id: "wshoe", name: "女鞋", headers: shoeHeaders, rows: wshoeRows, note: shoeNote),
        Chart(id: "mtop", name: "男装上衣", headers: topHeaders, rows: mtopRows,
              note: "号型「170/88A」：170 是身高，88 是胸围，A 是正常体型。"),
        Chart(id: "wtop", name: "女装上衣", headers: topHeaders, rows: wtopRows,
              note: "号型「165/88A」：165 是身高，88 是胸围，A 是正常体型。"),
        Chart(id: "waist", name: "裤子腰围", headers: ["裤码", "腰围 英寸", "腰围 cm", "市尺"], rows: waistRows(),
              note: "裤码通常就是腰围英寸数；1 市尺 ≈ 33.3 cm。"),
    ]
    @State private var chartID = "mshoe"

    var body: some View {
        let chart = Self.charts.first { $0.id == chartID } ?? Self.charts[0]
        List {
            Picker("类别", selection: $chartID) {
                ForEach(Self.charts) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            Section {
                Grid(alignment: .center, horizontalSpacing: 8, verticalSpacing: 10) {
                    GridRow {
                        ForEach(chart.headers, id: \.self) { Text($0).font(.caption.bold()).foregroundStyle(.secondary) }
                    }
                    Divider()
                    ForEach(chart.rows, id: \.self) { row in
                        GridRow {
                            ForEach(Array(row.enumerated()), id: \.offset) { i, cell in
                                Text(cell).font(i == 0 ? .body.bold() : .body).monospacedDigit()
                            }
                        }
                    }
                }
                .padding(.vertical, 6)
            } footer: {
                Text(chart.note + " 表格为常见对照，仅供参考。")
            }
        }
    }
}

// MARK: - 随机数 / 抽签

struct RandomView: View {
    private enum Mode: String, CaseIterable { case number = "随机数", draw = "抽签", dice = "骰子硬币" }

    @State private var mode: Mode = .number
    @State private var minText = "1"
    @State private var maxText = "100"
    @State private var count = 1
    @State private var unique = true
    @State private var numbers: [Int] = []
    @AppStorage("random.options") private var optionsText = "火锅\n烧烤\n日料\n家常菜"
    @State private var picked: String?
    @State private var shuffled: [String] = []
    @State private var dice: [Int] = []
    @State private var diceCount = 2
    @State private var coin: String?

    var body: some View {
        Form {
            Picker("模式", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            switch mode {
            case .number: numberSection
            case .draw: drawSection
            case .dice: diceSection
            }
        }
        .keyboardDoneButton()
    }

    @ViewBuilder
    private var numberSection: some View {
        Section {
            NumberField(title: "最小", text: $minText, keyboard: .numbersAndPunctuation)
            NumberField(title: "最大", text: $maxText, keyboard: .numbersAndPunctuation)
            Stepper("个数：\(count)", value: $count, in: 1...50)
            Toggle("不重复", isOn: $unique)
            Button {
                generate()
            } label: {
                Label("生成", systemImage: "dice").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        if !numbers.isEmpty {
            Section("结果") {
                Text(numbers.map(String.init).joined(separator: "  "))
                    .font(.system(size: numbers.count == 1 ? 56 : 24, weight: .bold).monospacedDigit())
                    .frame(maxWidth: .infinity)
                    .textSelection(.enabled)
                    .padding(.vertical, 8)
            }
        }
    }

    private func generate() {
        guard let a = Int(minText), let b = Int(maxText) else { return }
        let lo = min(a, b), hi = max(a, b)
        KeyFeedback.tap(.medium)
        if unique {
            let n = min(count, hi - lo + 1)
            var set = Set<Int>()
            while set.count < n { set.insert(Int.random(in: lo...hi)) }
            numbers = Array(set).shuffled()
        } else {
            numbers = (0..<count).map { _ in Int.random(in: lo...hi) }
        }
    }

    @ViewBuilder
    private var drawSection: some View {
        let options = optionsText.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        Section {
            TextEditor(text: $optionsText)
                .frame(minHeight: 120)
        } header: {
            Text("选项（每行一个）")
        }
        Section {
            HStack {
                Button("抽一个") {
                    KeyFeedback.tap(.medium)
                    picked = options.randomElement()
                    shuffled = []
                }
                Spacer()
                Button("打乱顺序") {
                    KeyFeedback.tap(.medium)
                    shuffled = options.shuffled()
                    picked = nil
                }
            }
            .buttonStyle(.borderless)
            .disabled(options.isEmpty)
            if let picked {
                Text(picked)
                    .font(.system(size: 44, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            ForEach(Array(shuffled.enumerated()), id: \.offset) { i, s in
                HStack { Text("\(i + 1).").foregroundStyle(.secondary).monospacedDigit(); Text(s) }
            }
        }
    }

    @ViewBuilder
    private var diceSection: some View {
        Section("骰子") {
            Stepper("骰子个数：\(diceCount)", value: $diceCount, in: 1...6)
            Button("掷骰子") {
                KeyFeedback.tap(.heavy)
                dice = (0..<diceCount).map { _ in Int.random(in: 1...6) }
            }
            if !dice.isEmpty {
                HStack(spacing: 12) {
                    ForEach(Array(dice.enumerated()), id: \.offset) { _, d in
                        Image(systemName: "die.face.\(d).fill").font(.system(size: 44))
                    }
                }
                .frame(maxWidth: .infinity)
                Text("合计 \(dice.reduce(0, +))").frame(maxWidth: .infinity).foregroundStyle(.secondary)
            }
        }
        Section("硬币") {
            Button("抛硬币") {
                KeyFeedback.tap(.heavy)
                coin = Bool.random() ? "正面" : "反面"
            }
            if let coin {
                Text(coin).font(.system(size: 44, weight: .bold)).frame(maxWidth: .infinity)
            }
        }
    }
}
