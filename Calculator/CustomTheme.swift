import PhotosUI
import SwiftUI
import UIKit

/// 用户自己配的主题：三种颜色 + 可选背景照片，文字颜色按底色深浅自动选
struct CustomThemeConfig: Codable, Equatable {
    var background: UInt32 = 0x1E2433
    var digit: UInt32 = 0xE8ECF5
    var accent: UInt32 = 0xF2A65A
    /// 照片文件名，换照片时换名字，界面据此刷新
    var photo: String?
    /// 照片上盖的底色浓度，越大字越清楚
    var dim = 0.45

    static let storageKey = "theme.custom"
    static let themeID = "custom"

    static func load(_ raw: String? = UserDefaults.standard.string(forKey: storageKey)) -> CustomThemeConfig {
        guard let data = raw?.data(using: .utf8),
              let c = try? JSONDecoder().decode(CustomThemeConfig.self, from: data) else { return CustomThemeConfig() }
        return c
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(String(data: data, encoding: .utf8), forKey: Self.storageKey)
    }

    static func luminance(_ hex: UInt32) -> Double {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255
    }

    private static func text(on hex: UInt32) -> Color { Color(hex: luminance(hex) > 0.55 ? 0x1C1C1E : 0xFFFFFF) }

    /// 深色页面上太暗、浅色页面上太亮的强调色，退回文字颜色
    var readableAccent: Color {
        let dark = Self.luminance(background) <= 0.55, l = Self.luminance(accent)
        return (dark ? l < 0.3 : l > 0.65) ? Self.text(on: background) : Color(hex: accent)
    }

    var theme: Theme {
        let dark = Self.luminance(background) <= 0.55
        return Theme(
            id: Self.themeID, name: "自定义",
            displayBackground: Color(hex: background), displayText: Self.text(on: background),
            secondaryText: Self.text(on: background).opacity(0.6),
            digitKey: Color(hex: digit), digitText: Self.text(on: digit),
            operatorKey: Color(hex: accent), operatorText: Self.text(on: accent),
            divider: Color(hex: background), isDarkDisplay: dark,
            photo: photo, photoDim: dim, revision: "\(background)-\(digit)-\(accent)-\(photo ?? "")-\(dim)")
    }
}

/// 背景照片存放和读取（带内存缓存）
enum ThemePhoto {
    private static let cache = NSCache<NSString, UIImage>()

    private static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Theme", isDirectory: true)
    }

    static func image(_ name: String) -> UIImage? {
        if let hit = cache.object(forKey: name as NSString) { return hit }
        guard let img = UIImage(contentsOfFile: folder.appendingPathComponent(name).path) else { return nil }
        cache.setObject(img, forKey: name as NSString)
        return img
    }

    /// 缩小到屏幕够用的尺寸再存，返回文件名
    static func save(_ data: Data) -> String? {
        guard let img = UIImage(data: data) else { return nil }
        let scale = min(1, 2000 / max(img.size.width, img.size.height, 1))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            img.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpeg = small.jpegData(compressionQuality: 0.85) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try jpeg.write(to: folder.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func delete(_ name: String) {
        cache.removeObject(forKey: name as NSString)
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
    }
}

struct CustomThemeEditor: View {
    @State private var config = CustomThemeConfig.load()
    @State private var picked: PhotosPickerItem?
    @State private var photoFailed = false

    var body: some View {
        Form {
            Section {
                ThemeSwatch(theme: config.theme, selected: false)
                    .frame(width: 150)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            Section {
                ColorPicker("背景", selection: color(\.background), supportsOpacity: false)
                ColorPicker("数字键", selection: color(\.digit), supportsOpacity: false)
                ColorPicker("运算键", selection: color(\.accent), supportsOpacity: false)
            } header: {
                Text("颜色")
            } footer: {
                Text("文字会按底色深浅自动用黑色或白色。")
            }
            Section {
                PhotosPicker(selection: $picked, matching: .images) {
                    Label(config.photo == nil ? "选一张背景照片" : "换一张照片", systemImage: "photo")
                }
                if config.photo != nil {
                    VStack(alignment: .leading) {
                        Text("底色浓度")
                        Slider(value: $config.dim, in: 0...0.85).accessibilityLabel("底色浓度")
                    }
                    Button("去掉照片", role: .destructive) { setPhoto(nil) }
                }
                if photoFailed { Text("这张照片读取失败，换一张试试").foregroundStyle(.red) }
            } header: {
                Text("背景照片")
            } footer: {
                Text("照片只保存在本机。看不清数字时，把底色浓度调高。")
            }
        }
        .navigationTitle("自定义主题")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: config) { $0.save() }
        .onChange(of: picked) { item in
            guard let item else { return }
            Task {
                photoFailed = false
                if let data = try? await item.loadTransferable(type: Data.self), let name = ThemePhoto.save(data) {
                    setPhoto(name)
                } else {
                    photoFailed = true
                }
                picked = nil
            }
        }
    }

    private func setPhoto(_ name: String?) {
        if let old = config.photo { ThemePhoto.delete(old) }
        config.photo = name
    }

    private func color(_ path: WritableKeyPath<CustomThemeConfig, UInt32>) -> Binding<Color> {
        Binding(get: { Color(hex: config[keyPath: path]) }, set: { c in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
            func byte(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
            config[keyPath: path] = byte(r) << 16 | byte(g) << 8 | byte(b)
        })
    }
}
