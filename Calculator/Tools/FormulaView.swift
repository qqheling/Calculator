import SwiftUI

/// 一个公式：若干输入 → 若干输出
struct Formula: Identifiable, Hashable {
    let id: String
    let group: String
    let name: String
    let expression: String
    let inputs: [String]
    let compute: ([Double]) -> [(String, String)]

    static func == (a: Formula, b: Formula) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    private static func n(_ v: Double) -> String { Fmt.smart(v) }

    static let all: [Formula] = [
        // 平面几何
        Formula(id: "circle", group: "平面图形", name: "圆", expression: "C = 2πr，S = πr²", inputs: ["半径 r"]) { v in
            [("周长", n(2 * .pi * v[0])), ("面积", n(.pi * v[0] * v[0])), ("直径", n(2 * v[0]))]
        },
        Formula(id: "rect", group: "平面图形", name: "长方形", expression: "C = 2(a+b)，S = ab", inputs: ["长 a", "宽 b"]) { v in
            [("周长", n(2 * (v[0] + v[1]))), ("面积", n(v[0] * v[1])), ("对角线", n(hypot(v[0], v[1])))]
        },
        Formula(id: "triangle", group: "平面图形", name: "三角形（底和高）", expression: "S = ah / 2", inputs: ["底 a", "高 h"]) { v in
            [("面积", n(v[0] * v[1] / 2))]
        },
        Formula(id: "heron", group: "平面图形", name: "三角形（三边，海伦公式）", expression: "S = √(p(p−a)(p−b)(p−c))", inputs: ["边 a", "边 b", "边 c"]) { v in
            let p = (v[0] + v[1] + v[2]) / 2
            let s = p * (p - v[0]) * (p - v[1]) * (p - v[2])
            return s > 0 ? [("面积", n(s.squareRoot())), ("周长", n(2 * p))] : [("结果", "三边无法构成三角形")]
        },
        Formula(id: "trapezoid", group: "平面图形", name: "梯形", expression: "S = (a+b)h / 2", inputs: ["上底 a", "下底 b", "高 h"]) { v in
            [("面积", n((v[0] + v[1]) * v[2] / 2))]
        },
        Formula(id: "sector", group: "平面图形", name: "扇形", expression: "S = θπr² / 360", inputs: ["半径 r", "圆心角 θ（度）"]) { v in
            [("面积", n(v[1] / 360 * .pi * v[0] * v[0])), ("弧长", n(v[1] / 360 * 2 * .pi * v[0]))]
        },
        Formula(id: "pythagoras", group: "平面图形", name: "勾股定理", expression: "c = √(a² + b²)", inputs: ["直角边 a", "直角边 b"]) { v in
            [("斜边 c", n(hypot(v[0], v[1])))]
        },
        // 立体几何
        Formula(id: "cuboid", group: "立体图形", name: "长方体", expression: "V = abc", inputs: ["长 a", "宽 b", "高 c"]) { v in
            [("体积", n(v[0] * v[1] * v[2])), ("表面积", n(2 * (v[0] * v[1] + v[1] * v[2] + v[0] * v[2])))]
        },
        Formula(id: "cube", group: "立体图形", name: "正方体", expression: "V = a³", inputs: ["棱长 a"]) { v in
            [("体积", n(pow(v[0], 3))), ("表面积", n(6 * v[0] * v[0]))]
        },
        Formula(id: "cylinder", group: "立体图形", name: "圆柱", expression: "V = πr²h", inputs: ["底面半径 r", "高 h"]) { v in
            let r = v[0], h = v[1]
            return [("体积", n(.pi * r * r * h)), ("侧面积", n(2 * .pi * r * h)), ("表面积", n(2 * .pi * r * (r + h)))]
        },
        Formula(id: "cone", group: "立体图形", name: "圆锥", expression: "V = πr²h / 3", inputs: ["底面半径 r", "高 h"]) { v in
            let r = v[0], h = v[1], l = hypot(r, h)
            return [("体积", n(.pi * r * r * h / 3)), ("母线", n(l)), ("表面积", n(.pi * r * (r + l)))]
        },
        Formula(id: "sphere", group: "立体图形", name: "球", expression: "V = 4πr³ / 3", inputs: ["半径 r"]) { v in
            [("体积", n(4 * .pi * pow(v[0], 3) / 3)), ("表面积", n(4 * .pi * v[0] * v[0]))]
        },
        // 代数
        Formula(id: "quadratic", group: "代数", name: "一元二次方程", expression: "ax² + bx + c = 0", inputs: ["a", "b", "c"]) { v in
            let a = v[0], b = v[1], c = v[2]
            guard a != 0 else {
                return b != 0 ? [("x", n(-c / b))] : [("结果", c == 0 ? "任意实数" : "无解")]
            }
            let d = b * b - 4 * a * c
            if d > 0 {
                return [("判别式 Δ", n(d)), ("x₁", n((-b + d.squareRoot()) / (2 * a))), ("x₂", n((-b - d.squareRoot()) / (2 * a)))]
            } else if d == 0 {
                return [("判别式 Δ", "0"), ("x₁ = x₂", n(-b / (2 * a)))]
            } else {
                let re = -b / (2 * a), im = (-d).squareRoot() / (2 * abs(a))
                return [("判别式 Δ", n(d)), ("x₁", "\(n(re)) + \(n(im))i"), ("x₂", "\(n(re)) − \(n(im))i")]
            }
        },
        Formula(id: "linear2", group: "代数", name: "二元一次方程组", expression: "a₁x + b₁y = c₁，a₂x + b₂y = c₂",
                inputs: ["a₁", "b₁", "c₁", "a₂", "b₂", "c₂"]) { v in
            let det = v[0] * v[4] - v[1] * v[3]
            guard det != 0 else { return [("结果", "无唯一解")] }
            return [("x", n((v[2] * v[4] - v[1] * v[5]) / det)), ("y", n((v[0] * v[5] - v[2] * v[3]) / det))]
        },
        Formula(id: "arith", group: "代数", name: "等差数列", expression: "aₙ = a₁ + (n−1)d，Sₙ = n(a₁+aₙ)/2", inputs: ["首项 a₁", "公差 d", "项数 n"]) { v in
            let an = v[0] + (v[2] - 1) * v[1]
            return [("末项 aₙ", n(an)), ("和 Sₙ", n(v[2] * (v[0] + an) / 2))]
        },
        Formula(id: "geo", group: "代数", name: "等比数列", expression: "aₙ = a₁qⁿ⁻¹，Sₙ = a₁(1−qⁿ)/(1−q)", inputs: ["首项 a₁", "公比 q", "项数 n"]) { v in
            let a1 = v[0], q = v[1], k = v[2]
            let s = q == 1 ? a1 * k : a1 * (1 - pow(q, k)) / (1 - q)
            return [("末项 aₙ", n(a1 * pow(q, k - 1))), ("和 Sₙ", n(s))]
        },
        // 生活
        Formula(id: "discount", group: "生活", name: "打折", expression: "现价 = 原价 × 折扣 / 10", inputs: ["原价", "折扣（如 8.5 折填 8.5）"]) { v in
            let now = v[0] * v[1] / 10
            return [("现价", Fmt.money(now)), ("节省", Fmt.money(v[0] - now))]
        },
        Formula(id: "profit", group: "生活", name: "利润率", expression: "利润率 = (售价 − 成本) / 成本", inputs: ["成本", "售价"]) { v in
            let p = v[1] - v[0]
            return [("利润", Fmt.money(p)), ("成本利润率", v[0] != 0 ? Fmt.percent(p / v[0]) : "—"),
                    ("销售毛利率", v[1] != 0 ? Fmt.percent(p / v[1]) : "—")]
        },
        Formula(id: "change", group: "生活", name: "增长率", expression: "增长率 = (新值 − 原值) / 原值", inputs: ["原值", "新值"]) { v in
            [("变化量", n(v[1] - v[0])), ("增长率", v[0] != 0 ? Fmt.percent((v[1] - v[0]) / abs(v[0])) : "—")]
        },
        Formula(id: "speed", group: "生活", name: "速度", expression: "v = s / t", inputs: ["路程（千米）", "时间（小时）"]) { v in
            v[1] != 0 ? [("速度", n(v[0] / v[1]) + " km/h"), ("配速", pace(v[1] * 60 / v[0]))] : [("结果", "时间不能为 0")]
        },
        Formula(id: "fuel", group: "生活", name: "油耗", expression: "百公里油耗 = 油量 / 里程 × 100", inputs: ["行驶里程（千米）", "加油量（升）", "油价（元/升）"]) { v in
            guard v[0] > 0 else { return [("结果", "里程需大于 0")] }
            return [("百公里油耗", n(v[1] / v[0] * 100) + " L"), ("每公里油费", Fmt.money(v[1] * v[2] / v[0]) + " 元")]
        },
        Formula(id: "ohm", group: "物理", name: "欧姆定律", expression: "I = U / R，P = UI", inputs: ["电压 U（伏）", "电阻 R（欧）"]) { v in
            guard v[1] != 0 else { return [("结果", "电阻不能为 0")] }
            let i = v[0] / v[1]
            return [("电流 I", n(i) + " A"), ("功率 P", n(v[0] * i) + " W")]
        },
        Formula(id: "density", group: "物理", name: "密度", expression: "ρ = m / V", inputs: ["质量 m（千克）", "体积 V（立方米）"]) { v in
            v[1] != 0 ? [("密度 ρ", n(v[0] / v[1]) + " kg/m³")] : [("结果", "体积不能为 0")]
        },
        Formula(id: "kinetic", group: "物理", name: "动能", expression: "Eₖ = mv² / 2", inputs: ["质量 m（千克）", "速度 v（米/秒）"]) { v in
            [("动能", n(v[0] * v[1] * v[1] / 2) + " J")]
        },
    ]

