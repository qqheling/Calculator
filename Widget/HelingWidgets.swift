import WidgetKit
import SwiftUI
import AppIntents

@main
struct HelingWidgets: WidgetBundle {
    var body: some Widget {
        LastResultWidget()
        OpenCalculatorControl()
        OpenScanControl()
    }
}

// MARK: - 最近结果小组件（桌面 + 锁屏）

struct ResultEntry: TimelineEntry {
    let date: Date
    let expression: String?
    let result: String?
}

struct ResultProvider: TimelineProvider {
    func placeholder(in context: Context) -> ResultEntry {
        ResultEntry(date: .now, expression: "6000÷22", result: "272.72727273")
    }

    func getSnapshot(in context: Context, completion: @escaping (ResultEntry) -> Void) {
        completion(context.isPreview && WidgetBridge.last() == nil ? placeholder(in: context) : current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ResultEntry>) -> Void) {
        // App 每次算完会主动刷新，这里不需要定时更新
        completion(Timeline(entries: [current()], policy: .never))
    }

    private func current() -> ResultEntry {
        let last = WidgetBridge.last()
        return ResultEntry(date: .now, expression: last?.expression, result: last?.result)
    }
}

private enum Brand {
    static let top = Color(red: 0x86 / 255, green: 0x9F / 255, blue: 0xCE / 255)
    static let bottom = Color(red: 0x55 / 255, green: 0x6E / 255, blue: 0xA3 / 255)
    static var gradient: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }
}

struct LastResultView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ResultEntry

    var body: some View {
        content
            .containerBackground(for: .widget) {
                if family.isAccessory { Color.clear } else { Brand.gradient }
            }
            .widgetURL(URL(string: "helingcalc://calc"))
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryInline:
            Text(entry.result.map { "= \($0)" } ?? "荷凌计算器")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "plus.forwardslash.minus").font(.title3)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("荷凌计算器").font(.caption2).foregroundStyle(.secondary)
                Text(entry.result ?? "点按开始计算")
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.5)
                if let e = entry.expression {
                    Text(e).font(.caption2).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 14) {
                resultBlock
                VStack(spacing: 8) {
                    quickLink("草稿本", "note.text", "helingcalc://tool/scratch")
                    quickLink("扫描求和", "doc.viewfinder", "helingcalc://tool/scan")
                    quickLink("汇率", "dollarsign.circle", "helingcalc://tool/currency")
                }
                .frame(width: 112)
            }
        default:
            resultBlock
        }
    }

    private var resultBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: "plus.forwardslash.minus")
                Text("最近结果")
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.white.opacity(0.8))
            Spacer(minLength: 0)
            if let e = entry.expression {
                Text(e)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }
            Text(entry.result.map { "=\($0)" } ?? "点按开始计算")
                .font(.system(size: entry.result == nil ? 17 : 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func quickLink(_ title: String, _ icon: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack(spacing: 6) {
                Image(systemName: icon).frame(width: 18)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(maxHeight: .infinity)
            .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

private extension WidgetFamily {
    var isAccessory: Bool {
        self == .accessoryInline || self == .accessoryCircular || self == .accessoryRectangular
    }
}

struct LastResultWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.cjh.calculator.lastResult", provider: ResultProvider()) { entry in
            LastResultView(entry: entry)
        }
        .configurationDisplayName("荷凌计算器")
        .description("显示最近一次计算结果，点按打开计算器；中号带草稿本、扫描求和、汇率快捷入口。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

// MARK: - 控制中心按钮（iOS 18+）

struct OpenCalculatorControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.cjh.calculator.control.open") {
            ControlWidgetButton(action: OpenCalculatorIntent()) {
                Label("荷凌计算器", systemImage: "plus.forwardslash.minus")
            }
        }
        .displayName("打开计算器")
        .description("一键打开荷凌计算器")
    }
}

struct OpenScanControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.cjh.calculator.control.scan") {
            ControlWidgetButton(action: OpenScanIntent()) {
                Label("扫描求和", systemImage: "doc.viewfinder")
            }
        }
        .displayName("扫描求和")
        .description("拍照识别小票数字并求和")
    }
}
