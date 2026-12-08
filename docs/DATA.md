# 遊戲資料表 · Game Data

> 本檔由 `tools/gen_docs.gd` 從 `src/data/*.gd` 自動產生，請勿手動編輯。
> Generated from the game data — do not edit by hand.

## 卡牌 Cards（32 張）

各類型數量：強制執行 8 · 協商談判 8 · 系統漏洞 7 · 辦公裝置 7 · 雜務 2

### 強制執行

| ID | 名稱 | English | 稀有度 | 費用 | 效果 | 升級後 |
|---|---|---|---|---|---|---|
| `coffee_splash` | 咖啡潑灑 | Coffee Splash | starter | 1 | 造成 6 傷害。 | [1] 造成 9 傷害。 |
| `red_warning` | 紅色警告 | Red Warning | common | 1 | 造成 7 傷害。給予 2【破綻】。 | [1] 造成 9 傷害。給予 3【破綻】。 |
| `approval_stamp` | 主管核准章 | Supervisor's Stamp | common | 2 | 造成 14 傷害。<br>【崩壞加成·異常】造成 6 傷害。 | [2] 造成 18 傷害。<br>【崩壞加成·異常】造成 6 傷害。 |
| `stapler_barrage` | 釘書機連射 | Stapler Barrage | common | 1 | 造成 3 傷害 3 次。 | [1] 造成 3 傷害 4 次。 |
| `deadline` | 最後期限 | Deadline | common | 0 | 造成 4 傷害。<br>【崩壞加成·異常】造成 4 傷害。 | [0] 造成 6 傷害。<br>【崩壞加成·異常】造成 4 傷害。 |
| `force_close` | 強制結案 | Force Close | uncommon | 2 | 造成 10 傷害。目標生命低於 40% 時傷害 x3。 | [2] 造成 13 傷害。目標生命低於 40% 時傷害 x3。 |
| `overtime_rage` | 加班怒氣 | Overtime Fury | uncommon | 1 | 獲得 2【幹勁】。<br>歸檔。 | [1] 獲得 3【幹勁】。<br>歸檔。 |
| `kpi_slam` | KPI 重擊 | KPI Slam | rare | 3 | 對所有敵人造成 12 傷害（本回合每打出 1 張卡 +3）。 | [3] 對所有敵人造成 16 傷害（本回合每打出 1 張卡 +3）。 |

### 協商談判

| ID | 名稱 | English | 稀有度 | 費用 | 效果 | 升級後 |
|---|---|---|---|---|---|---|
| `please_calm` | 請冷靜 | Please Calm Down | starter | 1 | 獲得 5 格擋。 | [1] 獲得 8 格擋。 |
| `call_back` | 我們會再通知您 | We'll Get Back To You | starter | 1 | 獲得 4 格擋。給予 1【疲憊】。 | [1] 獲得 6 格擋。給予 2【疲憊】。 |
| `transfer_supervisor` | 轉接主管 | Transferring You | common | 1 | 使敵人進入【保留中】。<br>歸檔。 | [0] 使敵人進入【保留中】。<br>歸檔。 |
| `not_in_contract` | 這不在合約內 | Not In The Contract | common | 1 | 獲得 6 格擋。獲得 5【反訴】。 | [1] 獲得 8 格擋。獲得 7【反訴】。 |
| `fine_print` | 附加條款 | Fine Print | common | 0 | 給予 1【疲憊】。給予 4【文書作業】。 | [0] 給予 2【疲憊】。給予 6【文書作業】。 |
| `lawyer_consult` | 喵律師諮詢 | Ask Attorney Meow | uncommon | 2 | 所有敵人獲得 2【疲憊】。獲得 11 格擋。 | [2] 所有敵人獲得 3【疲憊】。獲得 14 格擋。 |
| `please_hold` | 請稍候 | Please Hold | uncommon | 1 | 獲得 8 格擋。抽 1 張卡。 | [1] 獲得 11 格擋。抽 1 張卡。 |
| `class_action` | 集體訴訟 | Class Action | rare | 2 | 所有敵人獲得 4【文書作業】。所有敵人的【文書作業】加倍。<br>歸檔。 | [2] 所有敵人獲得 7【文書作業】。所有敵人的【文書作業】加倍。<br>歸檔。 |

### 系統漏洞

