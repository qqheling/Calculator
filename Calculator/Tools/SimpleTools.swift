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
