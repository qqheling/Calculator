import SwiftUI

/// 首页收藏和最近使用（逗号分隔存在 UserDefaults 里）
enum ToolShelf {
    static let favoritesKey = "home.favorites"
    static let recentsKey = "home.recents"

    static func decode(_ s: String) -> [Tool] { s.split(separator: ",").compactMap { Tool(rawValue: String($0)) } }
    static func encode(_ t: [Tool]) -> String { t.map(\.rawValue).joined(separator: ",") }

    static func recordUse(_ tool: Tool) {
        let d = UserDefaults.standard
        let old = decode(d.string(forKey: recentsKey) ?? "")
        d.set(encode(Array(([tool] + old.filter { $0 != tool }).prefix(6))), forKey: recentsKey)
    }
}

struct HomeView: View {
    @Binding var tab: AppTab
    var openSettings: () -> Void
    @AppStorage("glass") private var glass = true
    @AppStorage("bigMode") private var bigMode = false
    @AppStorage(ToolShelf.favoritesKey) private var favoritesRaw = ""
    @AppStorage(ToolShelf.recentsKey) private var recentsRaw = ""
    @State private var search = ""
    @FocusState private var searching: Bool
    @EnvironmentObject private var router: AppRouter

    @Environment(\.appTheme) private var theme

    /// 手机竖屏 3 列（长辈模式 2 列），横屏和 iPad 自动加列
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: bigMode ? 140 : 104, maximum: 220), spacing: 8)]
    }
    private var favorites: [Tool] { ToolShelf.decode(favoritesRaw) }
    private var recents: [Tool] { ToolShelf.decode(recentsRaw).filter { !favorites.contains($0) } }

    var body: some View {
        NavigationStack(path: $router.homePath) {
            VStack(spacing: 0) {
                TopBar(tab: $tab, openSettings: openSettings)
                searchBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if search.trimmingCharacters(in: .whitespaces).isEmpty {
                            if !favorites.isEmpty { section("收藏", favorites) }
                            if !recents.isEmpty { section("最近使用", Array(recents.prefix(3))) }
                            section(favorites.isEmpty && recents.isEmpty ? nil : "全部工具", Tool.allCases)
                            Text("长按工具可以收藏，收藏的会排在最前面")
                                .font(.footnote)
                                .foregroundStyle(theme.secondaryText)
                                .frame(maxWidth: .infinity)
                        } else {
                            let found = Tool.allCases.filter { $0.matches(search) }
                            if found.isEmpty {
                                Text("没有找到「\(search)」")
                                    .foregroundStyle(theme.secondaryText)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 40)
                            } else {
                                section(nil, found)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }
                .scrollDismissesKeyboard(.immediately)
            }
            .background(AppBackdrop(theme: theme, glass: glass).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Tool.self) { tool in
                ToolScreen(tool: tool)
            }
        }
        .tint(theme.tint)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(theme.secondaryText)
            TextField("", text: $search, prompt: Text("搜索工具，支持拼音").foregroundColor(theme.secondaryText))
                .foregroundStyle(theme.displayText)
                .focused($searching)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityLabel("搜索工具")
            if !search.isEmpty {
                Button {
                    search = ""
                    searching = false
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(theme.displayText.opacity(0.1), in: Capsule())
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func section(_ title: String?, _ tools: [Tool]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.system(size: bigMode ? 20 : 15, weight: .semibold))
                    .foregroundStyle(theme.secondaryText)
                    .accessibilityAddTraits(.isHeader)
            }
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(tools) { tile($0) }
            }
        }
    }

    private func tile(_ tool: Tool) -> some View {
        let isFavorite = favorites.contains(tool)
        return Button {
            open(tool)
        } label: {
            ToolTile(tool: tool, theme: theme, glass: glass, big: bigMode)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityAction(named: isFavorite ? "取消收藏" : "收藏") { toggleFavorite(tool) }
        .contextMenu {
            Button {
                withAnimation { toggleFavorite(tool) }
            } label: {
                Label(isFavorite ? "取消收藏" : "收藏", systemImage: isFavorite ? "star.slash" : "star")
            }
        }
    }

    private func open(_ tool: Tool) {
        searching = false
        if tool == .standard {
            tab = .calculator
        } else {
            router.homePath.append(tool)
        }
    }

    private func toggleFavorite(_ tool: Tool) {
        var list = favorites
        if let i = list.firstIndex(of: tool) { list.remove(at: i) } else { list.append(tool) }
        favoritesRaw = ToolShelf.encode(list)
    }
}

private struct ToolTile: View {
    let tool: Tool
    let theme: Theme
    let glass: Bool
    let big: Bool

    var body: some View {
        VStack(spacing: 12) {
            Group {
                if let symbol = tool.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: big ? 36 : 28, weight: .medium))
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
            .frame(height: big ? 44 : 36)

            Text(tool.title)
                .font(.system(size: big ? 22 : 16, weight: big ? .medium : .regular))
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
    @AppStorage("bigMode") private var bigMode = false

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
            case .ledger: LedgerView()
            case .deposit: DepositView()
            case .energy: EnergyView()
            case .unitPrice: UnitPriceView()
            case .retire: RetireView()
            case .birthday: BirthdayView()
            case .timeFlow: TimeFlowView()
            }
        }
        .navigationTitle(tool.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .bigTextIfNeeded(bigMode)
        .onAppear { ToolShelf.recordUse(tool) }
    }
}
