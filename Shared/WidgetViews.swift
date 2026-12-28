import SwiftUI
import WidgetKit

// 小组件的画面。放在共用目录里，调试版 App 的预览页也能显示它们

enum Brand {
    static let top = Color(red: 0x86 / 255, green: 0x9F / 255, blue: 0xCE / 255)
    static let bottom = Color(red: 0x55 / 255, green: 0x6E / 255, blue: 0xA3 / 255)
    static var gradient: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }
}

extension WidgetFamily {
    var isAccessory: Bool {
        self == .accessoryInline || self == .accessoryCircular || self == .accessoryRectangular
    }
}

private struct WidgetTitle: View {
    let text: String
    let symbol: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.white.opacity(0.85))
    }
}

/// 白色细进度条（系统 ProgressView 在小组件里会跟随强调色）
private struct Bar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.25))
                Capsule().fill(.white).frame(width: max(g.size.width * fraction, 5))
            }
        }
        .frame(height: 5)
    }
}

// MARK: - 时光流年

struct TimeFlowWidgetView: View {
    let family: WidgetFamily
    let now: Date
    let holidays: HolidayCalendar
    let life: LifeSpan?

    private var year: Double { TimeFlow.fraction(.year, at: now) }
    private var yearNumber: String { "\(TimeFlow.calendar.component(.year, from: now))" }