| ID | 名稱 | English | 稀有度 | 費用 | 效果 | 升級後 |
|---|---|---|---|---|---|---|
| `system_error` | 系統錯誤 | System Error | starter | 1 | 造成 4 傷害。崩壞值 +15。 | [1] 造成 6 傷害。崩壞值 +20。 |
| `permission_denied` | 權限不足 | Permission Denied | common | 1 | 造成 6 傷害。崩壞值 +10。<br>【崩壞加成·異常】造成 6 傷害。 | [1] 造成 8 傷害。崩壞值 +10。<br>【崩壞加成·異常】造成 6 傷害。 |
| `memory_leak` | 記憶體洩漏 | Memory Leak | common | 0 | 崩壞值 +10。抽 1 張卡。<br>歸檔。 | [0] 崩壞值 +15。抽 2 張卡。<br>歸檔。 |
| `reboot` | 重新開機 | Reboot | uncommon | 1 | 崩壞值 -30。抽 2 張卡。獲得 1 能量。 | [1] 崩壞值 -30。抽 3 張卡。獲得 1 能量。 |
| `error_404` | 未知錯誤 404 | Error 404 | uncommon | 1 | 造成 5 + 崩壞值/3 傷害。 | [1] 造成 6 + 崩壞值/2 傷害。 |
| `glitch_harvest` | 漏洞回收 | Bug Bounty | uncommon | 0 | 獲得 崩壞值/2 的格擋。<br>【崩壞加成·臨界】獲得 2 能量。 | [0] 獲得 崩壞值/2 的格擋。抽 1 張卡。<br>【崩壞加成·臨界】獲得 2 能量。 |
| `blue_screen` | 藍色畫面 | Blue Screen | rare | 2 | 崩壞值 +30。所有敵人失去格擋。所有敵人獲得 2【破綻】。<br>歸檔。 | [1] 崩壞值 +30。所有敵人失去格擋。所有敵人獲得 2【破綻】。<br>歸檔。 |

### 辦公裝置

| ID | 名稱 | English | 稀有度 | 費用 | 效果 | 升級後 |
|---|---|---|---|---|---|---|
| `vending_machine` | 自動販賣機 | Vending Machine | common | 1 | 設置：每 2 回合開始時，獲得 1 能量。<br>歸檔。 | [0] 設置：每 2 回合開始時，獲得 1 能量。<br>歸檔。 |
| `ergonomic_chair` | 人體工學椅 | Ergonomic Chair | common | 1 | 設置：回合結束時，獲得 5 格擋。獲得 3 格擋。<br>歸檔。 | [1] 設置：回合結束時，獲得 7 格擋。獲得 3 格擋。<br>歸檔。 |
| `reminder_bot` | 提醒機器人 | Reminder Bot | common | 1 | 設置：回合開始時，隨機敵人獲得 2【文書作業】。<br>歸檔。 | [1] 設置：回合開始時，隨機敵人獲得 3【文書作業】。<br>歸檔。 |
| `time_clock` | 打卡鐘 | Time Clock | common | 1 | 設置：回合結束時，崩壞值 +6。崩壞值 +5。<br>歸檔。 | [1] 設置：回合結束時，崩壞值 +9。崩壞值 +5。<br>歸檔。 |
| `copier` | 影印機 | Photocopier | uncommon | 2 | 設置：回合開始時，抽 1 張卡。<br>歸檔。 | [1] 設置：回合開始時，抽 1 張卡。<br>歸檔。 |
| `projector` | 會議室投影機 | Meeting Projector | uncommon | 2 | 設置：回合結束時，對所有敵人造成 5 傷害。<br>歸檔。 | [2] 設置：回合結束時，對所有敵人造成 7 傷害。<br>歸檔。 |
| `macro_script` | 巨集腳本 | Macro Script | rare | 1 | 立即觸發所有辦公裝置。抽 1 張卡。 | [0] 立即觸發所有辦公裝置。抽 1 張卡。 |

### 雜務

| ID | 名稱 | English | 稀有度 | 費用 | 效果 | 升級後 |
|---|---|---|---|---|---|---|
| `spam_mail` | 垃圾郵件 | Spam Mail | junk | 1 | 歸檔。<br>沒有任何效果。 | [1] 歸檔。<br>沒有任何效果。 |
| `shredded_doc` | 碎紙片 | Shredded Memo | junk | 0 | 無法打出。<br>回合結束時若在手中則歸檔。 | [0] 無法打出。<br>回合結束時若在手中則歸檔。 |

