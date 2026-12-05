import AppIntents

/// 在「快捷指令」App 和 Siri 里出现的捷径
struct HelingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenScanIntent(), phrases: [
            "用\(.applicationName)扫描求和",
            "\(.applicationName)扫描求和",
        ])
        AppShortcut(intent: OpenScratchIntent(), phrases: [
            "打开\(.applicationName)草稿本",
        ])
        AppShortcut(intent: OpenCalculatorIntent(), phrases: [
            "打开\(.applicationName)",
        ])
    }
}
