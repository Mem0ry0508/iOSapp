import SwiftUI
import SwiftData
import Charts

enum StatsKind: String, CaseIterable, Identifiable {
    case expense = "支出"
    case income = "收入"
    case balance = "結餘"

    var id: String { rawValue }
}

enum StatsRange: String, CaseIterable, Identifiable {
    case month = "月"
    case halfYear = "半年"
    case year = "年"
    case custom = "自訂"

    var id: String { rawValue }
}

struct CategoryTotal: Identifiable {
    let category: CategoryInfo
    let total: Double
    var id: String { category.id }
}

struct BarTotal: Identifiable {
    let date: Date
    let total: Double
    var id: Date { date }
}

struct StatsView: View {
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @AppStorage("monthStartDay") private var startDay = 1
    @State private var kind: StatsKind = .expense
    @State private var range: StatsRange = .month
    @State private var offset = 0
    @State private var customStart = Calendar.current.date(byAdding: .day, value: -29, to: Date().startOfDay) ?? Date()
    @State private var customEnd = Date().startOfDay

    // MARK: 區間計算

    /// 目前要看的區間 [start, end)
    private var interval: (start: Date, end: Date) {
        let cal = Calendar.current
        switch range {
        case .month:
            let start = Period.shift(Period.current, months: offset)
            return (start, Period.end(of: start))
        case .halfYear:
            // 近 6 個月：以「目前月份」為最後一個月，每按一次移動一個月
            let last = Period.shift(Period.current, months: offset)
            return (Period.shift(last, months: -5), Period.end(of: last))
        case .year:
            let year = cal.component(.year, from: .now) + offset
            return (Period.start(year: year, month: 1), Period.start(year: year + 1, month: 1))
        case .custom:
            let start = min(customStart, customEnd).startOfDay
            let last = max(customStart, customEnd).startOfDay
            return (start, cal.date(byAdding: .day, value: 1, to: last) ?? last)
        }
    }

    /// 比較用的「上一段」區間（長度相同、緊接在前面）
    private var previousInterval: (start: Date, end: Date) {
        let cal = Calendar.current
        let span = interval
        switch range {
        case .month:
            return (Period.shift(span.start, months: -1), span.start)
        case .halfYear:
            return (Period.shift(span.start, months: -6), span.start)
        case .year:
            let year = cal.component(.year, from: .now) + offset - 1
            return (Period.start(year: year, month: 1), span.start)
        case .custom:
            let days = cal.dateComponents([.day], from: span.start, to: span.end).day ?? 1
            return (cal.date(byAdding: .day, value: -days, to: span.start) ?? span.start, span.start)
        }
    }

    /// 長條圖每根代表一天或一個月
    private var barUnit: Calendar.Component {
        switch range {
        case .month: return .day
        case .halfYear, .year: return .month
        case .custom:
            let span = interval
            let days = Calendar.current.dateComponents([.day], from: span.start, to: span.end).day ?? 0
            return days <= 62 ? .day : .month
        }
    }

    private var barTitle: String {
        barUnit == .day ? "每日" : "每月"
    }

    private func items(in span: (start: Date, end: Date)) -> [Expense] {
        expenses.filter { $0.date >= span.start && $0.date < span.end }
    }

    private func filterByKind(_ list: [Expense]) -> [Expense] {
        switch kind {
        case .expense: return list.filter { !$0.isIncome }
        case .income: return list.filter { $0.isIncome }
        case .balance: return list
        }
    }

    /// 這個區間內的全部紀錄（收入 + 支出）
    private var periodItems: [Expense] { items(in: interval) }

    /// 依「支出／收入／結餘」挑出要畫的紀錄
    private var kindItems: [Expense] { filterByKind(periodItems) }

    private var total: Double {
        kindItems.reduce(0) { $0 + $1.baseAmount }
    }

    private func totals(of list: [Expense]) -> [CategoryTotal] {
        Dictionary(grouping: list, by: { $0.category })
            .map { CategoryTotal(category: $0.key, total: $0.value.reduce(0) { $0 + $1.baseAmount }) }
            .sorted { $0.total > $1.total }
    }

    private var categoryTotals: [CategoryTotal] { totals(of: kindItems) }

    /// 上一段每個分類花了多少（用來顯示增減）
    private var previousTotals: [String: Double] {
        var result: [String: Double] = [:]
        for entry in totals(of: filterByKind(items(in: previousInterval))) {
            result[entry.id] = entry.total
        }
        return result
    }

    private var barTotals: [BarTotal] {
        let unit = barUnit
        return Dictionary(grouping: kindItems, by: { unit == .day ? $0.date.startOfDay : Period.start(containing: $0.date) })
            .map { entry in
                let value: Double
                if kind == .balance {
                    value = entry.value.incomeTotal - entry.value.expenseTotal
                } else {
                    value = entry.value.reduce(0) { $0 + $1.baseAmount }
                }
                return BarTotal(date: entry.key, total: value)
            }
            .sorted { $0.date < $1.date }
    }

