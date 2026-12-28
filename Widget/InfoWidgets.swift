import AppIntents
import SwiftUI
import WidgetKit

private struct Chrome: ViewModifier {
    let family: WidgetFamily
    let url: String

    func body(content: Content) -> some View {
        content
            .containerBackground(for: .widget) {
                if family.isAccessory { Color.clear } else { Brand.gradient }
            }
            .widgetURL(URL(string: url))
    }
}

private func startOfTomorrow(_ now: Date, plus n: Int = 0) -> Date {
    TimeFlow.calendar.date(byAdding: .day, value: n + 1, to: TimeFlow.calendar.startOfDay(for: now)) ?? now
}

// MARK: - 时光流年

struct TimeFlowIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "时光流年"
    static let description = IntentDescription("今年过了多少、离放假还有几天")

    /// 不填就用 App 里的
    @Parameter(title: "生日（不填用 App 里的）") var birth: Date?
}

struct TimeFlowEntry: TimelineEntry {
    let date: Date
    let holidays: HolidayCalendar
    let life: LifeSpan?
}

struct TimeFlowProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TimeFlowEntry { TimeFlowEntry(date: .now, holidays: HolidayCalendar(), life: nil) }

    func snapshot(for configuration: TimeFlowIntent, in context: Context) async -> TimeFlowEntry {
        TimeFlowEntry(date: .now, holidays: await .load(at: .now), life: life(configuration))
    }

    func timeline(for configuration: TimeFlowIntent, in context: Context) async -> Timeline<TimeFlowEntry> {
        let now = Date(), holidays = await HolidayCalendar.load(at: now), life = life(configuration)
        // 每小时走一格，零点再单独刷新一次，让天数准时变
        var dates = (0..<24).map { now.addingTimeInterval(Double($0) * 3600) }
        dates.append(startOfTomorrow(now))
        return Timeline(entries: dates.sorted().map { TimeFlowEntry(date: $0, holidays: holidays, life: life) }, policy: .atEnd)
    }

    private func life(_ c: TimeFlowIntent) -> LifeSpan? {
        let saved = WidgetBridge.life()
        if let b = c.birth { return LifeSpan(birth: b, years: saved?.years ?? LifeSpan.defaultYears) }
        return saved
    }
}

struct TimeFlowWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetBridge.Kind.timeFlow, intent: TimeFlowIntent.self, provider: TimeFlowProvider()) { entry in
            FamilyReader { family in
                TimeFlowWidgetView(family: family, now: entry.date, holidays: entry.holidays, life: entry.life)
                    .modifier(Chrome(family: family, url: "helingcalc://tool/timeFlow"))
            }
        }
        .configurationDisplayName("时光流年")
        .description("今年走到哪了，离放假还有几天。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

private struct FamilyReader<Content: View>: View {
    @Environment(\.widgetFamily) private var family
    @ViewBuilder let content: (WidgetFamily) -> Content
    var body: some View { content(family) }
}

// MARK: - 本月支出

struct LedgerWidgetEntry: TimelineEntry {
    let date: Date
    let data: LedgerSummary?
}

struct LedgerProvider: TimelineProvider {
    private static let sample = LedgerSummary(month: "", day: "", expense: 3286.5, income: 12_000, today: 86.4, top: [
        .init(name: "餐饮", total: 1320.5), .init(name: "购物", total: 899), .init(name: "交通", total: 367),
    ])

    func placeholder(in context: Context) -> LedgerWidgetEntry { LedgerWidgetEntry(date: .now, data: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (LedgerWidgetEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LedgerWidgetEntry>) -> Void) {
        // 记账时 App 会主动刷新；这里只负责每天零点把「今天」归零、跨月清零
        let now = Date()
        completion(Timeline(entries: [now, startOfTomorrow(now), startOfTomorrow(now, plus: 1)].map(entry), policy: .atEnd))
    }

    private func entry(at date: Date) -> LedgerWidgetEntry {
        LedgerWidgetEntry(date: date, data: WidgetBridge.ledger()?.valid(at: date))
    }
}

struct LedgerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetBridge.Kind.ledger, provider: LedgerProvider()) { entry in
            FamilyReader { family in
                LedgerWidgetView(family: family, data: entry.data)
                    .modifier(Chrome(family: family, url: "helingcalc://tool/ledger"))
            }
        }
        .configurationDisplayName("本月支出")
        .description("记账小本的本月支出和今日支出，中号可以直接记一笔。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryRectangular])
    }
}

// MARK: - 倒数日

struct CountdownIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "倒数日"
    static let description = IntentDescription("不填就显示 App 里最近的倒数日")

    @Parameter(title: "名称（不填用 App 里的）") var name: String?
    @Parameter(title: "日期") var date: Date?
    @Parameter(title: "每年重复", default: true) var yearly: Bool
}

struct CountdownEntry: TimelineEntry {
    let date: Date
    let events: [CountdownEvent]
    let linked: Bool
}

struct CountdownProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry {
        CountdownEntry(date: .now, events: [CountdownEvent(name: "生日", date: .now.addingTimeInterval(12 * 86_400), yearly: true)], linked: true)
    }

    func snapshot(for configuration: CountdownIntent, in context: Context) async -> CountdownEntry {
        let e = entry(configuration, .now)
        return context.isPreview && e.events.isEmpty ? placeholder(in: context) : e
    }

    func timeline(for configuration: CountdownIntent, in context: Context) async -> Timeline<CountdownEntry> {
        let now = Date()
        let dates = [now] + (0..<6).map { startOfTomorrow(now, plus: $0) }
        return Timeline(entries: dates.map { entry(configuration, $0) }, policy: .atEnd)
    }

    private func entry(_ c: CountdownIntent, _ date: Date) -> CountdownEntry {
        var events = WidgetBridge.countdowns()
        if let d = c.date {
            events = [CountdownEvent(name: c.name ?? "倒数日", date: d, yearly: c.yearly)]
        }
        return CountdownEntry(date: date, events: events, linked: WidgetBridge.isLinked)
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetBridge.Kind.countdown, intent: CountdownIntent.self, provider: CountdownProvider()) { entry in
            FamilyReader { family in
                CountdownWidgetView(family: family, now: entry.date, events: entry.events, linked: entry.linked)
                    .modifier(Chrome(family: family, url: "helingcalc://tool/date"))
            }
        }
        .configurationDisplayName("倒数日")
        .description("生日、纪念日、考试还有几天。长按编辑可以直接填一个日期。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}
