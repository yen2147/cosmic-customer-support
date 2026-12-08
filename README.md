# 夢境守望者：巨夢來襲
### Dream Warden: Nightmares Rising

高空飛行斬夢 × 2.5D HD 像素 × Roguelite。
眠城是一座漂浮在雲海上的城市，中央的「夢燈塔」守護所有人的夢。今晚燈塔的鏡片裂了，全城的惡夢膨脹成巨夢，從四面八方走向燈塔。
你是三百年來第一位新的守夢人「星羽」，醒來時什麼都不記得，只記得一個數字：**第零號夢**。

**版本：** 0.9.0（第一章「裂光之夜」，12 夜，可完整遊玩）
**引擎：** Godot 4.7（Compatibility renderer）
**平台：** Web（主要 Demo）、Android、iOS、Windows、macOS

---

## 遊玩

- **Web Demo：** https://yen2147.github.io/cosmic-customer-support/ （測試紀錄：[docs/PLATFORM_TESTS.md](docs/PLATFORM_TESTS.md)）
- 操作：左手在畫面任意處拖曳＝360° 飛行；右手「衝刺」（自動瞄準附近夢核）與按住「月光絲」（勾住巨夢繞圈）。
- 鍵盤：`WASD`／方向鍵飛行、`空白鍵`／`J` 衝刺、`Shift`／`K` 月光絲、`Esc` 暫停
- 直式（手機）與橫式（桌面）自動切換版面

## 核心系統

| 系統 | 內容 |
|---|---|
| 飛行斬夢 | 2400×2400 的漂浮城市，2.5D 高空透視。速度夠快時穿過巨夢身上的「夢核」就能斬斷，斬光就淨化 |
| 心流連斬 | 每斬一顆夢核就立刻刷新衝刺並回一點星塵；淨化後掉落星之碎片；每 10 連段發動「流星爆發」 |
| 夢境崩壞 | 0–100；30 亂流、60 星光 ×1.5、90 ×2，100 觸發【改寫夢境】（三選一夢境法則） |
| 四種流派 | 搖籃歌者（20%）、星偶師（40%）、流星劍士（60%）、清醒夢者（80%） |
| 第一章 | 12 夜的地圖：巨夢來襲、星座巨獸、夢中奇遇、墨墨的夜市攤、燈塔小憩，最後是「永夜之王」 |

詳見 [docs/STORY.md](docs/STORY.md) 與 [docs/DATA.md](docs/DATA.md)。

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

# 重新產生角色像素圖、城市地面與城市配置（原創，程式繪製）
python3 tools/gen_sprites.py
python3 tools/gen_city.py
```

## 文件

| 文件 | 內容 |
|---|---|
| [docs/GDD.md](docs/GDD.md) | 遊戲設計 |
| [docs/DATA.md](docs/DATA.md) | 卡牌／敵人／遺物／規則／事件資料表（`godot --headless --path . -s res://tools/gen_docs.gd` 自動產生） |
| [docs/STORY.md](docs/STORY.md) | 世界觀、角色、第零號夢 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 技術架構與擴充方式 |
| [docs/BUILD.md](docs/BUILD.md) | 各平台建置、簽章與上架需求 |
| [docs/PLATFORM_TESTS.md](docs/PLATFORM_TESTS.md) | 平台測試紀錄 |
| [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) | 已知問題 |
| [CHANGELOG.md](CHANGELOG.md) | 版本歷史 |
| `docs/art/` | 所有像素美術匯出（4 倍 PNG） |

## 素材授權

- 程式、像素美術（程式內以字串定義）、城市地面圖（tools/gen_city.py 程式繪製）、音效、音樂：本專案原創
- 字型：[Cubic 11 俐方體11號](https://github.com/ACh-K/Cubic-11)，作者自訂免費授權，允許商業與非商業使用、修改與散布（全文：`assets/fonts/Cubic_11_LICENSE.txt`）
- 引擎：Godot Engine（MIT）
