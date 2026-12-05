// 在 macOS 上生成 1024x1024 App 图标：swift scripts/make-icon.swift <输出路径>
//
// 图形取自 Lucide 的 "calculator" 图标（third_party/lucide/calculator.svg，ISC 许可证），
// 按原 24x24 网格的几何数据放大绘制，配上本 App 的雾蓝底色。
import AppKit

let size = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                           bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
let s = CGFloat(size)

// 背景：雾蓝竖向渐变
let space = CGColorSpaceCreateDeviceRGB()
let gradient = CGGradient(colorsSpace: space, colors: [
    CGColor(red: 0x86 / 255.0, green: 0x9F / 255.0, blue: 0xCE / 255.0, alpha: 1),
    CGColor(red: 0x55 / 255.0, green: 0x6E / 255.0, blue: 0xA3 / 255.0, alpha: 1),
] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])

// 切换到 SVG 的 24x24 坐标系（y 向下）
let scale: CGFloat = 30
let offset = (s - 24 * scale) / 2
ctx.translateBy(x: offset, y: s - offset)
ctx.scaleBy(x: scale, y: -scale)

ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
ctx.setLineWidth(2)            // stroke-width="2"
ctx.setLineCap(.round)         // stroke-linecap="round"
ctx.setLineJoin(.round)        // stroke-linejoin="round"

// <rect width="16" height="20" x="4" y="2" rx="2" />
ctx.addPath(CGPath(roundedRect: CGRect(x: 4, y: 2, width: 16, height: 20), cornerWidth: 2, cornerHeight: 2, transform: nil))
// <line x1="8" x2="16" y1="6" y2="6" />
ctx.move(to: CGPoint(x: 8, y: 6)); ctx.addLine(to: CGPoint(x: 16, y: 6))
// <line x1="16" x2="16" y1="14" y2="18" />
ctx.move(to: CGPoint(x: 16, y: 14)); ctx.addLine(to: CGPoint(x: 16, y: 18))
// <path d="Mx yh.01" /> —— 圆头短线即圆点
let dots: [(CGFloat, CGFloat)] = [(16, 10), (12, 10), (8, 10), (12, 14), (8, 14), (12, 18), (8, 18)]
for (x, y) in dots {
    ctx.move(to: CGPoint(x: x, y: y)); ctx.addLine(to: CGPoint(x: x + 0.01, y: y))
}
ctx.strokePath()
ctx.flush()

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
