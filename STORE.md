# 上架準備（App Store Connect）

## 已完成（在專案裡）
- Bundle ID：`com.mem0ry.littleledger`，版本 1.0 (1)，iOS 17+，只支援 iPhone 直向
- App 圖示 1024×1024（`Assets.xcassets/AppIcon`）
- 隱私清單 `PrivacyInfo.xcprivacy`：不追蹤、不蒐集資料；宣告使用 UserDefaults（原因碼 CA92.1）
- 類別：財經（`LSApplicationCategoryType`）；加密聲明：`ITSAppUsesNonExemptEncryption = NO`
- Face ID 用途說明；App 內「隱私說明」頁
- 單元測試 11 個

## 上架文案（草稿）
- 名稱：記帳小本
- 副標題：一天一個框，輕鬆養成記帳習慣
- 描述：記帳小本讓你用最少的步驟記下每一筆收支。每天的紀錄集中在一個框裡，支援 25 種分類與自訂分類、11 種幣別、每月預算、規律記帳、搜尋、統計圖表與連續記帳日曆。資料只存在你的手機，可用 Face ID 上鎖，也能匯出 CSV。
- 關鍵字：記帳,收支,預算,理財,日曆,帳本,花費,存錢

## 還需要你做（我無法代做）
1. Apple Developer Program 付費帳號，在 App Store Connect 建立 App 記錄
2. 隱私權政策網址（可把 App 內「隱私說明」文字放到一個公開網頁）
3. 用 6.9 吋 iPhone 模擬器重拍上架截圖
4. Xcode：Product → Archive → 上傳 → TestFlight 測試 → 送審
