#if DEBUG
import SwiftUI
import WidgetKit

/// 调试版专用：按真实尺寸摆出各小组件，供截图检查（helingcalc://widgets）
@available(iOS 17, *)
struct WidgetGallery: View {
    @State private var holidays = HolidayCalendar()
    private let now = Date()

    private var events: [CountdownEvent] {
        [("妈妈生日", 12), ("结婚纪念日", 45), ("高考", 161), ("小明毕业典礼", 178), ("旅行", 3)].map {
            CountdownEvent(name: $0.0, date: now.addingTimeInterval(Double($0.1) * 86_400), yearly: false)
        }
    }
    private var ledger: LedgerSummary {
        LedgerSummary(month: "", day: "", expense: 3286.5, income: 12000, today: 86.4,
                      top: [.init(name: "餐饮", total: 1320.5), .init(name: "购物", total: 899), .init(name: "交通", total: 367)])
    }
    private var life: LifeSpan { LifeSpan(birth: now.addingTimeInterval(-32 * 365.25 * 86_400), years: 80) }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                small { TimeFlowWidgetView(family: .systemSmall, now: now, holidays: holidays, life: life) }
                small { LedgerWidgetView(family: .systemSmall, data: ledger) }
            }
            HStack(spacing: 12) {
                small { CountdownWidgetView(family: .systemSmall, now: now, events: events) }
                small { LedgerWidgetView(family: .systemSmall, data: nil) }
            }
            medium { TimeFlowWidgetView(family: .systemMedium, now: now, holidays: holidays, life: life) }
            medium { LedgerWidgetView(family: .systemMedium, data: ledger) }
            HStack(spacing: 12) {
                accessory { TimeFlowWidgetView(family: .accessoryRectangular, now: now, holidays: holidays, life: nil) }
                accessory { CountdownWidgetView(family: .accessoryRectangular, now: now, events: events) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .task { holidays = await HolidayCalendar.load(at: now) }
    }

    private func small<V: View>(@ViewBuilder _ v: () -> V) -> some View { card(158, 158, v()) }
    private func medium<V: View>(@ViewBuilder _ v: () -> V) -> some View { card(338, 158, v()) }
    private func card<V: View>(_ w: CGFloat, _ h: CGFloat, _ v: V) -> some View {
        v.padding(16).frame(width: w, height: h).background(Brand.gradient, in: RoundedRectangle(cornerRadius: 24))
    }
    private func accessory<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        v().foregroundStyle(.white).frame(width: 160, height: 72)
    }
}
#endif
