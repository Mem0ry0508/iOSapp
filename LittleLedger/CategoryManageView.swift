import SwiftUI
import SwiftData

/// 分類管理：看所有分類與筆數、新增／編輯／刪除自訂分類，點分類看該分類的全部紀錄
struct CategoryManageView: View {
    @Environment(\.modelContext) private var context
    @Query private var all: [Expense]
    @Query(sort: \CustomCategory.sortIndex) private var customs: [CustomCategory]
    @AppStorage("smartSort") private var smartSort = false
    @State private var showIncome = false
    @State private var editing = false
    @State private var sheetTarget: CategoryEditTarget?

    private var list: [CategoryInfo] {
        sortedCategories(allCategoryInfos(isIncome: showIncome, customs: customs),
                         records: all,
                         smart: smartSort)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("類型", selection: $showIncome) {
                    Text("支出").tag(false)
                    Text("收入").tag(true)
                }
                .pickerStyle(.segmented)

                Toggle("智能分類排序", isOn: $smartSort)
                    .padding(.horizontal, 4)

                Text(editing ? "點自訂分類可以修改或刪除；內建分類不能刪除" : "點選分類，查看這個分類的所有帳務")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    ForEach(list) { item in
                        tile(item)
                    }

                    Button {
                        sheetTarget = CategoryEditTarget(existing: nil, isIncome: showIncome)
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 1.5, dash: [4]))
                                    .frame(width: 52, height: 52)
                                Image(systemName: "plus")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                            Text("新增分類")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(" ")
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("分類管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(editing ? "完成" : "編輯") {
                    editing.toggle()
                }
            }
        }
        .sheet(item: $sheetTarget) { target in
            CustomCategorySheet(target: target, allRecords: all)
        }
    }

    @ViewBuilder
    private func tile(_ item: CategoryInfo) -> some View {
        let custom = customs.first { "c:" + $0.uid == item.id }

        if editing {
            Button {
                if let custom {
                    sheetTarget = CategoryEditTarget(existing: custom, isIncome: custom.isIncome)
                }
            } label: {
                tileLabel(item)
                    .opacity(custom == nil ? 0.4 : 1)
                    .overlay(alignment: .topTrailing) {
                        if custom != nil {
                            Image(systemName: "pencil.circle.fill")
                                .foregroundStyle(Theme.accent)
                                .padding(4)
                        }
                    }
            }
            .buttonStyle(.plain)
            .disabled(custom == nil)
        } else {
            NavigationLink {
                RecordListView(title: item.title, filter: { $0.category == item })
            } label: {
                tileLabel(item)
            }
            .buttonStyle(.plain)
        }
    }

    private func tileLabel(_ item: CategoryInfo) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(item.color.opacity(0.2))
                    .frame(width: 52, height: 52)
                Image(systemName: item.icon)
                    .font(.system(size: 22))
                    .foregroundStyle(item.color)
            }
            Text(item.title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary)
            Text("\(all.filter { $0.category == item }.count) 筆")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

/// 要新增或編輯哪一個自訂分類
struct CategoryEditTarget: Identifiable {
    let id = UUID()
    let existing: CustomCategory?
    let isIncome: Bool
}

struct CustomCategorySheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var customs: [CustomCategory]

    let target: CategoryEditTarget
    let allRecords: [Expense]

    @State private var name: String
    @State private var icon: String
    @State private var hue: Double
    @State private var confirmDelete = false

    private let icons = [
        "fork.knife", "cup.and.saucer.fill", "cart.fill", "bag.fill", "tshirt.fill", "car.fill",
        "bus.fill", "tram.fill", "airplane", "bicycle", "house.fill", "bed.double.fill",
        "pawprint.fill", "book.fill", "graduationcap.fill", "gamecontroller.fill", "film.fill", "music.note",
        "figure.run", "dumbbell.fill", "cross.case.fill", "pills.fill", "heart.fill", "gift.fill",
        "phone.fill", "wifi", "bolt.fill", "drop.fill", "leaf.fill", "star.fill",
        "briefcase.fill", "creditcard.fill", "banknote.fill"
    ]

    private let hues: [Double] = [0.0, 0.06, 0.12, 0.2, 0.33, 0.45, 0.52, 0.6, 0.7, 0.78, 0.88, 0.95]

    init(target: CategoryEditTarget, allRecords: [Expense]) {
        self.target = target
        self.allRecords = allRecords
        _name = State(initialValue: target.existing?.name ?? "")
        _icon = State(initialValue: target.existing?.icon ?? "star.fill")
        _hue = State(initialValue: target.existing?.hue ?? 0.06)
    }

    private var preview: Color {
        Color(hue: hue, saturation: 0.62, brightness: 0.88)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("名稱") {
                    TextField(target.isIncome ? "例如：接案收入" : "例如：寵物", text: $name)
                }

                Section("圖示") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(icons, id: \.self) { symbol in
                            Button {
                                icon = symbol
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(icon == symbol ? preview.opacity(0.25) : Color.clear)
                                        .frame(width: 42, height: 42)
                                    Image(systemName: symbol)
                                        .font(.system(size: 20))
                                        .foregroundStyle(icon == symbol ? preview : Color.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("顏色") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(hues, id: \.self) { value in
                            Button {
                                hue = value
                            } label: {
                                Circle()
                                    .fill(Color(hue: value, saturation: 0.62, brightness: 0.88))
                                    .frame(width: 32, height: 32)
                                    .overlay {
                                        if abs(hue - value) < 0.001 {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if target.existing != nil {
                    Section {
                        Button("刪除這個分類", role: .destructive) {
                            confirmDelete = true
                        }
                    } footer: {
                        Text("用過這個分類的紀錄會改成「其他」。")
                    }
                }
            }
            .navigationTitle(target.existing == nil ? "新增分類" : "編輯分類")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .confirmationDialog("確定要刪除這個分類？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("刪除", role: .destructive) { delete() }
            }
        }
    }

    private func save() {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = target.existing {
            existing.name = title
            existing.icon = icon
            existing.hue = hue
        } else {
            let next = (customs.map { $0.sortIndex }.max() ?? 0) + 1
            context.insert(CustomCategory(name: title,
                                          icon: icon,
                                          hue: hue,
                                          isIncome: target.isIncome,
                                          sortIndex: next))
        }
        try? context.save()
        dismiss()
    }

    private func delete() {
        guard let existing = target.existing else { return }
        for record in allRecords where record.customCategory?.uid == existing.uid {
            record.customCategory = nil
        }
        context.delete(existing)
        try? context.save()
        dismiss()
    }
}
