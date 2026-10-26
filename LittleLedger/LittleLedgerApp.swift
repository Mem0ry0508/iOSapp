import SwiftUI
import SwiftData

@main
struct LittleLedgerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Expense.self, RecurringItem.self, CustomCategory.self, BudgetItem.self])
    }
}
