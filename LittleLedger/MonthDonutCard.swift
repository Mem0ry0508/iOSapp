import SwiftUI
import Charts

/// 動態牆最上方：當月分類圓餅圖（可左右切換月份）
struct MonthDonutCard: View {
    let expenses: [Expense]
    @State private var offset = 0

    private var monthStart: Date {
        (Calendar.current.date(byAdding: .month, value: offset, to: .now) ?? .now).startOfMonth
    }

    private var monthExpenses: [Expense] {
        expenses.filter { Calendar.current.isDate($0.date, equalTo: monthStart, toGranularity: .month) }
    }

    private var total: Double { monthExpenses.reduce(0) { $0 + $1.amount } }

    private var categoryTotals: [CategoryTotal] {
        Dictionary(grouping: monthExpenses, by: { $0.category })
            .map { CategoryTotal(category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    offset -= 1
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.borderless)

                Spacer()
                Text(monthStart.formatted(.dateTime.year().month()))
                    .font(.headline)
                Spacer()

                Button {
                    offset += 1
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.borderless)
                .disabled(offset >= 0)
            }

            ZStack {
                if categoryTotals.isEmpty {
                    Circle()
                        .stroke(Color(.systemGray5), lineWidth: 28)
                        .frame(width: 170, height: 170)
                } else {
                    Chart(categoryTotals) { item in
                        SectorMark(angle: .value("金額", item.total),
                                   innerRadius: .ratio(0.62),
                                   angularInset: 1.5)
                            .foregroundStyle(item.category.color)
                            .cornerRadius(4)
                    }
                    .frame(height: 190)
                }

                VStack(spacing: 2) {
                    Text("當月支出")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(money(total))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                }
            }

            if !categoryTotals.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(categoryTotals) { item in
                        HStack(spacing: 6) {
                            Circle().fill(item.category.color).frame(width: 8, height: 8)
                            Text(item.category.title)
                                .font(.caption)
                            Spacer()
                            Text(String(format: "%.0f%%", total > 0 ? item.total / total * 100 : 0))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