## 敵人 Enemies（9 種）

| ID | 名稱 | 案件 | HP | 行動 | 案件訴求（條件 → 滿足方式） |
|---|---|---|---|---|---|
| `trainee` | 受訓用假客戶<br>Training Customer | #0000 | 20–20 | 練習客訴（attack）、再練一次（attack） | 「」<br>→  |
| `late_notice` | 遲到通知<br>Late Notice | #0117 | 22–26 | 溫馨提醒（attack）、已逾期（debuff）、蓋上遲到章（attack） | 「這封信寄出時你還沒出生！請「準時」簽收！」<br>→ 一回合內用光所有能量 |
| `monday_clone` | 星期一分身<br>Monday Clone | #0001-B | 14–18 | 唉聲嘆氣（attack）、又是星期一（buff） | 「能不能讓今天快點過去……」<br>→ 單次造成 10 點以上傷害 |
| `intern` | 倒退實習生<br>Regressing Intern | #0233 | 26–30 | 鬧脾氣（attack）、哭鬧（debuff）、午睡（defend） | 「我需要有大人……不對，有「設備」監督我！」<br>→ 打出一張辦公裝置卡 |
| `printer` | 暴走印表機<br>Rampaging Printer | #0001 | 38–42 | 連續列印（attack）、卡紙（defend）、過熱（attack） | 「我已經印了三千份文件，為什麼沒有人來拿？！」<br>→ 一回合內打出 2 張協商談判卡 |
| `yesterday` | 昨日殘影<br>Lingering Yesterday | #0024 | 32–36 | 懷舊（defend）、後悔（attack）、重播（attack） | 「讓昨天結束吧……只要現實再鬆動一點點。」<br>→ 現實崩壞指數達到 40 |
| `shredder` | 時間碎紙機<br>Time Shredder | #0091 | 34–38 | 碎碎念（attack）、暖機（buff）、全力粉碎（attack） | 「餵我一份文件！什麼都好！最好是有 bug 的！」<br>→ 打出一張系統漏洞卡 |
| `courier` | 未來公文特派員<br>Courier From Next Week | #0000-F | 72–76 | 劇透（debuff）、提前送達（attack）、限時專送（attack） | 「現實太不穩定了！我的文件會被送到錯誤的時空！」<br>→ 回合結束時崩壞值 ≤ 29 |
| `eternal_monday` | 永恆星期一<br>The Eternal Monday | #0001-A | 170–170 | 鬧鐘轟炸（attack）、九點晨會（buff）、星期一憂鬱（debuff）、本週重來（buff）、還是星期一（attack）、無限加班（attack）、時間龜裂（buff） | 「我只是……想要一個週末。」<br>→ 一回合內打出 3 種不同類型的卡 |

### 遭遇組合 Encounters

- **easy**：late_notice ／ monday_clone + monday_clone ／ intern
- **normal**：printer ／ yesterday ／ shredder ／ late_notice + monday_clone ／ intern + late_notice ／ monday_clone + monday_clone + monday_clone
- **elite**：courier
- **boss**：eternal_monday

## 遺物 Relics（20 件）

