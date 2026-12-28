import Foundation

/// GitHub Releases 接口返回的内容（只取用得到的字段）
struct ReleaseInfo: Decodable, Equatable, Identifiable {
    struct Asset: Decodable, Equatable {
        let name: String
        let size: Int
        let digest: String?
        let browser_download_url: URL
    }

    let tag_name: String
    let body: String?
    let html_url: URL
    let assets: [Asset]

    var id: String { tag_name }

    var version: String {
        tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name
    }

    /// 备用线路，按顺序尝试，目录下都有 latest.json 和 Calculator-<版本>.ipa：
    /// 自建服务器（server/ 里的脚本定时同步）、jsDelivr CDN（发布时 CI 推到 dist 分支）
    static let mirrors = [
        "https://calc.qqheling.com/",
        "https://cdn.jsdelivr.net/gh/qqheling/Calculator@dist/",
    ]

    /// 安装包，只认 GitHub 和备用线路的地址
    var ipa: Asset? {
        assets.first {
            $0.name.lowercased().hasSuffix(".ipa")
                && (["https://github.com/"] + Self.mirrors).contains(where: $0.browser_download_url.absoluteString.hasPrefix)
        }
    }

    /// 依次尝试的下载地址：先用接口给的，再用备用线路
    var downloadURLs: [URL] {
        guard let ipa else { return [] }
        var urls = [ipa.browser_download_url]
        for base in Self.mirrors {
            if let mirror = URL(string: base + "Calculator-\(version).ipa"), !urls.contains(mirror) { urls.append(mirror) }
        }
        return urls
    }

    /// 更新说明：优先取「本次更新」一节，没有就用全文
    var notes: String {
        let lines = (body ?? "").replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var picked = lines
        if let start = lines.firstIndex(where: { $0.hasPrefix("#") && $0.contains("本次更新") }) {
            picked = Array(lines[(start + 1)...].prefix { !$0.hasPrefix("#") })
        }
        return picked
            .map { $0.hasPrefix("- ") ? "• " + $0.dropFirst(2) : $0 }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 逐段按数字比较，1.10 > 1.9，1.5 == 1.5.0
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0
            let r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    private static func parts(_ version: String) -> [Int] {
        version.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
    }
}
