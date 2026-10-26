import SwiftUI
import SwiftData

/// 行事曆模式：月曆 + 有紀錄的日子標點 + 點日期看當天收支與明細（可左滑刪除）
struct StatsCalendarView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("weekStartsMonday") private var mondayFirst = true

    let expenses: [Expense]
    @Binding var month: Date
    @State private var selected = Date().startOfDay

    private let accent = Color.orange

    // MARK: 計算

    private var weekdays: [String] {
        mondayFirst ? ["一", "二", "三", "四", "五", "六", "日"] : ["日", "一", "二", "三", "四", "五", "六"]
    }

    /// 該月第一天前面要補幾格空白
    private var leadingBlanks: Int {
        let weekday = Calendar.current.component(.weekday, from: month)
        return (weekday - (mondayFirst ? 2 : 1) + 7) % 7
    }

    private var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: month)?.count ?? 30
    }

    private var daysWithRecord: Set<Date> {
        Set(expenses
            .filter { Calendar.current.isDate($0.date, equalTo: month, toGranularity: .month) }
            .map { $0.date.startOfDay })
    }

    private var dayItems: [Expense] {
        expenses
            .filter { Calendar.current.isDate($0.date, inSameDayAs: selected) }
            .sorted { $0.date > $1.date }
    }

    private var isCurrentMonth: Bool {
        Calendar.current.isDate(month, equalTo: .now, toGranularity: .month)
    }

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
                if dayItems.isEmpty {
                    Text("這一天沒有記帳")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else {
                    ForEach(dayItems) { item in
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
        .onChange(of: month) { _, newMonth in
            // 換月份後，選到今天（如果在這個月）或該月 1 號
            if Calendar.current.isDate(newMonth, equalTo: .now, toGranularity: .month) {
                selected = Date().startOfDay
            } else {
                selected = newMonth.startOfMonth
            }
        }
        .onAppear {
            // 從別的月份切進來時，讓選到的日子落在目前月份內
            if !Calendar.current.isDate(selected, equalTo: month, toGranularity: .month) {
                selected = isCurrentMonth ? Date().startOfDay : month.startOfMonth
            }
        }
    }

    private var calendarCard: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    changeMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.borderless)

                Spacer()

                Text(month.formatted(.dateTime.year().month(.wide)))
                    .font(.headline)

                Spacer()

                Button {
                    changeMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.borderless)
                .disabled(isCurrentMonth)
                .opacity(isCurrentMonth ? 0.25 : 1)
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

            if !isCurrentMonth || !Calendar.current.isDateInToday(selected) {
                Button("回到今日") {
                    month = Date().startOfMonth
                    selected = Date().startOfDay
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.borderless)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func dayCell(day: Int) -> some View {
        let cal = Calendar.current
        let date = (cal.date(byAdding: .day, value: day - 1, to: month.startOfMonth) ?? month).startOfDay
        let isSelected = cal.isDate(date, inSameDayAs: selected)
        let isToday = cal.isDateInToday(date)
        let hasRecord = daysWithRecord.contains(date)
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
                    .fill(hasRecord ? accent : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 選到那天的 支出／收入／結餘
    private var summaryCard: some View {
        let spent = dayItems.expenseTotal
        let earned = dayItems.incomeTotal

        return VStack(spacing: 8) {
            Text(selected.formatted(.dateTime.month().day().weekday(.wide)))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                summaryItem("支出", spent, Color.orange)
                summaryItem("收入", earned, Color.blue)
                summaryItem("結餘", earned - spent, (earned - spent) >= 0 ? Color.green : Color.red)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func summaryItem(_ title: String, _ value: Double, _ color: Color) -> some View {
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

    private func changeMonth(_ delta: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: delta, to: month.startOfMonth) {
            month = next.startOfMonth
        }
    }

    private func delete(_ expense: Expense) {
        withAnimation {
            context.delete(expense)
            try? context.save()
        }
    }
}
