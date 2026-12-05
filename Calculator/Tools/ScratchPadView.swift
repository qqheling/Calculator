import SwiftUI

// MARK: - 数据

struct ScratchLine: Identifiable, Codable, Equatable {
    var id = UUID()
    var text = ""
}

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

// MARK: - 逐行求值

/// 规则：
/// - 每行可以以文字开头当说明（如「房租 3500」），文字后面的部分按算式计算
/// - 「名字 = 算式」定义变量，后面的行可以直接用这个名字
/// - 「上行」引用上一行结果；「合计 / 总计」求上一个空行以来的和
/// - # 或 // 开头的是注释
enum ScratchEvaluator {
    static let sumWords: Set<String> = ["合计", "总计", "小计", "sum", "total"]

    static func evaluate(_ lines: [ScratchLine]) -> [Double?] {
        analyze(lines).values
    }

    /// 页面合计：只加「原始数据」行，不加合计行和引用了上行/变量的行，避免重复计算
    static func total(_ lines: [ScratchLine]) -> Double? {
        let a = analyze(lines)
        let picked = zip(a.values, a.isDerived).compactMap { v, derived in derived ? nil : v }
        return picked.isEmpty ? nil : picked.reduce(0, +)
    }

    static func analyze(_ lines: [ScratchLine]) -> (values: [Double?], isDerived: [Bool]) {
        var vars: [String: Double] = [:]
        var results: [Double?] = []
        var derived: [Bool] = []
        var block: Double = 0
        var previous: Double?

        for line in lines {
            var text = normalize(line.text)
            if text.isEmpty {
                results.append(nil)
                derived.append(false)
                block = 0
                continue
            }
            if text.hasPrefix("#") || text.hasPrefix("//") {
                results.append(nil)
                derived.append(false)
                continue
            }

            // 变量赋值：左边是纯名字
            var assign: String?
            if let eq = text.firstIndex(of: "=") {
                let name = text[..<eq].trimmingCharacters(in: .whitespaces)
                if !name.isEmpty, name.allSatisfy({ !"+-×÷^()%.".contains($0) && !$0.isNumber }) {
                    assign = name
                    text = String(text[text.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                }
            }

            let value: Double?
            let isSum = sumWords.contains(text.lowercased())
                || sumWords.contains(where: { text.hasPrefix($0) && text.count <= $0.count + 1 })
            let refs = ["上行", "上一行", "prev"].contains(where: text.contains)
                || vars.keys.contains(where: text.contains)
            if isSum {
                value = block
            } else {
                value = compute(text, vars: vars, previous: previous)
            }

            results.append(value)
            derived.append(isSum || refs)
            if let v = value {
                if let a = assign { vars[a] = v }
                if !isSum { block += v }
                previous = v
            }
        }
        return (results, derived)
    }

    private static func normalize(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("//") { return t }
        var out = t
        let map: [String: String] = ["（": "(", "）": ")", "＋": "+", "－": "-", "＊": "×", "*": "×",
                                     "／": "÷", "/": "÷", "，": "", ",": "", "＝": "=", "％": "%", "。": "."]
        for (a, b) in map { out = out.replacingOccurrences(of: a, with: b) }
        // 数字之间的 x 当乘号：3x4、3 x 4
        out = out.replacingOccurrences(of: #"(?<=[0-9)])\s*[xX]\s*(?=[0-9(])"#, with: "×", options: .regularExpression)
        return out
    }

    private static func plain(_ v: Double) -> String {
        // 不用科学计数法，避免 e 被当成常数
        String(format: "%.12f", v)
    }

    static func compute(_ raw: String, vars: [String: Double], previous: Double?) -> Double? {
        var s = raw
        if let p = previous {
            for w in ["上行", "上一行", "prev"] { s = s.replacingOccurrences(of: w, with: "(\(plain(p)))") }
        }
        for name in vars.keys.sorted(by: { $0.count > $1.count }) {
            s = s.replacingOccurrences(of: name, with: "(\(plain(vars[name]!)))")
        }
        // 去掉结尾的单位文字，如「3500 元」
        let tailChars = Set("0123456789.)%!π")
        while let last = s.last, !tailChars.contains(last) { s.removeLast() }

        // 说明文字在前面：从左往右逐段丢掉，直到剩下的部分能算出结果
        // 例如「2月电费 120+86.5」→ 先试整行，再试「120+86.5」
        let parts = s.split(separator: " ", omittingEmptySubsequences: true)
        let funcs = ["sin", "cos", "tan", "asin", "acos", "atan", "ln", "log"]
        for k in parts.indices {
            var candidate = parts[k...].joined()
            // 同一段里文字和数字挨着（如「房租3500」），去掉开头的文字
            while let first = candidate.first,
                  !(first.isNumber || "(-.√π".contains(first)),
                  !funcs.contains(where: { candidate.hasPrefix($0) }) {
                candidate.removeFirst()
            }
            guard !candidate.isEmpty else { continue }
            if let v = try? ScientificParser(degrees: true).evaluate(candidate) { return v }
        }
        return nil
    }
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