    private static func pace(_ minutesPerKm: Double) -> String {
        guard minutesPerKm.isFinite, minutesPerKm > 0 else { return "—" }
        let total = Int((minutesPerKm * 60).rounded())
        return "\(total / 60)′\(String(format: "%02d", total % 60))″ /km"
    }
}

struct FormulaListView: View {
    @State private var search = ""

    private var groups: [(String, [Formula])] {
        let list = search.isEmpty ? Formula.all : Formula.all.filter { $0.name.contains(search) || $0.group.contains(search) }
        var order: [String] = []
        for f in list where !order.contains(f.group) { order.append(f.group) }
        return order.map { g in (g, list.filter { $0.group == g }) }
    }

    var body: some View {
        List {
            ForEach(groups, id: \.0) { group in
                Section(group.0) {
                    ForEach(group.1) { f in
                        NavigationLink(value: f) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.name)
                                Text(f.expression).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "搜索公式")
        .navigationDestination(for: Formula.self) { FormulaDetailView(formula: $0) }
    }
}

struct FormulaDetailView: View {
    let formula: Formula
    @State private var values: [String]

    init(formula: Formula) {
        self.formula = formula
        _values = State(initialValue: Array(repeating: "", count: formula.inputs.count))
    }

    var body: some View {
        Form {
            Section {
                Text(formula.expression).font(.body.monospaced())
            }
            Section("输入") {
                ForEach(formula.inputs.indices, id: \.self) { i in
                    NumberField(title: formula.inputs[i], text: $values[i], placeholder: "",
                                keyboard: .numbersAndPunctuation)
                }
            }
            let nums = values.map(\.number)
            if nums.allSatisfy({ $0 != nil }) {
                Section("结果") {
                    ForEach(Array(formula.compute(nums.map { $0! }).enumerated()), id: \.offset) { _, r in
                        ResultRow(title: r.0, value: r.1, emphasized: true)
                    }
                }
            }
        }
        .navigationTitle(formula.name)
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneButton()
    }
}
