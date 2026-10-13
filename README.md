# 記帳小本 LittleLedger

像滑動態貼文一樣記帳的 iOS App。每一天是一個大框框，裡面列出當天的每一筆消費：分類、金額、一句吐槽。
**目前版本：原型 v0.1（iOS 課堂作業初版）**

SwiftUI + SwiftData + Swift Charts，需要 iOS 17 / Xcode 16 以上，只支援 iPhone（直向）。

## 怎麼開

1. 用 Xcode 開啟 `LittleLedger.xcodeproj`
2. 選一台 iPhone 模擬器（iOS 17+）或接上實機 → Run
3. 第一次啟動會自動放入範例資料（約 6 週，中間有幾段空白日）

實機：專案已預設 Team，若要換成別的帳號，到 target → Signing & Capabilities 修改。

## 畫面

| Tab | 檔案 | 說明 |
|---|---|---|
| 動態牆 | FeedView / ExpenseRow | 週／月花費卡片 + 一天一個大框框（日期、當天總額、當天每筆消費）；**左滑任一筆即可刪除**；右下角 + 新增；右上角選單可載入範例或清空 |
| 新增記帳 | AddExpenseView | 上方選分類，下方計算機鍵盤（支援 + − × ÷）；可選備註、照片，可補記過去的日期 |
| 統計 | StatsView | 週／月切換與前後期間、分類甜甜圈圖、每日長條圖 |
| 連續記帳 | StreakView | 連續天數、鼓勵語、月曆（有記帳的日子亮起）、「立即記帳」按鈕 |

## 連續記帳的規則

不是手動打卡：**當天有新增至少一筆記帳，那天才算簽到**。
今天還沒記時，連續天數會從昨天往回算，不會馬上歸零（見 `Models.swift` 的 `Streak`）。

## 資料模型

`Expense`：amount、category、note、date、photoData（SwiftData）

## 檔案結構

```
LittleLedger.xcodeproj
LittleLedger/                 ← 原始碼資料夾（與專案同步，新增檔案會自動加入）
├── LittleLedgerApp.swift     App 入口、ModelContainer
├── ContentView.swift         TabView、首次啟動載入範例資料
├── Models.swift              Expense、分類、Streak 計算
├── SampleData.swift          範例資料
├── FeedView.swift            動態牆（一天一框、左滑刪除）
├── ExpenseRow.swift          一天框框裡的單筆消費
├── AddExpenseView.swift      新增記帳（分類格 + 計算機鍵盤）
├── StatsView.swift           統計圖表
└── StreakView.swift          連續記帳月曆
```

## 還沒做（之後可以加）

收據 OCR 掃描、支出／收入切換、自訂分類、24 小時限動模式、雙人比拚、Widget、提醒通知。
