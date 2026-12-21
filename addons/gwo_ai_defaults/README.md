# GWO Defaults R6

新手請先讀同資料夾 `QUICK_START.md`。完整 ZIP 根目錄的 `README.md`、`REVIEW_R6.md`、`MEMBER_ACCEPTANCE.md` 另提供進階路線與驗收。只複製 addons 時，請從原 ZIP 開啟這些根目錄文件。

# GWO 完整套件 R6（原版四模組 + 選用式 OpenField 預設函數）

**初學者要完整復刻：先讀 [QUICK_START.md](QUICK_START.md)，使用 `configure_full()`。** 下方第 2 節是保留給原 P26 替換範例與進階／部分功能整合者的 R3 相容入口，不要與新手完整路線混用。R5 完整路線自動綁定無敵 gate、提供 Area2D 預設速度取樣、驗證速度與敵人基本條件、使用 Arena Bounds 統一設定進場範圍；真正的碰撞 guard 仍必須接。R6 以 R5 程式碼凍結為基準，修正接線文件與範例：ZIP 根目錄 `REVIEW_R6.md`；ZIP 根目錄 `MEMBER_ACCEPTANCE.md`；ZIP 根目錄 `HOST_ARCHITECTURE_DIFF.md`。

- 用途：讓 2D 無牆 Host 一次安裝 P26 GWO 四大模組並 選用組長專案的預設策略，而不必重新編寫移動、Runtime Toolkit Provider、Spawn Controller callbacks、N05 數量管理與 Invincibility callbacks。
- 來源：`MOBS P26_LeaderOpenField_FourModules_N05_HostWiring_PersonalDemo_C3(1).zip` 與 `GWO套件(10).zip`。後者 VERSION 為 `P26-DOC03R1-OPENBUTTON-VIEWPORT-EXPERIMENT-C1`（個人展示實驗版，非正式 R10 驗收版）。
- 目標環境：Godot 4.6；單一 2D 無牆場景，RigidBody2D 敵人。不是有牆 A*、CharacterBody2D 或通用 HP 的即插即用實作。
- 本次交付：凍結 R5 的既有預設函數與整合場景，修正接線 README、獨立範例錯誤處理及靜態稽核。原 P26 替換範例保留；並非將原 Host 逐行不變地搬入套件。未在 Godot 執行 parser 或 runtime 測試，不能標示 QA PASS。

## 1. 安裝（同一 ZIP，兩種使用方式）

先備份 Host 專案。**解壓本 ZIP，將其中整個 `addons/` 複製到有 `project.godot` 的專案根目錄。** 不需要另外下載原版 ZIP。若已有同名原版模組，先比對版本、備份再替換，勿混合不同版本。不要把 examples 或 original_package 當作 addon 複製。**根目錄 project.godot 只供獨立範例使用，禁止覆蓋組員自己的 project.godot。**

- 初學者：使用全部四個資料夾，依下列接線步驟。
- 進階者：原三個資料夾仍可按 `original_package/README.md`、根目錄 `docs/` 與各模組 README 獨立選用；原版 README 中的相對路徑以本 ZIP 根目錄為準，不需要 `gwo_ai_defaults`。
- 不要在同一 arena 同時使用預設 runtime 與自行配置的另一套 Core/Bridge/Spawn。
- 若無原專案可參考，先看 `examples/clean_host/README.md`，可直接從本 ZIP 根目錄的 project.godot 匯入、F5 執行最小接線專案（未實測）。
- 完整來源、審查、限制及驗收：`history/REVIEW_R3.md`、`STATIC_AUDIT.txt`、`original_package/VERSION.txt`。

```text
你的遊戲/
├── project.godot
├── addons/
│   ├── gwo_ai/                       原版 Core
│   ├── gwo_ai_tools/                 原版 Runtime Toolkit
│   ├── gwo_ai_gameplay_extensions/   原版 Spawn + Invincibility
│   └── gwo_ai_defaults/              新增，可選用
│       ├── gwo_defaults.tscn
│       ├── default_runtime.gd
│       ├── default_settings.gd
│       ├── default_enemy.gd
│       ├── default_player_velocity.gd
│       ├── default_hit_gate.gd
│       └── README.md
└── 自己的場景和腳本
```

