import SwiftUI

struct UnitDef: Hashable {
    let name: String
    let symbol: String
    /// 换算到基准单位的系数（温度另行处理）
    let factor: Double
}

struct UnitCategory: Identifiable, Hashable {
    let id: String
    let name: String
    let units: [UnitDef]

    static let all: [UnitCategory] = [
        UnitCategory(id: "length", name: "长度", units: [
            .init(name: "千米", symbol: "km", factor: 1000),
            .init(name: "米", symbol: "m", factor: 1),
            .init(name: "分米", symbol: "dm", factor: 0.1),
            .init(name: "厘米", symbol: "cm", factor: 0.01),
            .init(name: "毫米", symbol: "mm", factor: 0.001),
            .init(name: "微米", symbol: "μm", factor: 1e-6),
            .init(name: "里", symbol: "里", factor: 500),
            .init(name: "丈", symbol: "丈", factor: 10.0 / 3),
            .init(name: "尺", symbol: "尺", factor: 1.0 / 3),
            .init(name: "寸", symbol: "寸", factor: 1.0 / 30),
            .init(name: "英里", symbol: "mi", factor: 1609.344),
            .init(name: "码", symbol: "yd", factor: 0.9144),
            .init(name: "英尺", symbol: "ft", factor: 0.3048),
            .init(name: "英寸", symbol: "in", factor: 0.0254),
            .init(name: "海里", symbol: "nmi", factor: 1852),
        ]),
        UnitCategory(id: "area", name: "面积", units: [
            .init(name: "平方千米", symbol: "km²", factor: 1e6),
            .init(name: "公顷", symbol: "ha", factor: 1e4),
            .init(name: "亩", symbol: "亩", factor: 10000.0 / 15),
            .init(name: "平方米", symbol: "m²", factor: 1),
            .init(name: "平方分米", symbol: "dm²", factor: 0.01),
            .init(name: "平方厘米", symbol: "cm²", factor: 1e-4),
            .init(name: "英亩", symbol: "acre", factor: 4046.8564224),
            .init(name: "平方英尺", symbol: "ft²", factor: 0.09290304),
            .init(name: "平方英寸", symbol: "in²", factor: 0.00064516),
        ]),
        UnitCategory(id: "volume", name: "体积", units: [
            .init(name: "立方米", symbol: "m³", factor: 1),
            .init(name: "升", symbol: "L", factor: 0.001),
            .init(name: "分升", symbol: "dL", factor: 1e-4),
            .init(name: "毫升", symbol: "mL", factor: 1e-6),
            .init(name: "立方厘米", symbol: "cm³", factor: 1e-6),
            .init(name: "美制加仑", symbol: "gal", factor: 0.003785411784),
            .init(name: "英制加仑", symbol: "UK gal", factor: 0.00454609),
            .init(name: "美制液量盎司", symbol: "fl oz", factor: 2.95735295625e-5),
            .init(name: "立方英尺", symbol: "ft³", factor: 0.028316846592),
        ]),
        UnitCategory(id: "mass", name: "重量", units: [
            .init(name: "吨", symbol: "t", factor: 1000),
            .init(name: "千克", symbol: "kg", factor: 1),
            .init(name: "克", symbol: "g", factor: 0.001),
            .init(name: "毫克", symbol: "mg", factor: 1e-6),
            .init(name: "斤", symbol: "斤", factor: 0.5),
            .init(name: "两", symbol: "两", factor: 0.05),
            .init(name: "钱", symbol: "钱", factor: 0.005),
            .init(name: "磅", symbol: "lb", factor: 0.45359237),
            .init(name: "盎司", symbol: "oz", factor: 0.028349523125),
            .init(name: "克拉", symbol: "ct", factor: 0.0002),
        ]),
        UnitCategory(id: "temperature", name: "温度", units: [
            .init(name: "摄氏度", symbol: "°C", factor: 1),
            .init(name: "华氏度", symbol: "°F", factor: 1),
            .init(name: "开尔文", symbol: "K", factor: 1),
        ]),
        UnitCategory(id: "speed", name: "速度", units: [
            .init(name: "米/秒", symbol: "m/s", factor: 1),
            .init(name: "千米/时", symbol: "km/h", factor: 1 / 3.6),
            .init(name: "英里/时", symbol: "mph", factor: 0.44704),
            .init(name: "节", symbol: "kn", factor: 1852.0 / 3600),
            .init(name: "马赫", symbol: "Ma", factor: 340.3),
        ]),
        UnitCategory(id: "time", name: "时间", units: [
            .init(name: "年（365 天）", symbol: "yr", factor: 31_536_000),
            .init(name: "周", symbol: "wk", factor: 604_800),
            .init(name: "天", symbol: "d", factor: 86_400),
            .init(name: "小时", symbol: "h", factor: 3600),
            .init(name: "分钟", symbol: "min", factor: 60),
            .init(name: "秒", symbol: "s", factor: 1),
            .init(name: "毫秒", symbol: "ms", factor: 0.001),
        ]),
        UnitCategory(id: "data", name: "数据", units: [
            .init(name: "比特", symbol: "bit", factor: 0.125),
            .init(name: "字节", symbol: "B", factor: 1),
            .init(name: "KB", symbol: "KB", factor: 1024),
            .init(name: "MB", symbol: "MB", factor: 1_048_576),
            .init(name: "GB", symbol: "GB", factor: 1_073_741_824),
            .init(name: "TB", symbol: "TB", factor: 1_099_511_627_776),
        ]),
        UnitCategory(id: "pressure", name: "压强", units: [
            .init(name: "帕", symbol: "Pa", factor: 1),
            .init(name: "千帕", symbol: "kPa", factor: 1000),
            .init(name: "兆帕", symbol: "MPa", factor: 1e6),
            .init(name: "标准大气压", symbol: "atm", factor: 101_325),
            .init(name: "巴", symbol: "bar", factor: 100_000),
            .init(name: "毫米汞柱", symbol: "mmHg", factor: 133.322387415),
            .init(name: "磅/平方英寸", symbol: "psi", factor: 6894.757293168),
        ]),
        UnitCategory(id: "energy", name: "能量", units: [
            .init(name: "焦耳", symbol: "J", factor: 1),
            .init(name: "千焦", symbol: "kJ", factor: 1000),
            .init(name: "卡", symbol: "cal", factor: 4.184),
            .init(name: "千卡（大卡）", symbol: "kcal", factor: 4184),
            .init(name: "千瓦时（度）", symbol: "kWh", factor: 3_600_000),
        ]),
    ]
}

