import SwiftUI
import SwiftData

struct DayGroup: Identifiable {
    let day: Date
    let items: [Expense]
    var id: Date { day }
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
            ScrollView {
                LazyVStack(spacing: 12, pinnedViews: []) {
                    HStack(spacing: 10) {
                        SummaryTile(title: "本週花費", value: money(weekTotal))
                        SummaryTile(title: "本月花費", value: money(monthTotal))
                    }

                    if expenses.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "square.and.pencil")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("還沒有任何貼文")
                                .font(.headline)
                            Text("點右下角的 + 發第一則消費貼文")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 60)
                    }

                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(title(for: group.day))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.top, 6)

                            ForEach(group.items) { expense in
                                ExpenseCard(expense: expense)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            context.delete(expense)
                                        } label: {
                                            Label("刪除這則貼文", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(Color(.systemGroupedBackground))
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

    private func title(for day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "今天" }
        if cal.isDateInYesterday(day) { return "昨天" }
        return day.formatted(.dateTime.month().day().weekday(.abbreviated))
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
