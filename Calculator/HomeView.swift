import SwiftUI

enum Tool: String, CaseIterable, Identifiable, Hashable {
    case standard, scientific, scratch, scan, fraction
    case currency, unit, base
    case relative, formula, chineseAmount
    case bmi, mortgage, tax
    case invest, tip, date
    case time, aa, discount
    case size, random

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "标准"
        case .scientific: return "科学"
        case .scratch: return "草稿本"
        case .scan: return "扫描求和"
        case .fraction: return "分数"
        case .currency: return "货币"
        case .unit: return "单位转换"
        case .base: return "进制"
        case .relative: return "亲戚称呼"
        case .formula: return "万能公式"
        case .chineseAmount: return "大写金额"
        case .bmi: return "BMI"
        case .mortgage: return "房贷"
        case .tax: return "个税"
        case .invest: return "理财"
        case .tip: return "小费"
        case .date: return "日期"
        case .time: return "时间计算"
        case .aa: return "AA 分账"
        case .discount: return "折扣叠加"
        case .size: return "尺码对照"
        case .random: return "随机抽签"
        }
    }

    /// SF Symbol 名；nil 时用文字图标
    var symbol: String? {
        switch self {
        case .standard: return "plus.forwardslash.minus"
        case .scientific: return "sum"
        case .scratch: return "note.text"
        case .scan: return "doc.viewfinder"
        case .fraction: return "divide.circle"
        case .currency: return "dollarsign.circle"
        case .unit: return "ruler"
        case .base: return nil
        case .relative: return "person.2"
        case .formula: return "function"
        case .chineseAmount: return nil
        case .bmi: return "speedometer"
        case .mortgage: return "house"
        case .tax: return "doc.text"
        case .invest: return "chart.line.uptrend.xyaxis"
        case .tip: return "creditcard"
        case .date: return "calendar"
        case .time: return "clock"
        case .aa: return "person.3"
        case .discount: return "tag"
        case .size: return "tshirt"
        case .random: return "dice"
        }
    }

    var textIcon: String {
        switch self {
        case .base: return "01\n10"
        case .chineseAmount: return "壹"
        default: return ""
        }
    }
}

struct HomeView: View {
    @Binding var tab: AppTab
    var openSettings: () -> Void
    @AppStorage("glass") private var glass = true
    @EnvironmentObject private var router: AppRouter

    @Environment(\.appTheme) private var theme
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        NavigationStack(path: $router.homePath) {
            VStack(spacing: 0) {
                TopBar(tab: $tab, openSettings: openSettings)

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(Tool.allCases) { tool in
                            Button {
                                if tool == .standard {
                                    tab = .calculator
                                } else {
                                    router.homePath.append(tool)
                                }
                            } label: {
                                ToolTile(tool: tool, theme: theme, glass: glass)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 24)
                }
            }
            .background(AppBackdrop(theme: theme, glass: glass).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Tool.self) { tool in
                ToolScreen(tool: tool)
            }
        }
        .tint(theme.operatorKey)
    }
}

private struct ToolTile: View {
    let tool: Tool
    let theme: Theme
    let glass: Bool

    var body: some View {
        VStack(spacing: 12) {
            Group {
                if let symbol = tool.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 28, weight: .medium))
                } else if tool == .base {
                    Text(tool.textIcon)
                        .font(.system(size: 14, weight: .heavy, design: .monospaced))
                        .multilineTextAlignment(.center)
                        .lineSpacing(-2)
                } else {
                    Text(tool.textIcon)
                        .font(.system(size: 30, weight: .bold))
                }
            }
            .frame(height: 36)

            Text(tool.title)
                .font(.system(size: 16))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(theme.displayText)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .contentShape(Rectangle())
        .modifier(GlassIfEnabled(enabled: glass, tint: nil,
                                 shape: RoundedRectangle(cornerRadius: 22, style: .continuous)))
    }
}

/// 各工具页面的路由
struct ToolScreen: View {
    let tool: Tool

    var body: some View {
        Group {
            switch tool {
            case .standard: EmptyView()
            case .scientific: ScientificView()
            case .scratch: ScratchPadView()
            case .scan: ScanSumView()
            case .fraction: FractionView()
            case .currency: CurrencyView()
            case .unit: UnitConverterView()
            case .base: BaseConverterView()
            case .relative: RelativeView()
            case .formula: FormulaListView()
            case .chineseAmount: ChineseAmountView()
            case .bmi: BMIView()
            case .mortgage: MortgageView()
            case .tax: TaxView()
            case .invest: InvestView()
            case .tip: TipView()
            case .date: DateCalcView()
            case .time: TimeCalcView()
            case .aa: AASplitView()
            case .discount: DiscountView()
            case .size: SizeChartView()
            case .random: RandomView()
            }
        }
        .navigationTitle(tool.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
