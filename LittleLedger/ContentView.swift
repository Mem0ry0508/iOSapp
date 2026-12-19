import SwiftUI
import SwiftData
import LocalAuthentication

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("didSeedDemo") private var didSeed = false
    @AppStorage("appLock") private var appLock = false
    @AppStorage("themeColor") private var themeColor = "orange"

    @State private var unlocked = false
    @State private var needsAuth = true

    var body: some View {
        TabView {
            FeedView()
                .tabItem { Label("首頁", systemImage: "rectangle.stack.fill") }

            StatsView()
                .tabItem { Label("統計", systemImage: "chart.pie.fill") }

            StreakView()
                .tabItem { Label("簽到", systemImage: "flame.fill") }
        }
        .tint(Theme.accent)
        .id(themeColor)
        .overlay {
            if appLock && !unlocked {
                lockScreen
            }
        }
        .onAppear {
            // 第一次啟動時自動放入範例資料，方便 demo
            if !didSeed {
                SampleData.insert(into: context)
                didSeed = true
            }
            Recurring.run(in: context)

            if appLock {
                authenticate()
            } else {
                unlocked = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                unlocked = false
                needsAuth = true
            case .active:
                Recurring.run(in: context)
                if appLock && needsAuth && !unlocked {
                    authenticate()
                }
            default:
                break
            }
        }
        .onChange(of: appLock) { _, isOn in
            // 剛開啟密碼保護時，不用馬上再解鎖一次
            if isOn { unlocked = true }
        }
    }

    private var lockScreen: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.accent)
                Text("記帳小本已鎖定")
                    .font(.headline)
                Button("解鎖") {
                    authenticate()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func authenticate() {
        needsAuth = false
        let auth = LAContext()
        var error: NSError?

        // 手機沒設定密碼時沒辦法驗證，直接放行
        guard auth.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            unlocked = true
            return
        }

        auth.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "解鎖記帳小本") { success, _ in
            DispatchQueue.main.async {
                if success { unlocked = true }
            }
        }
    }
}
