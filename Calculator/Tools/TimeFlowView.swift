import SwiftUI

/// 时光流年：今天、本周、本月、今年走到哪了，下次放假还有多久，以及自己的时光
struct TimeFlowView: View {
    static let birthKey = "birthday.date"          // 和「年龄生日」共用
    static let yearsKey = "timeflow.years"

    @StateObject private var holidays = HolidayStore()
    @AppStorage(birthKey) private var birth = 0.0
    @AppStorage(yearsKey) private var years = LifeSpan.defaultYears

    static func syncWidget() {
        let d = UserDefaults.standard
        guard d.object(forKey: birthKey) != nil else { return }
        let years = d.object(forKey: yearsKey) as? Int ?? LifeSpan.defaultYears
        WidgetBridge.saveLife(LifeSpan(birth: Date(timeIntervalSince1970: d.double(forKey: birthKey)), years: years))
    }

    private var life: LifeSpan? {
        // 0 表示还没填过（1970-01-01 零点整的概率可以忽略）
        birth == 0 ? nil : LifeSpan(birth: Date(timeIntervalSince1970: birth), years: years)
    }

    var body: some View {
        let calendar = HolidayCalendar(days: holidays.days)
        let thisYear = TimeFlow.calendar.component(.year, from: Date())

        Form {
            Section("此刻") {
                ForEach(TimeFlow.Span.allCases) { span in
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        FlowBar(title: span.rawValue, fraction: TimeFlow.fraction(span, at: t.date),
                                digits: span == .day || span == .week ? 2 : 4)
                    }
                }
            }

            Section {
                ResultRow(title: "下次休息", value: calendar.restText)
                if let h = calendar.holiday(at: Date()) {
                    if h.daysAway == 0 {
                        ResultRow(title: "\(h.name)假期中", value: h.length == 1 ? "最后一天" : "还剩 \(h.length) 天", emphasized: true)
                    } else {
                        ResultRow(title: "离\(h.name)放假", value: "\(h.daysAway) 天", emphasized: true)
                        ResultRow(title: "这次放", value: "\(h.length) 天")
                    }
                } else if !holidays.failedYears.isEmpty {
                    Text("放假安排获取失败，联网后重新打开试试").foregroundStyle(.secondary)
                }
            } header: {
                Text("盼头")
            } footer: {
                Text("已计入法定节假日和调休。次年的放假安排一般在 11 月公布。")
            }

            Section {
                DatePicker("生日", selection: Binding(
                    get: { life?.birth ?? BirthMath.gregorian.date(from: DateComponents(year: 1995, month: 1, day: 1))! },
                    set: { birth = $0.timeIntervalSince1970; Self.syncWidget() }),
                    in: ...Date(), displayedComponents: .date)
                if let life {
                    Stepper(value: $years, in: 50...120) {
                        HStack {
                            Text("按多少岁计")
                            Spacer()
                            Text("\(years) 岁").monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: years) { _ in Self.syncWidget() }
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        FlowBar(title: "走过", fraction: life.fraction(at: t.date), digits: 6)
                    }
                    ResultRow(title: "已经度过", value: "\(Fmt.num(Double(TimeFlow.days(from: life.birth, to: Date())), 0)) 天")
                    ResultRow(title: "前面还有", value: "约 \(Fmt.num(Double(life.weekendsLeft(at: Date())), 0)) 个周末")
                }
            } header: {
                Text("我的时光")
            } footer: {
                Text(life == nil ? "选好生日后显示。生日只保存在本机。" : "每个周末都值得好好过。桌面可以添加「时光流年」小组件。")
            }
        }
        .environment(\.locale, Locale(identifier: "zh_CN"))
        .task { await holidays.ensure(years: thisYear...(thisYear + 1)) }
    }
}

private struct FlowBar: View {
    let title: String
    let fraction: Double
    let digits: Int

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(title)
                Spacer()
                Text(TimeFlow.percent(fraction, digits: digits)).font(.title3.weight(.semibold)).monospacedDigit()
            }
            ProgressView(value: fraction)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)过了 \(TimeFlow.percent(fraction))")
    }
}