struct UnitConverterView: View {
    @AppStorage("unit.category") private var categoryID = "length"
    @State private var fromIndex = 1
    @State private var text = "1"

    private var category: UnitCategory {
        UnitCategory.all.first { $0.id == categoryID } ?? UnitCategory.all[0]
    }

    var body: some View {
        Form {
            Section {
                Picker("类别", selection: Binding(get: { categoryID }, set: { categoryID = $0; fromIndex = 0 })) {
                    ForEach(UnitCategory.all) { Text($0.name).tag($0.id) }
                }
                Picker("单位", selection: $fromIndex) {
                    ForEach(category.units.indices, id: \.self) { i in
                        Text("\(category.units[i].name) \(category.units[i].symbol)").tag(i)
                    }
                }
                NumberField(title: "数值", text: $text, unit: category.units[safe: fromIndex]?.symbol,
                            keyboard: categoryID == "temperature" ? .numbersAndPunctuation : .decimalPad)
            }

            if let v = text.number, let from = category.units[safe: fromIndex] {
                Section("换算结果") {
                    ForEach(category.units.indices, id: \.self) { i in
                        let u = category.units[i]
                        if i != fromIndex {
                            HStack {
                                Text(u.name)
                                Spacer()
                                Text(Fmt.smart(convert(v, from: from, to: u)))
                                    .monospacedDigit()
                                    .textSelection(.enabled)
                                Text(u.symbol).foregroundStyle(.secondary).frame(minWidth: 36, alignment: .leading)
                            }
                        }
                    }
                }
            }
        }
        .keyboardDoneButton()
    }

    private func convert(_ v: Double, from: UnitDef, to: UnitDef) -> Double {
        if categoryID == "temperature" {
            let c: Double
            switch from.symbol {
            case "°F": c = (v - 32) * 5 / 9
            case "K": c = v - 273.15
            default: c = v
            }
            switch to.symbol {
            case "°F": return c * 9 / 5 + 32
            case "K": return c + 273.15
            default: return c
            }
        }
        return v * from.factor / to.factor
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
