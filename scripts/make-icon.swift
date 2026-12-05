// 在 macOS 上生成 1024x1024 App 图标：swift scripts/make-icon.swift <输出路径>
import AppKit

let size = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                           bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let s = CGFloat(size)
NSGradient(starting: NSColor(white: 0.16, alpha: 1), ending: NSColor(white: 0.04, alpha: 1))!
    .draw(in: NSRect(x: 0, y: 0, width: s, height: s), angle: -90)

let orange = NSColor(red: 1.0, green: 0.62, blue: 0.04, alpha: 1)
let dark = NSColor(white: 0.24, alpha: 1)

// 2x2 圆形按键
let d: CGFloat = 330, gap: CGFloat = 60
let origin = (s - (d * 2 + gap)) / 2
let keys: [(String, NSColor, NSColor)] = [
    ("÷", orange, .white), ("×", orange, .white),   // 上排（y 较大）
    ("7", dark, .white), ("=", orange, .white),
]
for (i, k) in keys.enumerated() {
    let col = CGFloat(i % 2), row = CGFloat(1 - i / 2)
    let rect = NSRect(x: origin + col * (d + gap), y: origin + row * (d + gap), width: d, height: d)
    k.1.setFill()
    NSBezierPath(ovalIn: rect).fill()
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 190, weight: .medium),
        .foregroundColor: k.2,
    ]
    let str = NSAttributedString(string: k.0, attributes: attrs)
    let ts = str.size()
    str.draw(at: NSPoint(x: rect.midX - ts.width / 2, y: rect.midY - ts.height / 2))
}

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
