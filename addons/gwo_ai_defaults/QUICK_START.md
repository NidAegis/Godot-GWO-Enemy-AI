# R6 組員接線手冊：完整功能路線（先看本檔）

## 0. 先確認適用範圍
Godot 4.6、單一無牆 2D 場景、RigidBody2D 敵人、由套件生成敵人。Player 可為 Area2D、CharacterBody2D 或 RigidBody2D。已有的遊戲規則仍歸 Host。原 P26 的面板配置適合 1800×950；其他視窗需實機確認面板及額外按鈕不遮住遊戲。此版本尚未實機驗收。**若你的敵人已使用 CharacterBody2D、有牆導航、既有不可替換的移動父類別，或場上預放敵人，本手冊不承諾直接套用；請交由套件作者評估，不要讓組員自行補寫 GWO 策略。**

先解壓 ZIP → Godot Import 根目錄 `project.godot` → F5。方向鍵移動、R 重開、J 攻擊。此為完整功能路線的現成範例（Area2D Player 不含速度回呼）。不要把範例的 project.godot 覆蓋自己的專案。

## 1. 複製套件及設定場景（不用寫 AI）

先確認沒有既有 GWO Manager、Bridge、Panel、Spawn Timer 同時運作。如果你的敵人已經有移動腳本，先備份並確認能把原追蹤／速度 writer 停用；不能直接刪除整個腳本而丟失攻擊、血量等自有規則。若不確定哪些是移動 writer，請套件作者協助，這不是純接線範圍。

1. 備份組員自己的遊戲，將整個 `addons/` 複製到 `project.godot` 同層。三個原版資料夾與 `gwo_ai_defaults` 都要有。
2. 把 `addons/gwo_ai_defaults/gwo_defaults.tscn` 拖到主場景 Main，命名 `GWODefaults`。不要保留第二個 Core/Bridge/生成 Timer。不要在場景預先放置需要被此套件控制的敵人。
3. 敵人場景根必須是 RigidBody2D：Gravity Scale = 0、Freeze = OFF，至少一個有效 CollisionShape2D/CollisionPolygon2D，碰撞 Layer/Mask 依你遊戲設定。掛 `addons/gwo_ai_defaults/default_enemy.gd`；若需保留自己的敵人腳本，第一行改成 `extends "res://addons/gwo_ai_defaults/default_enemy.gd"`，保留非移動遊戲規則，移除競爭速度 writer；如覆寫 `_ready` / `_physics_process` 要呼叫對應 super。Inspector 的 Visual Path 選敵人自己的 Sprite2D/AnimatedSprite2D 等 CanvasItem。敵人外觀不必用原 P26 素材。
4. 點 Main 中的 GWODefaults，在 Inspector 設 Arena Bounds（世界座標 x/y/width/height，例如 0,0,1280,720），Auto Spawn Perimeter 保持 ON，Spawn Margin=50；套件會自動設定敵人進場範圍並於場地外圍生成。不要額外改每隻敵人的 game_area_size。若要沿用 P26 原場地，Auto Spawn Perimeter 關閉，Spawn Bounds 使用既有 P26 值、Arena Bounds 使用 (0,0,1800,950)。Spawn Interval 預設 0.9 秒。玩家應在進場範圍內。
5. 若要全部展示：確認 GWORuntimePanel 的 Enable Developer View / Enable Runtime Panel / Show GWO Debug Visuals 均 ON、GWODefaults 的 Show Extension Controls ON。預設即 ON；如後續刻意關閉，控制不可用是預期效果。

## 2. Player 接線（保留自己的移動及死亡規則）

以下假設 Player 與 GWODefaults 同為 Main 子節點。若不同，請用 Inspector/節點樹確認實際路徑。在原 Player 腳本加入：

```gdscript
@onready var gwo = $"../GWODefaults"

func get_world_position() -> Vector2:
    return global_position
```

**不必新增速度變數或計算速度。** 完整路線優先採用既有 `get_current_velocity()`（若有，必須回傳有限 Vector2），其次直接讀 CharacterBody2D/RigidBody2D 的引擎速度；Area2D/其他 Node2D 沒有回呼時，預設套件依每次物理 tick 的世界座標變化估計速度。組員不用寫 Prediction 演算法或位置差分。若玩家在 idle process 更新位置，取樣可能有一個 tick 延遲或抖動；若已有可靠速度回呼可保留，以重現原 P26 的輸入。重開時 `start_round()` 自動重置取樣；遊戲中瞬間傳送，請在移動到新座標後呼叫 `gwo.reset_player_prediction()`，避免把傳送距離當速度。

在玩家原本真正的「確認被 GWO 敵人撞擊」事件中、扣除生命/死亡/Game Over 等副作用之前加入：

```gdscript
if gwo.blocks_player_hit():
    return
```