原三個資料夾不得被修改。本次新套件依賴原四大模組全數安裝；若只想使用部分原模組，請直接依原套件 README 自行整合。

## 2. R3 相容接線步驟（進階／部分功能；新手請用 QUICK_START）

### A. 主場景：加入預設整合場景

在 Godot FileSystem 找到 `res://addons/gwo_ai_defaults/gwo_defaults.tscn`，拖入 Main 場景成為子節點，名稱保持 `GWODefaults`。它已包含設定節點、Core Manager、Bridge、Runtime Toolkit、Spawn Controller、Invincibility Controller、展示狀態與兩個按鈕，不必再手動加入第二套。

如果原本 Main 已經接入 GWO，先移除舊的重複 Manager/Bridge/Panel/Spawn/Invincibility 節點與相關 signal、timer、每幀呼叫，保留自己的遊戲邏輯。不可同時啟用原 Host 的第二個移動、Rank 或 Spawn Writer。

### B. 敵人場景：選用預設移動腳本

敵人根節點必須為 `RigidBody2D`，`gravity_scale = 0`，建議設定好 CollisionShape2D、碰撞 layer/mask 及圖像節點。如果沒有舊敵人腳本，直接掛上 `default_enemy.gd`；有自己的動畫腳本則讓它繼承：

```gdscript
extends "res://addons/gwo_ai_defaults/default_enemy.gd"

func _ready():
    # 可保留自己的動畫初始化；不需自己計算 GWO。
    super._ready()
```

敵人場景會在 configure 時實例化一次後立即釋放以檢查根腳本（不會進入 SceneTree）；請勿在 `_init` 寫入遊戲全域狀態。若覆寫 `_physics_process` 必須呼叫 `super._physics_process(delta)` 且不可另外寫入速度或移動。若原本有其他基底類別或不同物理模型，不能直接套用此繼承方式。預設 `visual_path = AnimatedSprite2D`，若圖像節點名不同請在 Inspector 改成對應 CanvasItem；沒有圖像也可執行，僅不會有 Rank 色彩變化。`label_offset` 可調整標籤位置。`game_area_size` 原值 (1800,950)，定義世界座標 (0,0) 到該尺寸的進場範圍，與生成區域一併依遊戲修改。

不需要自己實作 `apply_gwo_authoritative_rank`、`apply_gwo_pack_context`、`apply_gwo_fresh_formal_target` 等 Adapter handoff；父類別已實作。不要自行加入 `gwo_default_mobs` 或 `gwo_enemies` 群組，前者由預設 Runtime 登記，後者由原 Bridge/Adapter 管理。原 Host 若使用其他 `mobs` 群組，可以保留。

### C. Player：位置與速度接線

玩家必須是 Node2D 或其子類別，並在既有腳本中加入：

```gdscript
func get_world_position() -> Vector2:
    return global_position
```

玩家預測要有真實速度。若是 CharacterBody2D 且 `velocity` 確實是目前速度，加入：

```gdscript
func get_current_velocity() -> Vector2:
    return velocity
```

若為 Area2D，回傳自己現有移動程式記錄的當前速度（像原專案 `current_velocity`）。未提供該函數且沒有可用的引擎速度（例如 Area2D 舊相容路線），或回傳非 Vector2／非有限向量時，預設回傳零速度，F6 Provider 顯示 Unsupported，預設移動不會有實際非零速度的預測差異；不可用假速度宣稱支援。玩家不能以 Vector2.ZERO 代替缺失位置。

### D. Main：最少接線（不含無敵）

已有 Main 腳本的話只需合併下列宣告與函數內容，不要重複 `_ready()`。把 Enemy Scene 在 Inspector 指定為自己的敵人 `.tscn`。

```gdscript
@export var enemy_scene: PackedScene
@onready var defaults = $GWODefaults

func _ready():
    if not defaults.configure($Player, enemy_scene, self):
        push_error("GWO Defaults wiring failed")
        return
    # 若玩家一開始就在遊戲中且可見，可以在此開始。
    defaults.start_round()
```

