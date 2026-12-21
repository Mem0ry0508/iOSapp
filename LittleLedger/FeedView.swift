import SwiftUI
import SwiftData

/// 同一天的所有紀錄
struct DayGroup: Identifiable {
    let day: Date
    let items: [Expense]

    var id: Date { day }
    var expense: Double { items.expenseTotal }
    var income: Double { items.incomeTotal }
}

struct FeedView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var showAdd = false
    @State private var showCalendar = false
    @State private var showPicker = false
    @State private var month = Period.current
    @AppStorage("monthStartDay") private var startDay = 1
    @State private var showAll = false

    /// 目前選到的月份（或全部）內的紀錄
    private var periodItems: [Expense] {
        if showAll { return expenses }
        let end = Period.end(of: month)
        return expenses.filter { $0.date >= month && $0.date < end }
    }

    private var groups: [DayGroup] {
        Dictionary(grouping: periodItems, by: { $0.date.startOfDay })
            .map { DayGroup(day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    private var headerTitle: String {
        if showAll && !showCalendar { return "全部" }
        return Period.label(month)
    }

    var body: some View {
        NavigationStack {
            Group {
                if showCalendar {
                    StatsCalendarView(expenses: expenses, month: $month)
                } else {
                    feedList
                }
            }
            .navigationTitle("記帳小本")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        MoreView()
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                    .accessibilityLabel("更多")
                }

                ToolbarItem(placement: .principal) {
                    Button {
                        showPicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(headerTitle)
                                .font(.headline)
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(.primary)
                    }
                    .accessibilityLabel("選擇月份")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink {
                        MessageCenterView()
                    } label: {
                        BellLabel()
                    }
                    .accessibilityLabel("訊息中心")

                    NavigationLink {
                        SearchView()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("搜尋")

                    Button {
                        showCalendar.toggle()
                    } label: {
                        Image(systemName: showCalendar ? "chart.pie" : "calendar")
                    }
                    .accessibilityLabel(showCalendar ? "切換為列表" : "切換為行事曆")
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(Theme.accent)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 20)
                .accessibilityLabel("新增一筆")
            }
            .onChange(of: startDay) { _, _ in
                month = Period.current
            }
            .sheet(isPresented: $showAdd) {
                AddExpenseView()
            }
            .sheet(isPresented: $showPicker) {
                MonthPickerSheet(month: $month, showAll: $showAll)
                    .presentationDetents([.height(340)])
            }
        }
    }

    private var feedList: some View {
        List {
            Section {
                // 左右滑動：第一頁收支與分類圓餅圖，第二頁預算
                TabView {
                    MonthDonutCard(items: periodItems, isAll: showAll)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 34)
                        .tag(0)

                    BudgetCard(items: periodItems, isAll: showAll)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 34)
                        .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .frame(height: 470)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            if periodItems.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "square.and.pencil")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("這段期間還沒有紀錄")
                            .font(.headline)
                        Text("點右下角的 + 記下一筆")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
            }

            // 一天一個大框框：第一列是日期與當天收支，其餘是當天每筆紀錄（可左滑刪除）
            ForEach(groups) { group in
                Section {
                    DayHeaderRow(day: group.day, expense: group.expense, income: group.income)

                    ForEach(group.items) { expense in
                        ExpenseRow(expense: expense)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    delete(expense)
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

    private func delete(_ expense: Expense) {
        withAnimation {
            context.delete(expense)
            try? context.save()
        }
    }
}

/// 一天的框框最上面那一列：日期 + 當天支出／收入
struct DayHeaderRow: View {
    let day: Date
    let expense: Double
    let income: Double

    private var title: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "yyyy/MM/dd EEEE"
        let base = formatter.string(from: day)

        let cal = Calendar.current
        if cal.isDateInToday(day) { return "今天 " + base }
        if cal.isDateInYesterday(day) { return "昨天 " + base }
        return base
    }

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.bold))
            Spacer()
            HStack(spacing: 10) {
                if income > 0 {
                    Text("+" + money(income))
                        .foregroundStyle(Color.green)
                }
                if expense > 0 {
                    Text("-" + money(expense))
                        .foregroundStyle(Theme.accent)
                }
            }
            .font(.subheadline.weight(.bold))
            .monospacedDigit()
        }
    }
}

/// 選月份：上面切年份，下面 12 個月，右上角「全部」
struct MonthPickerSheet: View {
    @Binding var month: Date
    @Binding var showAll: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int

    init(month: Binding<Date>, showAll: Binding<Bool>) {
        _month = month
        _showAll = showAll
        _year = State(initialValue: Calendar.current.component(.year, from: month.wrappedValue))
    }

    private let cal = Calendar.current
    private var currentYear: Int { cal.component(.year, from: .now) }

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Button {
                    year -= 1
                } label: {
                    Image(systemName: "chevron.left")
                }

                Text("\(year)年")
                    .font(.headline)
                    .frame(minWidth: 80)

                Button {
                    year += 1
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(year >= currentYear)

                Spacer()

                Button {
                    showAll = true
                    dismiss()
                } label: {
                    Text("全部")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(showAll ? Theme.accent : Color(.systemGray5))
                        .foregroundStyle(showAll ? Color.white : Color.primary)
                        .clipShape(Capsule())
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(1...12, id: \.self) { m in
                    monthButton(m)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private func monthButton(_ m: Int) -> some View {
        let date = Period.start(year: year, month: m)
        let isFuture = date > Date()
        let isSelected = !showAll && abs(date.timeIntervalSince(month)) < 1

        return Button {
            month = date
            showAll = false
            dismiss()
        } label: {
            Text("\(m)月")
                .font(.body.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(isSelected ? Theme.accent : Color(.systemGray6))
                .foregroundStyle(isSelected ? Color.white : (isFuture ? Color(.systemGray3) : Color.primary))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
    }
}
