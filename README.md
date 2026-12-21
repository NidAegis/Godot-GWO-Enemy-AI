# 基於GWO演算法之Godot混合式敵人AI套件

## 一、專題簡介

本專題以灰狼最佳化演算法（Grey Wolf Optimizer, GWO）為基礎，使用 Godot 4.6 與 GDScript 開發適用於 2D 遊戲的模組化敵人 AI 套件。

套件以敵人與玩家的距離作為適應度，動態分配 Alpha、Beta、Delta 與 Omega 階級，結合三領導者目標更新、Omega 補位、群體分離及移動預測，使多名敵人能呈現不同的追擊與包圍行為。

## 二、套件架構

```text
addons/
├── gwo_ai/
├── gwo_ai_tools/
├── gwo_ai_gameplay_extensions/
├── gwo_ai_defaults/
└── gwo_host_presets/
```

| 資料夾 | 用途 |
| --- | --- |
| `gwo_ai` | GWO Core：適應度計算、階級分配、Formal GWO 目標計算、敵人註冊及介面轉接。 |
| `gwo_ai_tools` | Runtime Toolkit：執行期間的功能切換、參數調整及狀態顯示。 |
| `gwo_ai_gameplay_extensions` | Spawn Controller 與 Invincibility Controller：敵人生成控制及玩家無敵狀態控制。 |
| `gwo_ai_defaults` | 無牆預設函數：提供相容無牆環境的敵人行為及整合接線。 |
| `gwo_host_presets` | 有牆預設函數：提供相容有牆環境的敵人行為、導航及整合接線。 |

前三個資料夾包含原版套件的四大功能模組；後兩個資料夾為可選用的預設函數層，並非額外的 GWO 核心演算法。

## 三、主要功能

- GWO Core：動態階級更新、三領導者目標計算及敵人生命週期管理。
- Runtime Toolkit：DIRECT / GWO 模式切換、Formal GWO、Omega Slots、Separation、Prediction、階級標籤及參考圈顯示；支援調整移動速度、補位半徑、分離半徑、敵人行動延遲、階級更新間隔及敵人數量上限等參數。
- Spawn Controller：控制敵人生成的啟用與停用，透過遊戲端接線執行實際生成與數量管理。
- Invincibility Controller：切換玩家無敵狀態，透過遊戲端的受擊入口實施傷害保護。

## 四、三種套用方式

| 套用方式 | 所需資料夾 | 說明 |
| --- | --- | --- |
| 原版（不含預設函數） | gwo_ai、gwo_ai_tools、gwo_ai_gameplay_extensions | 由使用者自行設計敵人行為、移動與遊戲事件接線。 |
| 無牆有預設函數 | 原版三個資料夾＋gwo_ai_defaults | 適用於相容的無牆 2D 場景，預設採用 RigidBody2D 敵人。 |
| 有牆有預設函數 | 原版三個資料夾＋gwo_host_presets | 適用於相容的有牆 2D 場景，預設採用 CharacterBody2D 與 NavigationAgent2D。 |

## 五、基本套用說明

1. 備份原 Godot 專案，將所需的 addons 資料夾放入與 project.godot 同層的位置。
2. 依遊戲環境選擇原版、無牆預設版或有牆預設版。
3. 原版依各模組 README 實作介面及接線；無牆預設版使用 `gwo_defaults.tscn`，有牆預設版使用 `preset_rig_full.tscn`，再依實際場景配置玩家、敵人、生成位置及遊戲事件。
4. 無牆版須在實際受擊入口接上無敵判斷；有牆版須正確配置導航、碰撞層與傷害接線。
5. 執行遊戲，確認敵人行為、功能切換、生成、死亡及無敵保護等功能。

套件本身不包含完整遊戲規則，地圖、角色素材、攻擊、血量與實際物理移動仍須由遊戲端或所選預設策略整合。若同時保留兩種預設函數資料夾，應依場景選用對應策略，不應在同一場景重複建立 GWO 控制組件。

根目錄的 addons/ 是原版與兩套預設函數的程式碼；另提供根目錄 project.godot 與 examples/ 作為審查用測試及整合範例。不應將此 project.godot 覆蓋到其他遊戲專案。

## 六、審查用測試與原始紀錄

請參閱 [review_evidence/README.md](review_evidence/README.md)。

- 本專題報告程式 3.5 的原始範例位於 [examples/clean_host/](examples/clean_host/)。
- 根目錄 project.godot 可使用 Godot 匯入；執行 F5 預設進入無牆範例，有牆範例可開啟 addons/gwo_host_presets/examples/wall_arena_example.tscn 後按 F6。
- 無畫面功能測試使用原有 R6 兩支測試及有牆 R7 傷害接線檢查。封存版及合併驗證專案各通過 27、31、12 項檢查；另附原始效能 CSV。
- 審查用合併專案以兩個封存版本的共同檔案與各自預設層組成，沒有改寫 addon 程式碼。若要核對此儲存庫與封存版的一致性，請先執行 review_evidence/verify_addons.py。

## 七、已知限制及保留檔案

- Formal GWO 的世界座標目標仍會受原點影響。無牆預設層啟用有效補位時，Formal 目標比重為 0.3 × 0.6 = 18%，無有效補位時為 30%；有牆預設層為 50%。混合及導航不能消除座標依賴。
- Rank Update Interval 預設 5 秒。Inspector 可設 0.1–10 秒（0.1 秒步進），執行期 setter 接受改變後的 1–10 整數秒；讀回僅檢查 1–10 範圍，故 1.5 秒仍能讀回而 0.5 秒不能。建議目前使用 1–10 整數秒。
- gwo_config.gd 為 extends Resource 的未實作設定預留檔；原版完整性核對的 14 個檔案包含此檔、其他腳本、場景與說明文件，不是 14 個可用功能程式。
- 保留封存版本的開發註解，以便與報告程式行號及原始檔 SHA-256 比對；舊開發代號不影響執行，註解清理可另於後續版本進行。
