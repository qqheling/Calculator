import Charts
import SwiftUI

// MARK: - 数据

struct LedgerEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var amount: Double
    var isIncome = false
    var category: String
    var note = ""
    var date = Date()
}

extension LedgerEntry {
    /// 用一条计算历史起草一笔账；结果是 0 时没有意义，返回 nil。负数当作支出取绝对值
    init?(from item: HistoryItem) {
        guard let v = item.result.number, abs(v) >= 0.005 else { return nil }
        self.init(amount: abs(v), category: LedgerStore.expenseCategories[0], note: item.note ?? "")
    }
}

final class LedgerStore: ObservableObject {
    static let shared = LedgerStore()
    static let expenseCategories = ["餐饮", "交通", "购物", "日用", "住房", "娱乐", "医疗", "学习", "人情", "其他"]
    static let incomeCategories = ["工资", "奖金", "兼职", "理财", "红包", "其他"]

    @Published private(set) var entries: [LedgerEntry] = []
    private let key = "ledger.entries.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([LedgerEntry].self, from: data) {
            entries = saved
        }
    }

    func save(_ e: LedgerEntry) {
        if let i = entries.firstIndex(where: { $0.id == e.id }) { entries[i] = e } else { entries.append(e) }
        persist()
    }

    func delete(_ ids: Set<UUID>) {
        entries.removeAll { ids.contains($0.id) }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey: key) }
        syncWidget()
    }

    func syncWidget() {
        WidgetBridge.saveLedger(.make(entries.map { ($0.date, $0.amount, $0.isIncome, $0.category) }, now: Date()))
    }
}

// MARK: - 界面

struct LedgerView: View {
    @ObservedObject private var store = LedgerStore.shared
    @State private var month = Date()
    @State private var editing: LedgerEntry?
    @State private var exported: ExportedFile?

    private let cal = Calendar(identifier: .gregorian)
    private let zh = Locale(identifier: "zh_CN")

    private struct CategoryTotal: Identifiable {
        let id: String
        let total: Double
    }

