import SwiftUI

/// 完整历史记录：搜索算式/结果/备注，左滑删除，点开可使用、编辑或加备注
struct HistoryListView: View {
    @ObservedObject var engine: CalculatorEngine
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var noteTarget: HistoryItem?
    @State private var noteText = ""

    private var filtered: [HistoryItem] {
        let all = engine.history.reversed()
        guard !search.isEmpty else { return Array(all) }
        return all.filter {
            $0.line.contains(search) || ($0.note ?? "").localizedCaseInsensitiveContains(search)
        }
    }

    /// 按天分组
    private var groups: [(String, [HistoryItem])] {
        let cal = Calendar.current
        var order: [String] = []
        var dict: [String: [HistoryItem]] = [:]
        for item in filtered {
            let key: String
            if let d = item.date {
                if cal.isDateInToday(d) { key = "今天" }
                else if cal.isDateInYesterday(d) { key = "昨天" }
                else { key = d.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN"))) }
            } else {
                key = "更早"
            }
            if dict[key] == nil { order.append(key) }
            dict[key, default: []].append(item)
        }
        return order.map { ($0, dict[$0]!) }
    }

    var body: some View {
        NavigationStack {
            List {
                if filtered.isEmpty {
                    Text(search.isEmpty ? "还没有历史记录" : "没有找到「\(search)」")
                        .foregroundStyle(.secondary)
                }
                ForEach(groups, id: \.0) { group in
                    Section(group.0) {
                        ForEach(group.1) { item in
                            row(item)
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "搜索算式、结果或备注")
            .navigationTitle("历史记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("备注", isPresented: Binding(get: { noteTarget != nil }, set: { if !$0 { noteTarget = nil } })) {
                TextField("例如：2 月电费", text: $noteText)
                Button("保存") { if let t = noteTarget { engine.setNote(noteText, for: t) } }
                Button("取消", role: .cancel) {}
            } message: {
                Text(noteTarget?.line ?? "")
            }
        }
    }

    private func row(_ item: HistoryItem) -> some View {
        Menu {
            Button {
                engine.use(item)
                dismiss()
            } label: { Label("使用结果", systemImage: "arrow.down.to.line") }
            Button {
                engine.edit(item)
                dismiss()
            } label: { Label("编辑算式", systemImage: "pencil") }
            Button {
                noteText = item.note ?? ""
                noteTarget = item
            } label: { Label(item.note == nil ? "添加备注" : "修改备注", systemImage: "note.text") }
            Button {
                UIPasteboard.general.string = item.result
            } label: { Label("复制结果", systemImage: "doc.on.doc") }
            Button {
                UIPasteboard.general.string = item.line
            } label: { Label("复制整条算式", systemImage: "text.alignright") }
        } label: {
            VStack(alignment: .trailing, spacing: 3) {
                HStack {
                    if let note = item.note {
                        Label(note, systemImage: "note.text")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let d = item.date {
                        Text(d.formatted(date: .omitted, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                Text(item.expression)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text("=" + item.result)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button(role: .destructive) {
                withAnimation { engine.delete(item) }
            } label: { Label("删除", systemImage: "trash") }
        }
    }
}
