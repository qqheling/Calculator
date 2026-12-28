import Foundation

/// 把算式和按键转成适合朗读的中文（语音播报和旁白共用）
enum SpeechText {
    static func key(_ k: String) -> String {
        switch k {
        case "+": return "加"
        case "-", "−": return "减"
        case "×": return "乘"
        case "÷": return "除以"
        case "=": return "等于"
        case ".": return "点"
        case "%": return "百分号"
        case "(": return "左括号"
        case ")": return "右括号"
        case "^": return "次方"
        case "√": return "根号"
        case "⌫": return "退格"
        case "AC": return "清空"
        case "π": return "派"
        case "x²": return "平方"
        case "n!": return "阶乘"
        case "2nd": return "切换反三角函数"
        case "Deg": return "角度制"
        case "Rad": return "弧度制"
        case "Ans": return "上次结果"
        case "sin": return "正弦"
        case "cos": return "余弦"
        case "tan": return "正切"
        case "asin": return "反正弦"
        case "acos": return "反余弦"
        case "atan": return "反正切"
        case "ln": return "自然对数"
        case "log": return "常用对数"
        default: return k
        }
    }

    static func expression(_ s: String) -> String {
        var out = ""
        let chars = Array(s)
        for (i, c) in chars.enumerated() {
            switch c {
            case "-", "−":
                let unary = i == 0 || "+-−×÷(=".contains(chars[i - 1])
                out += unary ? "负" : "减"
            case ".": out += "."            // 数字里的小数点交给语音引擎
            case "%": out += "百分之"
            default: out += key(String(c))
            }
        }
        // 「10百分之」→「百分之10」
        return out.replacingOccurrences(of: #"([0-9.]+)百分之"#, with: "百分之$1", options: .regularExpression)
    }

    static func result(_ value: String) -> String { "等于" + expression(value) }
}
