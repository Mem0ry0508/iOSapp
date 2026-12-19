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
    @AppStorage("monthStartDay") private var monthStartDay = 1
    @AppStorage("mainCurrency") private var mainCurrency = "TWD"
    @AppStorage("reminderOn") private var reminderOn = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 21 * 60
    @AppStorage("appLock") private var appLock = false
    @AppStorage("smartSort") private var smartSort = false
    @AppStorage("themeColor") private var themeColor = "orange"
    @Query private var allExpenses: [Expense]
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
                Picker("每月起始日", selection: $monthStartDay) {
                    ForEach(1...28, id: \.self) { day in
                        Text("\(day) 日").tag(day)
                    }
                }

                Picker("每週起始日", selection: $mondayFirst) {
                    Text("週一").tag(true)
                    Text("週日").tag(false)
                }

                Toggle("記帳提醒", isOn: $reminderOn)
                if reminderOn {
                    DatePicker("提醒時間", selection: reminderTime, displayedComponents: .hourAndMinute)
                }

                Picker("主要顯示貨幣", selection: $mainCurrency) {
                    ForEach(Currency.all) { item in
                        Text("\(item.code) \(item.name) \(item.symbol)").tag(item.code)
                    }
                }

                NavigationLink("匯率設定") {
                    RatesView()
                }
            }

            Section {
                Toggle("密碼保護", isOn: $appLock)
                Toggle("智能分類排序", isOn: $smartSort)
            } header: {
                Text("偏好設定")
            } footer: {
                Text("密碼保護開啟後，每次從背景回到 App 都要用 Face ID 或手機密碼解鎖。智能分類排序會把常用的分類排在前面。")
            }

            Section("外觀") {
                Picker("主題色", selection: $themeColor) {
                    ForEach(Theme.options, id: \.key) { option in
                        Text(option.name).tag(option.key)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section {
                LabeledContent("版本", value: "1.0 (1)")
                NavigationLink("隱私說明") {
                    PrivacyInfoView()
                }
            } header: {
                Text("關於")
            }

            Section("資料") {
                ShareLink(item: CSVExport.make(from: allExpenses),
                          preview: SharePreview("記帳小本匯出.csv")) {
                    Label("匯出全部紀錄 (CSV)", systemImage: "square.and.arrow.up")
                }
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
                BudgetView()
            } label: {
                Label("預算", systemImage: "target")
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

/// 匯率設定：1 單位外幣 = 多少新台幣（離線使用，需要時自己更新）
struct RatesView: View {
    @State private var texts: [String: String] = [:]

    private var foreign: [Currency] {
        Currency.all.filter { $0.code != "TWD" }
    }

    var body: some View {
        Form {
            Section {
                ForEach(foreign) { item in
                    HStack {
                        Text("1 \(item.code) =")
                        TextField("匯率", text: binding(for: item))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("TWD")
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("統計時，外幣紀錄會用這裡的匯率換成新台幣再加總。App 不會自動更新匯率。")
            }

            Section {
                Button("全部還原成預設匯率", role: .destructive) {
                    UserDefaults.standard.removeObject(forKey: "currencyRates")
                    texts = [:]
                }
            }
        }
        .navigationTitle("匯率設定")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(for item: Currency) -> Binding<String> {
        Binding(
            get: {
                texts[item.code] ?? Currency.rate(for: item.code).formatted(.number.precision(.fractionLength(0...4)))
            },
            set: { newValue in
                texts[item.code] = newValue
                guard let value = Double(newValue), value > 0 else { return }
                var rates = Currency.customRates
                rates[item.code] = value
                UserDefaults.standard.set(rates, forKey: "currencyRates")
            }
        )
    }
}


/// App 內的隱私說明（上架時隱私權政策的內容）
struct PrivacyInfoView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("資料只存在你的手機")
                    .font(.title3.bold())
                Text("記帳小本不需要註冊帳號，也沒有伺服器。你輸入的金額、分類、備註、照片與設定，都只儲存在這支手機裡，不會上傳，也不會分享給任何人。")
                Text("權限用途")
                    .font(.title3.bold())
                Text("• Face ID：只用來在開啟密碼保護時解鎖 App。\n• 通知：只用來在你設定的時間提醒記帳。\n• 照片：只讀取你自己挑選的照片，附在該筆紀錄上。")
                Text("匯出與刪除")
                    .font(.title3.bold())
                Text("你可以在「功能設定」匯出全部紀錄為 CSV，也可以隨時清空全部紀錄。刪除 App 會一併刪除手機裡的資料。")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("隱私說明")
        .navigationBarTitleDisplayMode(.inline)
    }
}
