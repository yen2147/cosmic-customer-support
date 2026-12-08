# 宇宙客服中心：現實故障中
### Cosmic Customer Support: Reality Not Responding

荒謬職場 × 2D HD 像素 × 回合制卡牌 Roguelike。
你是「宇宙公共服務局」的新進客服，負責處理整個宇宙的客訴——包括「星期一太常出現」和「昨天想要退貨」。
利用規則漏洞串連卡牌，推高【現實崩壞指數】，在 100 時改寫這場戰鬥的物理定律。
而檔案櫃深處，有一份編號 **#000000** 的案件，狀態是「未建立」。

**版本：** 0.1.0（第一部門：時間管理部，可完整遊玩）
**引擎：** Godot 4.7（Compatibility renderer）
**平台：** Web（主要 Demo）、Android、iOS、Windows、macOS

---

## 遊玩

- **Web Demo：** https://yen2147.github.io/cosmic-customer-support/ （測試紀錄：[docs/PLATFORM_TESTS.md](docs/PLATFORM_TESTS.md)）
- 操作：點卡牌 → 點敵人（或拖曳）。鍵盤：`1-0` 選牌、`Tab` 切換目標、`Enter` 打出、`E` 結束回合、`Esc` 設定、`F11` 全螢幕
- 直式（手機）與橫式（桌面）自動切換版面

## 核心系統

| 系統 | 內容 |
|---|---|
| 戰鬥 | 60 HP、每回合 3 能量、抽 5 張、手牌上限 10，敵人意圖永遠可見 |
| 四大流派 | 強制執行（爆發）、協商談判（控制/保留）、系統漏洞（崩壞）、辦公裝置（自動化） |
| 案件訴求 | 每位敵人有一個可滿足的訴求，滿足後對方「保留中」並發獎金 |
| 現實崩壞 | 0–100；30/60/90 三階段效果，100 觸發【現實重寫】（12 條規則三選一） |
| 第一部門 | 32 張卡（26 張可收集）、6 種一般敵人、1 菁英、1 首領（永恆的星期一）、10 件遺物、6 個事件（含跨局記憶）、商店、休息、地圖 |

詳見 [docs/GDD.md](docs/GDD.md)。

## 開發

```bash
# 自動化測試（戰鬥模糊測試、決定性、存檔、整局模擬、流派平衡）
sh tools/run_tests.sh

# UI 冒煙測試（實際驅動每個畫面，直式與橫式）
godot --headless --path . -s res://tests/ui_smoke.gd

# 編譯檢查所有腳本
sh tools/check_scripts.sh

# 匯出 Web 並部署到 gh-pages
sh tools/deploy_web.sh

# 重新產生所有音效與音樂（原創，程式合成）
python3 tools/gen_audio.py
```

## 文件

| 文件 | 內容 |
|---|---|
| [docs/GDD.md](docs/GDD.md) | 遊戲設計 |
| [docs/DATA.md](docs/DATA.md) | 卡牌／敵人／遺物／規則／事件資料表（`godot --headless --path . -s res://tools/gen_docs.gd` 自動產生） |
| [docs/STORY.md](docs/STORY.md) | 世界觀、角色、案件 000000 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 技術架構與擴充方式 |
| [docs/BUILD.md](docs/BUILD.md) | 各平台建置、簽章與上架需求 |
| [docs/PLATFORM_TESTS.md](docs/PLATFORM_TESTS.md) | 平台測試紀錄 |
| [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) | 已知問題 |
| [CHANGELOG.md](CHANGELOG.md) | 版本歷史 |
| `docs/art/` | 所有像素美術匯出（4 倍 PNG） |

## 素材授權

- 程式、像素美術（程式內以字串定義）、音效、音樂：本專案原創
- 字型：[Cubic 11 俐方體11號](https://github.com/ACh-K/Cubic-11)，作者自訂免費授權，允許商業與非商業使用、修改與散布（全文：`assets/fonts/Cubic_11_LICENSE.txt`）
- 引擎：Godot Engine（MIT）
