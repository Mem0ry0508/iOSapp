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

    var id: String { rawValue }

    /// 長條圖每根代表一天（月）或一個月（半年、年）
    var barUnit: Calendar.Component {
        self == .month ? .day : .month
    }

    var barTitle: String {
        self == .month ? "每日" : "每月"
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

struct StatsView: View {
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var kind: StatsKind = .expense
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

    /// 這個區間內的全部紀錄（收入 + 支出）
    private var periodItems: [Expense] {
        let span = interval
        return expenses.filter { $0.date >= span.start && $0.date < span.end }
    }

    /// 依「支出／收入／結餘」挑出要畫的紀錄
    private var kindItems: [Expense] {
        switch kind {
        case .expense: return periodItems.filter { !$0.isIncome }
        case .income: return periodItems.filter { $0.isIncome }
        case .balance: return periodItems
        }
    }

    private var total: Double {
        kindItems.reduce(0) { $0 + $1.amount }
    }

    private var categoryTotals: [CategoryTotal] {
        Dictionary(grouping: kindItems, by: { $0.category })
            .map { CategoryTotal(category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    private var barTotals: [BarTotal] {
        Dictionary(grouping: kindItems, by: { range == .month ? $0.date.startOfDay : $0.date.startOfMonth })
            .map { entry in
                let value: Double
                if kind == .balance {
                    value = entry.value.incomeTotal - entry.value.expenseTotal
                } else {
                    value = entry.value.reduce(0) { $0 + $1.amount }
                }
                return BarTotal(date: entry.key, total: value)
            }
            .sorted { $0.date < $1.date }
    }

    private var periodTitle: String {
        let cal = Calendar.current
        let span = interval
        switch range {
        case .month:
            return span.start.formatted(.dateTime.year().month())
        case .halfYear:
            let last = cal.date(byAdding: .month, value: -1, to: span.end) ?? span.end
            return span.start.formatted(.dateTime.year().month()) + " – " + last.formatted(.dateTime.year().month())
        case .year:
            return span.start.formatted(.dateTime.year())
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
            statItem("支出", spent, Color.orange)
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
            Text(range.barTitle + (kind == .balance ? "結餘" : (kind == .income ? "收入" : "支出")))
                .font(.headline)

            if kind == .balance {
                Chart(barTotals) { item in
                    BarMark(x: .value("日期", item.date, unit: range.barUnit),
                            y: .value("金額", item.total))
                        .foregroundStyle(item.total >= 0 ? Color.green : Color.red)
                        .cornerRadius(3)
                }
                .frame(height: 170)
            } else {
                Chart(barTotals) { item in
                    BarMark(x: .value("日期", item.date, unit: range.barUnit),
                            y: .value("金額", item.total))
                        .foregroundStyle(kind == .income ? Color.blue.gradient : Color.orange.gradient)
                        .cornerRadius(3)
                }
                .frame(height: 170)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    /// 各分類的金額與佔比，點進去看該分類在這段期間的每一筆
    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(kind == .income ? "收入明細" : "支出明細")
                .font(.headline)

            ForEach(categoryTotals) { item in
                NavigationLink {
                    RecordListView(title: item.category.title, filter: periodFilter(for: item.category))
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.category.icon)
                            .foregroundStyle(item.category.color)
                            .frame(width: 24)
                        Text(item.category.title)
                            .font(.subheadline)
                        Spacer()
                        Text(String(format: "%.1f%%", total > 0 ? item.total / total * 100 : 0))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(money(item.total))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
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

    private func periodFilter(for category: ExpenseCategory) -> (Expense) -> Bool {
        let span = interval
        return { $0.category == category && $0.date >= span.start && $0.date < span.end }
    }
}
