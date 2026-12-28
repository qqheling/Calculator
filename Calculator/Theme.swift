import SwiftUI

struct Theme: Identifiable, Equatable {
    let id: String
    let name: String
    let displayBackground: Color
    let displayText: Color
    let secondaryText: Color
    let digitKey: Color
    let digitText: Color
    let operatorKey: Color
    let operatorText: Color
    let divider: Color
    /// 状态栏用浅色还是深色文字
    let isDarkDisplay: Bool
    /// 背景照片（只有自定义主题有）
    var photo: String? = nil
    var photoDim = 0.0
    /// 自定义主题改了颜色后 id 不变，靠它判断需要刷新
    var revision = ""

    /// 工具页里按钮、链接的颜色：运算键颜色和页面底色太接近时，换成看得清的
    var tint: Color {
        switch id {
        case "night": return operatorText
        case "paper": return Color(hex: 0x8A6A2F)
        case CustomThemeConfig.themeID: return CustomThemeConfig.load().readableAccent
        default: return operatorKey
        }
    }

    static func == (a: Theme, b: Theme) -> Bool { a.id == b.id && a.revision == b.revision }

    static let all: [Theme] = [mistBlue, night, sakura, mint, paper, ocean]

    static func named(_ id: String) -> Theme {
        if id == CustomThemeConfig.themeID { return CustomThemeConfig.load().theme }
        return all.first { $0.id == id } ?? mistBlue
    }

    /// 默认：深灰显示区 + 浅灰数字键 + 雾蓝运算键
    static let mistBlue = Theme(
        id: "mistBlue", name: "雾蓝",
        displayBackground: Color(hex: 0x222222), displayText: .white, secondaryText: Color(hex: 0x8A8A8A),
        digitKey: Color(hex: 0xD9D9D9), digitText: .black,
        operatorKey: Color(hex: 0x6C86B8), operatorText: .black,
        divider: Color(hex: 0x9C9C9C), isDarkDisplay: true)

    static let night = Theme(
        id: "night", name: "暗夜",
        displayBackground: Color(hex: 0x0B0B0D), displayText: Color(hex: 0xF2F2F2), secondaryText: Color(hex: 0x6B6B70),
        digitKey: Color(hex: 0x1F1F23), digitText: Color(hex: 0xEDEDED),
        operatorKey: Color(hex: 0x2E2E34), operatorText: Color(hex: 0xF0A04B),
        divider: Color(hex: 0x0B0B0D), isDarkDisplay: true)

    static let sakura = Theme(
        id: "sakura", name: "樱粉",
        displayBackground: Color(hex: 0x2D2226), displayText: Color(hex: 0xFFF3F6), secondaryText: Color(hex: 0xA88C95),
        digitKey: Color(hex: 0xFBEFF2), digitText: Color(hex: 0x4A2F38),
        operatorKey: Color(hex: 0xE79AAE), operatorText: Color(hex: 0x3A1F28),
        divider: Color(hex: 0xD9BEC6), isDarkDisplay: true)

    static let mint = Theme(
        id: "mint", name: "薄荷",
        displayBackground: Color(hex: 0x1D2B28), displayText: Color(hex: 0xEFFAF6), secondaryText: Color(hex: 0x86A39B),
        digitKey: Color(hex: 0xE6F3EE), digitText: Color(hex: 0x1F3A33),
        operatorKey: Color(hex: 0x6DBEA6), operatorText: Color(hex: 0x10291F),
        divider: Color(hex: 0xB5CFC6), isDarkDisplay: true)

    static let paper = Theme(
        id: "paper", name: "纸白",
        displayBackground: Color(hex: 0xF5F1E8), displayText: Color(hex: 0x2B2B2B), secondaryText: Color(hex: 0x9A9488),
        digitKey: Color(hex: 0xFFFFFF), digitText: Color(hex: 0x2B2B2B),
        operatorKey: Color(hex: 0xE2D3B5), operatorText: Color(hex: 0x4A3B1F),
        divider: Color(hex: 0xDDD6C8), isDarkDisplay: false)

    static let ocean = Theme(
        id: "ocean", name: "深海",
        displayBackground: Color(hex: 0x0E1A2B), displayText: Color(hex: 0xE8F1FF), secondaryText: Color(hex: 0x6C809C),
        digitKey: Color(hex: 0x1B2A40), digitText: Color(hex: 0xE8F1FF),
        operatorKey: Color(hex: 0x3B78D8), operatorText: .white,
        divider: Color(hex: 0x0E1A2B), isDarkDisplay: true)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

// MARK: - 当前主题（由 RootView 按设置和系统深浅色算好后注入）

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = Theme.mistBlue
}

extension EnvironmentValues {
    var appTheme: Theme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}
