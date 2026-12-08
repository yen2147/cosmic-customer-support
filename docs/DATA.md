# 遊戲資料表 · Game Data

> 本檔由 `tools/gen_docs.gd` 從 `src/data/*.gd` 自動產生，請勿手動編輯。
> Generated from the game data — do not edit by hand.

## 裝備 Gear（4 件）

| ID | 名稱 | English | 說明 |
|---|---|---|---|
| `blade` | 星光刃 | Starlight Blade | 飛過夢核時，速度要超過門檻才斬得開。升級：速度門檻降低（520→455→390）。 |
| `rope` | 月光絲 | Moonthread | 月光絲（鉤索）的射程與拉力。升級：勾得更遠、繞得更快。 |
| `tank` | 星塵瓶 | Stardust Vial | 衝刺和月光絲會消耗星塵。升級：容量更大、回復更快。 |
| `suit` | 夢織斗篷 | Dreamweave Cloak | 被巨夢打中時失去的夢光。升級：受到的傷害 -20%／-40%。 |

## 巨人 Giants（9 種）

| ID | 名稱 | English | 身高 | 走速 px/s | 弱點數 | 分數倍率 | 特性 |
|---|---|---|---|---|---|---|---|
| `monday_clone` | 失眠羊 | Sleepless Sheep | 330 | 34 | 2–3 | ×1.0 | 數不完的羊。最常見的巨夢，常成群出現。 |
| `late_notice` | 遲到鬧鐘 | Late Alarm | 280 | 62 | 1–2 | ×2.0 | 跑得超快，但星光 ×2。 |
| `intern` | 煩惱泡泡 | Worry Bubble | 320 | 30 | 2–2 | ×1.2 | 每 6 秒多長出一個夢核，越拖越麻煩。 |
| `printer` | 考卷魔像 | Exam Golem | 300 | 28 | 2–3 | ×1.4 | 會朝你丟紙團：被打中會失去夢光、斷開月光絲。 |
| `yesterday` | 昨日殘影 | Yesterday's Echo | 320 | 32 | 2–3 | ×1.3 | 夢核會忽隱忽現，看準時機。 |
| `shredder` | 鏽甲騎士 | Rusted Knight | 360 | 26 | 2–3 | ×1.6 | 裝甲夢核要斬 2 下、速度要更快；打中你會修好一個夢核。 |
| `courier` | 星座巨鯨 | Constellation Whale | 380 | 24 | 5–5 | ×3.0 | 星座巨獸：5 顆星核要「依編號順序」斬，星光 ×3、算 2 隻。 |
| `eternal_monday` | 永夜之王 | King of Endless Night | 560 | 11 | 4–5 | ×4.0 | 魔王：3 階段，每階段的星核都要依順序斬；每過一階段會召喚失眠羊。 |
| `trainee` | 練習用夢氣球 | Practice Dream Balloon | 330 | 0 | 1–1 | ×1.0 |  |

## 辦公小物 Perks（19 個）

| ID | 名稱 | English | 稀有度 | 流派 | 效果 |
|---|---|---|---|---|---|
| `lanyard` | 守夢人徽章 | Warden's Badge | starter | — | 每夜結束後回復 3 夢光。 |
| `auto_stamper` | 小星偶 | Little Star Puppet | common | device | 每 8 秒自動斬掉最靠近燈塔的巨夢一個夢核。 |
| `glitch_crystal` | 清醒水晶 | Lucid Crystal | common | exploit | 每夜開始夢境崩壞 +40；崩壞 60 以上星光再 +25%。 |
| `lucky_cat` | 招月貓 | Moon-Beckoning Cat | common | — | 每淨化一隻巨夢多得 3 月幣。 |
| `overtime_clock` | 延長的夜 | Lengthened Night | common | — | 每夜時間 +10 秒。 |
| `smile` | 晚安吻 | Goodnight Kiss | common | — | 每淨化一隻巨夢回復 1 夢光。 |
| `stamp_ink` | 流星碎片 | Meteor Shard | common | enforce | 速度超過門檻 1.6 倍的一斬＝暴擊，直接多斬 1 下並加分。 |
| `zen_plant` | 搖籃曲音盒 | Lullaby Music Box | common | negotiate | 所有巨夢走路速度 -20%。 |
| `coffee_machine` | 星塵泉 | Stardust Spring | uncommon | device | 星塵回復速度 ×2。 |
| `combo_badge` | 連星徽章 | Binary Star Badge | uncommon | enforce | 連斬倍率每斬 +0.25（原本 +0.15）。 |
| `headphones` | 燈塔護罩 | Lighthouse Ward | uncommon | negotiate | 巨夢撞上燈塔只扣一半夢光。 |
| `intern_helper` | 預知夢貓頭鷹 | Foresight Owl | uncommon | device | 巨夢攻擊的預警時間 +75%，紙團飛得更慢。 |
| `rewrite_manual` | 夢境改寫書 | Book of Rewrites | uncommon | exploit | 每夜可以多改寫 1 次夢境法則，改寫時多 1 個選項。 |
| `undo_sticker` | 幸運四葉草 | Four-Leaf Clover | uncommon | negotiate | 每夜第一次被打中不算。 |
| `vip_card` | 古老星圖 | Ancient Star Chart | uncommon | — | 星座巨獸和魔王的星光 ×1.5，走路速度 -25%。 |
| `energy_drink` | 熬夜星茶 | Midnight Star Tea | rare | — | 月光絲耗星塵 -40%、衝刺 -30%，但每夜開始失去 4 夢光。 |
| `long_rope` | 長尾月絲 | Long Moonthread | rare | — | 月光絲射程 +25%，拉力 +15%。 |
| `overclock_chip` | 失眠沙漏 | Sleepless Hourglass | rare | exploit | 被打中不再增加崩壞，改成崩壞會自己上升兩倍快。 |
| `speed_folder` | 彗尾羽毛 | Comet-Tail Feather | rare | enforce | 斬擊時飛得越快，星光越多（最多再 ×1.5）。 |

## 現實改寫 Reality Rewrites（6 條）

| ID | 名稱 | English | 效果 |
|---|---|---|---|
| `freeze` | 夢境凍結 | Frozen Dream | 所有巨夢凍結 8 秒（不走、不攻擊）。 |
| `low_gravity` | 順風之夢 | Tailwind Dream | 接下來 12 秒飛行速度 +40%，衝刺減速變慢，盡情飛！ |
| `double_pay` | 雙倍星光 | Double Starlight | 這一夜剩下的時間星光 ×2。 |
| `free_coffee` | 星塵湧泉 | Stardust Geyser | 接下來 15 秒衝刺和月光絲不耗星塵，而且門檻速度 -30%。 |
| `auto_reply` | 守護星群 | Guardian Stars | 接下來 15 秒，每 2.5 秒自動斬掉一個夢核。 |
| `mass_resolve` | 黎明一瞥 | Glimpse of Dawn | 場上每隻巨夢立刻失去 2 個夢核。 |

## 事件 Events（6 個）

- **許願販賣機在鬧脾氣** `vending_raise` — 4 個選項；有跨局記憶變體
- **永不散場的夢之茶會** `endless_meeting` — 3 個選項
- **夢遊的柴犬** `dog_lawsuit` — 3 個選項；有跨局記憶變體
- **印夢機想休假** `copier_vacation` — 2 個選項；有跨局記憶變體
- **來自明天的信** `future_resignation` — 3 個選項
- **老月要你背出守夢人誓詞** `ten_year_report` — 4 個選項