    private var periodTitle: String {
        let span = interval
        switch range {
        case .month:
            return Period.label(span.start)
        case .halfYear:
            let last = Period.shift(span.end, months: -1)
            return Period.label(span.start) + " – " + Period.label(last)
        case .year:
            return span.start.formatted(.dateTime.year())
        case .custom:
            return span.start.formatted(.dateTime.month().day()) + " – "
                + (Calendar.current.date(byAdding: .day, value: -1, to: span.end) ?? span.end)
                    .formatted(.dateTime.month().day())
        }
    }

    private var comparisonName: String {
        switch range {
        case .month: return "上個月"
        case .halfYear: return "前半年"
        case .year: return "去年"
        case .custom: return "前一段"
        }
    }

    // MARK: 畫面

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("類型", selection: $kind) {
                        ForEach(StatsKind.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("範圍", selection: $range) {
                        ForEach(StatsRange.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: range) { _, _ in offset = 0 }

                    if range == .custom {
                        HStack {
                            DatePicker("開始", selection: $customStart, in: ...Date(), displayedComponents: .date)
                                .labelsHidden()
                            Text("至")
                                .foregroundStyle(.secondary)
                            DatePicker("結束", selection: $customEnd, in: ...Date(), displayedComponents: .date)
                                .labelsHidden()
                        }
                    } else {
                        HStack {
                            Button {
                                offset -= 1
                            } label: {
                                Image(systemName: "chevron.left")
                            }
                            Spacer()
                            Text(periodTitle)
                                .font(.headline)
                            Spacer()
                            Button {
                                offset += 1
                            } label: {
                                Image(systemName: "chevron.right")
                            }
                            .disabled(offset >= 0)
                        }
                        .padding(.horizontal, 4)
                    }

                    if kindItems.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "chart.pie")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("這段期間沒有\(kind == .income ? "收入" : (kind == .expense ? "支出" : ""))紀錄")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 60)
                    } else if kind == .balance {
                        balanceCard
                        barCard
                    } else {
                        donutCard
                        barCard
                        detailCard
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("統計")
        }
    }

    private var donutCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("分類佔比").font(.headline)

            ZStack {
                Chart(categoryTotals) { item in
                    SectorMark(angle: .value("金額", item.total),
                               innerRadius: .ratio(0.62),
                               angularInset: 1.5)
                        .foregroundStyle(item.category.color)
                        .cornerRadius(4)
                }
                .frame(height: 210)

                VStack(spacing: 2) {
                    Text(kind == .income ? "總收入" : "總支出")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(money(total))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var balanceCard: some View {
        let earned = periodItems.incomeTotal
        let spent = periodItems.expenseTotal
        let net = earned - spent

        return HStack {
            statItem("收入", earned, Color.blue)
            statItem("支出", spent, Theme.accent)
            statItem("結餘", net, net >= 0 ? Color.green : Color.red)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func statItem(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(money(value))
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    private var barCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(barTitle + (kind == .balance ? "結餘" : (kind == .income ? "收入" : "支出")))
                .font(.headline)

            if kind == .balance {
                Chart(barTotals) { item in
                    BarMark(x: .value("日期", item.date, unit: barUnit),
                            y: .value("金額", item.total))
                        .foregroundStyle(item.total >= 0 ? Color.green : Color.red)
                        .cornerRadius(3)
                }
                .frame(height: 170)
            } else {
                Chart(barTotals) { item in
                    BarMark(x: .value("日期", item.date, unit: barUnit),
                            y: .value("金額", item.total))
                        .foregroundStyle(kind == .income ? Color.blue.gradient : Theme.accent.gradient)
                        .cornerRadius(3)
                }
                .frame(height: 170)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    /// 各分類的金額與佔比，右邊顯示跟上一段比增減，點進去看該分類在這段期間的每一筆
    private var detailCard: some View {
        let previous = previousTotals

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(kind == .income ? "收入明細" : "支出明細")
                    .font(.headline)
                Spacer()
                Text("與" + comparisonName + "比較")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(categoryTotals) { item in
                NavigationLink {
                    RecordListView(title: item.category.title, filter: periodFilter(for: item.category))
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.category.icon)
                            .foregroundStyle(item.category.color)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.category.title)
                                .font(.subheadline)
                            Text(String(format: "%.1f%%", total > 0 ? item.total / total * 100 : 0))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(money(item.total))
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                            changeLabel(now: item.total, before: previous[item.id] ?? 0)
                        }

                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func changeLabel(now: Double, before: Double) -> some View {
        let delta = now - before
        if abs(delta) < 0.5 {
            Text("持平")
                .font(.caption2)
                .foregroundStyle(.secondary)
        } else {
            // 支出變多是壞事（紅），收入變多是好事（綠）
            let good = (kind == .income) == (delta > 0)
            Text((delta > 0 ? "↑ " : "↓ ") + money(abs(delta)))
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(good ? Color.green : Color.red)
        }
    }

    private func periodFilter(for category: CategoryInfo) -> (Expense) -> Bool {
        let span = interval
        return { $0.category == category && $0.date >= span.start && $0.date < span.end }
    }
}
