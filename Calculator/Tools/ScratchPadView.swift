import SwiftUI

// MARK: - 数据

struct ScratchDoc: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = "未命名"
    var lines: [ScratchLine] = [ScratchLine()]
    var updated = Date()
}

final class ScratchStore: ObservableObject {
    @Published var docs: [ScratchDoc] = [] {
        didSet { save() }
    }
    private let key = "scratch.docs.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([ScratchDoc].self, from: data) {
            docs = saved
        }
        if docs.isEmpty {
            docs = [ScratchDoc(title: "示例：月度开销", lines: [
                "# 每行一个算式，前面可以写文字说明".scratchLine,
                "房租 3500".scratchLine,
                "水电 120 + 86.5".scratchLine,
                "物业 2.5 × 89".scratchLine,
                "伙食 = 45 × 30".scratchLine,
                "总支出 = 合计".scratchLine,
                "".scratchLine,
                "# 引用变量和上一行".scratchLine,
                "两人平摊 总支出 ÷ 2".scratchLine,
                "伙食占比% 伙食 ÷ 总支出 × 100".scratchLine,
            ])]
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(docs) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

private extension String {
    var scratchLine: ScratchLine { ScratchLine(text: self) }
}

// MARK: - 界面

struct ScratchPadView: View {
    @StateObject private var store = ScratchStore()

    var body: some View {
        List {
            ForEach(store.docs) { doc in
                NavigationLink {
                    ScratchEditor(store: store, docID: doc.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(doc.title).font(.headline)
                        HStack {
                            Text(doc.updated.formatted(date: .abbreviated, time: .shortened))
                            Spacer()
                            if let total = total(doc) {
                                Text("合计 \(Fmt.smart(total))").monospacedDigit()
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { store.docs.remove(atOffsets: $0) }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.docs.insert(ScratchDoc(title: "草稿 \(store.docs.count + 1)"), at: 0)
                } label: {
                    Label("新建", systemImage: "square.and.pencil")
                }
            }
        }
        .overlay {
            if store.docs.isEmpty {
                Text("点右上角新建一页草稿").foregroundStyle(.secondary)
            }
        }
    }

    private func total(_ doc: ScratchDoc) -> Double? {
        ScratchEvaluator.total(doc.lines)
    }
}

struct ScratchEditor: View {
    @ObservedObject var store: ScratchStore
    let docID: ScratchDoc.ID
    @EnvironmentObject private var router: AppRouter
    @FocusState private var focused: ScratchLine.ID?
    @State private var showHelp = false

    private var index: Int? { store.docs.firstIndex { $0.id == docID } }

    var body: some View {
        if let i = index {
            let results = ScratchEvaluator.evaluate(store.docs[i].lines)
            let total = ScratchEvaluator.total(store.docs[i].lines) ?? 0

            VStack(spacing: 0) {
                List {
                    Section {
                        TextField("标题", text: $store.docs[i].title)
                            .font(.title3.bold())
                    }
                    Section {
                        ForEach(Array(store.docs[i].lines.enumerated()), id: \.element.id) { idx, line in
                            HStack(alignment: .firstTextBaseline) {
                                TextField("输入算式，如：午饭 32 + 18", text: lineBinding(i, line.id), axis: .vertical)
                                    .focused($focused, equals: line.id)
                                    .submitLabel(.next)
                                    .onSubmit { insertLine(after: line.id, in: i) }
                                    .font(.body.monospacedDigit())
                                if idx < results.count, let r = results[idx] {
                                    Text(Fmt.smart(r))
                                        .font(.body.monospacedDigit().weight(.medium))
                                        .foregroundStyle(Color.accentColor)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        .onDelete { offsets in
                            store.docs[i].lines.remove(atOffsets: offsets)
                            if store.docs[i].lines.isEmpty { store.docs[i].lines = [ScratchLine()] }
                        }
                        Button {
                            store.docs[i].lines.append(ScratchLine())
                            focused = store.docs[i].lines.last?.id
                        } label: {
                            Label("添加一行", systemImage: "plus")
                        }
                    }
                }

                // 底部合计
                HStack {
                    Text("全部合计").foregroundStyle(.secondary)
                    Spacer()
                    Text(Fmt.smart(total))
                        .font(.title2.monospacedDigit().weight(.semibold))
                        .textSelection(.enabled)
                    Menu {
                        Button {
                            UIPasteboard.general.string = Fmt.smart(total)
                        } label: { Label("复制合计", systemImage: "doc.on.doc") }
                        Button {
                            router.sendToCalculator(plainNumber(total))
                        } label: { Label("送到计算器", systemImage: "plus.forwardslash.minus") }
                        Button {
                            UIPasteboard.general.string = exportText(i, results)
                        } label: { Label("复制整页（含结果）", systemImage: "doc.plaintext") }
                    } label: {
                        Image(systemName: "ellipsis.circle").font(.title3)
                    }
                }
                .padding()
                .background(.bar)
            }
            .navigationTitle(store.docs[i].title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showHelp = true } label: { Image(systemName: "questionmark.circle") }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    ForEach(["+", "−", "×", "÷", "(", ")", "="], id: \.self) { s in
                        Button(s) { appendToFocused(s == "−" ? "-" : s, in: i) }
                    }
                    Spacer()
                    Button("完成") { focused = nil }
                }
            }
            .onChange(of: store.docs[i].lines) { _ in store.docs[i].updated = Date() }
            .alert("草稿本用法", isPresented: $showHelp) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("每行一个算式，前面可写文字说明，如「房租 3500」。\n「名字 = 算式」定义变量，后面可直接用名字。\n「上行」引用上一行结果。\n「合计」求上一个空行以来的和。\n# 开头的行是注释。")
            }
        } else {
            Text("这页草稿已删除").foregroundStyle(.secondary)
        }
    }

    private func lineBinding(_ i: Int, _ id: ScratchLine.ID) -> Binding<String> {
        Binding {
            store.docs[i].lines.first { $0.id == id }?.text ?? ""
        } set: { new in
            guard let j = store.docs[i].lines.firstIndex(where: { $0.id == id }) else { return }
            // 多行粘贴：拆成多行
            if new.contains("\n") {
                let parts = new.components(separatedBy: "\n")
                store.docs[i].lines[j].text = parts[0]
                let rest = parts.dropFirst().map { ScratchLine(text: $0) }
                store.docs[i].lines.insert(contentsOf: rest, at: j + 1)
                focused = rest.last?.id
            } else {
                store.docs[i].lines[j].text = new
            }
        }
    }

    private func insertLine(after id: ScratchLine.ID, in i: Int) {
        guard let j = store.docs[i].lines.firstIndex(where: { $0.id == id }) else { return }
        let line = ScratchLine()
        store.docs[i].lines.insert(line, at: j + 1)
        DispatchQueue.main.async { focused = line.id }
    }

    private func appendToFocused(_ s: String, in i: Int) {
        guard let id = focused, let j = store.docs[i].lines.firstIndex(where: { $0.id == id }) else { return }
        store.docs[i].lines[j].text += s
    }

    private func exportText(_ i: Int, _ results: [Double?]) -> String {
        zip(store.docs[i].lines, results).map { line, r in
            r.map { "\(line.text) = \(Fmt.smart($0))" } ?? line.text
        }.joined(separator: "\n")
    }
}

/// 送进计算器用的纯数字（无千分位、无科学计数法）
func plainNumber(_ v: Double) -> String {
    var s = String(format: "%.10f", v)
    while s.contains("."), s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s == "-0" ? "0" : s
}
