import SwiftUI

// MARK: - BMI

struct BMIView: View {
    @AppStorage("bmi.height") private var height = ""
    @AppStorage("bmi.weight") private var weight = ""

    private var bmi: Double? {
        guard let h = height.number, let w = weight.number, h > 0, w > 0 else { return nil }
        let m = h / 100
        return w / (m * m)
    }

    /// 中国成人标准（卫健委 WS/T 428）
    private func category(_ b: Double) -> (String, Color) {
        switch b {
        case ..<18.5: return ("偏瘦", .blue)
        case ..<24: return ("正常", .green)
        case ..<28: return ("超重", .orange)
        default: return ("肥胖", .red)
        }
    }

    var body: some View {
        Form {
            Section {
                NumberField(title: "身高", text: $height, unit: "cm")
                NumberField(title: "体重", text: $weight, unit: "kg")
            }

            if let b = bmi, let h = height.number {
                let (name, color) = category(b)
                let m = h / 100
                Section("结果") {
                    ResultRow(title: "BMI", value: Fmt.num(b, 1), emphasized: true)
                    HStack {
                        Text("体型").foregroundStyle(.secondary)
                        Spacer()
                        Text(name).bold().foregroundStyle(color)
                    }
                    BMIBar(value: b)
                        .padding(.vertical, 6)
                    ResultRow(title: "正常体重范围",
                              value: "\(Fmt.num(18.5 * m * m, 1)) – \(Fmt.num(23.9 * m * m, 1)) kg")
                }
            }

            Section {
                Text("偏瘦 < 18.5 ≤ 正常 < 24 ≤ 超重 < 28 ≤ 肥胖")
                    .font(.footnote).foregroundStyle(.secondary)
            } footer: {
                Text("按中国成人标准划分，仅供参考。")
            }
        }
        .keyboardDoneButton()
    }
}

private struct BMIBar: View {
    let value: Double
    private let lo = 14.0, hi = 34.0

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let x = min(max((value - lo) / (hi - lo), 0), 1) * w
            ZStack(alignment: .leading) {
                LinearGradient(colors: [.blue, .green, .green, .orange, .red],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(height: 8)
                    .clipShape(Capsule())
                Circle()
                    .fill(.white)
                    .overlay(Circle().stroke(.black.opacity(0.3), lineWidth: 1))
                    .frame(width: 16, height: 16)
                    .offset(x: x - 8)
            }
            .frame(height: 16)
        }
        .frame(height: 16)
    }
}

// MARK: - 小费

struct TipView: View {
    @State private var bill = ""
    @AppStorage("tip.percent") private var percent = 15.0
    @State private var people = 1

    private let presets: [Double] = [0, 5, 10, 15, 18, 20]

