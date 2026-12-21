# R5 最小接線測試專案（尚未在 Godot 執行）

1. 解壓完整 R5 ZIP，Godot 4.6 Project Manager → Import，選根目錄 `project.godot`。
2. 等待 import，按 F5；不需複製檔案或手動修改專案解析度。使用原版 addons 和預設函數。
3. 方向鍵移動，R 重開，J 攻擊附近敵人。面板測 F2–F7、F10/F11、數值 +/-，以及 Spawn/Invincibility 按鈕。先開無敵以便長時間檢查行為，再關閉並重新碰撞驗證死亡。
4. 依根 README 第 7 節及 REVIEW_R5.md 驗收。測試場景不是動態通過的證據。

若要在自己的空白專案重建範例，複製 addons 與 `examples/clean_host/`（保留此相對路徑），設定 viewport 1800×950、window override 1260×665、stretch canvas_items，開啟 `examples/clean_host/gwo_example_main.tscn`。

勿將交付根目錄 project.godot 覆蓋到自己的遊戲。本例僅有幾何圖形、玩家輸入、碰撞、R、J 等 Host 邏輯，GWO 行為與 Provider 均來自 addons。無牆 RigidBody2D、單場景；不支援有牆/HP 等其他物理與規則。

R5 範例 Main 使用 configure_full；Player 真實 body_entered 直接使用 blocks_player_hit()。另有 full_wiring_test.gd 驗證碰撞 ON/OFF 的候選自動測試。

R5 範例 Area2D 玩家不提供 get_current_velocity()；完整路線會自動取樣，移動時可從 get_wiring_report() 的 prediction_source/prediction_velocity 確認。
