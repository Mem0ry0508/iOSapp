import SwiftUI
import SwiftData
import UserNotifications

/// 每天固定時間的記帳提醒（本機通知）
enum Reminder {
    static func apply(enabled: Bool, minutes: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["dailyReminder"])
        guard enabled else { return }

        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "記帳小本"
            content.body = "今天記帳了嗎？花一分鐘記下來，連續天數才不會中斷。"

            var time = DateComponents()
            time.hour = minutes / 60
            time.minute = minutes % 60
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)

            center.add(UNNotificationRequest(identifier: "dailyReminder", content: content, trigger: trigger))
        }
    }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("weekStartsMonday") private var mondayFirst = true
    @AppStorage("reminderOn") private var reminderOn = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 21 * 60
    @AppStorage("appLock") private var appLock = false
    @AppStorage("smartSort") private var smartSort = false
    @State private var confirmClear = false

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(byAdding: .minute, value: reminderMinutes, to: Date().startOfDay) ?? Date()
            },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                reminderMinutes = (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
            }
        )
    }

    var body: some View {
        Form {
            Section("記帳設定") {
                Picker("每週起始日", selection: $mondayFirst) {
                    Text("週一").tag(true)
                    Text("週日").tag(false)
                }

                Toggle("記帳提醒", isOn: $reminderOn)
                if reminderOn {
                    DatePicker("提醒時間", selection: reminderTime, displayedComponents: .hourAndMinute)
                }

                LabeledContent("主要顯示貨幣", value: "TWD 新台幣 $")
            }

            Section {
                Toggle("密碼保護", isOn: $appLock)
                Toggle("智能分類排序", isOn: $smartSort)
            } header: {
                Text("偏好設定")
            } footer: {
                Text("密碼保護開啟後，每次從背景回到 App 都要用 Face ID 或手機密碼解鎖。智能分類排序會把常用的分類排在前面。")
            }

            Section("資料") {
                Button("載入範例資料") {
                    SampleData.insert(into: context)
                }
                Button("清空全部紀錄", role: .destructive) {
                    confirmClear = true
                }
            }
        }
        .navigationTitle("功能設定")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: reminderOn) { _, _ in
            Reminder.apply(enabled: reminderOn, minutes: reminderMinutes)
        }
        .onChange(of: reminderMinutes) { _, _ in
            Reminder.apply(enabled: reminderOn, minutes: reminderMinutes)
        }
        .confirmationDialog("確定要清空全部紀錄？這個動作無法復原。",
                            isPresented: $confirmClear,
                            titleVisibility: .visible) {
            Button("清空", role: .destructive) {
                try? context.delete(model: Expense.self)
                try? context.save()
            }
        }
    }
}

/// 左上角選單頁：搜尋、分類管理、規律記帳、設定
struct MoreView: View {
    var body: some View {
        List {
            NavigationLink {
                SearchView()
            } label: {
                Label("搜尋收支", systemImage: "magnifyingglass")
            }
            NavigationLink {
                CategoryManageView()
            } label: {
                Label("分類管理", systemImage: "square.grid.2x2")
            }
            NavigationLink {
                RecurringListView()
            } label: {
                Label("規律記帳", systemImage: "repeat")
            }
            NavigationLink {
                SettingsView()
            } label: {
                Label("功能設定", systemImage: "gearshape")
            }
        }
        .navigationTitle("更多")
        .navigationBarTitleDisplayMode(.inline)
    }
}
