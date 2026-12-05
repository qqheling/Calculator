import SwiftUI

// MARK: - 法定节假日数据

/// 中国法定节假日与调休，数据来自开源项目 NateScarlet/holiday-cn（按国务院公告整理）
@MainActor
final class HolidayStore: ObservableObject {
    struct Day: Codable {
        let name: String
        let date: String      // yyyy-MM-dd
        let isOffDay: Bool
    }
    private struct YearFile: Codable { let days: [Day] }

    /// 日期 → (节日名, 是否放假)；不在表里的按周末/工作日处理
    @Published private(set) var days: [String: (String, Bool)] = [:]
    @Published private(set) var loadedYears: Set<Int> = []
    @Published private(set) var failedYears: Set<Int> = []

    private let cachePrefix = "holiday.cn."

    init() {
        let thisYear = Calendar(identifier: .gregorian).component(.year, from: Date())
        for y in (thisYear - 1)...(thisYear + 1) { loadCache(y) }
    }

    private func loadCache(_ year: Int) {
        guard let data = UserDefaults.standard.data(forKey: cachePrefix + "\(year)"),
              let file = try? JSONDecoder().decode(YearFile.self, from: data) else { return }
        apply(file, year: year)
    }

    private func apply(_ file: YearFile, year: Int) {
        for d in file.days { days[d.date] = (d.name, d.isOffDay) }
        loadedYears.insert(year)
    }

    func ensure(years: ClosedRange<Int>) async {
        for y in years where !loadedYears.contains(y) && !failedYears.contains(y) {
            // 国务院一般在前一年 11 月左右公布，再往后的年份没有数据
            let url = URL(string: "https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(y).json")!
            do {
                let (data, resp) = try await URLSession.shared.data(from: url)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let file = try JSONDecoder().decode(YearFile.self, from: data)
                UserDefaults.standard.set(data, forKey: cachePrefix + "\(y)")
                apply(file, year: y)
            } catch {
                failedYears.insert(y)
            }
        }
    }

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    func info(_ date: Date) -> (String, Bool)? { days[Self.keyFormatter.string(from: date)] }

    func isWorkday(_ date: Date, cal: Calendar) -> Bool {
        if let (_, off) = info(date) { return !off }        // 调休上班日 isOffDay = false
        let w = cal.component(.weekday, from: date)
        return w != 1 && w != 7
    }
}

// MARK: - 倒数日

struct CountdownEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var date: Date
    var yearly: Bool
}

// MARK: - 界面

struct DateCalcView: View {
    private enum Mode: String, CaseIterable { case interval = "日期间隔", offset = "日期推算", countdown = "倒数日" }

    @StateObject private var holidays = HolidayStore()
    @State private var mode: Mode = .interval
    @State private var start = Date()
    @State private var end = Date()
    @State private var days = ""
    @State private var forward = true
    @State private var workdaysOnly = false
    @AppStorage("countdown.events") private var eventsData = Data()
    @State private var editing: CountdownEvent?

    private let cal = Calendar(identifier: .gregorian)

    private var events: [CountdownEvent] {
        (try? JSONDecoder().decode([CountdownEvent].self, from: eventsData)) ?? []
    }

    private func saveEvents(_ list: [CountdownEvent]) {
        eventsData = (try? JSONEncoder().encode(list)) ?? Data()
    }

