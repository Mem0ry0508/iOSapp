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

// MARK: - 統一的分類資料（內建分類與自訂分類都用它）

struct CategoryInfo: Hashable, Identifiable {
    let id: String          // 內建分類 = rawValue；自訂分類 = "c:" + uid
    let title: String
    let icon: String
    let color: Color
    let isIncome: Bool

    static func == (lhs: CategoryInfo, rhs: CategoryInfo) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension ExpenseCategory {
    var info: CategoryInfo {
        CategoryInfo(id: rawValue, title: title, icon: icon, color: color, isIncome: isIncome)
    }
}

/// 使用者自己新增的分類
@Model
final class CustomCategory {
    var uid: String
    var name: String
    var icon: String
    var hue: Double
    var isIncome: Bool
    var sortIndex: Int

    init(name: String, icon: String, hue: Double, isIncome: Bool, sortIndex: Int) {
        self.uid = UUID().uuidString
        self.name = name
        self.icon = icon
        self.hue = hue
        self.isIncome = isIncome
        self.sortIndex = sortIndex
    }

    var info: CategoryInfo {
        CategoryInfo(id: "c:" + uid,
                     title: name,
                     icon: icon,
                     color: Color(hue: hue, saturation: 0.62, brightness: 0.88),
                     isIncome: isIncome)
    }
}

/// 某種（收入或支出）的全部分類：內建的在前，自訂的在後
func allCategoryInfos(isIncome: Bool, customs: [CustomCategory]) -> [CategoryInfo] {
    let builtin = (isIncome ? ExpenseCategory.incomeCases : ExpenseCategory.expenseCases).map { $0.info }
    let mine = customs
        .filter { $0.isIncome == isIncome }
        .sorted { $0.sortIndex < $1.sortIndex }
        .map { $0.info }
    return builtin + mine
}

/// 用 id 找回分類（內建或自訂）
func categoryInfo(for id: String, customs: [CustomCategory]) -> CategoryInfo {
    if id.hasPrefix("c:"), let found = customs.first(where: { "c:" + $0.uid == id }) {
        return found.info
    }
    return ExpenseCategory.stored(id).info
}

/// 智能排序：開啟時依使用次數由多到少，次數相同維持原順序
func sortedCategories(_ list: [CategoryInfo], records: [Expense], smart: Bool) -> [CategoryInfo] {
    guard smart else { return list }
    var counts: [CategoryInfo: Int] = [:]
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
    var currency: String = "TWD"
    var customCategory: CustomCategory?

    init(amount: Double,
         category: ExpenseCategory,
         note: String,
         date: Date = .now,
         photoData: Data? = nil,
         currency: String = "TWD") {
        self.amount = amount
        self.categoryRaw = category.rawValue
        self.note = note
        self.date = date
        self.photoData = photoData
        self.currency = currency
    }

    /// 這筆的分類（自訂分類優先）
    var category: CategoryInfo {
        customCategory?.info ?? ExpenseCategory.stored(categoryRaw).info
    }

    /// 收入或支出由分類決定
    var isIncome: Bool {
        category.isIncome
    }

    /// 換算成新台幣的金額（統計與加總都用這個）
    var baseAmount: Double {
        amount * Currency.rate(for: currency)
    }

    /// 指定分類；自訂分類被刪掉時會退回「其他」
    func assign(_ info: CategoryInfo, customs: [CustomCategory]) {
        if info.id.hasPrefix("c:"),
           let found = customs.first(where: { "c:" + $0.uid == info.id }) {
            customCategory = found
            categoryRaw = (found.isIncome ? ExpenseCategory.otherIncome : ExpenseCategory.otherExpense).rawValue
        } else {
            customCategory = nil
            categoryRaw = info.id
        }
    }
}

extension Array where Element == Expense {
    var expenseTotal: Double {
        filter { !$0.isIncome }.reduce(0) { $0 + $1.baseAmount }
    }

    var incomeTotal: Double {
        filter { $0.isIncome }.reduce(0) { $0 + $1.baseAmount }
    }
}

// MARK: - 幣別

struct Currency: Identifiable, Hashable {
    let code: String
    let name: String
    let symbol: String
    let defaultRate: Double     // 1 單位 = 多少新台幣（可在設定裡改）

