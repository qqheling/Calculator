import SwiftUI

/// 亲属关系推算：把「我的爸爸的妈妈……」这样的关系链换算成称呼
enum Kinship {
    enum Rel: String, CaseIterable {
        case f, m, h, w, ob, lb, os, ls, s, d

        var label: String {
            switch self {
            case .f: return "爸爸"
            case .m: return "妈妈"
            case .h: return "老公"
            case .w: return "老婆"
            case .ob: return "哥哥"
            case .lb: return "弟弟"
            case .os: return "姐姐"
            case .ls: return "妹妹"
            case .s: return "儿子"
            case .d: return "女儿"
            }
        }

        var key: String {
            switch self {
            case .f: return "父"
            case .m: return "母"
            case .h: return "夫"
            case .w: return "妻"
            case .ob: return "兄"
            case .lb: return "弟"
            case .os: return "姐"
            case .ls: return "妹"
            case .s: return "子"
            case .d: return "女"
            }
        }

        var isMale: Bool { [.f, .h, .ob, .lb, .s].contains(self) }
        var isSibling: Bool { [.ob, .lb, .os, .ls].contains(self) }
        var isChild: Bool { self == .s || self == .d }
    }

    /// 关系链化简，如「哥哥的爸爸」=「爸爸」，「儿子的妈妈」= 自己或老婆
    static func normalize(_ chain: [Rel], meIsMale: Bool) -> [Rel] {
        var c = chain
        var changed = true
        while changed {
            changed = false
            var i = 0
            while i + 1 < c.count {
                let a = c[i], b = c[i + 1]
                // 前一个人（关系对的「主人」）的性别
                let ownerMale = i == 0 ? meIsMale : c[i - 1].isMale
                var replacement: [Rel]?

                switch (a, b) {
                case (_, .f) where a.isSibling: replacement = [.f]
                case (_, .m) where a.isSibling: replacement = [.m]
                case (_, .f) where a.isChild: replacement = ownerMale ? [] : [.h]
                case (_, .m) where a.isChild: replacement = ownerMale ? [.w] : []
                case (.f, .w): replacement = [.m]
                case (.m, .h): replacement = [.f]
                case (.h, .w), (.w, .h): replacement = []
                case (_, .ob) where a.isChild, (_, .lb) where a.isChild: replacement = [.s]
                case (_, .os) where a.isChild, (_, .ls) where a.isChild: replacement = [.d]
                case (.ob, .ob), (.os, .ob): replacement = [.ob]
                case (.lb, .lb), (.ls, .lb): replacement = [.lb]
                case (.os, .os), (.ob, .os): replacement = [.os]
                case (.ls, .ls), (.lb, .ls): replacement = [.ls]
                default: break
                }

                if let r = replacement {
                    c.replaceSubrange(i...(i + 1), with: r)
                    changed = true
                } else {
                    i += 1
                }
            }
        }
        return c
    }

    /// 键里 b = 兄弟（不分长幼），sis = 姐妹
    private static let table: [String: String] = [
        "f": "爸爸", "m": "妈妈", "h": "老公", "w": "老婆",
        "ob": "哥哥", "lb": "弟弟", "os": "姐姐", "ls": "妹妹", "s": "儿子", "d": "女儿",

        "f,f": "爷爷", "f,m": "奶奶", "m,f": "外公", "m,m": "外婆",
        "f,ob": "伯父（大伯）", "f,lb": "叔叔", "f,sis": "姑妈", "m,b": "舅舅", "m,sis": "姨妈",
        "f,s": "哥哥 / 弟弟 / 自己", "m,s": "哥哥 / 弟弟 / 自己",
        "f,d": "姐姐 / 妹妹 / 自己", "m,d": "姐姐 / 妹妹 / 自己",
        "ob,w": "嫂子", "lb,w": "弟媳", "os,h": "姐夫", "ls,h": "妹夫",
        "b,s": "侄子", "b,d": "侄女", "sis,s": "外甥", "sis,d": "外甥女",
        "s,w": "儿媳", "d,h": "女婿", "s,s": "孙子", "s,d": "孙女", "d,s": "外孙", "d,d": "外孙女",
        "h,f": "公公", "h,m": "婆婆", "w,f": "岳父", "w,m": "岳母",
        "h,ob": "大伯子", "h,lb": "小叔子", "h,os": "大姑子", "h,ls": "小姑子",
        "w,ob": "大舅子", "w,lb": "小舅子", "w,os": "大姨子", "w,ls": "小姨子",

        "f,f,f": "曾祖父（太爷爷）", "f,f,m": "曾祖母（太奶奶）",
        "f,m,f": "曾外祖父", "f,m,m": "曾外祖母",
        "m,f,f": "外曾祖父（太姥爷）", "m,f,m": "外曾祖母（太姥姥）",
        "m,m,f": "外曾外祖父", "m,m,m": "外曾外祖母",
        "f,f,ob": "伯祖父（大爷爷）", "f,f,lb": "叔祖父（小爷爷）", "f,f,sis": "姑奶奶",
        "f,m,b": "舅爷爷", "f,m,sis": "姨奶奶",
        "m,f,b": "叔外公（舅姥爷）", "m,f,sis": "姑外婆（姑姥姥）",
        "m,m,b": "舅外公（舅姥爷）", "m,m,sis": "姨外婆（姨姥姥）",
        "f,f,s": "爸爸 / 伯父 / 叔叔", "f,m,s": "爸爸 / 伯父 / 叔叔",
        "f,f,d": "姑妈", "f,m,d": "姑妈",
        "m,f,s": "舅舅", "m,m,s": "舅舅",
        "m,f,d": "妈妈 / 姨妈", "m,m,d": "妈妈 / 姨妈",
        "f,ob,w": "伯母（大妈）", "f,lb,w": "婶婶", "f,sis,h": "姑父",
        "m,b,w": "舅妈", "m,sis,h": "姨父",
        "f,b,s": "堂兄弟", "f,b,d": "堂姐妹",
        "f,sis,s": "表兄弟（姑表）", "f,sis,d": "表姐妹（姑表）",
        "m,b,s": "表兄弟（舅表）", "m,b,d": "表姐妹（舅表）",
        "m,sis,s": "表兄弟（姨表）", "m,sis,d": "表姐妹（姨表）",
        "h,ob,w": "大嫂（妯娌）", "h,lb,w": "弟妹（妯娌）",
        "w,os,h": "襟兄（连襟）", "w,ls,h": "襟弟（连襟）",
        "h,b,s": "侄子", "h,b,d": "侄女", "h,sis,s": "外甥", "h,sis,d": "外甥女",
        "w,b,s": "内侄", "w,b,d": "内侄女", "w,sis,s": "外甥", "w,sis,d": "外甥女",
        "b,s,w": "侄媳妇", "b,d,h": "侄女婿", "sis,s,w": "外甥媳妇", "sis,d,h": "外甥女婿",
        "b,s,s": "侄孙", "b,s,d": "侄孙女", "sis,s,s": "外甥孙", "sis,s,d": "外甥孙女",
        "s,w,f": "亲家公", "s,w,m": "亲家母", "d,h,f": "亲家公", "d,h,m": "亲家母",
        "s,s,s": "曾孙", "s,s,d": "曾孙女", "s,d,s": "曾外孙", "s,d,d": "曾外孙女",
        "d,s,s": "外曾孙", "d,s,d": "外曾孙女", "d,d,s": "外曾外孙", "d,d,d": "外曾外孙女",
        "s,s,w": "孙媳妇", "s,d,h": "孙女婿", "d,s,w": "外孙媳妇", "d,d,h": "外孙女婿",
        "h,f,f": "爷爷公公（祖翁）", "h,f,m": "奶奶婆婆（祖姑）",
        "w,f,f": "太岳父", "w,f,m": "太岳母",
        "ob,w,f": "亲家公（嫂子的爸爸）", "ob,w,m": "亲家母（嫂子的妈妈）",
        "f,f,b,s": "堂叔伯", "f,b,s,s": "堂侄", "f,b,s,d": "堂侄女",
    ]

