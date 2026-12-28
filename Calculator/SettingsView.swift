import SwiftUI

struct SettingsView: View {
    @ObservedObject var engine: CalculatorEngine
    @ObservedObject var updater: UpdateChecker
    @AppStorage("theme") private var themeID = Theme.mistBlue.id
    @AppStorage("theme.followSystem") private var followSystem = false
    @AppStorage("theme.light") private var lightID = Theme.paper.id
    @AppStorage("theme.dark") private var darkID = Theme.mistBlue.id
    @AppStorage("glass") private var glass = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("keySound") private var keySound = false
    @AppStorage("decimals") private var decimals = 8
    @AppStorage("icloudSync") private var icloudSync = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var currentTheme
    @AppStorage(CustomThemeConfig.storageKey) private var customTheme = ""
    @AppStorage("bigMode") private var bigMode = false
    @AppStorage(Speaker.keysKey) private var speakKeys = false
    @AppStorage(Speaker.resultKey) private var speakResult = false
    @State private var confirmClear = false
    @State private var pickingFor: ThemeSlot = .main

    private enum ThemeSlot: String, CaseIterable { case main = "主题", light = "浅色模式", dark = "深色模式" }

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 14)]

    private var selectedID: String {
        switch pickingFor {
        case .main: return themeID
        case .light: return lightID
        case .dark: return darkID
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("跟随系统深浅色", isOn: $followSystem.animation())
                    if followSystem {
                        Picker("为哪种模式选主题", selection: $pickingFor) {
                            Text("浅色模式").tag(ThemeSlot.light)
                            Text("深色模式").tag(ThemeSlot.dark)
                        }
                        .pickerStyle(.segmented)
                    }
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Theme.all + [CustomThemeConfig.load(customTheme).theme]) { theme in
                            ThemeSwatch(theme: theme, selected: theme.id == selectedID)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(theme.name + "主题")
                                .accessibilityAddTraits(theme.id == selectedID ? [.isButton, .isSelected] : .isButton)
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.2)) { select(theme) }
                                }
                        }
                    }
                    .padding(.vertical, 6)
                    NavigationLink("编辑自定义主题") { CustomThemeEditor() }
                } header: {
                    Text("主题")
                } footer: {
                    if followSystem {
                        Text("系统切换深浅色时自动换主题。当前：浅色用「\(Theme.named(lightID).name)」，深色用「\(Theme.named(darkID).name)」。")
                    }
                }

                Section {
                    Toggle("液态玻璃效果", isOn: $glass)
                } header: {
                    Text("外观")
                } footer: {
                    Text("iOS 26 及以上使用系统 Liquid Glass，按键按下时有弹性高光；关闭后恢复平铺按键。")
                }

                Section {
                    Toggle("大字模式", isOn: $bigMode)
                    Toggle("朗读按键", isOn: $speakKeys)
                    Toggle("朗读结果", isOn: $speakResult)
                } header: {
                    Text("长辈模式")
                } footer: {
                    Text("大字模式放大数字、按键和各工具的文字。朗读在手机静音时也会出声。")
                }

                Section {
                    Stepper(value: $decimals, in: 0...12) {
                        HStack {
                            Text("保留小数位数")
                            Spacer()
                            Text("\(decimals)").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                    Toggle("按键震动", isOn: $haptics)
                    Toggle("按键音", isOn: $keySound)
                } header: {
                    Text("计算")
                } footer: {
                    Text("结果按四舍五入保留，例如 6000÷22 保留 8 位得 272.72727273。按键音跟随手机静音开关。")
                }

                Section {
                    Toggle("iCloud 同步历史记录", isOn: $icloudSync)
                        .onChange(of: icloudSync) { on in
                            if on { engine.syncNow() }
                        }
                    Button("清空历史记录（\(engine.history.count) 条）", role: .destructive) {
                        confirmClear = true
                    }
                    .disabled(engine.history.isEmpty)
                } header: {
                    Text("历史")
                } footer: {
                    Text("iCloud 同步需要签名时为 App 开启 iCloud（Key-Value 存储）能力，否则开关不起作用。\n点历史记录可把结果接到当前算式里，长按可编辑算式、加备注、复制或删除。长按 ← 清空当前算式。手机横过来是科学计算器，算出的结果同样记进历史。")
                }

                UpdateSettingsSection(updater: updater)

                Section("关于") {
                    LabeledContent("版本", value: appVersion)
                    // 字面量按 Markdown 解析，TG 账号可直接点开
                    Text("这个计算器是受不了其他计算器要么不好用，要么弹广告还要VIP，自己受够了，决定自己手搓，你能得到此计算器证明是作者自己放出去了，可以联系作者TG：[@qqheling8](https://t.me/qqheling8)\n欢迎各位小朋友来一起玩。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .confirmationDialog("清空全部历史记录？", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("清空", role: .destructive) { engine.clearHistory() }
            } message: {
                Text(icloudSync ? "开启了 iCloud 同步，其他设备上的历史也会被清空，且无法恢复。" : "清空后无法恢复。")
            }
            .onAppear { pickingFor = followSystem ? .light : .main }
            .onChange(of: followSystem) { on in pickingFor = on ? .light : .main }
        }
    }

    private func select(_ theme: Theme) {
        switch pickingFor {
        case .main: themeID = theme.id
        case .light: lightID = theme.id
        case .dark: darkID = theme.id
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

/// 主题小样：上半显示区，下半两种按键
struct ThemeSwatch: View {
    let theme: Theme
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottomTrailing) {
                    theme.displayBackground
                    Text("12+3")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.displayText)
                        .padding(6)
                }
                .frame(height: 40)
                HStack(spacing: 1) {
                    theme.digitKey
                    theme.digitKey
                    theme.operatorKey
                }
                .frame(height: 26)
                .background(theme.divider)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: selected ? 3 : 1)
            )

            Text(theme.name)
                .font(.footnote)
                .foregroundStyle(selected ? .primary : .secondary)
        }
        .contentShape(Rectangle())
    }
}
