import SwiftUI
import SwiftData

/// 統計頁的「行事曆」模式：月曆 + 有記帳的日子標點 + 點日期看當天明細
struct StatsCalendarView: View {
    @Environment(\.modelContext) private var context
    let expenses: [Expense]

    @State private var monthOffset = 0
    @State private var selected = Date().startOfDay

    private let accent = Color.orange
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    // MARK: 計算

    private var monthStart: Date {
        let cal = Calendar.current
        let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: .now)) ?? .now
        return cal.date(byAdding: .month, value: monthOffset, to: thisMonth) ?? thisMonth
    }

    /// 該月第一天前面要補幾格空白（週一開頭）
    private var leadingBlanks: Int {
        let weekday = Calendar.current.component(.weekday, from: monthStart)
        return (weekday + 5) % 7
    }

    private var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: monthStart)?.count ?? 30
    }

    private var monthExpenses: [Expense] {
        expenses.filter { Calendar.current.isDate($0.date, equalTo: monthStart, toGranularity: .month) }
    }

    private var daysWithExpense: Set<Date> {
        Set(monthExpenses.map { $0.date.startOfDay })
    }

    private var dayExpenses: [Expense] {
        expenses
            .filter { Calendar.current.isDate($0.date, inSameDayAs: selected) }
            .sorted { $0.date > $1.date }
    }

    private var dayTotal: Double { dayExpenses.reduce(0) { $0 + $1.amount } }
    private var monthTotal: Double { monthExpenses.reduce(0) { $0 + $1.amount } }

    // MARK: 畫面

    var body: some View {
        List {
            Section {
                calendarCard
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 0, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                summaryCard
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 0, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            // 當天明細：可左滑刪除
            Section {
                if dayExpenses.isEmpty {
                    Text("這一天沒有記帳")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else {
                    ForEach(dayExpenses) { item in
                        ExpenseRow(expense: item)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    delete(item)
                                } label: {
                                    Label("刪除", systemImage: "trash")
                                }
                            }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, 90, for: .scrollContent)
    }

    private var calendarCard: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    changeMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                }

                Spacer()

                Text(monthStart.formatted(.dateTime.year().month(.wide)))
                    .font(.headline)

                Spacer()

                Button {
                    changeMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(monthOffset >= 0)
                .opacity(monthOffset >= 0 ? 0.25 : 1)
            }

            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { w in
                    Text(w)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(0..<(leadingBlanks + daysInMonth), id: \.self) { index in
                    if index < leadingBlanks {
                        Color.clear.frame(height: 44)
                    } else {
                        dayCell(day: index - leadingBlanks + 1)
                    }
                }
            }

            if monthOffset != 0 || !Calendar.current.isDateInToday(selected) {
                Button("回到今日") {
                    monthOffset = 0
                    selected = Date().startOfDay
                }
                .font(.footnote)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func dayCell(day: Int) -> some View {
        let cal = Calendar.current
        let date = (cal.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart).startOfDay
        let isSelected = cal.isDate(date, inSameDayAs: selected)
        let isToday = cal.isDateInToday(date)
        let hasExpense = daysWithExpense.contains(date)
        let isFuture = date > Date().startOfDay

        return Button {
            selected = date
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if isSelected {
                        Circle().fill(accent)
                    } else if isToday {
                        Circle().stroke(accent, lineWidth: 1.5)
                    }
                    Text("\(day)")
                        .font(.system(size: 16, weight: (isSelected || isToday) ? .semibold : .regular))
                        .foregroundStyle(isSelected ? Color.white : (isFuture ? Color(.systemGray4) : Color.primary))
                }
                .frame(width: 34, height: 34)

                Circle()
                    .fill(hasExpense ? accent : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var summaryCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(selected.formatted(.dateTime.month().day().weekday(.wide)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("當日 " + money(dayTotal))
                    .font(.headline)
                    .monospacedDigit()
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("本月累計")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(money(monthTotal))
                    .font(.headline)
                    .monospacedDigit()
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func delete(_ expense: Expense) {
        withAnimation {
            context.delete(expense)
            try? context.save()
        }
    }

    private func changeMonth(_ delta: Int) {
        monthOffset += delta
        selected = monthOffset == 0 ? Date().startOfDay : monthStart.startOfDay
    }
}