    var id: String { code }

    static let all: [Currency] = [
        Currency(code: "TWD", name: "新台幣", symbol: "$", defaultRate: 1),
        Currency(code: "USD", name: "美元", symbol: "US$", defaultRate: 31.5),
        Currency(code: "JPY", name: "日圓", symbol: "¥", defaultRate: 0.21),
        Currency(code: "EUR", name: "歐元", symbol: "€", defaultRate: 36.5),
        Currency(code: "KRW", name: "韓元", symbol: "₩", defaultRate: 0.023),
        Currency(code: "CNY", name: "人民幣", symbol: "CN¥", defaultRate: 4.4),
        Currency(code: "HKD", name: "港幣", symbol: "HK$", defaultRate: 4.05),
        Currency(code: "GBP", name: "英鎊", symbol: "£", defaultRate: 42),
        Currency(code: "THB", name: "泰銖", symbol: "฿", defaultRate: 0.9),
        Currency(code: "AUD", name: "澳幣", symbol: "A$", defaultRate: 20.5),
        Currency(code: "SGD", name: "新加坡幣", symbol: "S$", defaultRate: 24.5)
    ]

    static func find(_ code: String) -> Currency {
        all.first { $0.code == code } ?? all[0]
    }

    /// 使用者改過的匯率（沒改就用預設）
    static var customRates: [String: Double] {
        (UserDefaults.standard.dictionary(forKey: "currencyRates") as? [String: Double]) ?? [:]
    }

    static func rate(for code: String) -> Double {
        if code == "TWD" { return 1 }
        return customRates[code] ?? find(code).defaultRate
    }

    /// 主要顯示貨幣（所有統計數字用它顯示）
    static var main: Currency {
        find(UserDefaults.standard.string(forKey: "mainCurrency") ?? "TWD")
    }
}

// MARK: - 月份區間（可設定每月起始日）

enum Period {
    /// 每月起始日（1…28）
    static var startDay: Int {
        let value = UserDefaults.standard.integer(forKey: "monthStartDay")
        return (1...28).contains(value) ? value : 1
    }

    /// 現在所在的月份區間起點
    static var current: Date { start(containing: .now) }

    /// 包含這個日期的區間起點
    static func start(containing date: Date) -> Date {
        let cal = Calendar.current
        let day = cal.component(.day, from: date)
        let first = date.startOfMonth
        let base = day >= startDay ? first : (cal.date(byAdding: .month, value: -1, to: first) ?? first)
        return cal.date(byAdding: .day, value: startDay - 1, to: base) ?? base
    }

    /// 下一個區間的起點（也就是這個區間的結束，不含）
    static func end(of start: Date) -> Date {
        shift(start, months: 1)
    }

    /// 往前或往後移動幾個月
    static func shift(_ start: Date, months: Int) -> Date {
        let cal = Calendar.current
        let moved = cal.date(byAdding: .month, value: months, to: start.startOfMonth) ?? start
        return cal.date(byAdding: .day, value: startDay - 1, to: moved) ?? moved
    }

    /// 某年某月的區間起點
    static func start(year: Int, month: Int) -> Date {
        let cal = Calendar.current
        let first = cal.date(from: DateComponents(year: year, month: month, day: 1)) ?? .now
        return cal.date(byAdding: .day, value: startDay - 1, to: first) ?? first
    }

    /// 顯示用名稱：以起點所在的月份命名
    static func label(_ start: Date) -> String {
        start.formatted(.dateTime.year().month())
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

/// 把「新台幣」金額換成主要顯示貨幣後顯示
func money(_ value: Double) -> String {
    let main = Currency.main
    let converted = value / Currency.rate(for: main.code)
    return main.symbol + Int(converted.rounded()).formatted()
}

/// 用某個幣別原本的金額顯示（單筆紀錄用）
func moneyIn(_ amount: Double, code: String) -> String {
    Currency.find(code).symbol + amount.formatted(.number.precision(.fractionLength(0...2)))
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
