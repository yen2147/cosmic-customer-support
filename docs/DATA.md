# 遊戲資料表 · Game Data

> 本檔由 `tools/gen_docs.gd` 從 `src/data/*.gd` 自動產生，請勿手動編輯。
> Generated from the game data — do not edit by hand.

## 裝備 Gear（4 件）

| ID | 名稱 | English | 說明 |
|---|---|---|---|
| `blade` | 印章刃 | Stamp Blade | 飛過弱點時，速度要超過門檻才砍得動。升級：速度門檻降低（520→455→390）。 |
| `rope` | 識別證繩 | Lanyard Rope | 繩索射程與拉力。升級：射程更遠、拉得更快。 |
| `tank` | 咖啡保溫瓶 | Coffee Flask | 按住拉繩會消耗咖啡。升級：容量更大、回復更快。 |
| `suit` | 抗壓西裝 | Stress Suit | 被巨人打到時失去的理智。升級：受到的傷害 -20%／-40%。 |

## 巨人 Giants（9 種）

| ID | 名稱 | English | 身高 | 走速 px/s | 弱點數 | 分數倍率 | 特性 |
|---|---|---|---|---|---|---|---|
| `monday_clone` | 星期一分身 | Monday Clone | 330 | 34 | 2–3 | ×1.0 | 普通巨人，常常成群出現。 |
| `late_notice` | 遲到通知 | Late Notice | 280 | 62 | 1–2 | ×2.0 | 走得超快，但分數 ×2。 |
| `intern` | 倒退實習生 | Regressing Intern | 320 | 30 | 2–2 | ×1.2 | 每 6 秒長出一個新弱點，快點解決。 |
| `printer` | 暴走印表機 | Rampaging Printer | 300 | 28 | 2–3 | ×1.4 | 會朝你發射紙團：被打中會斷繩。 |
| `yesterday` | 昨天的你 | Yesterday's You | 320 | 32 | 2–3 | ×1.3 | 弱點會忽隱忽現，看準時機。 |
| `shredder` | 碎紙機課長 | Shredder Manager | 360 | 26 | 2–3 | ×1.6 | 裝甲弱點要砍 2 下、速度要更快；打中你會修復一個弱點。 |
| `courier` | 跨次元快遞員 | Interdimensional Courier | 380 | 24 | 5–5 | ×3.0 | VIP：5 個弱點要「依編號順序」砍，分數 ×3、算 2 個業績。 |
| `eternal_monday` | 永恆星期一 | The Eternal Monday | 560 | 11 | 4–5 | ×4.0 | 魔王：3 階段，每階段弱點都要依順序砍；每過一階段會叫來分身。 |
| `trainee` | 訓練用氣球巨人 | Training Balloon | 330 | 0 | 1–1 | ×1.0 |  |

## 辦公小物 Perks（19 個）

| ID | 名稱 | English | 稀有度 | 流派 | 效果 |
|---|---|---|---|---|---|
| `lanyard` | 無名識別證 | Blank ID Lanyard | starter | — | 每班結束後回復 3 理智。 |
| `auto_stamper` | 自動蓋章機 | Auto-Stamper | common | device | 每 8 秒自動砍掉最靠近客服中心的巨人一個弱點。 |
| `glitch_crystal` | 故障水晶 | Glitch Crystal | common | exploit | 每班開始崩壞 +40；崩壞 60 以上分數再 +25%。 |
| `lucky_cat` | 招財貓 | Lucky Cat | common | — | 每解決一個巨人多得 3 薪資。 |
| `overtime_clock` | 加班打卡鐘 | Overtime Clock | common | — | 每班時間 +10 秒。 |
| `smile` | 營業用微笑 | Service Smile | common | — | 每解決一個巨人回復 1 理智。 |
| `stamp_ink` | 印泥加量 | Extra Ink | common | enforce | 速度超過門檻 1.6 倍的一刀＝暴擊，直接多砍 1 下並加分。 |
| `zen_plant` | 療癒盆栽 | Zen Plant | common | negotiate | 所有巨人走路速度 -20%。 |
| `coffee_machine` | 咖啡機 | Coffee Machine | uncommon | device | 咖啡回復速度 ×2。 |
| `combo_badge` | 連段徽章 | Combo Badge | uncommon | enforce | 連段倍率每刀 +0.25（原本 +0.15）。 |
| `headphones` | 降噪耳機 | Noise-Cancel Headphones | uncommon | negotiate | 巨人走到客服中心只扣一半理智。 |
| `intern_helper` | 實習生小幫手 | Intern Helper | uncommon | device | 巨人攻擊的預警時間 +50%，紙團飛得更慢。 |
| `rewrite_manual` | 現實改寫手冊 | Rewrite Manual | uncommon | exploit | 每班可以多改寫 1 次規則，改寫時多 1 個選項。 |
| `undo_sticker` | 防錯便利貼 | Undo Sticker | uncommon | negotiate | 每班第一次被打中不算。 |
| `vip_card` | VIP 名片 | VIP Card | uncommon | — | VIP 和魔王的分數 ×1.5，走路速度 -25%。 |
| `energy_drink` | 提神飲料 | Energy Drink | rare | — | 拉繩不耗咖啡的時間多 40%（耗量 -40%），但每班開始失去 4 理智。 |
| `long_rope` | 伸縮識別證 | Retractable Badge | rare | — | 繩索射程 +25%，拉力 +15%。 |
| `overclock_chip` | 超頻晶片 | Overclock Chip | rare | exploit | 被打中不再增加崩壞，改成崩壞會自己上升兩倍快。 |
| `speed_folder` | 加速檔案夾 | Speed Folder | rare | enforce | 飛行速度越快，分數越高（最多再 ×1.5）。 |

## 現實改寫 Reality Rewrites（6 條）

| ID | 名稱 | English | 效果 |
|---|---|---|---|
| `freeze` | 時間暫停 | Time Stop | 所有巨人凍結 8 秒（不走、不攻擊）。 |
| `low_gravity` | 失重順風 | Zero-G Tailwind | 接下來 12 秒飛行速度 +40%，衝刺減速變慢 |
| `double_pay` | 雙倍薪水 | Double Pay | 本班剩下的時間分數 ×2。 |
| `free_coffee` | 無限咖啡 | Bottomless Coffee | 接下來 15 秒拉繩不耗咖啡，而且門檻速度 -30%。 |
| `auto_reply` | 自動回覆 | Auto-Reply | 接下來 15 秒，每 2.5 秒自動砍掉一個弱點。 |
| `mass_resolve` | 集體結案 | Mass Resolution | 場上每個巨人立刻失去 2 個弱點。 |

## 事件 Events（6 個）

- **自動販賣機要求加薪** `vending_raise` — 4 個選項；有跨局記憶變體
- **無止盡的會議** `endless_meeting` — 3 個選項
- **狗狗提出訴訟** `dog_lawsuit` — 3 個選項；有跨局記憶變體
- **影印機要求休假** `copier_vacation` — 2 個選項；有跨局記憶變體
- **未來的自己寄來辭職信** `future_resignation` — 3 個選項
- **主管要求補交十年前的報表** `ten_year_report` — 4 個選項

