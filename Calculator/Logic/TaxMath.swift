import Foundation

/// 个税：累计预扣法税率表和年终奖单独计税
enum TaxMath {
    static let threshold = 5000.0
    /// 年度综合所得税率表：(累计应纳税所得额上限, 税率, 速算扣除数)
    static let annualBrackets: [(Double, Double, Double)] = [
        (36_000, 0.03, 0), (144_000, 0.10, 2_520), (300_000, 0.20, 16_920), (420_000, 0.25, 31_920),
        (660_000, 0.30, 52_920), (960_000, 0.35, 85_920), (.infinity, 0.45, 181_920),
    ]
    /// 年终奖单独计税用的月度税率表（按 奖金 ÷ 12 找税率）
    static let monthlyBrackets: [(Double, Double, Double)] = [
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
}
