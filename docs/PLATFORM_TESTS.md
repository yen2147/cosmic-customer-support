# 平台測試紀錄 Platform Test Records

只記錄實際執行過的測試。「未測試」就是沒有測。

## 正式 Web Demo

**https://yen2147.github.io/cosmic-customer-support/**

部署方式：`tools/deploy_web.sh` → `gh-pages` 分支 → GitHub Pages。

## 測試紀錄（v0.2.0，2026-12-08）

| 平台 | 環境 | 結果 | 實際測試內容 |
|---|---|---|---|
| Web（正式網址） | Claude 內建瀏覽器，模擬手機 375×812 | ✅ 通過 | 新標題畫面、開始值班、略過劇情、地圖目標欄、進入戰鬥、教學第 1 步出現。AudioContext 狀態為 running，戰鬥音樂（27.8 秒）播完後自動重新開始（循環正常） |
| Web（本機） | 同上 | ✅ 通過 | 教學 1→3 步、點卡放大預覽、再點一次打出（敵人 30→24、能量 3→2） |
| macOS 視窗截圖巡覽 | `tools/shots.gd`，375×812 與 1280×720 | ✅ 通過 | 標題、劇情、地圖、戰鬥、選牌放大、結案印章、獎勵、商店、茶水間、事件、設定、結算、新人手冊，0 SCRIPT ERROR |
| iPhone Safari／Android Chrome 真機 | — | ⚠️ 未測試 | 仍需要真機確認字級與聲音（iPhone 靜音開關會讓 Web 無聲） |

## 測試紀錄（v0.1.0，2026-12-08）

| 平台 | 環境 | 結果 | 實際測試內容 |
|---|---|---|---|
| Web（正式網址） | Claude 內建瀏覽器（Chromium），桌面視窗 | ✅ 通過 | 網址回應 200、wasm MIME 正確、載入到標題、開始值班、劇情對白與略過、地圖自動捲到起點列、進入戰鬥、點卡＋點敵人打出（敵人 26→20 HP、能量 3→2） |
| Web（本機） | 同上，模擬手機 375×812 直式 | ✅ 通過 | 直式標題、繼續值班（存檔恢復）、直式戰鬥版面、崩壞條文字、長卡名自動縮字 |
| Web（本機） | 同上，橫式 800×600 | ✅ 通過 | 戰鬥打出卡牌、結束回合、敵人行動動畫、下一回合重抽 |
| Android | Android 15（API 35）arm64 模擬器，1080×2400 | ✅ 通過 | debug APK 安裝與啟動（GLES 3.1 Compatibility）、依系統語言自動切到英文、觸控點擊、拖曳出牌、結束回合與敵人攻擊（60→52）、Home 鍵進背景後存檔保留、戰鬥中返回鍵開暫停選單、標題畫面返回鍵離開、logcat 0 個 SCRIPT ERROR |
| macOS | Apple M4，macOS 15（Darwin 24.6） | ✅ 啟動通過 | Universal zip 解壓後執行，OpenGL 4.1（Metal）Compatibility，連續執行 8 秒，0 錯誤（只看 log，未截圖檢查畫面） |
| Windows | — | ⚠️ 未測試 | 已匯出 PE32+ x86-64 GUI exe，但沒有 Windows 機器或 Wine |
| iOS | — | ❌ 無法匯出 | 需要 Apple Developer Team ID 與完整版 Xcode（見 BUILD.md） |
| iPhone Safari | — | ⚠️ 未測試 | 沒有實體 iPhone；Web 版已使用無執行緒建置與觸控模擬滑鼠，理論上可以運作，需要真機確認 |
| Android Chrome（實機） | — | ⚠️ 未測試 | 只在模擬器上測過原生 APK，Web 版尚未在 Android Chrome 上開過 |

## 自動化測試（每次修改都會跑）

| 測試 | 指令 | v0.1.0 結果 |
|---|---|---|
| 邏輯／整局／平衡 | `sh tools/run_tests.sh` | 8015 checks 通過，0 失敗 |
| 戰鬥模糊測試 | 同上（隨機與貪婪策略各 275 場） | 0 卡死、0 負能量、0 同時勝敗，意圖與實際行動 100% 一致 |
| 整局模擬 | 同上（30 局） | 全部完成，無例外 |
| 流派平衡（大樣本） | `BALANCE_N=150 sh tools/run_tests.sh` | 強制 42%／協商 44%／漏洞 33%／裝置 45% |
| UI 冒煙測試 | `godot --headless --path . -s res://tests/ui_smoke.gd` | 標題→地圖→戰鬥→獎勵→（切直式）→地圖→商店→休息→事件→結果→標題，0 SCRIPT ERROR |
| 腳本編譯 | `sh tools/check_scripts.sh` | 全部通過 |

## 需要真機驗證的項目

1. iPhone Safari：
   - 載入時間。
   - 第一次點擊後是否有聲音。
   - 安全區與瀏海。
   - 縮放手勢不會誤觸。
2. Android Chrome：觸控拖曳出牌、全螢幕。
3. 低階手機上的效能：程序背景每幀重繪，必要時可降頻。
4. 內建瀏覽器的預覽面板被節流到 2 fps，所以這次無法量測 Web 版的真實幀率與動畫時長。
