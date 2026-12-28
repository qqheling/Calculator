import SwiftUI

enum AppTab: Hashable {
    case calculator, home
}

/// 全局导航：当前页、首页的导航栈，以及「把结果送到计算器」
final class AppRouter: ObservableObject {
    @Published var tab: AppTab = .calculator
    @Published var homePath = NavigationPath()
    let engine = CalculatorEngine()

    func sendToCalculator(_ number: String) {
        engine.load(number: number)
        tab = .calculator
    }

    /// 处理 helingcalc:// 链接（小组件、控制中心按钮、快捷指令用）
    /// - helingcalc://calc      打开计算页
    /// - helingcalc://home      打开首页
    /// - helingcalc://settings  打开设置（由 RootView 处理）
    /// - helingcalc://tool/xxx  打开首页的某个工具，如 tool/scratch、tool/scan
    func handle(_ url: URL) {
        guard url.scheme == "helingcalc" else { return }
        switch url.host {
        case "tool":
            let name = url.pathComponents.dropFirst().first ?? ""
            guard let tool = Tool(rawValue: name) else { return }
            if tool == .standard {
                tab = .calculator
            } else {
                tab = .home
                homePath = NavigationPath()
                homePath.append(tool)
            }
        case "home":
            tab = .home
            homePath = NavigationPath()
        default:
            tab = .calculator
        }
    }
}

/// 根视图：顶部「计算 / 首页」切换，两页都常驻内存，切换时保留输入状态
struct RootView: View {
    @StateObject private var router = AppRouter()
    @StateObject private var updater = UpdateChecker()
    @AppStorage("theme") private var themeID = Theme.mistBlue.id
    @AppStorage("theme.followSystem") private var followSystem = false
    @AppStorage("theme.light") private var lightID = Theme.paper.id
    @AppStorage("theme.dark") private var darkID = Theme.mistBlue.id
    /// 只为了在自定义主题改动时刷新界面
    @AppStorage(CustomThemeConfig.storageKey) private var customTheme = ""
    @AppStorage("bigMode") private var bigMode = false
    @State private var showSettings = false
    @State private var newEntry: LedgerEntry?
    /// 只在调试版用：预览小组件的样子
    @State private var showGallery = false

    private var engine: CalculatorEngine { router.engine }
    private var tab: AppTab { router.tab }
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase

    /// 跟随系统时按系统深浅色选主题，否则用固定主题
    private var theme: Theme {
        let id = followSystem ? (systemScheme == .dark ? darkID : lightID) : themeID
        return id == CustomThemeConfig.themeID ? CustomThemeConfig.load(customTheme).theme : Theme.named(id)
    }

    var body: some View {
        ZStack {
            ContentView(engine: engine, tab: $router.tab, openSettings: { showSettings = true })
                .opacity(tab == .calculator ? 1 : 0)
                .allowsHitTesting(tab == .calculator)

            HomeView(tab: $router.tab, openSettings: { showSettings = true })
                .opacity(tab == .home ? 1 : 0)
                .allowsHitTesting(tab == .home)
        }
        .animation(.easeInOut(duration: 0.18), value: tab)
        .environment(\.appTheme, theme)
        // 跟随系统时不强制深浅色，让系统决定；否则按主题设定状态栏颜色
        .preferredColorScheme(followSystem ? nil : (theme.isDarkDisplay ? .dark : .light))
        .sheet(isPresented: $showSettings) {
            SettingsView(engine: engine, updater: updater)
                .environment(\.appTheme, theme)
                .bigTextIfNeeded(bigMode)
        }
        // 设置页开着时不弹，设置页里会直接显示新版本
        .sheet(item: Binding(get: { showSettings ? nil : updater.prompt }, set: { updater.prompt = $0 })) { release in
            UpdatePrompt(updater: updater, release: release)
        }
        .sheet(item: $newEntry) { LedgerEditor(entry: $0) }
        #if DEBUG
        .fullScreenCover(isPresented: $showGallery) {
            if #available(iOS 17, *) { WidgetGallery() }
        }
        #endif
        .task { await updater.autoCheck() }
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            engine.syncNow()
            Task { await updater.autoCheck() }
            syncWidgets()
            // 控制中心按钮 / 快捷指令打开 App 时要去的页面
            if let route = WidgetBridge.takePendingRoute(), let url = URL(string: route) {
                open(url)
            }
        }
        .onOpenURL { open($0) }
        .environmentObject(router)
    }

    /// 每次回到前台把数据交给小组件，升级前就有的倒数日和账目也能显示
    private func syncWidgets() {
        WidgetBridge.markLinked()
        LedgerStore.shared.syncWidget()
        let d = UserDefaults.standard
        if let data = d.data(forKey: "countdown.events"),
           let list = try? JSONDecoder().decode([CountdownEvent].self, from: data) {
            WidgetBridge.saveCountdowns(list)
        }
        TimeFlowView.syncWidget()
    }

    private func open(_ url: URL) {
        #if DEBUG
        if url.host == "widgets" { showGallery = true; return }
        #endif
        if url.scheme == "helingcalc", url.host == "settings" {
            showSettings = true
        } else if url.scheme == "helingcalc", url.host == "ledger" {
            // 小组件上的「记一笔」
            router.handle(URL(string: "helingcalc://tool/ledger")!)
            newEntry = LedgerEntry(amount: 0, category: LedgerStore.expenseCategories[0])
        } else {
            router.handle(url)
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
                .accessibilityLabel("设置")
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
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }
}

/// 背景：平铺模式是纯色；玻璃模式加几团柔和的主题色光斑，让玻璃有东西可折射
struct AppBackdrop: View {
    let theme: Theme
    let glass: Bool

    var body: some View {
        if let name = theme.photo, let photo = ThemePhoto.image(name) {
            GeometryReader { g in
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
                    .overlay(theme.displayBackground.opacity(theme.photoDim))
            }
            .accessibilityHidden(true)
        } else if glass {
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