    var body: some View {
        Form {
            Picker("模式", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            switch mode {
            case .interval: intervalSection
            case .offset: offsetSection
            case .countdown: countdownSection
            }
        }
        .keyboardDoneButton()
        .environment(\.locale, Locale(identifier: "zh_CN"))
        .task(id: yearsNeeded) { await holidays.ensure(years: yearsNeeded) }
        .sheet(item: $editing) { event in
            CountdownEditor(event: event) { saved in
                var list = events
                if let i = list.firstIndex(where: { $0.id == saved.id }) { list[i] = saved } else { list.append(saved) }
                saveEvents(list)
            }
        }
    }

    private var yearsNeeded: ClosedRange<Int> {
        let a = cal.component(.year, from: min(start, end))
        let b = cal.component(.year, from: max(start, end))
        let now = cal.component(.year, from: Date())
        // 节假日数据只有已公布的年份，限制一下请求范围
        return max(min(a, now) , 2004)...min(max(b, now), now + 1)
    }

    // MARK: 日期间隔

    @ViewBuilder
    private var intervalSection: some View {
        Section {
            DatePicker("开始日期", selection: $start, displayedComponents: .date)
            dayInfo(start)
            DatePicker("结束日期", selection: $end, displayedComponents: .date)
            dayInfo(end)
        }
        let a = cal.startOfDay(for: min(start, end))
        let b = cal.startOfDay(for: max(start, end))
        let total = cal.dateComponents([.day], from: a, to: b).day ?? 0
        let ymd = cal.dateComponents([.year, .month, .day], from: a, to: b)
        let (work, offHolidays) = workdays(from: a, to: b)
        Section {
            ResultRow(title: "相差", value: "\(total) 天", emphasized: true)
            ResultRow(title: "约合", value: "\(ymd.year ?? 0) 年 \(ymd.month ?? 0) 个月 \(ymd.day ?? 0) 天")
            ResultRow(title: "周数", value: "\(total / 7) 周 \(total % 7) 天")
            ResultRow(title: "工作日", value: "\(work) 天")
            if offHolidays > 0 {
                ResultRow(title: "其中法定节假日（非周末）", value: "\(offHolidays) 天")
            }
        } header: {
            Text("结果")
        } footer: {
            Text("工作日按「开始日期当天算、结束日期当天不算」统计，已排除法定节假日、计入调休上班日。\(holidayNote)")
        }
    }

    // MARK: 日期推算

    @ViewBuilder
    private var offsetSection: some View {
        Section {
            DatePicker("起始日期", selection: $start, displayedComponents: .date)
            dayInfo(start)
            Picker("方向", selection: $forward) {
                Text("之后").tag(true)
                Text("之前").tag(false)
            }
            .pickerStyle(.segmented)
            NumberField(title: workdaysOnly ? "工作日数" : "天数", text: $days, unit: "天", keyboard: .numberPad)
            Toggle("只数工作日", isOn: $workdaysOnly)
        } footer: {
            if workdaysOnly { Text("跳过周末和法定节假日，计入调休上班日。\(holidayNote)") }
        }
        if let n = Int(days) {
            let target = workdaysOnly ? addWorkdays(n, to: start) : (cal.date(byAdding: .day, value: forward ? n : -n, to: start) ?? start)
            Section("结果") {
                ResultRow(title: "日期", value: target.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN"))),
                          emphasized: true)
                ResultRow(title: "星期", value: chineseWeekday(target))
                ResultRow(title: "农历", value: lunar(target))
                if let (name, off) = holidays.info(target) {
                    ResultRow(title: "当天", value: off ? "\(name)假期" : "\(name)调休上班")
                }
            }
        }
    }

    // MARK: 倒数日

    @ViewBuilder
    private var countdownSection: some View {
        let today = cal.startOfDay(for: Date())
        let list = events.map { ($0, nextDate(of: $0, from: today)) }.sorted { $0.1 < $1.1 }
        Section {
            if list.isEmpty {
                Text("添加生日、纪念日、考试等，随时看还有几天").foregroundStyle(.secondary)
            }
            ForEach(list, id: \.0.id) { e, date in
                let d = cal.dateComponents([.day], from: today, to: date).day ?? 0
                Button {
                    editing = e
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.name).foregroundStyle(.primary)
                            Text("\(date.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN")))) \(chineseWeekday(date))\(e.yearly ? " · 每年" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if d == 0 {
                            Text("就是今天").bold().foregroundStyle(Color.accentColor)
                        } else {
                            Text(d > 0 ? "还有" : "已过").font(.caption).foregroundStyle(.secondary)
                            Text("\(abs(d))").font(.title2.monospacedDigit().bold())
                                .foregroundStyle(d > 0 ? Color.accentColor : .secondary)
                            Text("天").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .onDelete { offsets in
                let ids = offsets.map { list[$0].0.id }
                saveEvents(events.filter { !ids.contains($0.id) })
            }
            Button {
                editing = CountdownEvent(name: "", date: Date(), yearly: true)
            } label: {
                Label("添加倒数日", systemImage: "plus")
            }
        } footer: {
            Text("勾选「每年重复」的（如生日）会自动算到下一次。左滑删除。")
        }
    }

    // MARK: 工具

    @ViewBuilder
    private func dayInfo(_ date: Date) -> some View {
        HStack {
            Text("\(chineseWeekday(date)) · 农历 \(lunar(date))")
            Spacer()
            if let (name, off) = holidays.info(date) {
                Text(off ? name : "\(name)调休")
                    .font(.caption.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background((off ? Color.red : Color.orange).opacity(0.15), in: Capsule())
                    .foregroundStyle(off ? .red : .orange)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private var holidayNote: String {
        holidays.failedYears.isEmpty ? "" : "（部分年份节假日数据获取失败，这些年份只排除周末）"
    }

    private static let lunarFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .chinese)
        f.locale = Locale(identifier: "zh_CN")
        f.dateStyle = .long
        return f
    }()

    private func lunar(_ d: Date) -> String { Self.lunarFormatter.string(from: d) }

    /// [a, b) 区间里的工作日数，以及落在工作日上的法定假日数
    private func workdays(from a: Date, to b: Date) -> (Int, Int) {
        var work = 0, holidaysOnWeekdays = 0
        var d = a
        var guardCount = 0
        while d < b && guardCount < 366 * 50 {
            if holidays.isWorkday(d, cal: cal) {
                work += 1
            } else if let (_, off) = holidays.info(d), off {
                let w = cal.component(.weekday, from: d)
                if w != 1 && w != 7 { holidaysOnWeekdays += 1 }
            }
            d = cal.date(byAdding: .day, value: 1, to: d)!
            guardCount += 1
        }
        return (work, holidaysOnWeekdays)
    }

    private func addWorkdays(_ n: Int, to date: Date) -> Date {
        var d = cal.startOfDay(for: date)
        var left = n
        let step = forward ? 1 : -1
        var guardCount = 0
        while left > 0 && guardCount < 366 * 50 {
            d = cal.date(byAdding: .day, value: step, to: d)!
            if holidays.isWorkday(d, cal: cal) { left -= 1 }
            guardCount += 1
        }
        return d
    }

    private func nextDate(of e: CountdownEvent, from today: Date) -> Date {
        let d = cal.startOfDay(for: e.date)
        guard e.yearly, d < today else { return d }
        var comps = cal.dateComponents([.month, .day], from: d)
        comps.year = cal.component(.year, from: today)
        var next = cal.date(from: comps) ?? d
        if next < today { comps.year! += 1; next = cal.date(from: comps) ?? d }
        return next
    }
}

private struct CountdownEditor: View {
    @State var event: CountdownEvent
    var onSave: (CountdownEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("名称，如：妈妈生日", text: $event.name)
                DatePicker("日期", selection: $event.date, displayedComponents: .date)
                Toggle("每年重复", isOn: $event.yearly)
            }
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .navigationTitle(event.name.isEmpty ? "新倒数日" : event.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { onSave(event); dismiss() }
                        .disabled(event.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
