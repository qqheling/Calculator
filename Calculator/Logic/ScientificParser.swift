import Foundation

// MARK: - 表达式求值（递归下降）

/// 支持 + − × ÷ ^ ( ) ! %、sin cos tan asin acos atan ln log √、π e、隐式乘法（如 2π、3(4+5)）
struct ScientificParser {
    enum Token: Equatable {
        case number(Double)
        case op(Character)          // + - × ÷ ^
        case lparen, rparen
        case fn(String)
        case postfix(Character)     // ! %
    }

    enum ParseError: Error { case syntax, domain }

    static let functions = ["asin", "acos", "atan", "sin", "cos", "tan", "ln", "log", "√"]

    var degrees: Bool
    var ans: Double = 0

    func evaluate(_ expr: String) throws -> Double {
        var tokens = try tokenize(expr)
        // 自动补齐右括号（函数 token 自带一个左括号）
        let open = tokens.filter { t in
            if case .fn = t { return true }
            return t == .lparen
        }.count
        let close = tokens.filter { $0 == .rparen }.count
        if open > close { tokens += Array(repeating: .rparen, count: open - close) }
        var p = Parser(tokens: tokens, degrees: degrees)
        let v = try p.expression()
        guard p.index == tokens.count else { throw ParseError.syntax }
        guard v.isFinite else { throw ParseError.domain }
        return v
    }

    func tokenize(_ s: String) throws -> [Token] {
        var out: [Token] = []
        let chars = Array(s)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isNumber || c == "." {
                var j = i
                while j < chars.count, chars[j].isNumber || chars[j] == "." { j += 1 }
                guard let v = Double(String(chars[i..<j])) else { throw ParseError.syntax }
                out.append(.number(v))
                i = j
                continue
            }
            switch c {
            case "+", "-", "−", "×", "*", "÷", "/", "^":
                let map: [Character: Character] = ["−": "-", "*": "×", "/": "÷"]
                out.append(.op(map[c] ?? c))
            case "(": out.append(.lparen)
            case ")": out.append(.rparen)
            case "!", "%": out.append(.postfix(c))
            case "π": out.append(.number(.pi))
            case "e": out.append(.number(M_E))
            default:
                let rest = String(chars[i...])
                if rest.hasPrefix("Ans") {
                    out.append(.number(ans))
                    i += 3
                    continue
                }
                guard let name = Self.functions.first(where: { rest.hasPrefix($0) }) else { throw ParseError.syntax }
                i += name.count
                // 函数名后面的 ( 一并吃掉
                if i < chars.count, chars[i] == "(" { i += 1 }
                out.append(.fn(name))
                continue
            }
            i += 1
        }
        return out
    }

    private struct Parser {
        let tokens: [Token]
        let degrees: Bool
        var index = 0
        /// 刚解析完的一项是不是单独的百分数（a ± b% = a × (1 ± b%)，和计算页一致）
        var isPercent = false

        var peek: Token? { index < tokens.count ? tokens[index] : nil }

        mutating func next() -> Token? {
            defer { index += 1 }
            return peek
        }

        mutating func expression() throws -> Double {
            var v = try term()
            while case .op(let o)? = peek, o == "+" || o == "-" {
                index += 1
                let r = try term()
                let rhs = isPercent ? v * r : r
                v = o == "+" ? v + rhs : v - rhs
                isPercent = false
            }
            return v
        }

        mutating func term() throws -> Double {
            var v = try unary()
            while true {
                if case .op(let o)? = peek, o == "×" || o == "÷" {
                    index += 1
                    let r = try unary()
                    if o == "÷" && r == 0 { throw ParseError.domain }
                    v = o == "×" ? v * r : v / r
                    isPercent = false
                } else if startsPrimary(peek) {
                    v *= try unary()          // 隐式乘法
                    isPercent = false
                } else {
                    return v
                }
            }
        }

        func startsPrimary(_ t: Token?) -> Bool {
            switch t {
            case .number?, .lparen?, .fn?: return true
            default: return false
            }
        }

        mutating func unary() throws -> Double {
            if case .op("-")? = peek { index += 1; return -(try unary()) }
            if case .op("+")? = peek { index += 1; return try unary() }
            return try power()
        }

        mutating func power() throws -> Double {
            let base = try postfix()
            if case .op("^")? = peek {
                index += 1
                let exp = try unary()        // 右结合
                isPercent = false
                return pow(base, exp)
            }
            return base
        }

        mutating func postfix() throws -> Double {
            var v = try primary()
            isPercent = false
            while case .postfix(let p)? = peek {
                index += 1
                if p == "%" {
                    v /= 100
                    isPercent = true
                } else {
                    guard v >= 0, v <= 170, v == v.rounded() else { throw ParseError.domain }
                    v = tgamma(v + 1)
                    isPercent = false
                }
            }
            return v
        }

        mutating func primary() throws -> Double {
            switch next() {
            case .number(let v)?:
                return v
            case .lparen?:
                let v = try expression()
                guard case .rparen? = next() else { throw ParseError.syntax }
                return v
            case .fn(let name)?:
                let x = try expression()
                guard case .rparen? = next() else { throw ParseError.syntax }
                return try apply(name, x)
            default:
                throw ParseError.syntax
            }
        }

        func apply(_ name: String, _ x: Double) throws -> Double {
            let toRad = degrees ? Double.pi / 180 : 1
            switch name {
            case "sin": return clean(sin(x * toRad))
            case "cos": return clean(cos(x * toRad))
            case "tan":
                let c = cos(x * toRad)
                guard abs(c) > 1e-12 else { throw ParseError.domain }
                return clean(tan(x * toRad))
            case "asin", "acos":
                guard (-1...1).contains(x) else { throw ParseError.domain }
                return (name == "asin" ? asin(x) : acos(x)) / toRad
            case "atan": return atan(x) / toRad
            case "ln":
                guard x > 0 else { throw ParseError.domain }
                return log(x)
            case "log":
                guard x > 0 else { throw ParseError.domain }
                return log10(x)
            case "√":
                guard x >= 0 else { throw ParseError.domain }
                return x.squareRoot()
            default: throw ParseError.syntax
            }
        }

        /// 去掉 sin(180°) 这类浮点残差
        func clean(_ v: Double) -> Double { abs(v) < 1e-12 ? 0 : v }
    }
}
