import SwiftUI
import SwiftData

/// 篩選條件：分類、時間範圍、金額範圍
struct SearchFilter {
    var categories: Set<CategoryInfo> = []
    var useStart = false
    var start = Date()
    var useEnd = false
    var end = Date()
    var minAmount = ""
    var maxAmount = ""

    var isActive: Bool {
        !categories.isEmpty || useStart || useEnd || !minAmount.isEmpty || !maxAmount.isEmpty
    }

    func matches(_ item: Expense) -> Bool {
        if !categories.isEmpty && !categories.contains(item.category) { return false }
        if useStart && item.date < start.startOfDay { return false }
        if useEnd,
           let endExclusive = Calendar.current.date(byAdding: .day, value: 1, to: end.startOfDay),
           item.date >= endExclusive {
            return false
        }
        if let low = Double(minAmount), item.baseAmount < low { return false }
        if let high = Double(maxAmount), item.baseAmount > high { return false }
        return true
    }
}

struct SearchView: View {
    @Query(sort: \Expense.date, order: .reverse) private var all: [Expense]
    @State private var query = ""
    @State private var filter = SearchFilter()
    @State private var showFilter = false

    private var keyword: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var results: [Expense] {
        all.filter { item in
            filter.matches(item)
                && (keyword.isEmpty
                    || item.note.localizedCaseInsensitiveContains(keyword)
                    || item.category.title.localizedCaseInsensitiveContains(keyword))
        }
    }

    var body: some View {
        Group {
            if keyword.isEmpty && !filter.isActive {
                ContentUnavailableView("要找哪筆收支呢？", systemImage: "magnifyingglass")
            } else if results.isEmpty {
                ContentUnavailableView("找不到符合的紀錄", systemImage: "doc.text.magnifyingglass")
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("共 \(results.count) 筆")
                        Spacer()
                        Text("支出 " + money(results.expenseTotal))
                            .foregroundStyle(Theme.accent)
                        Text("收入 " + money(results.incomeTotal))
                            .foregroundStyle(Color.blue)
                    }
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)

                    RecordList(items: results)
                }
            }
        }
        .navigationTitle("搜尋")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "請輸入關鍵字")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showFilter = true
                } label: {
                    Image(systemName: filter.isActive
                          ? "line.3.horizontal.decrease.circle.fill"
                          : "line.3.horizontal.decrease.circle")
                }
                .accessibilityLabel("篩選條件")
            }
        }
        .sheet(isPresented: $showFilter) {
            SearchFilterSheet(filter: $filter)
        }
    }
}

struct SearchFilterSheet: View {
    @Binding var filter: SearchFilter
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("分類") {
                    NavigationLink {
                        CategoryPickList(selection: $filter.categories)
                    } label: {
                        HStack {
                            Text("支出／收入分類")
                            Spacer()
                            Text(filter.categories.isEmpty ? "所有分類" : "已選 \(filter.categories.count) 項")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("時間範圍") {
                    Toggle("開始日期", isOn: $filter.useStart)
                    if filter.useStart {
                        DatePicker("從", selection: $filter.start, displayedComponents: .date)
                    }
                    Toggle("結束日期", isOn: $filter.useEnd)
                    if filter.useEnd {
                        DatePicker("到", selection: $filter.end, displayedComponents: .date)
                    }
                }

                Section("金額範圍") {
                    TextField("最低金額（新台幣）", text: $filter.minAmount)
                        .keyboardType(.decimalPad)
                    TextField("最高金額（新台幣）", text: $filter.maxAmount)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("篩選條件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("重設") {
                        filter = SearchFilter()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

/// 多選分類（沒選任何一個 = 所有分類）
struct CategoryPickList: View {
    @Binding var selection: Set<CategoryInfo>
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]

    var body: some View {
        List {
            Section("支出") {
                ForEach(allCategoryInfos(isIncome: false, customs: customs)) { item in
                    row(item)
                }
            }
            Section("收入") {
                ForEach(allCategoryInfos(isIncome: true, customs: customs)) { item in
                    row(item)
                }
            }
        }
        .navigationTitle("選擇分類")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清除") { selection = [] }
            }
        }
    }

    private func row(_ item: CategoryInfo) -> some View {
        Button {
            if selection.contains(item) {
                selection.remove(item)
            } else {
                selection.insert(item)
            }
        } label: {
            HStack {
                Image(systemName: item.icon)
                    .foregroundStyle(item.color)
                    .frame(width: 26)
                Text(item.title)
                    .foregroundStyle(.primary)
                Spacer()
                if selection.contains(item) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Theme.accent)
                }
            }
        }
    }
}