`configure` 第三參數為敵人生成到哪個父節點（此例為 Main）；會完成 player reference、Core signal、Toolkit provider、Spawn callbacks、Rank/Formal cadence 接線。預設使用 `spawn_bounds` 矩形周長隨機生成，不需要自己寫生成函數。若遊戲有開始按鈕，請把 `start_round()` 移至真正開始事件，且 Player 必須可見；不要在 `_process` 重複呼叫。

### E. Invincibility：必須接到真實死亡判定（選用）

只使用 D 步驟，無敵功能會顯示 Unsupported。若想完整復刻來源專案，必須接到實際的 Player hit→death gate。Player 腳本新增：

```gdscript
var gwo_hit_gate = preload("res://addons/gwo_ai_defaults/default_hit_gate.gd").new()

func _ready():
    gwo_hit_gate.bind_consumer("Player._on_body_entered()")
    # 保留原本的初始化

func _on_body_entered(_body):
    if gwo_hit_gate.blocks_hit():
        return
    # 從這裡開始保留原本真正的死亡/Game Over 程式碼
```

`_on_body_entered` 只是來源專案的實際事件名稱；你的遊戲若不同，改為真正死亡判定的名稱與內容。不可只宣告 gate 而沒有在死亡事件檢查。把 Main 的 configure 改成：

```gdscript
if not defaults.configure($Player, enemy_scene, self, Callable(), $Player.gwo_hit_gate):
    push_error("GWO Defaults wiring failed")
    return
```

Player 初始化完成後才 configure。原 Controller 仍負責 Requested、Actual、baseline restore，預設 gate 負責真正的 Host 防護狀態。不要直接寫 gate 內部 `_enabled`。這是撞到敵人→死亡的測試模式，不是通用減血/HP 免疫套件。要整合 HP 請自行設計適用的傷害機制；原四大模組沒有這項通用契約。

### F. 遊戲生命週期（在現有事件接線）

| 事件 | 呼叫 |
|---|---|
| 開始且 Player 可見 | `defaults.start_round()` |
| 開始但不自動生成 | `defaults.start_round(false)` |
| 主動生成一隻（同 cap 與 Bridge） | `defaults.spawn_one()` |
| 遊戲結束、停止生成 | `defaults.stop_round()` |
| 重開遊戲，非死亡清除全部預設敵人 | `defaults.reset_round()`，再依 Host 流程開始 |
| 由 Host 指定生成座標 | `defaults.spawn_one_at(world_position)`，同 cap、生命週期與 Bridge |
| 取得所有有效預設敵人 | `defaults.get_enemies()` |
| 某敵人真正死亡 | `defaults.kill_enemy(enemy)`；若需自訂死亡動畫，先 `notify_enemy_died(enemy)` 再自行清除，不可重複通知 |
| 非戰鬥移除單隻 | `defaults.despawn_enemy(enemy)` |

不要另設敵人生成 Timer；預設 Spawn Controller 已管理唯一計時器。非戰鬥移除（換關、超出畫面、N05 降上限）不可偽造真死亡通知；Bridge/Registry 會於後續幀清理。重開時若尚未清理完畢，Spawn 暫停等待。欲卸載請先停止、reset，等 raw/Registry/Mapping 都清零再移除場景；若 invincibility restore 拒絕，先解決 Host 外部 writer 衝突，不要強行刪除 live controller。

### G. 自訂生成位置（可選，不必寫移動）

可直接調整 GWODefaults Inspector 的 `spawn_bounds`、`spawn_interval`。**注意預設座標是 P26 右側戰鬥區 (530,-50) 到 (1850,1000)，並非自動適配所有遊戲。** 若使用不同大小的無牆地圖，須一併調整敵人的 `game_area_size`，讓玩家、敵人進場區域和生成範圍一致；固定世界原點 (0,0)，不支援任意偏移進場矩形。若已有 PathFollow2D，亦可傳入零參數 Callable：

```gdscript
func _spawn_position() -> Vector2:
    $MobPath/MobSpawnLocation.progress_ratio = randf()
    return $MobPath/MobSpawnLocation.global_position

# 在 Main._ready() 呼叫（不要和上面另一 configure 同時使用）
# defaults.configure($Player, enemy_scene, self, Callable(self, "_spawn_position"), $Player.gwo_hit_gate)
```

