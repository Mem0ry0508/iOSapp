import SwiftUI
import SwiftData

/// 連續記帳頁：只有「當天真的新增了記帳」才算簽到，沒有手動打卡
struct StreakView: View {
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var showAdd = false
    @State private var monthOffset = 0

    private let accent = Theme.accent
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    // MARK: 計算

    private var days: Set<Date> { Streak.loggedDays(expenses) }
    private var current: Int { Streak.current(days) }
    private var longest: Int { Streak.longest(days) }
    private var loggedToday: Bool { days.contains(Date().startOfDay) }

    private var message: String {
        if current > 0 && !loggedToday { return "今天還沒記帳，別讓連續中斷" }
        switch current {
        case 0: return "今天開始，記下第一筆吧"
        case 1: return "跨出第一步，好的開始是成功的一半"
        case 2...6: return "再撐一下，習慣正在養成"
        case 7...29: return "滿一週了，你超棒的"
        default: return "整整一個月，你是記帳達人"
        }
    }

    private var monthStart: Date {
        let cal = Calendar.current
        let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: .now)) ?? .now
        return cal.date(byAdding: .month, value: monthOffset, to: thisMonth) ?? thisMonth
    }

    /// 該月第一天前面要補幾格空白（週一開頭）
    private var leadingBlanks: Int {
        let weekday = Calendar.current.component(.weekday, from: monthStart)
        return (weekday + 5) % 7
    }

    private var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: monthStart)?.count ?? 30
    }

    // MARK: 畫面

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    hero
                    calendarCard
                    actionButton
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("連續記帳")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAdd) {
                AddExpenseView()
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.system(size: 44))
                .foregroundStyle(current > 0 ? accent : Color(.systemGray3))

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(current)")
                    .font(.system(size: 72, weight: .bold))
                    .monospacedDigit()
                Text("天")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("歷史最長 \(longest) 天")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var calendarCard: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    monthOffset -= 1
                } label: {
                    Image(systemName: "chevron.left")
                }

                Spacer()

                Text(monthStart.formatted(.dateTime.year().month(.wide)))
                    .font(.headline)

                Spacer()

                Button {
                    monthOffset += 1
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(monthOffset >= 0)
                .opacity(monthOffset >= 0 ? 0.25 : 1)
            }

            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { w in
                    Text(w)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(0..<(leadingBlanks + daysInMonth), id: \.self) { index in
                    if index < leadingBlanks {
                        Color.clear.frame(height: 40)
                    } else {
                        dayCell(day: index - leadingBlanks + 1)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func dayCell(day: Int) -> some View {
        let cal = Calendar.current
        let date = cal.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
        let logged = days.contains(date.startOfDay)
        let isToday = cal.isDateInToday(date)
        let isFuture = date.startOfDay > Date().startOfDay

        return ZStack {
            if logged {
                Circle().fill(accent)
            } else if isToday {
                Circle().stroke(accent, lineWidth: 1.5)
            }
            Text("\(day)")
                .font(.system(size: 16, weight: (logged || isToday) ? .semibold : .regular))
                .foregroundStyle(logged ? Color.white : (isFuture ? Color(.systemGray4) : Color.primary))
        }
        .frame(width: 36, height: 36)
        .frame(height: 40)
    }

    private var actionButton: some View {
        VStack(spacing: 8) {
            if loggedToday {
                Label("今天已完成記帳", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.green)
            }

            Button {
                showAdd = true
            } label: {
                Text("立即記帳")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}
