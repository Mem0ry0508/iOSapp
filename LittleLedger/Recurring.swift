import Foundation
import SwiftData

enum RecurrenceFrequency: String, CaseIterable, Identifiable {
    case daily, weekly, monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily: "每天"
        case .weekly: "每週"
        case .monthly: "每月"
        }
    }
}

/// 規律記帳項目（房租、訂閱費、薪水這類固定收支）
@Model
final class RecurringItem {
    var name: String
    var amount: Double
    var categoryRaw: String     // 內建分類 rawValue，或 "c:" + 自訂分類 uid
    var currency: String = "TWD"
    var frequencyRaw: String
    var weekday: Int        // 每週用：1 = 週日 … 7 = 週六
    var dayOfMonth: Int     // 每月用：1…31（沒有那天的月份記在月底）
    var limit: Int          // 0 = 無限次
    var generated: Int      // 已經自動記了幾次
    var startDate: Date
    var nextDate: Date      // 下一次要記的日子
    var isActive: Bool

    init(name: String,
         amount: Double,
         categoryID: String,
         currency: String = "TWD",
         frequency: RecurrenceFrequency,
         weekday: Int,
         dayOfMonth: Int,
         limit: Int,
         startDate: Date) {
        self.name = name
        self.amount = amount
        self.categoryRaw = categoryID
        self.currency = currency
        self.frequencyRaw = frequency.rawValue
        self.weekday = weekday
        self.dayOfMonth = dayOfMonth
        self.limit = limit
        self.generated = 0
        self.startDate = startDate.startOfDay
        self.isActive = true
        self.nextDate = Recurring.firstDate(frequency: frequency,
                                            start: startDate,
                                            weekday: weekday,
                                            dayOfMonth: dayOfMonth)
    }

    func category(_ customs: [CustomCategory]) -> CategoryInfo {
        categoryInfo(for: categoryRaw, customs: customs)
    }

    var frequency: RecurrenceFrequency {
        RecurrenceFrequency(rawValue: frequencyRaw) ?? .monthly
    }

    var ruleText: String {
        let names = ["日", "一", "二", "三", "四", "五", "六"]
        let rule: String
        switch frequency {
        case .daily: rule = "每天"
        case .weekly: rule = "每週" + names[max(0, min(6, weekday - 1))]
        case .monthly: rule = "每月 \(dayOfMonth) 日"
        }
        return rule + (limit == 0 ? " · 無限次" : " · 共 \(limit) 次")
    }
}

enum Recurring {
    /// 從開始日期起，第一個符合規則的日子
    static func firstDate(frequency: RecurrenceFrequency, start: Date, weekday: Int, dayOfMonth: Int) -> Date {
        let cal = Calendar.current
        let day = start.startOfDay

        switch frequency {
        case .daily:
            return day
        case .weekly:
            for i in 0..<7 {
                if let d = cal.date(byAdding: .day, value: i, to: day),
                   cal.component(.weekday, from: d) == weekday {
                    return d
                }
            }
            return day
        case .monthly:
            let candidate = monthDate(of: day, dayOfMonth: dayOfMonth)
            if candidate >= day { return candidate }
            let nextMonth = cal.date(byAdding: .month, value: 1, to: day.startOfMonth) ?? day
            return monthDate(of: nextMonth, dayOfMonth: dayOfMonth)
        }
    }

    /// 那個月的第 N 天（超過月底就用月底）
    private static func monthDate(of date: Date, dayOfMonth: Int) -> Date {
        let cal = Calendar.current
        let first = date.startOfMonth
        let count = cal.range(of: .day, in: .month, for: first)?.count ?? 28
        return cal.date(byAdding: .day, value: min(dayOfMonth, count) - 1, to: first) ?? first
    }

    static func next(after date: Date, frequency: RecurrenceFrequency, dayOfMonth: Int) -> Date {
        let cal = Calendar.current
        switch frequency {
        case .daily:
            return cal.date(byAdding: .day, value: 1, to: date) ?? date.addingTimeInterval(86400)
        case .weekly:
            return cal.date(byAdding: .day, value: 7, to: date) ?? date.addingTimeInterval(7 * 86400)
        case .monthly:
            let nextMonth = cal.date(byAdding: .month, value: 1, to: date.startOfMonth) ?? date
            return monthDate(of: nextMonth, dayOfMonth: dayOfMonth)
        }
    }

    /// 把「到期但還沒記」的項目補進記帳本（App 開啟、回到前景、新增項目後各跑一次）
    static func run(in context: ModelContext) {
        guard let items = try? context.fetch(FetchDescriptor<RecurringItem>()) else { return }
        let cal = Calendar.current
        let today = Date().startOfDay
        let customs = (try? context.fetch(FetchDescriptor<CustomCategory>())) ?? []

        for item in items where item.isActive {
            var safety = 0
            while item.nextDate <= today
                    && (item.limit == 0 || item.generated < item.limit)
                    && safety < 400 {
                var when = cal.date(byAdding: .hour, value: 12, to: item.nextDate) ?? item.nextDate
                if when > Date() { when = Date() }

                let record = Expense(amount: item.amount,
                                     category: .otherExpense,
                                     note: item.name,
                                     date: when,
                                     currency: item.currency)
                record.assign(item.category(customs), customs: customs)
                context.insert(record)
                item.generated += 1
                item.nextDate = next(after: item.nextDate,
                                     frequency: item.frequency,
                                     dayOfMonth: item.dayOfMonth)
                safety += 1
            }
            if item.limit != 0 && item.generated >= item.limit {
                item.isActive = false
            }
        }
        try? context.save()
    }
}
