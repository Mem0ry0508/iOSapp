import SwiftUI
import SwiftData

// MARK: - 分類（支出 16 種、收入 9 種）

enum ExpenseCategory: String, CaseIterable, Identifiable {
    // 支出
    case breakfast, lunch, dinner, drink, snack, alcohol, transport, shopping
    case entertainment, daily, rent, medical, social, gift, digital, otherExpense
    // 收入
    case salary, bonus, cashback, trade, dividend, rental, invest, otherIncome, travelBudget

    var id: String { rawValue }

    var isIncome: Bool {
        switch self {
        case .salary, .bonus, .cashback, .trade, .dividend, .rental, .invest, .otherIncome, .travelBudget:
            return true
        default:
            return false
        }
    }

    static var expenseCases: [ExpenseCategory] { allCases.filter { !$0.isIncome } }
    static var incomeCases: [ExpenseCategory] { allCases.filter { $0.isIncome } }

    /// 從資料庫存的文字還原；舊版 6 種分類對應到新的分類
    static func stored(_ raw: String) -> ExpenseCategory {
        if let found = ExpenseCategory(rawValue: raw) { return found }
        switch raw {
        case "food": return .lunch
        case "home": return .daily
        case "fun": return .entertainment
        default: return .otherExpense
        }
    }

    var title: String {
        switch self {
        case .breakfast: "早餐"
        case .lunch: "午餐"
        case .dinner: "晚餐"
        case .drink: "飲品"
        case .snack: "點心"
        case .alcohol: "酒類"
        case .transport: "交通"
        case .shopping: "購物"
        case .entertainment: "娛樂"
        case .daily: "日用品"
        case .rent: "房租"
        case .medical: "醫療"
        case .social: "社交"
        case .gift: "禮物"
        case .digital: "數位"
        case .otherExpense: "其他"
        case .salary: "薪水"
        case .bonus: "獎金"
        case .cashback: "回饋"
        case .trade: "交易"
        case .dividend: "股息"
        case .rental: "租金"
        case .invest: "投資"
        case .otherIncome: "其他"
        case .travelBudget: "旅遊預算"
        }
    }

    var icon: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .lunch: "fork.knife"
        case .dinner: "moon.stars.fill"
        case .drink: "cup.and.saucer.fill"
        case .snack: "birthday.cake.fill"
        case .alcohol: "wineglass.fill"
        case .transport: "bus.fill"
        case .shopping: "bag.fill"
        case .entertainment: "gamecontroller.fill"
        case .daily: "cart.fill"
        case .rent: "house.fill"
        case .medical: "cross.case.fill"
        case .social: "person.2.fill"
        case .gift: "gift.fill"
        case .digital: "iphone"
        case .otherExpense: "square.grid.2x2.fill"
        case .salary: "wallet.pass.fill"
        case .bonus: "dollarsign.circle.fill"
        case .cashback: "arrow.uturn.backward.circle.fill"
        case .trade: "arrow.left.arrow.right.circle.fill"
        case .dividend: "chart.bar.fill"
        case .rental: "building.2.fill"
        case .invest: "chart.line.uptrend.xyaxis"
        case .otherIncome: "square.grid.2x2.fill"
        case .travelBudget: "airplane"
        }
    }

    /// 依順序均分色相，每個分類顏色都不同
    var color: Color {
        let index = ExpenseCategory.allCases.firstIndex(of: self) ?? 0
        return Color(hue: Double(index) / Double(ExpenseCategory.allCases.count),
                     saturation: 0.62,
                     brightness: 0.88)
    }
}

/// 智能排序：開啟時依使用次數由多到少，次數相同維持原順序
func sortedCategories(_ list: [ExpenseCategory], records: [Expense], smart: Bool) -> [ExpenseCategory] {
    guard smart else { return list }
    var counts: [ExpenseCategory: Int] = [:]
    for record in records {
        counts[record.category, default: 0] += 1
    }
    return list.enumerated()
        .sorted { a, b in
            let ca = counts[a.element] ?? 0
            let cb = counts[b.element] ?? 0
            return ca != cb ? ca > cb : a.offset < b.offset
        }
        .map { $0.element }
}

// MARK: - 資料模型

@Model
final class Expense {
    var amount: Double
    var categoryRaw: String
    var note: String
    var date: Date
    @Attribute(.externalStorage) var photoData: Data?

    init(amount: Double,
         category: ExpenseCategory,
         note: String,
         date: Date = .now,
         photoData: Data? = nil) {
        self.amount = amount
        self.categoryRaw = category.rawValue
        self.note = note
        self.date = date
        self.photoData = photoData
    }

    var category: ExpenseCategory {
        ExpenseCategory.stored(categoryRaw)
    }

    /// 收入或支出由分類決定，不另外存欄位（資料庫結構不變，舊資料可直接沿用）
    var isIncome: Bool {
        category.isIncome
    }
}

extension Array where Element == Expense {
    var expenseTotal: Double {
        filter { !$0.isIncome }.reduce(0) { $0 + $1.amount }
    }

    var incomeTotal: Double {
        filter { $0.isIncome }.reduce(0) { $0 + $1.amount }
    }
}

// MARK: - 小工具

extension Date {
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }

    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? self
    }
}

func money(_ value: Double) -> String {
    "$" + Int(value.rounded()).formatted()
}

// MARK: - 連續記帳計算

enum Streak {
    /// 有記帳的日期集合（每天的 00:00）
    static func loggedDays(_ expenses: [Expense]) -> Set<Date> {
        Set(expenses.map { $0.date.startOfDay })
    }

    /// 目前連續天數：今天還沒記帳時，從昨天往回算（連續紀錄仍然有效）
    static func current(_ days: Set<Date>) -> Int {
        let cal = Calendar.current
        var cursor = Date().startOfDay
        if !days.contains(cursor) {
            cursor = cal.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        var count = 0
        while days.contains(cursor) {
            count += 1
            cursor = cal.date(byAdding: .day, value: -1, to: cursor) ?? .distantPast
        }
        return count
    }

    /// 歷史最長連續天數
    static func longest(_ days: Set<Date>) -> Int {
        let cal = Calendar.current
        let sorted = days.sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in sorted {
            if let p = previous, cal.date(byAdding: .day, value: 1, to: p) == day {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }
}
