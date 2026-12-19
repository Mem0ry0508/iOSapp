import Testing
import Foundation
@testable import LittleLedger

@Suite(.serialized)
struct LittleLedgerTests {

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: Date().startOfDay)!
    }

    // MARK: 分類
    @Test func categoryCounts() {
        #expect(ExpenseCategory.expenseCases.count == 16)
        #expect(ExpenseCategory.incomeCases.count == 9)
    }

    @Test func oldCategoriesMigrate() {
        #expect(ExpenseCategory.stored("food") == .lunch)
        #expect(ExpenseCategory.stored("home") == .daily)
        #expect(ExpenseCategory.stored("fun") == .entertainment)
        #expect(ExpenseCategory.stored("???") == .otherExpense)
        #expect(ExpenseCategory.stored("salary") == .salary)
    }

    // MARK: 幣別
    @Test func currencyRates() {
        UserDefaults.standard.removeObject(forKey: "currencyRates")
        #expect(Currency.rate(for: "TWD") == 1)
        #expect(Currency.rate(for: "USD") == 31.5)
        UserDefaults.standard.set(["USD": 30.0], forKey: "currencyRates")
        #expect(Currency.rate(for: "USD") == 30)
        UserDefaults.standard.removeObject(forKey: "currencyRates")
    }

    @Test func baseAmountAndTotals() {
        UserDefaults.standard.removeObject(forKey: "currencyRates")
        let list = [
            Expense(amount: 100, category: .lunch, note: ""),
            Expense(amount: 10, category: .drink, note: "", currency: "USD"),
            Expense(amount: 1000, category: .salary, note: "")
        ]
        #expect(list[1].baseAmount == 315)
        #expect(list.expenseTotal == 415)
        #expect(list.incomeTotal == 1000)
    }

    @Test func moneyFormatsInMainCurrency() {
        UserDefaults.standard.removeObject(forKey: "mainCurrency")
        UserDefaults.standard.removeObject(forKey: "currencyRates")
        #expect(money(100) == "$100")
    }

    // MARK: 月份區間
    @Test func periodDefaultStartsOnFirst() {
        UserDefaults.standard.removeObject(forKey: "monthStartDay")
        let d = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 17))!
        let s = Period.start(containing: d)
        #expect(Calendar.current.component(.day, from: s) == 1)
        #expect(Calendar.current.component(.month, from: s) == 10)
    }

    @Test func periodCustomStartDay() {
        UserDefaults.standard.set(5, forKey: "monthStartDay")
        defer { UserDefaults.standard.removeObject(forKey: "monthStartDay") }
        let cal = Calendar.current
        let early = cal.date(from: DateComponents(year: 2026, month: 10, day: 3))!
        let late = cal.date(from: DateComponents(year: 2026, month: 10, day: 20))!
        let s1 = Period.start(containing: early)
        let s2 = Period.start(containing: late)
        #expect(cal.component(.month, from: s1) == 9 && cal.component(.day, from: s1) == 5)
        #expect(cal.component(.month, from: s2) == 10 && cal.component(.day, from: s2) == 5)
        #expect(Period.end(of: s2) == cal.date(from: DateComponents(year: 2026, month: 11, day: 5)))
    }

    // MARK: 連續記帳
    @Test func streakCountsFromYesterdayWhenTodayEmpty() {
        let days: Set<Date> = [day(-1), day(-2), day(-3)]
        #expect(Streak.current(days) == 3)
    }

    @Test func streakIncludesToday() {
        #expect(Streak.current([day(0), day(-1)]) == 2)
    }

    @Test func streakBreaksOnGap() {
        #expect(Streak.current([day(0), day(-2)]) == 1)
        #expect(Streak.current([day(-3)]) == 0)
    }

    @Test func longestStreak() {
        let days: Set<Date> = [day(-10), day(-9), day(-8), day(-7), day(-3), day(-2)]
        #expect(Streak.longest(days) == 4)
        #expect(Streak.longest([]) == 0)
    }
}
