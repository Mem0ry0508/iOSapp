import SwiftUI
import SwiftData

/// 預算：key = "total"（每月總預算）或分類 id（分類預算），金額一律用新台幣
@Model
final class BudgetItem {
    var key: String
    var amount: Double

    init(key: String, amount: Double) {
        self.key = key
        self.amount = amount
    }
}

/// 水波形狀：progress 是水位高度（0…1），phase 讓波浪流動
struct WaveShape: Shape {
    var progress: Double
    var phase: Double

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let level = rect.height * (1 - min(max(progress, 0), 1))
        path.move(to: CGPoint(x: 0, y: level))
        var x: CGFloat = 0
        while x <= rect.width {
            let y = level + sin(Double(x / rect.width) * 2 * Double.pi * 1.5 + phase) * 6
            path.addLine(to: CGPoint(x: x, y: y))
            x += 2
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

/// 首頁第二張卡片：當月剩餘預算（水位圓圈）+ 分類預算進度
struct BudgetCard: View {
    let items: [Expense]
    let isAll: Bool

    @Query private var budgets: [BudgetItem]
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]
    @State private var phase = 0.0

    private var totalBudget: Double? {
        budgets.first { $0.key == "total" }?.amount
    }

    private var spent: Double { items.expenseTotal }

    private func spent(on key: String) -> Double {
        items.filter { !$0.isIncome && $0.category.id == key }.reduce(0) { $0 + $1.baseAmount }
    }

    private var categoryBudgets: [BudgetItem] {
        budgets.filter { $0.key != "total" }
    }

    var body: some View {
        VStack(spacing: 14) {
            if isAll {
                Text("預算以每個月為單位，請先在上方選一個月份")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else if let budget = totalBudget, budget > 0 {
                waveCircle(budget: budget)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "target")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.orange)
                    Text("還沒有設定每月預算")
                        .font(.headline)
                    Text("設定之後，這裡會顯示這個月還剩多少可以花")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 200)
            }

            ForEach(Array(categoryBudgets.prefix(3))) { item in
                categoryRow(item)
            }

            NavigationLink {
                BudgetView()
            } label: {
                Label("設定預算", systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func waveCircle(budget: Double) -> some View {
        let remaining = budget - spent
        let ratio = remaining / budget
        let tint = remaining < 0 ? Color.red : (ratio < 0.2 ? Color.orange : Color(red: 1.0, green: 0.45, blue: 0.45))

        return ZStack {
            Circle()
                .fill(Color(.systemGray6))

            WaveShape(progress: ratio, phase: phase)
                .fill(tint.opacity(0.85))
                .clipShape(Circle())

            Circle()
                .stroke(Color.primary, lineWidth: 2)

            VStack(spacing: 4) {
                Text(remaining < 0 ? "本月已超支" : "當月剩餘預算")
                    .font(.caption)
                    .foregroundStyle(.primary.opacity(0.7))
                Text(money(abs(remaining)))
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                Text("預算 " + money(budget))
                    .font(.caption)
                    .foregroundStyle(.primary.opacity(0.7))
            }
        }
        .frame(width: 200, height: 200)
        .onAppear {
            withAnimation(.linear(duration: 2.5).repeatForever(autoreverses: false)) {
                phase = Double.pi * 2
            }
        }
    }

    private func categoryRow(_ item: BudgetItem) -> some View {
        let info = categoryInfo(for: item.key, customs: customs)
        let used = spent(on: item.key)
        let over = used > item.amount

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: info.icon)
                    .foregroundStyle(info.color)
                    .frame(width: 20)
                Text(info.title)
                    .font(.caption.weight(.semibold))
                Spacer()
                Text(money(used) + " / " + money(item.amount))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(over ? Color.red : Color.secondary)
            }
            ProgressView(value: min(used, item.amount), total: max(item.amount, 1))
                .tint(over ? Color.red : info.color)
        }
    }
}

/// 設定每月總預算與各分類預算（以新台幣計）
struct BudgetView: View {
    @Environment(\.modelContext) private var context
    @Query private var budgets: [BudgetItem]
    @Query private var expenses: [Expense]
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]
    @State private var texts: [String: String] = [:]

    private var monthItems: [Expense] {
        let start = Period.current
        let end = Period.end(of: start)
        return expenses.filter { $0.date >= start && $0.date < end }
    }

    var body: some View {
        List {
            Section {
                row(key: "total",
                    title: "每月總預算",
                    icon: "target",
                    color: Color.orange,
                    used: monthItems.expenseTotal)
            } footer: {
                Text("預算金額以新台幣計算，每個月都會重新開始。")
            }

            Section("分類預算") {
                ForEach(allCategoryInfos(isIncome: false, customs: customs)) { info in
                    row(key: info.id,
                        title: info.title,
                        icon: info.icon,
                        color: info.color,
                        used: monthItems
                            .filter { !$0.isIncome && $0.category.id == info.id }
                            .reduce(0) { $0 + $1.baseAmount })
                }
            }
        }
        .navigationTitle("預算")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(key: String, title: String, icon: String, color: Color, used: Double) -> some View {
        let current = budgets.first { $0.key == key }?.amount
        let over = current != nil && used > (current ?? 0)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .frame(width: 24)
                Text(title)
                Spacer()
                TextField("未設定", text: binding(for: key, current: current))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 100)
            }

            if let current, current > 0 {
                ProgressView(value: min(used, current), total: current)
                    .tint(over ? Color.red : color)
                Text(over
                     ? "已超支 " + money(used - current)
                     : "已使用 " + money(used) + "，還剩 " + money(current - used))
                    .font(.caption)
                    .foregroundStyle(over ? Color.red : Color.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func binding(for key: String, current: Double?) -> Binding<String> {
        Binding(
            get: {
                if let typed = texts[key] { return typed }
                if let current, current > 0 { return String(Int(current)) }
                return ""
            },
            set: { newValue in
                texts[key] = newValue
                save(key: key, text: newValue)
            }
        )
    }

    private func save(key: String, text: String) {
        let value = Double(text) ?? 0
        let existing = budgets.first { $0.key == key }

        if value > 0 {
            if let existing {
                existing.amount = value
            } else {
                context.insert(BudgetItem(key: key, amount: value))
            }
        } else if let existing {
            context.delete(existing)
        }
        try? context.save()
    }
}
