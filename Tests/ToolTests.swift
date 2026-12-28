import Foundation

func testTools() {
    // 科学计算
    let p = ScientificParser(degrees: true)
    for (expr, want) in [
        ("sin(30)", 0.5), ("cos(60)", 0.5), ("tan(45)", 1), ("asin(1)", 90), ("2^3^2", 512), ("−2^2", -4),
        ("5!", 120), ("2π", 2 * Double.pi), ("√(16", 4), ("log(1000)", 3), ("ln(e)", 1), ("3(4+5)", 27),
        ("200+10%", 220), ("200−10%", 180), ("200×10%", 20), ("50%", 0.5), ("100+2×10%", 100.2),
        ("100+(10%)", 100.1), ("100+10%+10%", 121), ("100+50%^2", 100.25),
    ] { near(try? p.evaluate(expr), want, "科学 \(expr)", tolerance: 1e-9) }
    expect((try? p.evaluate("1÷0")) == nil, "科学除以 0")
    expect((try? p.evaluate("√(−1)")) == nil, "负数开方")

    // 分数
    equal((Fraction.make(1, 2)! + Fraction.make(1, 3)!)?.text, "5/6", "1/2+1/3")
    equal((Fraction.make(3, 4)! / Fraction.make(3, 8)!)?.text, "2", "3/4÷3/8")
    equal(Fraction.make(-7, 2)!.mixed, "-3 1/2", "带分数")

    // 房贷：100 万、3.05%、30 年
    let annuity = LoanMath.schedule(principal: 1_000_000, monthlyRate: 0.0305 / 12, months: 360, method: .annuity)
    equal(annuity.count, 360, "等额本息期数")
    near(annuity[0].payment, 4243.05, "等额本息月供")
    near(annuity.reduce(0) { $0 + $1.principal }, 1_000_000, "本金合计", tolerance: 0.01)
    near(annuity.last!.remaining, 0, "还清", tolerance: 0.01)
    let linear = LoanMath.schedule(principal: 1_200_000, monthlyRate: 0.003, months: 240, method: .linear)
    near(linear[0].payment, 5000 + 3600, "等额本金首月")
    near(linear.reduce(0) { $0 + $1.interest }, 1_200_000 * 0.003 * 241 / 2, "等额本金总利息")
    near(LoanMath.schedule(principal: 12_000, monthlyRate: 0, months: 12, method: .annuity)[0].payment, 1000, "零利率")

    // 个税
    near(TaxMath.annualTax(60_000), 3480, "年应纳税所得 6 万")
    near(TaxMath.annualTax(36_000), 1080, "第一档上限")
    near(TaxMath.annualTax(0), 0, "不用交税")
    near(TaxMath.bonusTaxSeparate(36_000), 1080, "年终奖 3.6 万")
    near(TaxMath.bonusTaxSeparate(36_001), 3390.1, "年终奖临界点")

    // 大写金额
    for (n, want) in [("1001.5", "壹仟零壹元伍角"), ("100000", "壹拾万元整"), ("10001", "壹万零壹元整"),
                      ("0.05", "伍分"), ("100.05", "壹佰元零伍分"), ("0", "零元整")] {
        equal(ChineseAmount.convert(n), want, "大写 \(n)")
    }

    // 草稿本
    let lines = ["房租 3500", "电费 120+86.5", "合计", "单价 = 12", "单价 × 3"].map { ScratchLine(text: $0) }
    let values = ScratchEvaluator.evaluate(lines)
    near(values[1], 206.5, "草稿本带说明")
    near(values[2], 3706.5, "草稿本合计")
    near(values[4], 36, "草稿本变量")

    // 首页搜索
    expect(Tool.mortgage.matches("房贷"), "搜名字")
    expect(Tool.mortgage.matches("月供"), "搜关键词")
    expect(Tool.mortgage.matches("fangdai"), "搜拼音")
    expect(Tool.mortgage.matches("fd"), "搜拼音首字母")
    expect(!Tool.mortgage.matches("生肖"), "不相关的搜不到")
    equal(Set(Tool.allCases.map(\.title)).count, Tool.allCases.count, "工具不重名")

    // 导出
    equal(CSV.make(header: ["算式", "备注"], rows: [["-5+3", "a,\"b\""], ["-5", "=1+1"]]),
          "\u{FEFF}算式,备注\r\n'-5+3,\"a,\"\"b\"\"\"\r\n-5,'=1+1\r\n", "CSV 转义")
}
