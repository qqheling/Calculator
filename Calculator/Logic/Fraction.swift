import Foundation

struct Fraction: Equatable {
    var n: Int
    var d: Int

    /// 约分并把负号放到分子上；溢出或分母为 0 返回 nil
    static func make(_ n: Int, _ d: Int) -> Fraction? {
        guard d != 0 else { return nil }
        let g = gcd(abs(n), abs(d))
        var nn = n / max(g, 1), dd = d / max(g, 1)
        if dd < 0 { nn = -nn; dd = -dd }
        return Fraction(n: nn, d: dd)
    }

    static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }

    private static func mul(_ a: Int, _ b: Int) -> Int? {
        let (r, o) = a.multipliedReportingOverflow(by: b); return o ? nil : r
    }
    private static func add(_ a: Int, _ b: Int) -> Int? {
        let (r, o) = a.addingReportingOverflow(b); return o ? nil : r
    }

    static func + (a: Fraction, b: Fraction) -> Fraction? {
        guard let x = mul(a.n, b.d), let y = mul(b.n, a.d), let s = add(x, y), let d = mul(a.d, b.d) else { return nil }
        return make(s, d)
    }
    static func - (a: Fraction, b: Fraction) -> Fraction? { a + Fraction(n: -b.n, d: b.d) }
    static func * (a: Fraction, b: Fraction) -> Fraction? {
        guard let n = mul(a.n, b.n), let d = mul(a.d, b.d) else { return nil }
        return make(n, d)
    }
    static func / (a: Fraction, b: Fraction) -> Fraction? {
        guard b.n != 0 else { return nil }
        return a * Fraction(n: b.d, d: b.n)
    }

    var text: String { d == 1 ? "\(n)" : "\(n)/\(d)" }

    var mixed: String {
        guard abs(n) >= d, d != 1 else { return text }
        let whole = n / d
        let rest = abs(n % d)
        return rest == 0 ? "\(whole)" : "\(whole) \(rest)/\(d)"
    }

    var decimal: Double { Double(n) / Double(d) }
}