未使用 gate 時省略第五參數。自訂位置必須回傳有限 world-space Vector2；無牆策略不做 NavMesh/A*、牆體避讓或安全距離檢查。請自行挑選安全生成區域，不在玩家碰撞區內生成。

## 3. 功能、接線與權責

| 功能 | 新套件已提供 | 權責 |
|---|---|---|
| F2 Direct / GWO | Direct 追玩家；GWO 接收 Rank、不同目標 | 預設敵人 + Core |
| F3 Formal GWO | Omega 接收 Core raw target；Safe/Slot blend；關閉/缺失時 nonformal fallback | Core 算 Formal；預設敵人只消費 |
| F4 Omega Slots | 均勻 slot 目標 | 預設敵人 |
| F5 Separation | 鄰居距離、分離力、速度合成 | 預設敵人 |
| F6 Prediction | 玩家位置 + 速度 × 預測時間；Direct 不使用 | 預設敵人；Player 提供真速度 |
| F7 Separation Radius Visual | 每隻敵人白圈（可獨立於 F5） | 預設設定 Guide Drawer |
| F10 Debug Labels | Rank / Action 文字 | 預設敵人、Provider |
| F11 Surround Guide | 玩家附近 Omega Slot Radius 黃圈 | 預設設定 Guide Drawer |
| Developer Master | 拒絕開發控制；隱藏開發文字、圈、Rank 顏色；保留實際遊戲行為 | Toolkit + 預設 Provider |
| Move Speed | 20–1500 px/s，步進 50 | 預設設定與敵人 |
| N01 Omega Slot Radius | 20–900 px，步進 20 | 預設設定與敵人 |
| N02 Separation Radius | 0–500 px，步進 10 | 預設設定與敵人 |
| N03 Enemy Start Delay | 0–10 s，步進 0.25，新生成生效 | 預設設定與敵人 |
| N04 Rank Update Interval | 1–10 s，步進 1；Core 接受才更新 | Core |
| N05 Max Mob Count | 3–30 隻，步進 1；先移除最遠 applied Omega，保留 A/B/D | 預設 Runtime + Core/Bridge |
| Spawn Controller | round/visibility/cap/pending gate、單次成功 intake | 原 Controller 排程；預設 Runtime 生成 |
| Invincibility | 原 Controller 三 callbacks 的預設 gate | Host 仍須接入死亡判定 |
| Pack Summary | 實際 registered raw 的 authoritative Rank 讀回 | 預設 Provider / Core |

F4–F6 需要有存活敵人才能顯示 supported；F6 還需要有效速度來源：完整路線可由套件取樣，原有回呼優先；相容路線沒有自動位置取樣，但可讀 CharacterBody2D/RigidBody2D 引擎速度。N05 在 raw/group/registry/mapping 計數不同步期間拒絕新變更；移除超過 30 process frames 尚未 settle 時維持 pending/ERROR（非原子 rollback），不可強行將 cap 顯示為已完成。

## 4. 預設參數（取自來源場景與腳本）

- 敵人數量上限 10，最小 3 / 最大 30；生成間隔 0.9 秒；Move Speed 1000 px/s。
- Surround Distance 300 px；Omega Slot Radius 220 px；Slot Blend 0.6；Formal Target Blend 0.3。
- Separation Radius 80 px、Strength 5.0；Prediction Time 0.45 秒；Enemy Start Delay 1 秒。
- Rank Update 5 秒，Core Formal Target Update 0.5 秒。Formal 的 A/C/D/X 運算仍由原 Core 產生，不在 default_enemy 另算。
- `GWOManager` 子節點為預設 Host settings，不是原 Core Manager；`GWOAddonManager` 才是 Core。於執行前調整對應 Inspector，執行時用 Toolkit。不要同時直接修改 Host settings 和原 Core 的設定權責。
- `GWODefaults/DemoOverlay` 保留來源專案的額外狀態與 Spawn/Invincibility 按鈕；可關閉 `show_extension_controls`。預設布局為 1800×950，其他解析度或 Host UI 可能需要調整。

## 5. 對原始碼的處理

