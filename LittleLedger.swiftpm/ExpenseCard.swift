import SwiftUI

/// 動態牆上的一則「消費貼文」
struct ExpenseCard: View {
    let expense: Expense

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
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
                    Text(expense.date.formatted(date: .omitted, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(money(expense.amount))
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
            }

            if let data = expense.photoData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 160)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            HStack(alignment: .top, spacing: 6) {
                Text(expense.note.isEmpty ? "（沒有吐槽）" : expense.note)
                    .font(.subheadline)
                    .foregroundStyle(expense.note.isEmpty ? .tertiary : .secondary)
                Spacer(minLength: 8)
                Text(expense.mood.emoji)
                    .font(.title3)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
