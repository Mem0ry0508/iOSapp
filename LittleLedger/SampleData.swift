import Foundation
import SwiftData

/// Demo 用範例資料：最近 12 天連續記帳，之後穿插幾天空白，方便展示 streak 與熱力圖
enum SampleData {
    private struct Template {
        let note: String
        let amount: Double
        let category: ExpenseCategory
    }

    private static let templates: [Template] = [
        Template(note: "趕作業必須先來一杯", amount: 150, category: .drink),
        Template(note: "趕末班車回宿舍", amount: 20, category: .transport),
        Template(note: "凌晨腦波弱買了新耳機", amount: 890, category: .shopping),
        Template(note: "學校旁邊的雞腿便當", amount: 95, category: .lunch),
        Template(note: "洗衣精特價，賺到", amount: 129, category: .daily),
        Template(note: "跟同學去看電影", amount: 320, category: .entertainment),
        Template(note: "手搖飲第三杯了…", amount: 65, category: .drink),
        Template(note: "樓下早餐店的蛋餅", amount: 45, category: .breakfast),
        Template(note: "衛生紙一次買太多", amount: 210, category: .daily),
        Template(note: "Switch 遊戲特賣忍不住", amount: 599, category: .digital),
        Template(note: "捷運加值", amount: 300, category: .transport),
        Template(note: "鹹酥雞配珍奶", amount: 180, category: .snack),
        Template(note: "趕報告前的晚餐", amount: 120, category: .dinner),
        Template(note: "新的筆記本，希望會認真寫", amount: 85, category: .shopping)
    ]

    /// 幾筆收入，讓月收入與結餘有東西可看
    private static let incomes: [(offset: Int, note: String, amount: Double, category: ExpenseCategory)] = [
        (2, "打工薪水", 18000, .salary),
        (8, "信用卡回饋", 86, .cashback),
        (20, "社團獎金", 1500, .bonus)
    ]

    private static let skippedOffsets: Set<Int> = [12, 19, 26, 31]

    static func insert(into context: ModelContext) {
        let cal = Calendar.current
        let today = Date().startOfDay
        var index = 0

        for offset in 0..<42 where !skippedOffsets.contains(offset) {
            let day = cal.date(byAdding: .day, value: -offset, to: today) ?? today
            let perDay = (offset % 3 == 0) ? 2 : 1

            for k in 0..<perDay {
                let t = templates[index % templates.count]
                index += 1

                let date: Date
                if offset == 0 {
                    // 今天的資料用「現在往前一點」，避免跑到未來時間
                    date = Date().addingTimeInterval(-Double(60 * (k + 1)))
                } else {
                    date = day.addingTimeInterval(Double((10 + k * 5) * 3600))
                }

                context.insert(Expense(amount: t.amount,
                                       category: t.category,
                                       note: t.note,
                                       date: date))
            }
        }
        for income in incomes {
            let day = cal.date(byAdding: .day, value: -income.offset, to: today) ?? today
            context.insert(Expense(amount: income.amount,
                                   category: income.category,
                                   note: income.note,
                                   date: day.addingTimeInterval(9 * 3600)))
        }
        try? context.save()
    }
}
