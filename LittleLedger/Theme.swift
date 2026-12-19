import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// 主題色：存在 UserDefaults（key: themeColor），預設橘色
enum Theme {
    static let options: [(key: String, name: String, color: Color)] = [
        ("orange", "橘", .orange),
        ("blue", "藍", .blue),
        ("green", "綠", .green),
        ("pink", "粉", .pink),
        ("purple", "紫", .purple)
    ]

    static var accent: Color {
        let key = UserDefaults.standard.string(forKey: "themeColor") ?? "orange"
        return options.first { $0.key == key }?.color ?? .orange
    }
}

/// 匯出成 CSV（用 Excel / Numbers 開啟；開頭加 BOM 避免中文亂碼）
struct CSVExport: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { item in
            Data(("\u{FEFF}" + item.text).utf8)
        }
    }

    static func make(from expenses: [Expense]) -> CSVExport {
        func esc(_ s: String) -> String {
            "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        var lines = ["日期,類型,分類,金額,幣別,新台幣金額,備註"]
        for e in expenses.sorted(by: { $0.date < $1.date }) {
            lines.append([
                formatter.string(from: e.date),
                e.isIncome ? "收入" : "支出",
                esc(e.category.title),
                String(e.amount),
                e.currency,
                String(e.baseAmount),
                esc(e.note)
            ].joined(separator: ","))
        }
        return CSVExport(text: lines.joined(separator: "\n"))
    }
}