| ID | 名稱 | English | 稀有度 | 效果 |
|---|---|---|---|---|
| `lanyard` | 無名識別證 | Blank ID Lanyard | starter | 戰鬥結束後回復 5 生命。<br>「員工資料不存在，但已完成到職程序。」 |
| `coffee_mug` | 員工馬克杯 | Staff Mug | common | 每場戰鬥第一回合 +1 能量。 |
| `stamp_pad` | 印泥盒 | Ink Pad | common | 每回合第一張強制執行卡 +3 傷害。 |
| `glitch_crystal` | 故障水晶 | Glitch Crystal | uncommon | 戰鬥開始時崩壞值 +25。 |
| `union_card` | 工會會員卡 | Union Card | uncommon | 戰鬥開始時，免費設置一台人體工學椅。 |
| `legal_pad` | 法律便條紙 | Legal Pad | common | 每當你讓敵人進入「保留中」，獲得 5 格擋。 |
| `overtime_form` | 加班申請單 | Overtime Form | uncommon | 回合結束時，每剩餘 1 能量獲得 4 格擋。 |
| `rewrite_manual` | 現實改寫手冊 | Rewrite Manual | rare | 現實重寫時多 1 個選項，並回復 6 生命。 |
| `paper_plane` | 紙飛機 | Paper Plane | common | 每當牌庫洗牌，對所有敵人造成 5 傷害。 |
| `speed_folder` | 加速檔案夾 | Speed Folder | uncommon | 攻擊傷害 +本回合已打出的卡牌張數。連打越多下越痛！ |
| `mouse_pad` | 防護滑鼠墊 | Guard Mousepad | uncommon | 回合開始時，格擋只會減半，不會歸零。 |
| `cactus` | 辦公室仙人掌 | Office Cactus | common | 每次獲得格擋，對隨機敵人造成 3 傷害。 |
| `overclock_chip` | 超頻晶片 | Overclock Chip | rare | 崩壞達【扭曲】（60）以上時，你的卡牌傷害 ×1.5。 |
| `error_log` | 錯誤日誌 | Error Log | common | 每回合開始時崩壞 +8。 |
| `extension_cord` | 延長線 | Extension Cord | rare | 所有裝置效果觸發 2 次。 |
| `smart_plug` | 智慧插座 | Smart Plug | common | 每打出一張辦公裝置卡：抽 1 張並獲得 4 格擋。 |
| `lucky_cat` | 招財貓 | Lucky Cat | common | 每場戰鬥勝利後多得 12 薪資。 |
| `combo_badge` | 連段徽章 | Combo Badge | rare | 「連續處理」提早 1 張觸發（第 2／4／6 張就有獎勵）。 |
| `energy_drink` | 提神飲料 | Energy Drink | rare | 每回合 +1 能量；但每回合開始失去 2 生命。 |
| `golden_stapler` | 黃金釘書機 | Golden Stapler | rare | 每回合打出第 3 張卡時，獲得 1 能量。 |

## 現實重寫規則 Rewrite Rules（12 條）

| ID | 名稱 | English | 適合流派 | 效果 |
|---|---|---|---|---|
| `violence_legal` | 暴力合法化 | Violence Legalized | enforce | 強制執行卡每次命中 +4 傷害。 |
| `defense_offense` | 防禦即攻擊 | Defense Is Offense | negotiate | 卡牌每給予格擋，對隨機敵人造成其一半的傷害。 |
| `free_lunch` | 免費午餐 | Free Lunch | any | 每回合打出的第一張卡費用為 0。 |
| `deja_vu` | 既視感 | Déjà Vu | any | 每回合打出的第一張卡，效果再結算一次。 |
| `paperwork_storm` | 文書風暴 | Paperwork Storm | negotiate | 每打出一張協商談判卡，所有敵人獲得 2 文書作業。 |
| `overclock` | 現實超頻 | Overclocked Reality | any | 每回合 +1 能量，但回合開始時失去 2 生命。 |
| `gravity_optional` | 重力改為選配 | Gravity Now Optional | negotiate | 回合開始時，保留一半的格擋。 |
| `infinite_coffee` | 無限續杯 | Bottomless Coffee | any | 每回合多抽 1 張卡。 |
| `automation_union` | 自動化工會 | Automation Union | device | 辦公裝置的效果觸發兩次。 |
| `counter_policy` | 反訴自動化 | Auto-Countersuit | negotiate | 每回合開始時獲得 4 反訴。 |
| `entropy_dividend` | 熵增紅利 | Entropy Dividend | exploit | 崩壞值每次上升時，對隨機敵人造成等量傷害。 |
| `weekend_mode` | 週末模式 | Weekend Mode | any | 敵人對你造成的傷害 -25%。 |

## 事件 Events（6 個）

- **自動販賣機要求加薪** `vending_raise` — 4 個選項；有跨局記憶變體
- **無止盡的會議** `endless_meeting` — 3 個選項
- **狗狗提出訴訟** `dog_lawsuit` — 3 個選項；有跨局記憶變體
- **影印機要求休假** `copier_vacation` — 2 個選項；有跨局記憶變體
- **未來的自己寄來辭職信** `future_resignation` — 3 個選項
- **主管要求補交十年前的報表** `ten_year_report` — 4 個選項

