import SwiftUI
import SwiftData

// MARK: - 分類

enum ExpenseCategory: String, CaseIterable, Identifiable {
    case food, home, transport, shopping, fun, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: "餐飲"
        case .home: "居家"
        case .transport: "交通"
        case .shopping: "購物"
        case .fun: "娛樂"
        case .other: "其他"
        }
    }

    var icon: String {
        switch self {
        case .food: "fork.knife"
        case .home: "house.fill"
        case .transport: "bicycle"
        case .shopping: "bag.fill"
        case .fun: "gamecontroller.fill"
        case .other: "ellipsis.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .food: .orange
        case .home: .teal
        case .transport: .blue
        case .shopping: .pink
        case .fun: .purple
        case .other: .gray
        }
    }
}

// MARK: - 心情

enum Mood: String, CaseIterable, Identifiable {
    case happy, ok, sad, angry

    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .happy: "😎"
        case .ok: "🙂"
        case .sad: "😭"
        case .angry: "😤"
        }
    }

    var label: String {
        switch self {
        case .happy: "划算"
        case .ok: "普通"
        case .sad: "心痛"
        case .angry: "衝動"
        }
    }
}

// MARK: - 資料模型

@Model
final class Expense {
    var amount: Double
    var categoryRaw: String
    var moodRaw: String
    var note: String
    var date: Date
    @Attribute(.externalStorage) var photoData: Data?

    init(amount: Double,
         category: ExpenseCategory,
         mood: Mood,
         note: String,
         date: Date = .now,
         photoData: Data? = nil) {
        self.amount = amount
        self.categoryRaw = category.rawValue
        self.moodRaw = mood.rawValue
        self.note = note
        self.date = date
        self.photoData = photoData
    }

    var category: ExpenseCategory {
        ExpenseCategory(rawValue: categoryRaw) ?? .other
    }

    var mood: Mood {
        Mood(rawValue: moodRaw) ?? .ok
    }
}

// MARK: - 小工具

extension Date {
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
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
