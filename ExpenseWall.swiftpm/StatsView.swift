import SwiftUI
import SwiftData
import Charts

enum StatsRange: String, CaseIterable, Identifiable {
    case week = "本週"
    case month = "本月"

    var id: String { rawValue }

    var component: Calendar.Component {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        }
    }
}

struct CategoryTotal: Identifiable {
    let category: ExpenseCategory
    let total: Double
    var id: String { category.rawValue }
}

struct DayTotal: Identifiable {
    let day: Date
    let total: Double
    var id: Date { day }
}

struct MoodAverage: Identifiable {
    let mood: Mood
    let average: Double
    let count: Int
    var id: String { mood.rawValue }
}

struct StatsView: View {
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var range: StatsRange = .week
    @State private var offset = 0

    // MARK: 計算

    private var referenceDate: Date {
        Calendar.current.date(byAdding: range.component, value: offset, to: .now) ?? .now
    }

    private var filtered: [Expense] {
        expenses.filter {
            Calendar.current.isDate($0.date, equalTo: referenceDate, toGranularity: range.component)
        }
    }

    private var total: Double {
        filtered.reduce(0) { $0 + $1.amount }
    }

    private var categoryTotals: [CategoryTotal] {
        Dictionary(grouping: filtered, by: { $0.category })
            .map { CategoryTotal(category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    private var dayTotals: [DayTotal] {
        Dictionary(grouping: filtered, by: { $0.date.startOfDay })
            .map { DayTotal(day: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.day < $1.day }
    }

    private var moodAverages: [MoodAverage] {
        Dictionary(grouping: filtered, by: { $0.mood })
            .map { entry in
                let sum = entry.value.reduce(0) { $0 + $1.amount }
                return MoodAverage(mood: entry.key, average: sum / Double(entry.value.count), count: entry.value.count)
            }
            .sorted { $0.average > $1.average }
    }

    private var periodTitle: String {
        let date = referenceDate
        switch range {
        case .week:
            if let interval = Calendar.current.dateInterval(of: .weekOfYear, for: date) {
                let end = Calendar.current.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
                return interval.start.formatted(.dateTime.month().day()) + " – " + end.formatted(.dateTime.month().day())
            }
            return "本週"
        case .month:
            return date.formatted(.dateTime.year().month())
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
                        moodCard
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
            Text("每日花費").font(.headline)

            Chart(dayTotals) { item in
                BarMark(x: .value("日期", item.day, unit: .day),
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

    private var moodCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("心情 × 花費").font(.headline)

            if let top = moodAverages.first {
                Text("「\(top.mood.label)」的時候花最多，平均每筆 \(money(top.average))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(moodAverages) { item in
                HStack {
                    Text(item.mood.emoji).font(.title3)
                    Text(item.mood.label).font(.subheadline)
                    Text("\(item.count) 筆")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("平均 \(money(item.average))")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
