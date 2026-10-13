import SwiftUI
import SwiftData

/// 同一天的所有消費
struct DayGroup: Identifiable {
    let day: Date
    let items: [Expense]

    var id: Date { day }
    var total: Double { items.reduce(0) { $0 + $1.amount } }
}

struct FeedView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var showAdd = false

    private var groups: [DayGroup] {
        Dictionary(grouping: expenses, by: { $0.date.startOfDay })
            .map { DayGroup(day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    private var weekTotal: Double {
        expenses
            .filter { Calendar.current.isDate($0.date, equalTo: .now, toGranularity: .weekOfYear) }
            .reduce(0) { $0 + $1.amount }
    }

    private var monthTotal: Double {
        expenses
            .filter { Calendar.current.isDate($0.date, equalTo: .now, toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        SummaryTile(title: "本週花費", value: money(weekTotal))
                        SummaryTile(title: "本月花費", value: money(monthTotal))
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                // 一天一個大框框：第一列是日期與當天總額，其餘是當天每筆消費（可左滑刪除）
                ForEach(groups) { group in
                    Section {
                        DayHeaderRow(day: group.day, total: group.total)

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
            .overlay {
                if expenses.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "square.and.pencil")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("還沒有任何紀錄")
                            .font(.headline)
                        Text("點右下角的 + 記下第一筆")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 120)
                }
            }
            .navigationTitle("記帳小本")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            SampleData.insert(into: context)
                        } label: {
                            Label("載入範例資料", systemImage: "tray.and.arrow.down")
                        }
                        Button(role: .destructive) {
                            try? context.delete(model: Expense.self)
                        } label: {
                            Label("清空全部", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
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
                        .background(Color.orange)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 20)
                .accessibilityLabel("新增一筆")
            }
            .sheet(isPresented: $showAdd) {
                AddExpenseView()
            }
        }
    }

    private func delete(_ expense: Expense) {
        withAnimation {
            context.delete(expense)
            try? context.save()
        }
    }
}

/// 一天的框框最上面那一列：日期 + 當天總額
struct DayHeaderRow: View {
    let day: Date
    let total: Double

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
            Text(money(total))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.orange)
        }
    }
}

struct SummaryTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
