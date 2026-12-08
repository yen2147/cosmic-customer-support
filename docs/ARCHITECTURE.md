# 技術架構 Architecture

Godot 4.7 · GDScript · Compatibility renderer（OpenGL 3.3 / ES 3.0 / WebGL 2）

## 分層

```
src/data/      純資料：cards / enemies / relics / events / story / loc（文字與在地化）
src/core/      純邏輯（RefCounted，不依賴場景樹，可在測試中直接 new）
  battle.gd      戰鬥引擎：回合、效果結算、意圖、訴求、崩壞、重寫、事件串流
  modifier.gd    規則修飾器基底（hooks）——重寫規則與遺物共用
  rewrites.gd    12 條現實重寫規則（Modifier 子類）
  run_state.gd   單局狀態：地圖、牌組、遺物、金錢、事件、存讀檔資料
  map_gen.gd     分支地圖生成（不交叉、保證商店/菁英）
  rng.gd         可重現亂數（seed + tag 派生，自製 Fisher-Yates）
  bot.gd         自動遊玩 AI（測試與平衡模擬用）
  save_system.gd 原子寫入 JSON（tmp → rename）、錯誤日誌
src/autoload/  Platform（版面/平台偵測/安全區）、Audio（匯流排/音效池）、Game（流程/存檔/設定）
src/art/       pixel_art.gd：字串像素矩陣 → Texture（自動描邊、快取、閃光/殘影模式）
src/ui/        UI 工具、畫面（screens/）、元件（widgets/）、故障著色器
tests/         run_tests.gd（邏輯）、test_run.gd（整局/平衡）、ui_smoke.gd（實際驅動 UI）
tools/         測試、編譯檢查、部署、音訊生成、文件生成腳本
```

## 關鍵設計決策

1. **戰鬥核心與表現完全分離。** `Battle` 只改狀態，並輸出事件字典陣列（`{"t": "damage", ...}`）。
   `battle_screen.gd` 用 `take_events()` 取得事件並逐一播放動畫。因此：
   - 戰鬥可以 headless 跑數千場模糊測試。
   - UI 永遠不會改變結果。
   - 新增動畫不會碰到規則。
2. **規則不寫死在戰鬥腳本中。** 卡牌效果是資料（`{"op": "damage", "amount": 6}`），由通用的 `_resolve()` 解譯。
   會改變規則的東西（重寫規則、遺物）都是 `Modifier` 的子類。它們透過 hooks 介入：
   `card_cost`、`outgoing_damage`、`incoming_damage`、`draw_bonus`、`on_card_played`、`on_rewrite` 等。
   新增一條規則 = 新增一個類別，不需改 `battle.gd`。
3. **決定性。**
   - 所有亂數都來自 `Rng.derive(seed, tag)`，例如地圖、每場戰鬥、獎勵各自有獨立的流。
   - 不使用 `Array.shuffle()` 或全域 `randi()`。
   - 加權抽選依排序後的 key 迭代。
   - 同一 seed，在任何平台都會得到同一局。
4. **存檔。**
   - `user://run.json`（單局）、`user://meta.json`（跨局旗標、線索、紀錄）、`user://settings.json`。
   - 全部帶 `version` 欄位，以原子寫入（先寫 tmp 再 rename）。
   - 讀檔時 `_normalize()` 修正 JSON 把 int 變 float 的問題。
   - 存檔記錄 `in_node` 與 `pending_rewards`。中途關閉後會回到正確節點：戰鬥從該場第一回合重來；事件結果不會重複套用。
   - 存檔時機：
     - 每個節點進出時。
     - 視窗關閉、App 進入背景、失去焦點時。
5. **版面。**
   - 直式 720×1280、橫式 1280×720 的邏輯解析度。
   - 使用 `canvas_items` + `expand`，視窗比例改變時切換 `content_scale_size`，畫面在 `layout_changed` 時重建。
   - UI 縮放（85–130%）以縮小邏輯解析度實現。
   - 行動裝置套用安全區（瀏海/手勢列）。
6. **錯誤處理。**
   - 戰鬥內警告（例如效果結算超過上限）寫入 `user://error_log.txt`，不會讓遊戲崩潰。
   - 存檔損毀時回到標題並提示。
   - 早期的焦點/暫停通知不會覆寫尚未載入的進度（`save_meta` 防護）。

## 新增內容

| 想新增 | 改哪裡 |
|---|---|
| 卡牌 | `src/data/cards.gd` 加一筆；需要新效果時在 `battle.gd::_resolve` 加一個 `op`，並在 `loc.gd::describe_effects` 加文字 |
| 敵人 | `src/data/enemies.gd`（行動、AI、訴求）＋ `pixel_art.gd` 精靈＋ `ENCOUNTERS` |
| 重寫規則 / 遺物 | `rewrites.gd` / `relics.gd`：INFO 一筆 + Modifier 子類 + `make()` 一行 |
| 事件 | `src/data/events.gd`；選項效果由 `run_state.gd::apply_effects` 解譯 |
| 新部門 | 新的 enemies/encounters/events 資料 + 地圖主題；核心不動 |

每次修改後執行 `sh tools/run_tests.sh`。測試會檢查：
- 每張卡都有描述且沒有未替換的 `%d`。
- 每個敵人的意圖與實際行動一致。
- 數千場戰鬥不會卡住，也不會同時勝敗。
- 存檔往返不失真，同 seed 結果相同。