| 原專案 | 抽離至 |
|---|---|
| mob.gd：有效 handoff、目標、速度、進場延遲、視覺 | default_enemy.gd |
| GWOManager.gd：設定下發、有效敵人、Rank 消費、Guide Drawer | default_settings.gd |
| main.gd：有效 Provider、每幀核心調度、生成、N05、額外按鈕 | default_runtime.gd |
| player.gd：碰撞死亡 gate 與三 callbacks | default_hit_gate.gd |
| main.tscn：有效整合節點 | gwo_defaults.tscn |

舊 GWOManager 的未啟用面板、熱鍵、舊 trim；mob.gd 的未使用舊 Formal 計算鏈；舊 `GWOEnemyAdapter.gd` 未抽入。原四大模組未被重寫。預設 runtime 使用自有 `gwo_default_mobs` 群組避免誤操作 Host 其他 mobs，並阻擋第二個預設 runtime；新增位置 callback、安全的型別/生命週期檢查與未接線的無敵 Unsupported。R2 另補上敵人場景與位置預檢、configure 錯誤原因、速度回傳檢查，並修正 N03 只在生成前設定。預先套用初始設定，確保內場新敵人使用目前的 delay，而非 `_ready` 後才設定。這些是可移植化變更，不主張與來源逐幀完全一致。

Player 移動、地圖、碰撞層、HUD、計分、音效、J 攻擊、遊戲輸贏等仍是 Host 遊戲邏輯；原 P26 專案替換範例保留這些邏輯，不把它們混入 GWO 預設套件。

## 6. 原 P26 C3 專案快速驗證（建議先做）

1. 將上傳的原 C3 專案完整解壓並複製一份作測試；勿覆蓋唯一原本。
2. 核對副本原三個 addons 與本 ZIP 的原版檔案雜湊一致後，加入 `gwo_ai_defaults/`；若不同則停止並先確認版本，勿覆蓋不明版本。
3. 從本 ZIP `examples/P26_C3_replacements/` 複製 `main.gd`、`main.tscn`、`mob.gd`、`player.gd` 到原專案根目錄，覆蓋同名檔。只這四個檔案。原 art/fonts/hud/Player/Mob 場景與 project.godot 均沿用使用者原專案；本 ZIP 不重新散布原素材。
4. 用 Godot 4.6 開啟該副本的 project.godot，等待 import，F5 執行。確認沒有 parser/runtime error。開始遊戲、等待生成，逐項測試第 7 節。
5. 若失敗，保留 Godot Output/Debugger 訊息、完整行號、測試步驟。恢復原四個檔案、移除新增 defaults 資料夾即可回到原專案。

`GWOManager.gd` 和 `GWOEnemyAdapter.gd` 原 root 腳本可留存備查；替換後 main.tscn 不會再掛載它們。不要讓舊 script 節點與 defaults 同時執行。原 Player 的 `test_mode_no_death` 在替換範例僅用於 gate 初值；運行中的實際狀態由 gate/Controller 讀寫。

## 7. 手動驗收（全部待執行）

| ID | 操作 | 預期 |
|---|---|---|
| S01 | Godot 4.6 import/F5/重開 | 無 parser 或 runtime error |
| S02 | Start，等待生成 | 唯一 Timer；達 cap 10 後不增加；群組/Registry/Mapping 一致 |
| S03 | F2 Direct/GWO 往返 | Direct 所有敵人追玩家；GWO 有 A/B/D/O 差異且不重建第二套 Rank |
| S04 | F3 Formal 開關、F4 slots | Omega 目標有效；Formal OFF/缺資料時 nonformal fallback |
| S05 | F5 分離、F6 預測、F7 白圈 | 行為與開關一致；玩家移動時才看得出預測差；F7 不等同 F5 |
| S06 | F10/F11、Developer Master OFF/ON | 文字/顏色/白圈/黃圈隱藏及恢復；開發控制拒絕、遊戲仍運行 |
| S07 | N01–N04、Move Speed +/- | 真實消費值變化；N03 只影響新生，N04 Core readback |
| S08 | N05 10→3，在 Direct 模式也測 | 每次移除最遠 applied Omega；A/B/D 保留；pending 不生成；settle 後才 commit |
| S09 | Spawn OFF/ON、N05 加上限 | timer 數維持 1；關閉不新增；開啟補到 cap |
| S10 | Invincibility ON/OFF + 實際撞敵 | ON 不死亡；OFF 真正死亡；Master OFF 不改 protection；未接線 Unsupported |
| S11 | J 攻擊、死亡、重開 | true death 通知；非死亡 reset 不偽造死亡；後續正常生成 |
| S12 | 原套件檔案 hash | 14 個原 addons 檔案保持 byte-identical |

