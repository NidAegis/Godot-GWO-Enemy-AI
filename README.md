# 基於GWO演算法之Godot混合式敵人AI套件

## 一、專題簡介

本專題以灰狼最佳化演算法（Grey Wolf Optimization, GWO）為基礎，使用 Godot 4.6 與 GDScript 開發適用於 2D 遊戲的模組化敵人 AI 套件。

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

本資料夾主要供原始程式碼審查；若要直接執行展示，須另有已完成套用的 Godot 專案及其場景、資源等必要檔案。
