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
        #if canImport(WidgetKit) && os(iOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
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
