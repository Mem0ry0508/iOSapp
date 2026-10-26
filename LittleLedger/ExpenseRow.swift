import SwiftUI

/// 一天的框框裡的「一筆消費」
struct ExpenseRow: View {
    let expense: Expense

    private var subtitle: String {
        let time = expense.date.formatted(date: .omitted, time: .shortened)
        return expense.note.isEmpty ? time : time + " · " + expense.note
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(expense.category.color.opacity(0.18))
                    .frame(width: 38, height: 38)
                Image(systemName: expense.category.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(expense.category.color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            if let data = expense.photoData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Text((expense.isIncome ? "+" : "-") + moneyIn(expense.amount, code: expense.currency))
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(expense.isIncome ? Color.green : Color.primary)
        }
        .padding(.vertical, 2)
    }
}
