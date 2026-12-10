# 夢境守望者：巨夢來襲
### Dream Warden: Nightmares Rising

3D 高速飛行 × 斬巨人 × Roguelite。
眠城是一座漂浮在雲海上的城市，中央的「夢燈塔」守護所有人的夢。今晚惡夢膨脹成巨夢，沿著五條大道走向燈塔。
你是守夢人「星羽」：射出月光絲勾住建築高速飛行，繞到巨夢背後，斬斷後頸的金色夢核。

**版本：** 1.0.0
**引擎：** Godot 4.7（Compatibility renderer）
**平台：** Web（主要 Demo）、Android、iOS、Windows、macOS（只有 Web 版有部署與實測，見 [docs/PLATFORM_TESTS.md](docs/PLATFORM_TESTS.md)）

---

## 遊玩

- **Web Demo：** https://yen2147.github.io/cosmic-customer-support/
- 第一次進入會先播一輪示範教學（電腦自己打一隻巨夢給你看），之後可以在標題或暫停選單重看。
- **電腦：** 滑鼠瞄準、按住左鍵射出月光絲（放開＝斬擊）、`WASD` 移動／繞行、右鍵或 `Shift` 閃避、`F` 鎖定、`Esc` 暫停。選夢紋時可以按 `1`／`2`／`3`。
- **手機：** 右半邊拖曳瞄準、「飛」按住射出月光絲、左搖桿移動、「閃避」、「鎖定開／關」。

## 玩法

| 系統 | 內容 |
|---|---|
| 飛行 | 月光絲勾住建築或巨夢，按住就被拉過去；星塵是飛行燃料 |
| 斬擊 | 從背後靠近夢核，外圈變綠時放開＝完美斬擊；正面會被擋 |
| 背後區 | 地面綠色扇形是巨夢的背後，紅色是正面；繞進背後會閃綠框、升起金色光柱 |
| 砍腳踝 | 高速劃過腳踝，巨夢跪下、後頸朝上，倒數圈顯示還剩多久 |
| 閃避 | 攻擊快打到你時畫面變慢變紅，這時按閃避＝完美閃避 |
| 夢紋（Roguelite） | 每過一波從 3 張夢紋選 1 張（14 種，可疊等級），整局有效 |
| 頭目：永夜之王 | 第 5 波。會跳躍震地、丟建築碎塊、背上長刺；先斬兩肩的夢核（斷臂）後頸才露出 |
| 夢晶（永久強化） | 過波、斷臂、淨化頭目、天亮都會得到夢晶，可以永久提升夢光上限、星塵回復、選夢紋時多一張卡 |

## 專案結構

| 路徑 | 內容 |
|---|---|
| `src/proto3d/` | 3D 遊戲本體：世界與城市（`world3d.gd`）、巨夢（`giant3d.gd`）、主角（`player3d.gd`）、HUD、夢紋、示範教學、畫面與輸入 |
| `src/ui/` | 根畫面、標題畫面、設定面板、介面主題 |
| `src/autoload/` | 設定、音訊、平台（安全區、縮放） |
| `tests/` | 3D 單元測試、機器人通關測試、示範教學測試、介面流程測試 |
| `tools/` | 測試、部署、截圖、效能剖析（`prof3d.gd`）腳本 |

## 開發

```bash
sh tools/check_scripts.sh     # 編譯檢查
sh tools/run_tests.sh         # 全部測試
sh tools/deploy_web.sh        # 測試 → 匯出 → 部署到 GitHub Pages
```

更多：[docs/BUILD.md](docs/BUILD.md)、[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)、[docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md)、[CHANGELOG.md](CHANGELOG.md)。

## 版權

只借用「勾索高速飛行、斬巨人弱點」這類通用玩法。角色、名稱、美術、音效、故事都是原創，所有模型都是程式產生的幾何形狀，沒有使用任何商業素材或其他作品的內容。字型：俐方體11號（Cubic 11，SIL OFL）。
