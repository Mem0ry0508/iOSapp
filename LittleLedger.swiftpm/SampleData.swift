import Foundation
import SwiftData

/// Demo 用範例資料：最近 12 天連續記帳，之後穿插幾天空白，方便展示 streak 與熱力圖
enum SampleData {
    private struct Template {
        let note: String
        let amount: Double
        let category: ExpenseCategory
        let mood: Mood
    }

    private static let templates: [Template] = [
        Template(note: "趕作業必須先來一杯", amount: 150, category: .food, mood: .sad),
        Template(note: "趕末班車回宿舍", amount: 20, category: .transport, mood: .ok),
        Template(note: "凌晨腦波弱買了新耳機", amount: 890, category: .shopping, mood: .angry),
        Template(note: "學校旁邊的雞腿便當", amount: 95, category: .food, mood: .happy),
        Template(note: "洗衣精特價，賺到", amount: 129, category: .home, mood: .happy),
        Template(note: "跟同學去看電影", amount: 320, category: .fun, mood: .happy),
        Template(note: "手搖飲第三杯了…", amount: 65, category: .food, mood: .sad),
        Template(note: "衛生紙一次買太多", amount: 210, category: .home, mood: .ok),
        Template(note: "Switch 遊戲特賣忍不住", amount: 599, category: .fun, mood: .angry),
        Template(note: "捷運加值", amount: 300, category: .transport, mood: .ok),
        Template(note: "鹹酥雞配珍奶", amount: 180, category: .food, mood: .sad),
        Template(note: "新的筆記本，希望會認真寫", amount: 85, category: .shopping, mood: .ok)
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
                                       mood: t.mood,
                                       note: t.note,
                                       date: date))
            }
        }
        try? context.save()
    }
}
