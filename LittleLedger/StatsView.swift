import SwiftUI
import SwiftData
import Charts

enum StatsRange: String, CaseIterable, Identifiable {
    case month = "月"
    case halfYear = "半年"
    case year = "年"

    var id: String { rawValue }

    /// 長條圖每根代表一天（月）或一個月（半年、年）
    var barUnit: Calendar.Component {
        self == .month ? .day : .month
    }

    var barTitle: String {
        self == .month ? "每日花費" : "每月花費"
    }
}

struct CategoryTotal: Identifiable {
    let category: ExpenseCategory
    let total: Double
    var id: String { category.rawValue }
}

struct BarTotal: Identifiable {
    let date: Date
    let total: Double
    var id: Date { date }
}

extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? self
    }
}

struct StatsView: View {
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var range: StatsRange = .month
    @State private var offset = 0

    // MARK: 計算

    /// 目前要看的區間 [start, end)
    private var interval: (start: Date, end: Date) {
        let cal = Calendar.current
        switch range {
        case .month:
            let start = (cal.date(byAdding: .month, value: offset, to: .now) ?? .now).startOfMonth
            return (start, cal.date(byAdding: .month, value: 1, to: start) ?? start)
        case .halfYear:
            // 近 6 個月：以「目前月份」為最後一個月，每按一次移動一個月
            let last = (cal.date(byAdding: .month, value: offset, to: .now) ?? .now).startOfMonth
            let end = cal.date(byAdding: .month, value: 1, to: last) ?? last
            return (cal.date(byAdding: .month, value: -6, to: end) ?? last, end)
        case .year:
            let shifted = cal.date(byAdding: .year, value: offset, to: .now) ?? .now
            let start = cal.date(from: cal.dateComponents([.year], from: shifted)) ?? shifted
            return (start, cal.date(byAdding: .year, value: 1, to: start) ?? start)
        }
    }

    private var filtered: [Expense] {
        let range = interval
        return expenses.filter { $0.date >= range.start && $0.date < range.end }
    }

    private var total: Double {
        filtered.reduce(0) { $0 + $1.amount }
    }

    private var categoryTotals: [CategoryTotal] {
        Dictionary(grouping: filtered, by: { $0.category })
            .map { CategoryTotal(category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    private var barTotals: [BarTotal] {
        Dictionary(grouping: filtered, by: { range == .month ? $0.date.startOfDay : $0.date.startOfMonth })
            .map { BarTotal(date: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.date < $1.date }
    }

    private var periodTitle: String {
        let cal = Calendar.current
        let range = interval
        switch self.range {
        case .month:
            return range.start.formatted(.dateTime.year().month())
        case .halfYear:
            let last = cal.date(byAdding: .month, value: -1, to: range.end) ?? range.end
            return range.start.formatted(.dateTime.year().month()) + " – " + last.formatted(.dateTime.year().month())
        case .year:
            return range.start.formatted(.dateTime.year())
        }
    }

    // MARK: 畫面

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("範圍", selection: $range) {
                        ForEach(StatsRange.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: range) { _, _ in offset = 0 }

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

                    if filtered.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "chart.pie")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("這段期間沒有消費紀錄")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 60)
                    } else {
                        donutCard
                        barCard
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
                    Text("總支出")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(money(total))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                }
            }

            VStack(spacing: 8) {
                ForEach(categoryTotals) { item in
                    HStack {
                        Image(systemName: item.category.icon)
                            .foregroundStyle(item.category.color)
                            .frame(width: 22)
                        Text(item.category.title)
                            .font(.subheadline)
                        Spacer()
                        Text(String(format: "%.0f%%", total > 0 ? item.total / total * 100 : 0))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(money(item.total))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var barCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(range.barTitle).font(.headline)

            Chart(barTotals) { item in
                BarMark(x: .value("日期", item.date, unit: range.barUnit),
                        y: .value("金額", item.total))
                    .foregroundStyle(Color.orange.gradient)
                    .cornerRadius(3)
            }
            .frame(height: 170)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
