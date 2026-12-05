import SwiftUI

enum AppTab: Hashable {
    case calculator, home
}

/// 根视图：顶部「计算 / 首页」切换，两页都常驻内存，切换时保留输入状态
struct RootView: View {
    @StateObject private var engine = CalculatorEngine()
    @AppStorage("theme") private var themeID = Theme.mistBlue.id
    @AppStorage("theme.followSystem") private var followSystem = false
    @AppStorage("theme.light") private var lightID = Theme.paper.id
    @AppStorage("theme.dark") private var darkID = Theme.mistBlue.id
    @State private var tab: AppTab = .calculator
    @State private var showSettings = false
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase

    /// 跟随系统时按系统深浅色选主题，否则用固定主题
    private var theme: Theme {
        if followSystem {
            return Theme.named(systemScheme == .dark ? darkID : lightID)
        }
        return Theme.named(themeID)
    }

    var body: some View {
        ZStack {
            ContentView(engine: engine, tab: $tab, openSettings: { showSettings = true })
                .opacity(tab == .calculator ? 1 : 0)
                .allowsHitTesting(tab == .calculator)

            HomeView(tab: $tab, openSettings: { showSettings = true })
                .opacity(tab == .home ? 1 : 0)
                .allowsHitTesting(tab == .home)
        }
        .animation(.easeInOut(duration: 0.18), value: tab)
        .environment(\.appTheme, theme)
        // 跟随系统时不强制深浅色，让系统决定；否则按主题设定状态栏颜色
        .preferredColorScheme(followSystem ? nil : (theme.isDarkDisplay ? .dark : .light))
        .sheet(isPresented: $showSettings) {
            SettingsView(engine: engine)
                .environment(\.appTheme, theme)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { engine.syncNow() }
        }
    }
}

/// 顶栏：中间「计算 首页」，右边设置
struct TopBar: View {
    @Binding var tab: AppTab
    var openSettings: () -> Void
    @AppStorage("glass") private var glass = true

    @Environment(\.appTheme) private var theme

    var body: some View {
        ZStack {
            HStack(spacing: 28) {
                tabButton("计算", .calculator)
                tabButton("首页", .home)
            }
            HStack {
                Spacer()
                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(theme.displayText)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .modifier(GlassIfEnabled(enabled: glass, tint: nil, shape: Circle()))
            }
        }
        .frame(height: 48)
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    private func tabButton(_ title: String, _ value: AppTab) -> some View {
        Button {
            tab = value
        } label: {
            Text(title)
                .font(.system(size: 22, weight: tab == value ? .semibold : .regular))
                .foregroundStyle(tab == value ? theme.displayText : theme.secondaryText)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 背景：平铺模式是纯色；玻璃模式加几团柔和的主题色光斑，让玻璃有东西可折射
struct AppBackdrop: View {
    let theme: Theme
    let glass: Bool

    var body: some View {
        if glass {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                ZStack {
                    theme.displayBackground
                    Circle().fill(theme.operatorKey)
                        .frame(width: w * 1.1).blur(radius: 90).opacity(0.75)
                        .offset(x: -w * 0.35, y: h * 0.22)
                    Circle().fill(theme.digitKey)
                        .frame(width: w * 0.9).blur(radius: 100).opacity(0.3)
                        .offset(x: w * 0.4, y: h * 0.38)
                    Circle().fill(theme.operatorKey)
                        .frame(width: w * 0.75).blur(radius: 90).opacity(0.4)
                        .offset(x: w * 0.35, y: -h * 0.28)
                }
                .frame(width: w, height: h)
            }
        } else {
            theme.displayBackground
        }
    }
}
