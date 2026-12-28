import SwiftUI
import UIKit

/// 系统分享面板
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct ExportedFile: Identifiable {
    let id = UUID()
    let url: URL

    static func write(_ data: Data, name: String) -> ExportedFile? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        let url = folder.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return ExportedFile(url: url)
        } catch {
            return nil
        }
    }

    static func csv(name: String, header: [String], rows: [[String]]) -> ExportedFile? {
        write(Data(CSV.make(header: header, rows: rows).utf8), name: name + ".csv")
    }

    /// 把一个视图画成图片
    @MainActor
    static func image<V: View>(name: String, _ view: V) -> ExportedFile? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        guard let data = renderer.uiImage?.pngData() else { return nil }
        return write(data, name: name + ".png")
    }
}

extension View {
    func shareSheet(_ file: Binding<ExportedFile?>) -> some View {
        sheet(item: file) { ShareSheet(items: [$0.url]).presentationDetents([.medium, .large]) }
    }

    /// 长辈模式：表单类页面的文字至少放大到系统「超大」字号
    func bigTextIfNeeded(_ big: Bool) -> some View {
        transformEnvironment(\.dynamicTypeSize) { size in
            if big, size < .xxxLarge { size = .xxxLarge }
        }
    }
}