例如 `examples/clean_host/gwo_example_player.gd` 已有 Area2D 的 `body_entered` 信號接線，先確認碰到預設敵人，再呼叫防護，再執行原死亡程式。若原事件同時處理牆、道具或其他傷害，只在 GWO 敵人分支中呼叫 guard；`gwo.is_gwo_enemy(body)` 可用於分流，不要直接攔截所有事件。若直接由 Player Area2D.body_entered 偵測，Monitoring 須 ON、Player Mask 須包含 Enemy Layer；可沿用不同的真實 hitbox 路徑。不是重新定義第二個同名事件，也不是把防護寫進空的假函數。

## 3. Main 接線（初始化＋開始）

以下假設 Main、Player、GWODefaults 名稱及層級如範例；在 Main Inspector 將 Enemy Scene 拖入敵人 .tscn。已有 `_ready` 則合併其中內容，不要新增重複函數。

```gdscript
@export var enemy_scene: PackedScene
@onready var gwo = $GWODefaults

func _ready() -> void:
    if not gwo.configure_full($Player, enemy_scene, self, &"_on_body_entered"):
        push_error("GWO wiring failed: see Output")
        return
    if not gwo.start_round():
        push_error("GWO round failed: see Output")
        return
```

`&"_on_body_entered"` 改為 Player 真正的死亡事件函數名稱（不是信號名稱）。若有開始按鈕或 Player 初始隱藏，把 `gwo.start_round()` 移到原本開始事件且玩家已顯示的位置。若 Player 的真實碰撞死亡函數不在 Player 節點，而在獨立 hitbox/其他節點，此版 `configure_full` 只接受 Player 上的方法；請套件作者確認實際接線，勿建立假的同名空函數。不要每幀 configure。`configure_full` 會自動接 Core、Bridge、Provider、Spawn 及無敵 callbacks；缺少必要輸入、已有但無效的速度回呼、敵人形狀或無敵安裝會拒絕啟動。它無法靜態證明你已在真正死亡事件寫入 guard，因此仍須撞擊驗收。

## 4. 只在既有事件呼叫（不需要重新寫策略）

| 既有事件 | 呼叫 |
|---|---|
| 開始 | `gwo.start_round()` |
| Game Over | `gwo.stop_round()` |
| 重開 | `gwo.reset_round()` → 原本玩家復活 → `gwo.start_round()` |
| 敵人真死亡 | `gwo.kill_enemy(enemy)`（取代原 queue_free；不重複通知） |
| 非戰鬥移除 | `gwo.despawn_enemy(enemy)` |
| 手動生成 | `gwo.start_round(false)`；需要時 `gwo.spawn_one_at(world_position)`，碰撞回呼內用 call_deferred |

## 5. 驗收，不是只看敵人有動

若開始失敗，停止操作並保存 Output；不能把 configure 成功等同 start_round 成功。若只複製 addons，可回到原始交付 ZIP 取得根目錄的審查與測試檔。

先 F5，無 parser/runtime error；等至少 4 隻敵人。面板 Open 後測 F2/F3/F4/F5/F6/F7/F10/F11、Move Speed、N01–N05、Master OFF/ON、Spawn OFF/ON；測敵人真死亡、重開、Invincibility ON/OFF **實際碰撞**。缺一即不能宣稱完整。詳細操作和通過條件見套件 ZIP 根目錄 `REVIEW_R6.md` 及 `history/REVIEW_R5.md` 的 T01–T22。N05 必須待 Registry settle 才能 commit。F4–F6 無敵人時可能 Unsupported；有敵人仍 Unsupported 時檢查速度回讀/接線。Player 須真正移動才能看 Prediction。

如果玩家完全無法移動、敵人不動、面板 Unsupported 或不會死亡，先檢查 Godot Output 與本節；不要自行補寫 GWO 策略。

如果 configure 失敗：看 Godot Output 的 `GWO Defaults configure:` 原因。可在 Main 初始化後加 `print(gwo.get_wiring_report())`；configured/full_route/prediction_input_valid/invincibility_installed 應 true。prediction_source 應為 host_callback / character_real_velocity / rigid_linear_velocity / position_sample 之一；移動時 prediction_velocity 應反映實際速度（取樣路線允許一個物理 tick 延遲）。hit_guard_calls 是實際呼叫次數，碰撞後應增加；只看次數仍不能證明死亡被攔截。請使用 ON/OFF 兩次新碰撞測試。

進階／部分功能：原 `configure(...)` 仍保留，詳根 README 的相容路線。原三個 addons 不變。此版不要求組員重寫 GWO 移動、包圍、分離、預測、Rank、面板 Provider、生成排程、N05 或無敵回呼；如果需要重寫上述功能才跑得動，應回報套件缺陷，不是組員作業。

## 6. 交付前交叉驗收

先用原 ZIP 內建範例核對結果，再在組員自己的相容 Host 副本中，只做本手冊接線。記錄所有改動的腳本、函數與 Inspector 設定；不准以補寫 GWO 策略方式讓測試通過。使用根目錄 `MEMBER_ACCEPTANCE.md` 填寫結果。R6 不改 R5 的任何 addons `.gd`/`.tscn`，原 P26 替換範例也未改；不同路線不能混接。
