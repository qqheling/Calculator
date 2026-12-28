import Foundation
#if canImport(WidgetKit) && os(iOS)
import WidgetKit
#endif

/// App 与小组件之间共享的数据（App Group）。
/// 签名时没有开启 App Group 也不会出错，只是小组件读不到最近结果，显示默认内容。
enum WidgetBridge {
    static let appGroup = "group.com.cjh.calculator"

    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    struct Last: Codable {
        let expression: String
        let result: String
        let date: Date
    }

    static func saveLast(expression: String, result: String) {
        let last = Last(expression: expression, result: result, date: Date())
        if let data = try? JSONEncoder().encode(last) {
            defaults.set(data, forKey: "widget.last")
        }
        reload(Kind.lastResult)
    }

    enum Kind {
        static let lastResult = "com.cjh.calculator.lastResult"
        static let timeFlow = "com.cjh.calculator.timeFlow"
        static let ledger = "com.cjh.calculator.ledger"
        static let countdown = "com.cjh.calculator.countdown"
    }

    private static func reload(_ kind: String) {
        #if canImport(WidgetKit) && os(iOS)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
        #endif
    }

    // MARK: 时光流年、记账、倒数日

    /// App 打开过就会写入。小组件读不到，说明还没打开过 App，或签名时没开 App Group
    static var isLinked: Bool { defaults.bool(forKey: "widget.linked") }
    static func markLinked() { defaults.set(true, forKey: "widget.linked") }

    static func saveLife(_ v: LifeSpan) { push(v, "widget.life", Kind.timeFlow) }
    static func life() -> LifeSpan? { read("widget.life") }
    static func saveLedger(_ v: LedgerSummary) { push(v, "widget.ledger", Kind.ledger) }
    static func ledger() -> LedgerSummary? { read("widget.ledger") }
    static func saveCountdowns(_ v: [CountdownEvent]) { push(v, "widget.countdowns", Kind.countdown) }
    static func countdowns() -> [CountdownEvent] { read("widget.countdowns") ?? [] }

    /// 内容有变化才写入并刷新，省下系统给小组件的刷新次数
    private static func push<T: Codable & Equatable>(_ value: T, _ key: String, _ kind: String) {
        let old: T? = read(key)
        guard old != value, let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
        reload(kind)
    }

    private static func read<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    static func last() -> Last? {
        guard let data = defaults.data(forKey: "widget.last") else { return nil }
        return try? JSONDecoder().decode(Last.self, from: data)
    }

    /// 控制中心按钮 / 快捷指令要打开的页面，App 回到前台时读取并跳转
    static func setPendingRoute(_ url: String) {
        defaults.set(url, forKey: "widget.pendingRoute")
        UserDefaults.standard.set(url, forKey: "widget.pendingRoute")
    }

    static func takePendingRoute() -> String? {
        let r = defaults.string(forKey: "widget.pendingRoute") ?? UserDefaults.standard.string(forKey: "widget.pendingRoute")
        defaults.removeObject(forKey: "widget.pendingRoute")
        UserDefaults.standard.removeObject(forKey: "widget.pendingRoute")
        return r
    }
}
