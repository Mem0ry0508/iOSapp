# 記帳小本 LittleLedger

一天一個大框框、輕鬆記錄每筆消費的 iOS 記帳 App。每一天是一個大框框，裡面列出當天的每一筆消費：分類、金額、一句吐槽。
**目前版本：原型 v0.1（iOS 課堂作業初版）**

SwiftUI + SwiftData + Swift Charts，需要 iOS 17 / Xcode 16 以上，只支援 iPhone（直向）。

## 怎麼開

1. 用 Xcode 開啟 `LittleLedger.xcodeproj`
2. 選一台 iPhone 模擬器（iOS 17+）或接上實機 → Run
3. 第一次啟動會自動放入範例資料（約 6 週，中間有幾段空白日）

實機：專案已預設 Team，若要換成別的帳號，到 target → Signing & Capabilities 修改。

## 畫面

| 位置 | 檔案 | 說明 |
|---|---|---|
| 首頁 | FeedView / MonthDonutCard | 上方月支出／月收入、支出分類圓餅圖、月結餘；一天一個大框框，**左滑可刪除**；標題點開選年月（或「全部」）；右上角切換**行事曆**與搜尋；左上角進「更多」；**左右滑**切到第二頁預算水波圓圈；眼睛鈕可隱藏餘額；每月起始日可自訂 |
| 行事曆模式 | StatsCalendarView | 月曆標出有紀錄的日子，點日期看當天支出／收入／結餘與明細（可左滑刪除），「回到今日」 |
| 新增記帳 | AddExpenseView | 「常用記錄」：選分類後一鍵帶入常用的備註與金額；支出／收入切換、16 種支出 + 9 種收入分類、計算機鍵盤、備註、照片、可補記過去日期、可選幣別 |
| 統計 | StatsView | 支出／收入／結餘 × 月／半年／年／自訂區間，與上一期比較（增減），圓餅圖、長條圖、分類明細（點進去看該分類每一筆） |
| 訊息中心（首頁鈴鐺） | MessageCenter | 依本機資料即時產生提醒：預算用量與超支、今天有沒有記、即將自動記帳的規律項目、與上期比較；有警示時鈴鐺顯示紅點 |
| 連續記帳 | StreakView | 連續天數、鼓勵語、月曆、「立即記帳」按鈕 |
| 更多 → 搜尋 | SearchView | 關鍵字搜尋，右上角篩選：分類、時間範圍、金額範圍 |
| 更多 → 分類管理 | CategoryManageView | 看所有分類與筆數；可新增／編輯／刪除自訂分類（名稱、圖示、顏色），可開智能排序 |
| 更多 → 預算 | Budget | 每月總預算＋各分類預算，進度條；首頁第二頁顯示當月剩餘預算 |
| 更多 → 規律記帳 | Recurring / RecurringViews | 房租、訂閱、薪水等固定收支：每天／每週／每月，次數或無限，開 App 時自動補記 |
| 更多 → 功能設定 | SettingsView（含主題色、CSV 匯出、`Theme.swift`） | 每週起始日、每月起始日、主要顯示貨幣與匯率（手動設定）、記帳提醒（本機通知）、密碼保護（Face ID／手機密碼）、智能分類排序、載入範例／清空 |

## 連續記帳的規則

不是手動打卡：**當天有新增至少一筆記帳，那天才算簽到**。
今天還沒記時，連續天數會從昨天往回算，不會馬上歸零（見 `Models.swift` 的 `Streak`）。

## 資料模型

`Expense`：amount、category、note、date、photoData（SwiftData）。收入或支出由分類決定。
`RecurringItem`：名稱、金額、分類、頻率、次數、下次日期（規律記帳）。

## 檔案結構

```
LittleLedger.xcodeproj
LittleLedger/                 ← 原始碼資料夾（與專案同步，新增檔案會自動加入）
├── LittleLedgerApp.swift     App 入口、ModelContainer
├── ContentView.swift         TabView、首次啟動載入範例資料
├── Models.swift              Expense、分類、Streak 計算
├── SampleData.swift          範例資料
├── FeedView.swift            首頁（一天一框、左滑刪除）
├── ExpenseRow.swift          單筆紀錄
├── MonthDonutCard.swift      首頁上方的月圓餅圖
├── StatsCalendarView.swift   行事曆模式
├── RecordList.swift          依日期分組的紀錄清單（分類頁、搜尋共用）
├── AddExpenseView.swift      新增記帳（分類格 + 計算機鍵盤）
├── StatsView.swift           統計圖表
├── StreakView.swift          連續記帳月曆
├── SearchView.swift          搜尋與篩選
├── CategoryManageView.swift  分類管理
├── Budget.swift              預算資料、水波圓圈、預算設定頁
├── Recurring.swift           規律記帳的資料與補記邏輯
├── RecurringViews.swift      規律記帳畫面
└── SettingsView.swift        功能設定、更多選單
```

## 還沒做（之後可以加）

收據 OCR 掃描與發票記帳、預算、多幣別、自訂／編輯分類、每月起始日、自訂統計區間、24 小時限動模式、雙人比拚、Widget。

## 沒有做的功能

- 發票載具／發票記帳：需串接財政部電子發票 API，課堂範圍外。

## 驗證說明

以上功能已在 Xcode 建置並於 iPhone 17 模擬器啟動，無編譯錯誤、啟動無當機；畫面與互動細節（含密碼保護、提醒通知）需在實機或模擬器手動確認。
