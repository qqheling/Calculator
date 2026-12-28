import Foundation

private func calc(_ s: String) -> String {
    switch CalculatorEngine.evaluate(s) {
    case .success(let v): return NSDecimalNumber(decimal: v).stringValue
    case .failure(let e): return e.message
    }
}

/// 模拟按键：数字和符号照写，n 表示 =，b 表示退格
private func press(_ keys: String, on e: CalculatorEngine) {
    for k in keys {
        switch k {
        case "0"..."9": e.inputDigit(Int(String(k))!)
        case ".": e.inputDecimalPoint()
        case "(": e.inputParenthesis(open: true)
        case ")": e.inputParenthesis(open: false)
        case "%": e.inputPercent()
        case "=": e.equals()
        case "b": e.backspace()
        default: e.inputOperator(k)
        }
    }
}

func testEngine() throws {
    for (expr, want) in [
        ("1+2×3", "7"), ("(1+2)×3", "9"), ("0.1+0.2", "0.3"), ("10÷4", "2.5"), ("2-3-4", "-5"),
        ("100÷10÷2", "5"), ("-5+3", "-2"), ("5×-3", "-15"), ("5-(-3)", "8"), ("((2+3)×2", "10"),
        ("200+10%", "220"), ("200-10%", "180"), ("200×10%", "20"), ("50%", "0.5"), ("100+(5%)", "100.05"),
        ("5÷0", "不能除以 0"), ("5+", "算式有误"), ("999999999999999×999999999999999", "999999999999998000000000000001"),
    ] { equal(calc(expr), want, expr) }

    let e = CalculatorEngine()
    e.clearHistory()
    func last(_ keys: String) -> String {
        e.clear()
        press(keys, on: e)
        return e.history.last?.result ?? "无"
    }
    equal(last("6000÷22="), "272.72727273", "保留 8 位小数")
    equal(last("1÷3×3="), "1", "1÷3×3")
    equal(last("5+-×3="), "15", "连按运算符时替换")
    equal(last("007+1="), "8", "去掉前导 0")
    equal(last("1.2.3+1="), "2.23", "只允许一个小数点")
    equal(last("(1+2=") , "3", "自动补右括号")
    equal(last("2+3=×4="), "20", "接着上次结果算")
    equal(last("12b+1="), "2", "退格")

    e.clear(); let count = e.history.count
    press("5÷0=", on: e)
    equal(e.errorMessage, "不能除以 0", "除以 0 提示")
    equal(e.history.count, count, "出错不记历史")

    equal(e.paste("128 + 56*3 ="), true, "粘贴")
    equal(e.preview, "296", "粘贴后预览")
    equal(e.paste("你好"), false, "粘贴无效文字")

    // 粘贴识别
    for (text, want) in [
        ("128+56×3", "128+56×3"), ("１２＋３", "12+3"), ("1,234.5 + 2,000", "1234.5+2000"),
        ("¥35.5+¥12", "35.5+12"), ("3 x 4", "3×4"), ("（1+2）*3=9", "(1+2)×3"),
        ("合计：12+3", "12+3"), ("100加20减5", "100+20-5"), ("8除以2", "8÷2"), ("2(3+4)", "2×(3+4)"),
        ("买菜清单\n12+8.5\n谢谢", "12+8.5"), ("42", "42"),
    ] { equal(ExpressionPaste.normalize(text), want, "粘贴 \(text)") }
    for bad in ["", "你好", "12 34", "5+", "1)+2", "12:30"] {
        equal(ExpressionPaste.normalize(bad), nil, "拒绝 \(bad)")
    }

    // 语音
    equal(SpeechText.expression("5×-3"), "5乘负3", "朗读负数")
    equal(SpeechText.expression("200+10%"), "200加百分之10", "朗读百分数")
    equal(SpeechText.result("-2.5"), "等于负2.5", "朗读结果")
}

func testClearScreen() {
    let e = CalculatorEngine()
    e.clearHistory()
    e.restoreScreen()
    e.record(expression: "1+1", result: "2")
    e.inputDigit(5)
    e.clearScreen()
    equal(e.expression, "", "清屏清掉算式")
    equal(e.screenHistory.count, 0, "清屏后屏幕没有历史")
    equal(e.history.count, 1, "清屏不删历史")
    equal(CalculatorEngine().screenHistory.count, 0, "重开后仍是清屏状态")
    e.record(expression: "2+2", result: "4")
    equal(e.screenHistory.map(\.result), ["4"], "清屏后只显示新算的")
    e.restoreScreen()
    equal(e.screenHistory.map(\.result), ["2", "4"], "可以找回")
}
