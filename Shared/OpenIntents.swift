import AppIntents

/// 打开 App 的某个页面：控制中心按钮、快捷指令、Siri 共用
struct OpenCalculatorIntent: AppIntent {
    static let title: LocalizedStringResource = "打开计算器"
    static let description = IntentDescription("打开荷凌计算器的计算页")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        WidgetBridge.setPendingRoute("helingcalc://calc")
        return .result()
    }
}

struct OpenScanIntent: AppIntent {
    static let title: LocalizedStringResource = "扫描求和"
    static let description = IntentDescription("拍照识别小票、账单里的数字并求和")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        WidgetBridge.setPendingRoute("helingcalc://tool/scan")
        return .result()
    }
}

struct OpenScratchIntent: AppIntent {
    static let title: LocalizedStringResource = "打开草稿本"
    static let description = IntentDescription("打开荷凌计算器的草稿本")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        WidgetBridge.setPendingRoute("helingcalc://tool/scratch")
        return .result()
    }
}
