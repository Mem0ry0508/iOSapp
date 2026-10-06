import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("didSeedDemo") private var didSeed = false

    var body: some View {
        TabView {
            FeedView()
                .tabItem { Label("動態牆", systemImage: "rectangle.stack.fill") }

            StatsView()
                .tabItem { Label("統計", systemImage: "chart.pie.fill") }

            StreakView()
                .tabItem { Label("簽到", systemImage: "flame.fill") }
        }
        .tint(.orange)
        .onAppear {
            // 第一次啟動時自動放入範例資料，方便 demo
            if !didSeed {
                SampleData.insert(into: context)
                didSeed = true
            }
        }
    }
}