    var body: some View {
        Form {
            Section {
                NumberField(title: "账单金额", text: $bill)
            }
            Section("小费比例") {
                Picker("预设", selection: $percent) {
                    ForEach(presets, id: \.self) { Text("\(Int($0))%").tag($0) }
                }
                .pickerStyle(.segmented)
                Stepper(value: $percent, in: 0...100, step: 1) {
                    HStack {
                        Text("自定义")
                        Spacer()
                        Text("\(Int(percent))%").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                Stepper(value: $people, in: 1...50) {
                    HStack {
                        Text("人数")
                        Spacer()
                        Text("\(people) 人").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }

            if let b = bill.number, b > 0 {
                let tip = b * percent / 100
                let total = b + tip
                Section("结果") {
                    ResultRow(title: "小费", value: Fmt.money(tip))
                    ResultRow(title: "合计", value: Fmt.money(total), emphasized: true)
                    if people > 1 {
                        ResultRow(title: "每人小费", value: Fmt.money(tip / Double(people)))
                        ResultRow(title: "每人应付", value: Fmt.money(total / Double(people)), emphasized: true)
                    }
                }
            }
        }
        .keyboardDoneButton()
    }
}

// MARK: - 日期

struct DateCalcView: View {
    private enum Mode: String, CaseIterable { case interval = "日期间隔", offset = "日期推算" }

    @State private var mode: Mode = .interval
    @State private var start = Date()
    @State private var end = Date()
    @State private var days = ""
    @State private var forward = true

    private let cal = Calendar(identifier: .gregorian)

    var body: some View {
        Form {
            Picker("模式", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            switch mode {
            case .interval: intervalSection
            case .offset: offsetSection
            }
        }
        .keyboardDoneButton()
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }

    @ViewBuilder
    private var intervalSection: some View {
        Section {
            DatePicker("开始日期", selection: $start, displayedComponents: .date)
            DatePicker("结束日期", selection: $end, displayedComponents: .date)
        }
        let a = cal.startOfDay(for: min(start, end))
        let b = cal.startOfDay(for: max(start, end))
        let total = cal.dateComponents([.day], from: a, to: b).day ?? 0
        let ymd = cal.dateComponents([.year, .month, .day], from: a, to: b)
        Section("结果") {
            ResultRow(title: "相差", value: "\(total) 天", emphasized: true)
            ResultRow(title: "约合", value: "\(ymd.year ?? 0) 年 \(ymd.month ?? 0) 个月 \(ymd.day ?? 0) 天")
            ResultRow(title: "周数", value: "\(total / 7) 周 \(total % 7) 天")
            ResultRow(title: "工作日（周一至周五）", value: "\(workdays(from: a, to: b)) 天")
        }
    }

    @ViewBuilder
    private var offsetSection: some View {
        Section {
            DatePicker("起始日期", selection: $start, displayedComponents: .date)
            Picker("方向", selection: $forward) {
                Text("之后").tag(true)
                Text("之前").tag(false)
            }
            .pickerStyle(.segmented)
            NumberField(title: "天数", text: $days, unit: "天", keyboard: .numberPad)
        }
        if let n = Int(days) {
            let target = cal.date(byAdding: .day, value: forward ? n : -n, to: start) ?? start
            Section("结果") {
                ResultRow(title: "日期", value: target.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN"))),
                          emphasized: true)
                ResultRow(title: "星期", value: chineseWeekday(target))
            }
        }
    }

    /// [a, b) 区间里的工作日数
    private func workdays(from a: Date, to b: Date) -> Int {
        let total = cal.dateComponents([.day], from: a, to: b).day ?? 0
        let fullWeeks = total / 7
        var count = fullWeeks * 5
        var d = cal.date(byAdding: .day, value: fullWeeks * 7, to: a)!
        while d < b {
            let w = cal.component(.weekday, from: d)
            if w != 1 && w != 7 { count += 1 }
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        return count
    }
}

// MARK: - 大写金额

struct ChineseAmountView: View {
    @State private var text = ""

    var body: some View {
        Form {
            Section {
                NumberField(title: "金额", text: $text, unit: "元")
            }
            if let result = ChineseAmount.convert(text) {
                Section("大写") {
                    Text(result)
                        .font(.title3)
                        .textSelection(.enabled)
                        .padding(.vertical, 4)
                    Button {
                        UIPasteboard.general.string = result
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                }
            } else if !text.isEmpty {
                Section {
                    Text("请输入 0 – 9999,9999,9999.99 之间的金额，最多两位小数")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .keyboardDoneButton()
    }
}

enum ChineseAmount {
    private static let digits = Array("零壹贰叁肆伍陆柒捌玖")
    private static let units = ["", "拾", "佰", "仟"]
    private static let bigUnits = ["", "万", "亿"]

    /// 数字转人民币大写，如 1001.5 → 壹仟零壹元伍角
    static func convert(_ input: String) -> String? {
        let s = input.replacingOccurrences(of: ",", with: "")
        guard let dec = Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")), dec >= 0 else { return nil }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count > 2 || (parts.count == 2 && parts[1].count > 2) { return nil }
        var rounded = Decimal(), d = dec
        NSDecimalRound(&rounded, &d, 2, .plain)
        let cents = NSDecimalNumber(decimal: rounded * 100).int64Value
        guard cents < 1_000_000_000_000_00 else { return nil }

        let yuan = cents / 100
        let jiao = Int((cents / 10) % 10)
        let fen = Int(cents % 10)

        var out = ""
        if yuan > 0 {
            out = integerPart(yuan) + "元"
        }
        if jiao == 0 && fen == 0 {
            return (out.isEmpty ? "零元" : out) + "整"
        }
        if jiao > 0 {
            out += String(digits[jiao]) + "角"
        } else if yuan > 0 {
            out += "零"
        }
        if fen > 0 { out += String(digits[fen]) + "分" }
        return out
    }

    private static func integerPart(_ n: Int64) -> String {
        // 按 4 位一组：个、万、亿
        var groups: [Int] = []
        var v = n
        while v > 0 { groups.append(Int(v % 10000)); v /= 10000 }

        var result = ""
        for i in stride(from: groups.count - 1, through: 0, by: -1) {
            let g = groups[i]
            if g == 0 { continue }
            // 不是最高组、且本组不满千位（或中间隔了全零组），要补「零」
            if !result.isEmpty && (g < 1000 || groups[i + 1] == 0) && !result.hasSuffix("零") {
                result += "零"
            }
            result += group(g) + bigUnits[i]
        }
        return result
    }

    private static func group(_ g: Int) -> String {
        var s = ""
        var zero = false
        let ds = [g / 1000, (g / 100) % 10, (g / 10) % 10, g % 10]
        for (i, d) in ds.enumerated() {
            if d == 0 {
                if !s.isEmpty { zero = true }
            } else {
                if zero { s += "零"; zero = false }
                s += String(digits[d]) + units[3 - i]
            }
        }
        return s
    }
}

// MARK: - 进制

struct BaseConverterView: View {
    @State private var text = ""
    @State private var base = 10

    private let bases: [(Int, String)] = [(2, "二进制"), (8, "八进制"), (10, "十进制"), (16, "十六进制")]

    private var value: UInt64? {
        let s = text.replacingOccurrences(of: " ", with: "").lowercased()
        guard !s.isEmpty else { return nil }
        return UInt64(s, radix: base)
    }

    var body: some View {
        Form {
            Section {
                Picker("输入进制", selection: Binding(get: { base }, set: { switchBase(to: $0) })) {
                    ForEach(bases, id: \.0) { Text($0.1).tag($0.0) }
                }
                .pickerStyle(.segmented)
                TextField("输入数字", text: $text)
                    .font(.title3.monospaced())
                    .keyboardType(base == 16 ? .asciiCapable : .numberPad)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            } footer: {
                if !text.isEmpty && value == nil {
                    Text("不是有效的\(bases.first { $0.0 == base }?.1 ?? "")数字（仅支持非负整数）")
                        .foregroundStyle(.red)
                }
            }

            if let v = value {
                Section("结果") {
                    ResultRow(title: "二进制", value: grouped(String(v, radix: 2), every: 4))
                    ResultRow(title: "八进制", value: String(v, radix: 8))
                    ResultRow(title: "十进制", value: String(v))
                    ResultRow(title: "十六进制", value: String(v, radix: 16).uppercased())
                }
            }
        }
        .keyboardDoneButton()
    }

    /// 切换进制时，把当前数值转成新进制继续编辑
    private func switchBase(to new: Int) {
        if let v = value {
            text = String(v, radix: new).uppercased()
        } else {
            text = ""
        }
        base = new
    }

    private func grouped(_ s: String, every n: Int) -> String {
        var out = ""
        for (i, ch) in s.enumerated() {
            if i > 0 && (s.count - i) % n == 0 { out += " " }
            out.append(ch)
        }
        return out
    }
}
