import SwiftUI
import SwiftData
import PhotosUI

// MARK: - 計算機按鍵

private enum Key: Hashable {
    case digit(String)
    case op(String)
    case ac
    case back
    case ok
}

private let operators = "+-×÷"

/// 簡單的四則運算（先乘除後加減），格式錯誤回傳 nil
private func evaluate(_ text: String) -> Double? {
    var numbers: [Double] = []
    var ops: [Character] = []
    var current = ""

    for ch in text {
        if operators.contains(ch) {
            guard let value = Double(current) else { return nil }
            numbers.append(value)
            ops.append(ch)
            current = ""
        } else {
            current.append(ch)
        }
    }
    guard let last = Double(current) else { return nil }
    numbers.append(last)

    // 先處理 × ÷
    var reduced: [Double] = [numbers[0]]
    var addOps: [Character] = []
    for (i, op) in ops.enumerated() {
        let rhs = numbers[i + 1]
        switch op {
        case "×":
            reduced[reduced.count - 1] *= rhs
        case "÷":
            guard rhs != 0 else { return nil }
            reduced[reduced.count - 1] /= rhs
        default:
            addOps.append(op)
            reduced.append(rhs)
        }
    }

    // 再處理 + -
    var result = reduced[0]
    for (i, op) in addOps.enumerated() {
        result = (op == "+") ? result + reduced[i + 1] : result - reduced[i + 1]
    }
    return result
}

private func formatResult(_ value: Double) -> String {
    let rounded = (value * 100).rounded() / 100
    if rounded == rounded.rounded() {
        return String(Int(rounded))
    }
    var text = String(format: "%.2f", rounded)
    while text.hasSuffix("0") { text.removeLast() }
    return text
}

// MARK: - 新增記帳頁

