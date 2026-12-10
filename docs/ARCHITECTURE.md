# 架構 Architecture（v1.0）

- `scenes/main.tscn` → `src/ui/main.gd`：根節點，切換畫面（`title`、`proto3d`）並放置設定面板。網址帶 `?3d` 或環境變數 `DREAM_3D=1` 時直接進遊戲。
- `src/ui/screens/title_screen.gd`：標題、示範教學入口、永久強化（夢晶）、設定。
- `src/proto3d/proto3d_screen.gd`：遊戲畫面。3D 畫在離屏 SubViewport，大小是螢幕真實像素（依畫質分級設上限，自動降畫質），HUD 疊在上面；處理觸控／鍵鼠輸入、暫停、選夢紋、結算。
- `src/proto3d/world3d.gd`：遊戲邏輯與場景。城市（五條巨夢大道，大道上沒有建築）、波次、斬擊判定、閃避、子彈時間、噴血特效、夢紋效果、夢晶存檔（`user://dream3d.cfg`）、載入預熱（先把所有材質與特效畫一次，避免網頁版中途編譯著色器卡頓）。
- `src/proto3d/giant3d.gd`：巨夢模型（零件合併成少量網格）、行走／排隊、攻擊、背後區扇形、金色光柱、跪下；頭目的跳躍、丟碎塊、背刺、斷臂。
- `src/proto3d/player3d.gd`：主角模型、月光絲物理、星塵。
- `src/proto3d/hud3d.gd`：所有 2D 介面（血條、準心、標記、閃避提示、頭目血條、浮動分數）。字形在載入時預先畫過，所有字都用固定尺寸，縮放動畫用變換矩陣。
- `src/proto3d/perks3d.gd`：夢紋資料與抽卡。
- `src/proto3d/demo3d.gd`：示範教學（電腦自己操作並顯示說明）。
- `src/proto3d/kit3d.gd`：著色器、共用材質、網格工具。
- `src/story/story_data.gd`：故事模式資料——角色（兩邊陣營）、三位可操作守夜人的能力、五個章節的波次設定與劇本、戰鬥中對話；章節進度存在 `user://dream3d.cfg` 的 `[story]`。
- `src/story/portrait.gd`：角色半身像（全部用程式畫，沒有外部素材）。
- `src/ui/screens/story_screen.gd`：劇情播放（背景、兩邊角色、打字機對話、跳過）。
- `src/ui/screens/chapters_screen.gd`：章節選擇、選角、人物檔案。

測試：`tests/unit3d.gd`（純邏輯）、`tests/proto3d_test.gd`（機器人實際打完整局；必須贏、只按住不放的機器人必須輸）、`tests/demo3d_test.gd`、`tests/ui_smoke.gd`。
