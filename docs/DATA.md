# 遊戲資料表 · Game Data

> 本檔由 `tools/gen_docs.gd` 從 `src/data/*.gd` 自動產生，請勿手動編輯。
> Generated from the game data — do not edit by hand.

## 工具 Tools（6 個）

| ID | 名稱 | English | 冷卻 Lv1/2/3（秒） | 說明 |
|---|---|---|---|---|
| `stamp` | 蓋章 | Stamp | 0.0/0.0/0.0 | 處理「蓋章」需求。升級：一次處理 2／3 個蓋章。 |
| `form` | 表格 | Form | 0.0/0.0/0.0 | 處理「表格」需求。升級：一次處理 2／3 張表格。 |
| `coffee` | 咖啡 | Coffee | 4.0/3.0/2.0 | 處理「咖啡」需求，並回復該客戶 25% 耐心。有冷卻時間。 |
| `apology` | 道歉 | Apology | 5.0/4.0/3.0 | 處理「道歉」需求，並讓其他客戶回復 15% 耐心。 |
| `transfer` | 轉接 | Transfer | 9.0/7.0/5.0 | 處理「轉接」需求。對不需要轉接的客戶使用＝直接把他轉走（不扣理智、也不得分）。VIP 和魔王不能轉。 |
| `reboot` | 重開機 | Reboot | 7.0/5.5/4.0 | 處理「重開機」需求，修好卡住的工具，崩壞 -10。 |

## 客戶 Customers（9 種）

| ID | 名稱 | English | 耐心（秒） | 需求數 | 分數倍率 | 特性 |
|---|---|---|---|---|---|---|
| `monday_clone` | 星期一分身 | Monday Clone | 11.0 | 2–3 | ×1.0 | 普通客戶，常常成群出現。 |
| `late_notice` | 遲到通知 | Late Notice | 6.0 | 1–2 | ×2.0 | 耐心超短，但分數 ×2。 |
| `intern` | 倒退實習生 | Regressing Intern | 13.0 | 2–2 | ×1.2 | 等越久，需求越多（每 5 秒 +1）。 |
| `printer` | 暴走印表機 | Rampaging Printer | 12.0 | 2–3 | ×1.4 | 到櫃台時會讓一個工具卡住 4 秒（重開機可修）。 |
| `yesterday` | 昨天的你 | Yesterday's You | 10.0 | 2–3 | ×1.3 | 需求和上一位客戶一模一樣。 |
| `shredder` | 碎紙機課長 | Shredder Manager | 13.0 | 3–4 | ×1.6 | 用錯工具，已完成的需求會被碎掉重來。 |
| `courier` | 跨次元快遞員 | Interdimensional Courier | 22.0 | 5–5 | ×3.0 | VIP：5 個需求要「依順序」處理，分數 ×3。 |
| `eternal_monday` | 永恆星期一 | The Eternal Monday | 20.0 | 4–5 | ×4.0 | 魔王：3 階段，每階段都要依順序處理；每過一階段會叫來分身。 |
| `trainee` | 受訓用假客戶 | Training Customer | 999.0 | 1–1 | ×1.0 |  |

## 辦公小物 Perks（19 個）

| ID | 名稱 | English | 稀有度 | 流派 | 效果 |
|---|---|---|---|---|---|
| `lanyard` | 無名識別證 | Blank ID Lanyard | starter | — | 每班結束後回復 3 理智。 |
| `auto_stamper` | 自動蓋章機 | Auto-Stamper | common | device | 每 6 秒自動幫一位客戶蓋一個章。 |
| `glitch_crystal` | 故障水晶 | Glitch Crystal | common | exploit | 每班開始崩壞 +40；崩壞 60 以上分數再 +25%。 |
| `lucky_cat` | 招財貓 | Lucky Cat | common | — | 每完成一位客戶多得 2 薪資。 |
| `overtime_clock` | 加班打卡鐘 | Overtime Clock | common | — | 每班時間 +10 秒。 |
| `smile` | 營業用微笑 | Service Smile | common | — | 每完成一位客戶回復 1 理智。 |
| `stamp_ink` | 印泥加量 | Extra Ink | common | enforce | 蓋章一次處理該客戶「所有」蓋章需求。 |
| `zen_plant` | 療癒盆栽 | Zen Plant | common | negotiate | 所有客戶耐心下降速度 -20%。 |
| `coffee_machine` | 咖啡機 | Coffee Machine | uncommon | device | 咖啡和道歉的冷卻時間減半。 |
| `combo_badge` | 連段徽章 | Combo Badge | uncommon | enforce | 連續處理倍率每次 +0.4（原本 +0.25）。 |
| `headphones` | 降噪耳機 | Noise-Cancel Headphones | uncommon | negotiate | 生氣離開的客戶只扣一半理智。 |
| `intern_helper` | 實習生小幫手 | Intern Helper | uncommon | device | 每 8 秒自動處理一個隨機需求。 |
| `rewrite_manual` | 現實改寫手冊 | Rewrite Manual | uncommon | exploit | 每班可以多改寫 1 次規則，改寫時多 1 個選項。 |
| `undo_sticker` | 防錯便利貼 | Undo Sticker | uncommon | negotiate | 每位客戶第一次用錯工具不算錯。 |
| `vip_card` | VIP 名片 | VIP Card | uncommon | — | VIP 和魔王的分數 ×1.5，耐心 +5 秒。 |
| `energy_drink` | 提神飲料 | Energy Drink | rare | — | 所有工具冷卻 -40%，但每班開始失去 4 理智。 |
| `extra_window` | 加開窗口 | Extra Window | rare | — | 櫃台多 1 個窗口：同時接待更多客戶，賺更多也更忙。 |
| `overclock_chip` | 超頻晶片 | Overclock Chip | rare | exploit | 用錯工具不再增加崩壞，改成崩壞會自己上升兩倍快。 |
| `speed_folder` | 加速檔案夾 | Speed Folder | rare | enforce | 在客戶耐心還剩一半以上時完成，分數再 ×1.5。 |

## 現實改寫 Reality Rewrites（6 條）

| ID | 名稱 | English | 效果 |
|---|---|---|---|
| `freeze` | 時間暫停 | Time Stop | 所有客戶耐心凍結 8 秒。 |
| `wild_stamp` | 萬用印章 | Wild Stamp | 接下來 12 秒，蓋章可以處理任何需求。 |
| `double_pay` | 雙倍薪水 | Double Pay | 本班剩下的時間分數 ×2。 |
| `calm` | 全員冷靜 | Everyone Calm | 所有客戶耐心回滿，本班耐心下降 -30%。 |
| `auto_reply` | 自動回覆 | Auto-Reply | 接下來 15 秒，每 2.5 秒自動處理一個需求。 |
| `mass_resolve` | 集體結案 | Mass Resolution | 櫃台前的一般客戶全部立刻滿意離開（魔王：完成 2 個需求）。 |

## 事件 Events（6 個）

- **自動販賣機要求加薪** `vending_raise` — 4 個選項；有跨局記憶變體
- **無止盡的會議** `endless_meeting` — 3 個選項
- **狗狗提出訴訟** `dog_lawsuit` — 3 個選項；有跨局記憶變體
- **影印機要求休假** `copier_vacation` — 2 個選項；有跨局記憶變體
- **未來的自己寄來辭職信** `future_resignation` — 3 個選項
- **主管要求補交十年前的報表** `ten_year_report` — 4 個選項

