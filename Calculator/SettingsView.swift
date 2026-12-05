import SwiftUI

struct SettingsView: View {
    @ObservedObject var engine: CalculatorEngine
    @Binding var themeID: String
    @Binding var haptics: Bool
    @Binding var decimals: Int
    @Binding var glass: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 14)]

    var body: some View {
        NavigationStack {
            Form {
                Section("主题") {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Theme.all) { theme in
                            ThemeSwatch(theme: theme, selected: theme.id == themeID)
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.2)) { themeID = theme.id }
                                }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    Toggle("液态玻璃效果", isOn: $glass)
                } header: {
                    Text("外观")
                } footer: {
                    Text("iOS 26 及以上使用系统 Liquid Glass，按键按下时有弹性高光；关闭后恢复平铺按键。")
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
                } header: {
                    Text("计算")
                } footer: {
                    Text("结果按四舍五入保留，例如 6000÷22 保留 8 位得 272.72727273。")
                }

                Section {
                    Button("清空历史记录（\(engine.history.count) 条）", role: .destructive) {
                        confirmClear = true
                    }
                    .disabled(engine.history.isEmpty)
                } header: {
                    Text("历史")
                } footer: {
                    Text("点历史记录可把结果接到当前算式里，长按可复制或删除单条。长按 ← 清空当前算式。")
                }

                Section("关于") {
                    LabeledContent("版本", value: appVersion)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("App 图标")
                        Text("基于 Lucide 图标库的 calculator 图标（ISC 许可证），© Lucide Icons and Contributors。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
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
                Text("清空后无法恢复。")
            }
        }
        .preferredColorScheme(Theme.named(themeID).isDarkDisplay ? .dark : .light)
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

/// 主题小样：上半显示区，下半两种按键
private struct ThemeSwatch: View {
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