    private var monthEntries: [LedgerEntry] {
        store.entries.filter { cal.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    private var days: [(Date, [LedgerEntry])] {
        Dictionary(grouping: monthEntries) { cal.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }
            .map { ($0.key, $0.value) }
    }

    private var isCurrentMonth: Bool { cal.isDate(month, equalTo: Date(), toGranularity: .month) }

    var body: some View {
        let list = monthEntries
        let expense = list.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount }
        let income = list.filter(\.isIncome).reduce(0) { $0 + $1.amount }

        Form {
            Section {
                HStack {
                    monthButton("chevron.left", "上个月", by: -1)
                    Spacer()
                    Text(month.formatted(.dateTime.year().month().locale(zh))).font(.headline)
                    Spacer()
                    monthButton("chevron.right", "下个月", by: 1).disabled(isCurrentMonth)
                }
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                ResultRow(title: "支出", value: Fmt.money(expense), emphasized: true)
                ResultRow(title: "收入", value: Fmt.money(income))
                ResultRow(title: "结余", value: Fmt.money(income - expense))
                Button {
                    editing = LedgerEntry(amount: 0, category: LedgerStore.expenseCategories[0],
                                          date: isCurrentMonth ? Date() : month)
                } label: { Label("记一笔", systemImage: "plus.circle.fill") }
            }

            if expense > 0 {
                Section("支出分类") { categoryChart(list) }
            }

            if list.isEmpty {
                Section {
                    Text("这个月还没有记录。在计算页长按一条历史，也可以把结果直接记进来。")
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(days, id: \.0) { day, items in
                Section("\(day.formatted(.dateTime.month().day().locale(zh))) \(chineseWeekday(day))") {
                    ForEach(items) { row($0) }
                        .onDelete { offsets in store.delete(Set(offsets.map { items[$0].id })) }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("导出本月表格") { export(list, name: "账单\(monthName)") }.disabled(list.isEmpty)
                    Button("导出全部表格") { export(store.entries.sorted { $0.date > $1.date }, name: "全部账单") }
                        .disabled(store.entries.isEmpty)
                } label: { Image(systemName: "square.and.arrow.up") }
                .accessibilityLabel("导出")
            }
        }
        .sheet(item: $editing) { LedgerEditor(entry: $0) }
        .shareSheet($exported)
    }

    private var monthName: String {
        let c = cal.dateComponents([.year, .month], from: month)
        return "\(c.year ?? 0)年\(c.month ?? 0)月"
    }

    private func monthButton(_ symbol: String, _ label: String, by n: Int) -> some View {
        Button {
            month = cal.date(byAdding: .month, value: n, to: month) ?? month
        } label: {
            Image(systemName: symbol).frame(width: 36, height: 30)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    private func categoryChart(_ list: [LedgerEntry]) -> some View {
        let totals = Dictionary(grouping: list.filter { !$0.isIncome }, by: \.category)
            .map { CategoryTotal(id: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
        return Chart(totals) { t in
            BarMark(x: .value("金额", t.total), y: .value("分类", t.id))
                .cornerRadius(4)
                .annotation(position: .trailing) {
                    Text(Fmt.num(t.total)).font(.caption).foregroundStyle(.secondary)
                }
        }
        .chartYScale(domain: totals.map(\.id))
        .chartXScale(domain: 0...((totals.first?.total ?? 1) * 1.25))
        .chartXAxis(.hidden)
        .frame(height: CGFloat(totals.count) * 34 + 10)
        .padding(.vertical, 4)
    }

    private func row(_ e: LedgerEntry) -> some View {
        Button {
            editing = e
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.category).foregroundStyle(.primary)
                    if !e.note.isEmpty { Text(e.note).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                Text((e.isIncome ? "+" : "-") + Fmt.money(e.amount))
                    .monospacedDigit()
                    .foregroundStyle(e.isIncome ? .green : .primary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func export(_ list: [LedgerEntry], name: String) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        exported = ExportedFile.csv(name: name, header: ["时间", "收支", "分类", "金额", "备注"], rows: list.map {
            [f.string(from: $0.date), $0.isIncome ? "收入" : "支出", $0.category, String(format: "%.2f", $0.amount), $0.note]
        })
    }
}

/// 新增或修改一笔；计算页长按历史「记一笔」也用它
struct LedgerEditor: View {
    @State private var entry: LedgerEntry
    @State private var amount: String
    @Environment(\.dismiss) private var dismiss
    @AppStorage("bigMode") private var bigMode = false

    init(entry: LedgerEntry) {
        _entry = State(initialValue: entry)
        _amount = State(initialValue: entry.amount > 0 ? Fmt.num(entry.amount, 2, grouping: false) : "")
    }

    private var categories: [String] {
        let base = entry.isIncome ? LedgerStore.incomeCategories : LedgerStore.expenseCategories
        return base.contains(entry.category) ? base : base + [entry.category]
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("收支", selection: Binding(get: { entry.isIncome }, set: {
                    entry.isIncome = $0
                    entry.category = ($0 ? LedgerStore.incomeCategories : LedgerStore.expenseCategories)[0]
                })) {
                    Text("支出").tag(false)
                    Text("收入").tag(true)
                }
                .pickerStyle(.segmented)
                NumberField(title: "金额", text: $amount, unit: "元")
                Picker("分类", selection: $entry.category) {
                    ForEach(categories, id: \.self) { Text($0).tag($0) }
                }
                TextField("备注（可不填）", text: $entry.note)
                DatePicker("时间", selection: $entry.date)
            }
            .keyboardDoneButton()
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .navigationTitle("记一笔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        entry.amount = ((amount.number ?? 0) * 100).rounded() / 100
                        LedgerStore.shared.save(entry)
                        dismiss()
                    }
                    .disabled((amount.number ?? 0) < 0.005)
                }
            }
        }
        .bigTextIfNeeded(bigMode)
        .presentationDetents([.medium, .large])
    }
}
