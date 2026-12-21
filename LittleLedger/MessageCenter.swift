import SwiftUI
import SwiftData

/// 訊息中心：根據本機資料即時產生的提醒（預算、連續記帳、今天有沒有記、即將到期的規律記帳、與上月比較）
struct Notice: Identifiable {
    enum Level { case warning, info, good }
    let id = UUID()
    let level: Level
    let icon: String
    let title: String
    let detail: String

    var color: Color {
        switch level {
        case .warning: .red
        case .info: .blue
        case .good: .green
        }
    }
}

enum NoticeBuilder {
    static func build(expenses: [Expense], budgets: [BudgetItem], recurring: [RecurringItem], customs: [CustomCategory]) -> [Notice] {
        var list: [Notice] = []
        let cal = Calendar.current
        let start = Period.current
        let end = Period.end(of: start)
        let month = expenses.filter { $0.date >= start && $0.date < end }
        let spent = month.expenseTotal

        // 預算
        if let total = budgets.first(where: { $0.key == "total" })?.amount, total > 0 {
            let ratio = spent / total
            if ratio >= 1 {
                list.append(Notice(level: .warning, icon: "exclamationmark.triangle.fill",
                                   title: "本月預算已超支",
                                   detail: "已花 \(money(spent))，預算 \(money(total))，超出 \(money(spent - total))。"))
            } else if ratio >= 0.8 {
                list.append(Notice(level: .warning, icon: "gauge.with.dots.needle.67percent",
                                   title: "本月預算用了 \(Int(ratio * 100))%",
                                   detail: "還剩 \(money(total - spent))，留意接下來的花費。"))
            } else {
                list.append(Notice(level: .good, icon: "checkmark.seal.fill",
                                   title: "本月預算還很充裕",
                                   detail: "已用 \(Int(ratio * 100))%，還剩 \(money(total - spent))。"))
            }
        }
        for b in budgets where b.key != "total" && b.amount > 0 {
            let used = month.filter { !$0.isIncome && $0.category.id == b.key }.reduce(0) { $0 + $1.baseAmount }
            if used >= b.amount {
                let name = categoryInfo(for: b.key, customs: customs).title
                list.append(Notice(level: .warning, icon: "exclamationmark.circle.fill",
                                   title: "「\(name)」預算已超支",
                                   detail: "已花 \(money(used))，預算 \(money(b.amount))。"))
            }
        }

        // 今天有沒有記
        let days = Streak.loggedDays(expenses)
        let current = Streak.current(days)
        if days.contains(Date().startOfDay) {
            list.append(Notice(level: .good, icon: "flame.fill",
                               title: "今天已完成記帳",
                               detail: "連續記帳 \(current) 天，繼續保持。"))
        } else if current > 0 {
            list.append(Notice(level: .warning, icon: "flame",
                               title: "今天還沒記帳",
                               detail: "記一筆就能讓連續 \(current) 天繼續下去。"))
        } else {
            list.append(Notice(level: .info, icon: "pencil.line",
                               title: "今天記下第一筆吧",
                               detail: "當天新增至少一筆，就會開始累積連續天數。"))
        }

        // 即將到期的規律記帳（7 天內）
        let soon = cal.date(byAdding: .day, value: 7, to: Date().startOfDay) ?? Date()
        for item in recurring where item.isActive && item.nextDate <= soon && item.nextDate > Date().startOfDay {
            let when = item.nextDate.formatted(.dateTime.month().day())
            list.append(Notice(level: .info, icon: "arrow.triangle.2.circlepath",
                               title: "\(item.name) 即將自動記帳",
                               detail: "\(when) 會記一筆 \(moneyIn(item.amount, code: item.currency))。"))
        }

        // 與上個月比較
        let prevStart = Period.shift(start, months: -1)
        let prev = expenses.filter { $0.date >= prevStart && $0.date < start }.expenseTotal
        if prev > 0 && spent > 0 {
            let diff = spent - prev
            let pct = Int((abs(diff) / prev * 100).rounded())
            list.append(Notice(level: diff > 0 ? .info : .good,
                               icon: diff > 0 ? "arrow.up.right" : "arrow.down.right",
                               title: diff > 0 ? "支出比上期多 \(pct)%" : "支出比上期少 \(pct)%",
                               detail: "本期 \(money(spent))，上期 \(money(prev))。"))
        }
        return list
    }
}

struct MessageCenterView: View {
    @Query private var expenses: [Expense]
    @Query private var budgets: [BudgetItem]
    @Query private var recurring: [RecurringItem]
    @Query private var customs: [CustomCategory]

    var body: some View {
        let notices = NoticeBuilder.build(expenses: expenses, budgets: budgets, recurring: recurring, customs: customs)
        List(notices) { notice in
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: notice.icon)
                    .font(.title3)
                    .foregroundStyle(notice.color)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(notice.title).font(.subheadline.weight(.semibold))
                    Text(notice.detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        .overlay {
            if notices.isEmpty {
                ContentUnavailableView("目前沒有提醒", systemImage: "bell.slash")
            }
        }
        .navigationTitle("訊息中心")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 首頁右上角的鈴鐺，有需要注意的提醒時顯示紅點
struct BellLabel: View {
    @Query private var expenses: [Expense]
    @Query private var budgets: [BudgetItem]
    @Query private var recurring: [RecurringItem]
    @Query private var customs: [CustomCategory]

    private var hasWarning: Bool {
        NoticeBuilder.build(expenses: expenses, budgets: budgets, recurring: recurring, customs: customs)
            .contains { $0.level == .warning }
    }

    var body: some View {
        Image(systemName: "bell")
            .overlay(alignment: .topTrailing) {
                if hasWarning {
                    Circle().fill(Color.red).frame(width: 8, height: 8).offset(x: 3, y: -2)
                }
            }
    }
}