    /// 依次尝试精确键和「兄弟/姐妹」泛化键
    static func lookup(_ chain: [Rel]) -> String? {
        let codes = chain.map(\.rawValue)
        var candidates: [[String]] = [[]]
        for c in codes {
            let general: String? = (c == "ob" || c == "lb") ? "b" : (c == "os" || c == "ls") ? "sis" : nil
            candidates = candidates.flatMap { prefix in
                [prefix + [c]] + (general.map { [prefix + [$0]] } ?? [])
            }
        }
        for key in candidates.map({ $0.joined(separator: ",") }) {
            if let v = table[key] { return v }
        }
        return nil
    }

    static func title(for chain: [Rel], meIsMale: Bool) -> String {
        guard !chain.isEmpty else { return "自己" }
        let n = normalize(chain, meIsMale: meIsMale)
        if n.isEmpty { return "自己" }
        return lookup(n) ?? "关系有点远，暂未收录"
    }
}

struct RelativeView: View {
    @AppStorage("kin.male") private var meIsMale = true
    @State private var chain: [Kinship.Rel] = []

    private let rows: [[Kinship.Rel]] = [[.f, .m, .h, .w, .ob], [.lb, .os, .ls, .s, .d]]

    /// 当前链末尾那个人的性别，用来决定能不能选「夫」「妻」
    private var currentIsMale: Bool { chain.last?.isMale ?? meIsMale }

    var body: some View {
        VStack(spacing: 16) {
            Picker("我是", selection: $meIsMale) {
                Text("我是男生").tag(true)
                Text("我是女生").tag(false)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .onChange(of: meIsMale) { _ in chain = [] }

            VStack(alignment: .trailing, spacing: 12) {
                Spacer(minLength: 0)
                Text(chainText)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                Text(Kinship.title(for: chain, meIsMale: meIsMale))
                    .font(.system(size: 40, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    .minimumScaleFactor(0.4)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.horizontal, 24)

            VStack(spacing: 10) {
                ForEach(rows.indices, id: \.self) { r in
                    HStack(spacing: 10) {
                        ForEach(rows[r], id: \.self) { rel in
                            let disabled = chain.count >= 6
                                || (rel == .h && currentIsMale)
                                || (rel == .w && !currentIsMale)
                            keyButton(rel.key, sub: rel.label) { chain.append(rel) }
                                .disabled(disabled)
                                .opacity(disabled ? 0.35 : 1)
                        }
                    }
                }
                HStack(spacing: 10) {
                    keyButton("⌫", sub: "退格") { if !chain.isEmpty { chain.removeLast() } }
                    keyButton("AC", sub: "清空") { chain = [] }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .padding(.top, 8)
    }

    private var chainText: String {
        chain.isEmpty ? "我" : "我的" + chain.map(\.label).joined(separator: "的")
    }

    private func keyButton(_ title: String, sub: String, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 2) {
                Text(title).font(.system(size: 22, weight: .medium))
                Text(sub).font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
