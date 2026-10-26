import SwiftUI
import SwiftData

/// 依日期分組的紀錄清單（可左滑刪除），給分類頁、搜尋結果共用
struct RecordList: View {
    @Environment(\.modelContext) private var context
    let items: [Expense]

    private var groups: [DayGroup] {
        Dictionary(grouping: items, by: { $0.date.startOfDay })
            .map { DayGroup(day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        List {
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
    }

    private func delete(_ expense: Expense) {
        withAnimation {
            context.delete(expense)
            try? context.save()
        }
    }
}

/// 單一分類（或任何條件）的紀錄頁
struct RecordListView: View {
    let title: String
    let filter: (Expense) -> Bool

    @Query(sort: \Expense.date, order: .reverse) private var all: [Expense]

    var body: some View {
        let items = all.filter(filter)
        Group {
            if items.isEmpty {
                ContentUnavailableView("沒有紀錄", systemImage: "tray")
            } else {
                RecordList(items: items)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
