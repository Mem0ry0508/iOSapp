import SwiftUI
import Charts

/// 動態牆最上方：月支出／月收入、支出分類圓餅圖、月結餘
struct MonthDonutCard: View {
    let items: [Expense]
    let isAll: Bool
    @AppStorage("hideBalance") private var hideBalance = false

    private var spent: Double { items.expenseTotal }
    private var earned: Double { items.incomeTotal }

    private var categoryTotals: [CategoryTotal] {
        Dictionary(grouping: items.filter { !$0.isIncome }, by: { $0.category })
            .map { CategoryTotal(category: $0.key, total: $0.value.reduce(0) { $0 + $1.baseAmount }) }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isAll ? "累計支出" : "月支出")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(money(spent))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.orange)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(isAll ? "累計收入" : "月收入")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(money(earned))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.blue)
                }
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
                    HStack(spacing: 6) {
                        Text(isAll ? "結餘" : "月結餘")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            hideBalance.toggle()
                        } label: {
                            Image(systemName: hideBalance ? "eye.slash" : "eye")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                    }
                    Text(hideBalance ? "••••" : money(earned - spent))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                }
            }

            if !categoryTotals.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(Array(categoryTotals.prefix(6))) { item in
                        HStack(spacing: 6) {
                            Circle().fill(item.category.color).frame(width: 8, height: 8)
                            Text(item.category.title)
                                .font(.caption)
                            Spacer()
                            Text(String(format: "%.0f%%", spent > 0 ? item.total / spent * 100 : 0))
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