    private var holidayText: String {
        guard let h = holidays.holiday(at: now) else { return holidays.restText(at: now) }
        if h.daysAway == 0 { return h.length == 1 ? "\(h.name)假期最后一天" : "\(h.name)假期还剩 \(h.length) 天" }
        return "离\(h.name)放假 \(h.daysAway) 天"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(yearNumber) 已过 \(TimeFlow.percent(year))")
        case .accessoryCircular:
            Gauge(value: year) {
                Text("今年")
            } currentValueLabel: {
                Text(TimeFlow.percent(year, digits: 0))
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("\(yearNumber) 已过 \(TimeFlow.percent(year))").font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                Gauge(value: year) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity)
                Text(holidayText).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            }
        case .systemMedium:
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    WidgetTitle(text: "时光流年", symbol: "hourglass")
                    Spacer()
                    Text(holidayText).font(.caption.weight(.medium)).foregroundStyle(.white).lineLimit(1)
                }
                Spacer(minLength: 6)
                VStack(spacing: 7) {
                    ForEach(TimeFlow.Span.allCases) { row($0.rawValue, TimeFlow.fraction($0, at: now)) }
                    if let life { row("我的", life.fraction(at: now)) }
                }
            }
        default:
            VStack(alignment: .leading, spacing: 3) {
                WidgetTitle(text: "\(yearNumber) 已过", symbol: "hourglass")
                Spacer(minLength: 0)
                Text(TimeFlow.percent(year))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Bar(fraction: year)
                Spacer(minLength: 0)
                Text(holidayText).font(.footnote).foregroundStyle(.white.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func row(_ title: String, _ f: Double) -> some View {
        HStack(spacing: 8) {
            Text(title).frame(width: 30, alignment: .leading)
            Bar(fraction: f)
            Text(TimeFlow.percent(f)).monospacedDigit().frame(width: 46, alignment: .trailing)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.white)
    }
}

// MARK: - 本月支出

struct LedgerWidgetView: View {
    let family: WidgetFamily
    /// nil 表示读不到 App 的数据
    let data: LedgerSummary?

    private func money(_ v: Double) -> String {
        v.formatted(.number.precision(.fractionLength(v >= 10_000 ? 0 : 2)).locale(Locale(identifier: "en_US")))
    }

    var body: some View {
        if let d = data {
            content(d)
        } else {
            UnlinkedView(family: family, title: "本月支出", symbol: "book.closed")
        }
    }

    @ViewBuilder
    private func content(_ d: LedgerSummary) -> some View {
        switch family {
        case .accessoryInline:
            Text("本月支出 ¥\(money(d.expense))").privacySensitive()
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("本月支出").font(.caption2).foregroundStyle(.secondary)
                Text("¥\(money(d.expense))").font(.headline).lineLimit(1).minimumScaleFactor(0.5).privacySensitive()
                Text("今天 ¥\(money(d.today))").font(.caption2).privacySensitive()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 16) {
                main(d)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(d.top, id: \.name) { c in
                        VStack(spacing: 3) {
                            HStack {
                                Text(c.name).lineLimit(1)
                                Spacer(minLength: 4)
                                Text(money(c.total)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).privacySensitive()
                            }
                            .font(.caption2)
                            Bar(fraction: d.expense > 0 ? c.total / d.expense : 0)
                        }
                    }
                    Spacer(minLength: 0)
                    Link(destination: URL(string: "helingcalc://ledger/new")!) {
                        Label("记一笔", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
            }
        default:
            main(d)
        }
    }

    private func main(_ d: LedgerSummary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            WidgetTitle(text: "本月支出", symbol: "book.closed")
            Spacer(minLength: 0)
            Text("¥" + money(d.expense))
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.4)
                .privacySensitive()
            Spacer(minLength: 0)
            Group {
                Text("今天 ¥\(money(d.today))")
                if d.income > 0 { Text("收入 ¥\(money(d.income))") }
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.85))
            .lineLimit(1).minimumScaleFactor(0.6)
            .privacySensitive()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 倒数日

struct CountdownWidgetView: View {
    let family: WidgetFamily
    let now: Date
    let events: [CountdownEvent]
    var linked = true

    var body: some View {
        let list = CountdownEvent.upcoming(events, from: now)
        if let first = list.first {
            content(first, list)
        } else if linked {
            HintView(family: family, title: "倒数日", symbol: "calendar", hint: "点按去添加，或长按小组件直接填写")
        } else {
            UnlinkedView(family: family, title: "倒数日", symbol: "calendar", extra: "也可长按小组件直接填写")
        }
    }

    private func dayText(_ n: Int) -> String { n == 0 ? "今天" : "\(n) 天" }

    private func dateText(_ e: CountdownEvent) -> String {
        e.next(from: now).formatted(.dateTime.month().day().weekday(.abbreviated).locale(Locale(identifier: "zh_CN")))
    }

    @ViewBuilder
    private func content(_ first: (event: CountdownEvent, days: Int), _ list: [(event: CountdownEvent, days: Int)]) -> some View {
        switch family {
        case .accessoryInline:
            Text(first.days == 0 ? "今天是\(first.event.name)" : "\(first.event.name)还有 \(first.days) 天")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text("\(first.days)").font(.title2.weight(.semibold)).minimumScaleFactor(0.5)
                    Text(first.event.name).font(.system(size: 9)).lineLimit(1)
                }
                .padding(4)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(first.event.name).font(.headline).lineLimit(1)
                Text(first.days == 0 ? "就是今天" : "还有 \(first.days) 天").font(.body)
                Text(dateText(first.event)).font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 16) {
                big(first)
                if list.count > 1 {
                    VStack(spacing: 9) {
                        ForEach(list.dropFirst().prefix(4), id: \.event.id) { item in
                            HStack {
                                Text(item.event.name).lineLimit(1)
                                Spacer(minLength: 4)
                                Text(dayText(item.days)).monospacedDigit().bold()
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                }
            }
        default:
            big(first)
        }
    }

    private func big(_ item: (event: CountdownEvent, days: Int)) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            WidgetTitle(text: item.event.name, symbol: "calendar")
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(item.days == 0 ? "今天" : "\(item.days)")
                    .font(.system(size: 46, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.4)
                if item.days > 0 { Text("天").font(.callout) }
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            Text(dateText(item.event)).font(.caption).foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 没有数据时

private struct HintView: View {
    let family: WidgetFamily
    let title: String
    let symbol: String
    let hint: String

    var body: some View {
        switch family {
        case .accessoryInline: Text(title)
        case .accessoryCircular: Image(systemName: symbol).font(.title3)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(hint).font(.caption2).lineLimit(2)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                WidgetTitle(text: title, symbol: symbol)
                Spacer(minLength: 0)
                Text(hint).font(.footnote).foregroundStyle(.white).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

private struct UnlinkedView: View {
    let family: WidgetFamily
    let title: String
    let symbol: String
    var extra: String?

    var body: some View {
        HintView(family: family, title: title, symbol: symbol,
                 hint: "请先打开一次 App。仍不显示，是签名时没开启 App Group" + (extra.map { "；" + $0 } ?? ""))
    }
}
