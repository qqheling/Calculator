import SwiftUI
import PhotosUI
import Vision
import UIKit

/// 拍照或从相册选图，识别里面的数字并求和（系统本地文字识别，不联网）
struct ScanSumView: View {
    private struct Found: Identifiable {
        let id = UUID()
        let value: Double
        let text: String      // 原始数字文本
        let line: String      // 所在的整行文字，方便辨认
        var selected: Bool
    }

    @EnvironmentObject private var router: AppRouter
    @State private var pickerItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var found: [Found] = []
    @State private var lines: [String] = []
    @State private var recognizing = false
    @State private var showCamera = false
    @State private var message: String?

    private var total: Double { found.filter(\.selected).reduce(0) { $0 + $1.value } }
    private var selectedCount: Int { found.filter(\.selected).count }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Button {
                        showCamera = true
                    } label: {
                        Label("拍照", systemImage: "camera")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("相册", systemImage: "photo")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                Text("适合小票、账单、表格。识别在手机本地完成，图片不会上传。")
            }

            if let image {
                Section {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .frame(maxWidth: .infinity)
                }
            }

            if recognizing {
                Section { HStack { ProgressView(); Text("正在识别…") } }
            }
            if let message {
                Section { Text(message).foregroundStyle(.secondary) }
            }

            if !found.isEmpty {
                Section {
                    HStack {
                        Text("已选 \(selectedCount) 个").foregroundStyle(.secondary)
                        Spacer()
                        Text(Fmt.num(total, 4))
                            .font(.title2.monospacedDigit().weight(.semibold))
                            .textSelection(.enabled)
                    }
                    HStack {
                        Button("全选") { setAll(true) }
                        Spacer()
                        Button("只选带小数的") {
                            for i in found.indices { found[i].selected = found[i].text.contains(".") }
                        }
                        Spacer()
                        Button("全不选") { setAll(false) }
                    }
                    .buttonStyle(.borderless)
                    .font(.footnote)
                    HStack {
                        Button {
                            router.sendToCalculator(plainNumber(total))
                        } label: { Label("送到计算器", systemImage: "plus.forwardslash.minus") }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = expression
                        } label: { Label("复制算式", systemImage: "doc.on.doc") }
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("合计")
                }

                Section("识别到的数字（点选/取消）") {
                    ForEach($found) { $f in
                        Button {
                            f.selected.toggle()
                        } label: {
                            HStack {
                                Image(systemName: f.selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(f.selected ? Color.accentColor : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.text).font(.body.monospacedDigit())
                                    Text(f.line).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !lines.isEmpty {
                Section("识别到的全部文字") {
                    Text(lines.joined(separator: "\n"))
                        .font(.footnote)
                        .textSelection(.enabled)
                }
            }
        }
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                    await process(img)
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { img in
                showCamera = false
                if let img { Task { await process(img) } }
            }
            .ignoresSafeArea()
        }
    }

    private var expression: String {
        found.filter(\.selected).map(\.text).joined(separator: "+") + "=" + plainNumber(total)
    }

    private func setAll(_ on: Bool) {
        for i in found.indices { found[i].selected = on }
    }

    @MainActor
    private func process(_ img: UIImage) async {
        image = img
        found = []
        lines = []
        message = nil
        recognizing = true
        defer { recognizing = false }

        let recognized = await Self.recognize(img)
        lines = recognized
        found = recognized.flatMap { line in
            Self.numbers(in: line).map { Found(value: $0.1, text: $0.0, line: line, selected: true) }
        }
        if recognized.isEmpty {
            message = "没有识别到文字，换个角度或光线再试试"
        } else if found.isEmpty {
            message = "识别到了文字，但没有找到数字"
        }
    }

    /// 用 Vision 识别文字，返回按行排列的字符串
    private static func recognize(_ img: UIImage) async -> [String] {
        guard let cg = img.cgImage else { return [] }
        return await withCheckedContinuation { cont in
            // 识别失败时完成回调和 catch 可能都会走到，保证只 resume 一次
            let lock = NSLock()
            var done = false
            func finish(_ r: [String]) {
                lock.lock(); defer { lock.unlock() }
                guard !done else { return }
                done = true
                cont.resume(returning: r)
            }
            let request = VNRecognizeTextRequest { req, _ in
                let obs = (req.results as? [VNRecognizedTextObservation]) ?? []
                // 从上到下排序（Vision 坐标原点在左下）
                let sorted = obs.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
                finish(sorted.compactMap { $0.topCandidates(1).first?.string })
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(cgImage: cg, orientation: img.cgOrientation)
            DispatchQueue.global(qos: .userInitiated).async {
                do { try handler.perform([request]) } catch { finish([]) }
            }
        }
    }

    /// 从一行文字里找数字：支持千分位、负号、小数，忽略日期时间里的冒号部分
    static func numbers(in line: String) -> [(String, Double)] {
        let pattern = #"(?<![\d.:/])-?(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?(?![\d:/])"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = line as NSString
        return re.matches(in: line, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            let s = ns.substring(with: m.range)
            guard let v = Double(s.replacingOccurrences(of: ",", with: "")) else { return nil }
            return (s, v)
        }
    }
}

private extension UIImage {
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

/// 系统相机
struct CameraPicker: UIViewControllerRepresentable {
    var onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.delegate = context.coordinator
        return c
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