另提供 `examples/smoke_test.gd`（未執行）：可在解壓後的 R6 根目錄先執行 `godot --headless --editor --path . --import`，再使用 `godot --headless --path . --script res://examples/smoke_test.gd` 測試基礎生成、模式、N05 與 gate readback；不代替完整人工遊戲測試。

## 8. R3 相容接線合約與歷史審查

- 初學者先讀 `QUICK_START.md`，完整查核見 `REVIEW_R6.md`、`HOST_ARCHITECTURE_DIFF.md` 與 `FUNCTION_TRACE.md`。
- R3 將可直接匯入的最小範例放在交付 ZIP 根目錄（不是必須安裝的插件）。原 P26 替換範例子目錄含 `.gdignore`，避免範例專案載入欠缺原素材的替換場景；複製替換檔到真正 P26 專案根目錄即可。
- `spawn_one_at` 仍須先 configure 且 start_round；不接受已放置於場景的敵人直接註冊。使用 `start_round(false)` 停用自動生成、由 Host 在事件呼叫 `spawn_one_at`。若需要多種敵人場景、既有敵人或自訂生命週期，須使用進階原契約或後續擴充，不能承諾此版支援。
- `kill_enemy` 只在 Bridge 接受真死亡通知時 queue_free；非死亡則使用 `despawn_enemy`。不需碰觸 Core、Bridge、內部群組。
- `get_world_position()` 必須回傳與玩家 global_position 一致的實際世界座標，`get_current_velocity()` 必須為零參數且真實速度。
- R3 歷史 R2 審查與稽核已移入 `history/`，不得當成 R3 測試證據。

若在物理碰撞 callback 中觸發生成，請將 `spawn_one_at` 或 `spawn_one` 延後呼叫（例如 `defaults.call_deferred("spawn_one_at", world_position)`），不要在 physics query flush 時直接新增物理節點。

## 9. R5 新手公開介面

- `configure_full(player, enemy_scene, spawn_parent, death_handler)`：必要的 Player world position、有效速度來源（缺少 Area2D 回呼時使用預設取樣）、有效敵人場景、唯一 Core、已安裝 Invincibility gate；不承諾已接入死亡 guard。
- `blocks_player_hit()`：在已確認 GWO 敵人碰撞的真正死亡事件呼叫；取代自行建立 gate。`is_gwo_enemy(body)` 提供碰撞分類。
- `get_wiring_report()`：配置、速度來源/值、無敵安裝與 guard 呼叫觀察、生成狀態；不是實機驗收證明。
- `arena_bounds` 及 `auto_spawn_perimeter`：只影響完整路線；舊 configure 保留原每敵人 game_area_size 與 spawn_bounds，方便 P26 相容。完整路線可使用偏移的世界 Rect2；不是導航、鏡頭邊界或有牆避障。
- `default_player_velocity.gd`：相同唯讀速度入口同時供敵人預測與 F6 readback 使用；已有 callback 優先，其次 CharacterBody2D.get_real_velocity()/RigidBody2D.linear_velocity。完整路線下若沒有前述來源，使用物理 tick 位置取樣（不寫入 Player 位置或速度）；錯誤 callback 不假裝支援。`reset_player_prediction()` 在傳送後清除取樣，start/reset round 也會重置。相容 configure 不自動取樣，保留原合約。
- 執行 R5 實際碰撞測試候選腳本：先 `godot --headless --editor --path . --import`，再 `godot --headless --path . --script res://examples/full_wiring_test.gd`。舊 smoke_test 另測相容路線。兩者均未在本環境執行。
- 若只複製 addons：`addons/gwo_ai_defaults/QUICK_START.md` 與根速查同步。完整範例與審查留在交付 ZIP。
