import Foundation

// CI 每次编译前运行：计算核心、各工具算法、更新逻辑。有一项不对就不出安装包。
var failures = 0
var passed = 0

func expect(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failures += 1; print("FAIL: \(name)") }
}
func equal<T: Equatable>(_ got: T, _ want: T, _ name: String) {
    if got == want { passed += 1 } else { failures += 1; print("FAIL: \(name)：得到 \(got)，应为 \(want)") }
}
func near(_ got: Double?, _ want: Double, _ name: String, tolerance: Double = 0.005) {
    guard let got, abs(got - want) <= tolerance else {
        failures += 1
        print("FAIL: \(name)：得到 \(got.map { "\($0)" } ?? "nil")，应为 \(want)")
        return
    }
    passed += 1
}

try testEngine()
testTools()
testLife()
testTimeFlow()
testClearScreen()
try testUpdate()

print("通过 \(passed) 项，失败 \(failures) 项")
exit(failures == 0 ? 0 : 1)
