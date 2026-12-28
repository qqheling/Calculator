import Foundation

/// 生成 Excel / WPS / Numbers 都能打开的 CSV（带 BOM，中文不乱码）
enum CSV {
    static func make(header: [String], rows: [[String]]) -> String {
        "\u{FEFF}" + ([header] + rows).map { $0.map(field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    private static func field(_ raw: String) -> String {
        var s = raw
        // 以 = + - @ 开头的文字会被表格软件当公式执行，加引号变成纯文字；普通负数保留
        if let c = s.first, "=+-@".contains(c), Double(s) == nil { s = "'" + s }
        guard s.contains(where: { ",\"\r\n".contains($0) }) || s.contains("\r\n") else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
