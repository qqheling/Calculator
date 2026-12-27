import Foundation

// CI 里与 ReleaseInfo.swift 一起编译运行，检查版本比较和接口解析
func expect(_ ok: Bool, _ name: String) {
    guard ok else { print("FAIL: \(name)"); exit(1) }
    print("ok: \(name)")
}

expect(ReleaseInfo.isNewer("1.5.1", than: "1.5"), "1.5.1 > 1.5")
expect(ReleaseInfo.isNewer("1.10", than: "1.9"), "1.10 > 1.9")
expect(!ReleaseInfo.isNewer("1.5", than: "1.5.0"), "1.5 == 1.5.0")
expect(!ReleaseInfo.isNewer("1.5.1", than: "1.6"), "1.5.1 < 1.6")

func release(_ url: String, _ body: String) throws -> ReleaseInfo {
    let json: [String: Any] = [
        "tag_name": "v1.6", "body": body, "draft": false,
        "html_url": "https://github.com/qqheling/Calculator/releases/tag/v1.6",
        "assets": [["name": "Calculator-unsigned.ipa", "size": 3, "digest": NSNull(), "browser_download_url": url]],
    ]
    return try JSONDecoder().decode(ReleaseInfo.self, from: JSONSerialization.data(withJSONObject: json))
}

let good = try release("https://github.com/a/b.ipa", "## 标题\r\n说明\r\n### 本次更新\r\n- 甲\r\n- 乙\r\n\r\n### 功能\r\n- 丙")
expect(good.version == "1.6", "去掉 v 前缀")
expect(good.ipa != nil, "找到 IPA")
expect(good.notes == "• 甲\n• 乙", "只取本次更新")
expect(try release("https://example.com/b.ipa", "x").ipa == nil, "拒绝非 GitHub 地址")
expect(try release("https://github.com/b.ipa", "全文").notes == "全文", "没有本次更新时用全文")
