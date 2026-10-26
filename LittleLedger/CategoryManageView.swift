import SwiftUI
import SwiftData

/// 分類管理：看所有分類、各分類有幾筆，點進去看該分類的全部紀錄
struct CategoryManageView: View {
    @Query private var all: [Expense]
    @AppStorage("smartSort") private var smartSort = false
    @State private var showIncome = false

    private var list: [ExpenseCategory] {
        sortedCategories(showIncome ? ExpenseCategory.incomeCases : ExpenseCategory.expenseCases,
                         records: all,
                         smart: smartSort)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("類型", selection: $showIncome) {
                    Text("支出").tag(false)
                    Text("收入").tag(true)
                }
                .pickerStyle(.segmented)

                Toggle("智能分類排序", isOn: $smartSort)
                    .padding(.horizontal, 4)

                Text("點選分類，查看這個分類的所有帳務")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    ForEach(list) { item in
                        NavigationLink {
                            RecordListView(title: item.title, filter: { $0.category == item })
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(item.color.opacity(0.2))
                                        .frame(width: 52, height: 52)
                                    Image(systemName: item.icon)
                                        .font(.system(size: 22))
                                        .foregroundStyle(item.color)
                                }
                                Text(item.title)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text("\(all.filter { $0.category == item }.count) 筆")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("分類管理")
        .navigationBarTitleDisplayMode(.inline)
    }
}
