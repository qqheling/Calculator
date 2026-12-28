import Foundation

func testUpdate() throws {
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
    equal(good.version, "1.6", "去掉 v 前缀")
    equal(good.notes, "• 甲\n• 乙", "只取本次更新")
    equal(good.downloadURLs.map(\.absoluteString),
          ["https://github.com/a/b.ipa", "https://calc.qqheling.com/Calculator-1.6.ipa",
           "https://cdn.jsdelivr.net/gh/qqheling/Calculator@dist/Calculator-1.6.ipa"], "GitHub 优先，备用在后")
    equal(try release("https://calc.qqheling.com.evil.com/b.ipa", "x").ipa, nil, "拒绝冒充的域名")
    equal(try release("https://example.com/b.ipa", "x").ipa, nil, "拒绝陌生地址")
    let mirror = "https://calc.qqheling.com/Calculator-1.6.ipa"
    equal(try release(mirror, "x").downloadURLs.filter { $0.absoluteString == mirror }.count, 1, "备用线路不重复")
    equal(try release("https://github.com/b.ipa", "全文").notes, "全文", "没有本次更新时用全文")
}
