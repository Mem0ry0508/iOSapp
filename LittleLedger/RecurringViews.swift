import SwiftUI
import SwiftData

struct RecurringListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \RecurringItem.startDate, order: .reverse) private var items: [RecurringItem]
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]
    @State private var showAdd = false

    var body: some View {
        List {
            ForEach(items) { item in
                let info = item.category(customs)
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(info.color.opacity(0.18))
                            .frame(width: 38, height: 38)
                        Image(systemName: info.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(info.color)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.subheadline.weight(.semibold))
                        Text(item.ruleText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(item.isActive
                             ? "已記 \(item.generated) 次 · 下次 \(item.nextDate.formatted(.dateTime.month().day()))"
                             : "已結束 · 共記了 \(item.generated) 次")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Text((info.isIncome ? "+" : "-") + moneyIn(item.amount, code: item.currency))
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(info.isIncome ? Color.green : Color.primary)
                }
                .opacity(item.isActive ? 1 : 0.5)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        context.delete(item)
                        try? context.save()
                    } label: {
                        Label("刪除", systemImage: "trash")
                    }
                }
            }
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("還沒有規律記帳",
                                       systemImage: "repeat",
                                       description: Text("房租、訂閱費、薪水這類固定收支，設定一次就會自動記入。"))
            }
        }
        .navigationTitle("規律記帳")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            RecurringEditSheet()
        }
    }
}

struct RecurringEditSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var isIncome = false
    @State private var category: CategoryInfo = ExpenseCategory.rent.info
    @State private var currency = "TWD"
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]
    @State private var frequency: RecurrenceFrequency = .monthly
    @State private var weekday = 2
    @State private var dayOfMonth = 1
    @State private var unlimited = true
    @State private var limit = 12
    @State private var startDate = Date()
    @State private var errorMessage: String?

    private let weekdayNames = ["日", "一", "二", "三", "四", "五", "六"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("名稱（例如：房租）", text: $name)
                    HStack {
                        TextField("金額", text: $amountText)
                            .keyboardType(.decimalPad)
                        Picker("幣別", selection: $currency) {
                            ForEach(Currency.all) { item in
                                Text(item.code).tag(item.code)
                            }
                        }
                        .labelsHidden()
                    }
                }

                Section("收支分類") {
                    Picker("類型", selection: $isIncome) {
                        Text("支出").tag(false)
                        Text("收入").tag(true)
                    }
                    .pickerStyle(.segmented)

                    Picker("分類", selection: $category) {
                        ForEach(allCategoryInfos(isIncome: isIncome, customs: customs)) { item in
                            Label(item.title, systemImage: item.icon).tag(item)
                        }
                    }
                }

                Section("規律記帳時間") {
                    Picker("頻率", selection: $frequency) {
                        ForEach(RecurrenceFrequency.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if frequency == .weekly {
                        Picker("星期", selection: $weekday) {
                            ForEach(1...7, id: \.self) { day in
                                Text("週" + weekdayNames[day - 1]).tag(day)
                            }
                        }
                    }

                    if frequency == .monthly {
                        Stepper("每月 \(dayOfMonth) 日", value: $dayOfMonth, in: 1...31)
                    }

                    Toggle("無限次", isOn: $unlimited)
                    if !unlimited {
                        Stepper("共 \(limit) 次", value: $limit, in: 1...120)
                    }

                    DatePicker("開始日期", selection: $startDate, displayedComponents: .date)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("新增項目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("確認") { save() }
                }
            }
            .onChange(of: isIncome) { _, income in
                category = income ? ExpenseCategory.salary.info : ExpenseCategory.rent.info
            }
        }
    }

    private func save() {
        guard let amount = Double(amountText), amount > 0 else {
            errorMessage = "請輸入大於 0 的金額"
            return
        }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)

        let item = RecurringItem(name: title.isEmpty ? category.title : title,
                                 amount: amount,
                                 categoryID: category.id,
                                 currency: currency,
                                 frequency: frequency,
                                 weekday: weekday,
                                 dayOfMonth: dayOfMonth,
                                 limit: unlimited ? 0 : limit,
                                 startDate: startDate)
        context.insert(item)
        try? context.save()
        Recurring.run(in: context)
        dismiss()
    }
}
