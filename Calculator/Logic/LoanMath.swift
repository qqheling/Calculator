import Foundation

enum RepayMethod: String, CaseIterable { case annuity = "等额本息", linear = "等额本金" }

struct LoanRow: Identifiable {
    let id: Int
    var payment, principal, interest, remaining: Double
}

enum LoanMath {
    /// 生成还款计划。linearPrincipal：等额本金时每月固定还的本金（缩短年限时沿用原值）
    static func schedule(principal p: Double, monthlyRate i: Double, months n: Int,
                         method: RepayMethod, linearPrincipal: Double? = nil) -> [LoanRow] {
        guard p > 0, n > 0 else { return [] }
        var rows: [LoanRow] = []
        var remaining = p
        switch method {
        case .annuity:
            let m = i == 0 ? p / Double(n) : p * i * pow(1 + i, Double(n)) / (pow(1 + i, Double(n)) - 1)
            for k in 1...n {
                let interest = remaining * i
                let principal = min(m - interest, remaining)
                remaining = max(remaining - principal, 0)
                rows.append(LoanRow(id: k, payment: principal + interest, principal: principal, interest: interest, remaining: remaining))
            }
        case .linear:
            let pp = linearPrincipal ?? p / Double(n)
            var k = 0
            while remaining > 0.005 && k < 1200 {
                k += 1
                let interest = remaining * i
                let principal = min(pp, remaining)
                remaining -= principal
                rows.append(LoanRow(id: k, payment: principal + interest, principal: principal, interest: interest, remaining: max(remaining, 0)))
            }
        }
        return rows
    }

    /// 等额本息保持月供不变时，还清 p 需要的期数
    static func monthsToRepay(principal p: Double, monthlyRate i: Double, payment m: Double) -> Int? {
        guard p > 0 else { return 0 }
        if i == 0 { return Int((p / m).rounded(.up)) }
        let x = 1 - p * i / m
        guard x > 0 else { return nil }
        return Int((-log(x) / log(1 + i)).rounded(.up))
    }

    /// 把几笔贷款的计划按期相加（组合贷）
    static func combine(_ a: [LoanRow], _ b: [LoanRow]) -> [LoanRow] {
        let n = max(a.count, b.count)
        return (0..<n).map { k in
            let x = k < a.count ? a[k] : LoanRow(id: k + 1, payment: 0, principal: 0, interest: 0, remaining: 0)
            let y = k < b.count ? b[k] : LoanRow(id: k + 1, payment: 0, principal: 0, interest: 0, remaining: 0)
            return LoanRow(id: k + 1, payment: x.payment + y.payment, principal: x.principal + y.principal,
                           interest: x.interest + y.interest, remaining: x.remaining + y.remaining)
        }
    }
}