struct AddExpenseView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var expression = ""
    @State private var category: CategoryInfo = ExpenseCategory.lunch.info
    @State private var currency = "TWD"
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]
    @State private var isIncome = false
    @Query private var allRecords: [Expense]
    @AppStorage("smartSort") private var smartSort = false
    @State private var note = ""
    @State private var date = Date()
    @State private var errorMessage: String?
    @State private var pickedItem: PhotosPickerItem?
    @State private var photoData: Data?

    private let accent = Theme.accent
    private let gap: CGFloat = 8
    private let keyHeight: CGFloat = 68

    private let keyColumns: [[Key]] = [
        [.digit("7"), .digit("4"), .digit("1"), .digit("00")],
        [.digit("8"), .digit("5"), .digit("2"), .digit("0")],
        [.digit("9"), .digit("6"), .digit("3"), .digit(".")],
        [.op("÷"), .op("×"), .op("+"), .op("-")]
    ]

    // MARK: 狀態判斷

    private var hasOperator: Bool {
        expression.contains { operators.contains($0) }
    }

    private var currentToken: String {
        if let index = expression.lastIndex(where: { operators.contains($0) }) {
            return String(expression[expression.index(after: index)...])
        }
        return expression
    }

    private var categoryList: [CategoryInfo] {
        sortedCategories(allCategoryInfos(isIncome: isIncome, customs: customs),
                         records: allRecords,
                         smart: smartSort)
    }

    private var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    private var canGoNextDay: Bool {
        date.startOfDay < Date().startOfDay
    }

    private var dateTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "yyyy/MM/dd EEEE"
        return (isToday ? "今日 " : "") + formatter.string(from: date)
    }

    // MARK: 畫面

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 22) {
                        ForEach(categoryList) { item in
                            categoryButton(item)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 24)
                }

                suggestionBar
                bottomPanel
            }
            .background(Color(.systemBackground))
            .navigationTitle("新增一筆")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .principal) {
                    Picker("類型", selection: $isIncome) {
                        Text("支出").tag(false)
                        Text("收入").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 160)
                }
            }
            .onChange(of: isIncome) { _, income in
                category = income ? ExpenseCategory.salary.info : ExpenseCategory.lunch.info
            }
            .onChange(of: pickedItem) { _, item in
                guard let item else { return }
                Task {
                    photoData = try? await item.loadTransferable(type: Data.self)
                }
            }
        }
    }

    // MARK: 常用記錄（智能備註）

    private struct Suggestion: Identifiable, Hashable {
        let note: String
        let amount: Double
        let currency: String
        var id: String { "\(note)|\(amount)|\(currency)" }
    }

    /// 這個分類最常出現的「備註＋金額」，最多 5 組
    private var suggestions: [Suggestion] {
        let mine = allRecords.filter { $0.category == category && !$0.note.isEmpty }
        let grouped = Dictionary(grouping: mine) {
            Suggestion(note: $0.note, amount: $0.amount, currency: $0.currency)
        }
        return grouped.sorted { $0.value.count > $1.value.count }
            .prefix(5).map { $0.key }
    }

    @ViewBuilder
    private var suggestionBar: some View {
        let items = suggestions
        if !items.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items) { item in
                        Button {
                            note = item.note
                            currency = item.currency
                            expression = item.amount.formatted(.number.precision(.fractionLength(0...2)).grouping(.never))
                        } label: {
                            Text("\(item.note) \(moneyIn(item.amount, code: item.currency))")
                                .font(.footnote)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(accent.opacity(0.14), in: Capsule())
                                .foregroundStyle(accent)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(Color(.systemBackground))
        }
    }

    private func categoryButton(_ item: CategoryInfo) -> some View {
        Button {
            category = item
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    if category == item {
                        Circle().fill(accent.opacity(0.18)).frame(width: 52, height: 52)
                    }
                    Image(systemName: item.icon)
                        .font(.system(size: 24))
                        .foregroundStyle(category == item ? accent : Color.primary)
                }
                .frame(width: 56, height: 56)

                Text(item.title)
                    .font(.footnote)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    // MARK: 下方面板

    private var bottomPanel: some View {
        VStack(spacing: 0) {
            Divider()

            infoBar
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(.systemBackground))

            Divider()

            VStack(spacing: 10) {
                dateSelector
                keypad
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(Color(.secondarySystemBackground))
        }
    }

    private var infoBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: category.icon)
                    .font(.title3)
                    .frame(width: 30)

                Menu {
                    ForEach(Currency.all) { item in
                        Button("\(item.code) \(item.name)") {
                            currency = item.code
                        }
                    }
                } label: {
                    Text(currency)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color(.systemGray5))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                Text(Currency.find(currency).symbol + (expression.isEmpty ? "0" : expression))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(Color(.systemGray4))
                    .frame(width: 1, height: 30)

                TextField("輸入備註", text: $note)
                    .font(.subheadline)
                    .frame(maxWidth: 130)

                PhotosPicker(selection: $pickedItem, matching: .images) {
                    if let data = photoData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 30, height: 30)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "photo.on.rectangle")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 30)
                    }
                }
            }

            HStack(spacing: 8) {
                Text(category.title)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())

                Spacer(minLength: 0)

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var dateSelector: some View {
        HStack {
            Button {
                shiftDay(-1)
            } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            HStack(spacing: 8) {
                Image(systemName: "calendar")
                Text(dateTitle)
                    .font(.subheadline.weight(.medium))
            }

            Spacer()

            Button {
                shiftDay(1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .opacity(canGoNextDay ? 1 : 0.25)
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: 鍵盤

    private var keypad: some View {
        HStack(alignment: .top, spacing: gap) {
            ForEach(0..<keyColumns.count, id: \.self) { column in
                VStack(spacing: gap) {
                    ForEach(keyColumns[column], id: \.self) { key in
                        keyButton(key)
                    }
                }
            }

            VStack(spacing: gap) {
                keyButton(.ac)
                keyButton(.back)
                okButton
            }
        }
    }

    private func keyButton(_ key: Key) -> some View {
        Button {
            press(key)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(isOperatorStyle(key) ? accent.opacity(0.15) : Color(.systemBackground))
                keyLabel(key)
            }
            .frame(maxWidth: .infinity)
            .frame(height: keyHeight)
        }
        .buttonStyle(.plain)
    }

    private var okButton: some View {
        Button {
            press(.ok)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(accent)
                Text(hasOperator ? "=" : "OK")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .frame(height: keyHeight * 2 + gap)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func keyLabel(_ key: Key) -> some View {
        switch key {
        case .digit(let text):
            Text(text)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.primary)
        case .op(let text):
            Text(text)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(accent)
        case .ac:
            Text("AC")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(accent)
        case .back:
            Image(systemName: "delete.left")
                .font(.system(size: 26))
                .foregroundStyle(accent)
        case .ok:
            EmptyView()
        }
    }

    private func isOperatorStyle(_ key: Key) -> Bool {
        switch key {
        case .op, .ac, .back: return true
        default: return false
        }
    }

    // MARK: 按鍵邏輯

    private func press(_ key: Key) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        errorMessage = nil

        switch key {
        case .digit(let text):
            inputDigit(text)
        case .op(let text):
            guard !expression.isEmpty else { return }
            if let last = expression.last, operators.contains(last) {
                expression.removeLast()
            }
            expression += text
        case .ac:
            expression = ""
        case .back:
            if !expression.isEmpty { expression.removeLast() }
        case .ok:
            confirm()
        }
    }

    private func inputDigit(_ text: String) {
        let token = currentToken

        if text == "." {
            if token.contains(".") { return }
            expression += token.isEmpty ? "0." : "."
            return
        }

        if text == "00" {
            if token.isEmpty || token == "0" { return }
        }

        if let dot = token.firstIndex(of: ".") {
            let decimals = token[token.index(after: dot)...].count
            if decimals + text.count > 2 { return }
        }

        if token == "0" {
            expression.removeLast()
            expression += text
            return
        }

        if token.count + text.count > 9 { return }
        expression += text
    }

    private func confirm() {
        if hasOperator {
            var cleaned = expression
            while let last = cleaned.last, operators.contains(last) {
                cleaned.removeLast()
            }
            if let value = evaluate(cleaned), value > 0 {
                expression = formatResult(value)
            } else {
                errorMessage = "金額要大於 0"
            }
            return
        }

        guard let value = Double(expression), value > 0 else {
            errorMessage = "請先輸入金額"
            return
        }
        save(amount: value)
    }

    private func shiftDay(_ offset: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: offset, to: date) else { return }
        if next.startOfDay > Date().startOfDay { return }
        date = next
    }

    private func save(amount: Double) {
        // 今天用現在時間；補記過去的日子用中午 12 點
        let saveDate: Date = isToday
            ? Date()
            : (Calendar.current.date(byAdding: .hour, value: 12, to: date.startOfDay) ?? date)

        let expense = Expense(amount: amount,
                              category: .otherExpense,
                              note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                              date: saveDate,
                              photoData: photoData,
                              currency: currency)
        expense.assign(category, customs: customs)
        context.insert(expense)
        try? context.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}
