# 四關卡行為比較量化驗證（2026-12-26）

## 測試來源與條件
- 專案：四關卡展示_敵人1.5倍大_速度225.zip
- SHA-256：0e196ee1050e6397bb3549af2b9278b84f74f3829aeef13ffdeb4dc4005e5b71
- 實際執行：Linux，Godot 4.8.stable.official.6b1d9928d，headless，固定模擬幀率 60。
- 四關地圖、開場位置與敵人數一致，8 隻敵人、速度 225、Slots Radius 150、Separation Radius 70、Rank Interval 10 秒。玩家位於 (680,400)，不移動、不攻擊、無敵。
- L01：GWO、Formal ON、Slots ON；L02：DIRECT、Formal ON、Slots ON（DIRECT 不經過階級目標）；L03：GWO、Formal OFF、Slots ON；L04：GWO、Formal OFF、Slots OFF。
- 種子 101–105，每關 5 次；每次於 5、10、15、20 秒採樣。共 20 次測試、80 個位置截面、640 筆敵人位置紀錄。

## 重現
1. 解壓相同版本的展示專案，將 compare.gd 複製至 project.godot 所在目錄。compare.gd 僅將原始測試腳本的輸出路徑調整為 res://raw_positions.csv；精確原始腳本附為 compare_original.gd。
2. 以 Godot 4.8 執行匯入，例如 `godot --headless --path . --editor --import`；再執行 `godot --headless --path . --fixed-fps 60 --script compare.gd`。請以實際 Godot 執行檔名稱取代 godot。
3. 執行完成後，確認 20 筆 [COMPARE PASS]，將專案根目錄的 raw_positions.csv 複製到本驗證資料夾，再執行 `python metrics.py`，可重算 sample_metrics.csv 與 summary.csv。保留本次封存 CSV 可直接驗算，不必重新執行遊戲。
4. 安裝 matplotlib 後執行 `python plot_positions.py` 可繪製種子 101、20 秒同尺度位置圖。wall_arena/level.gd 是繪圖取牆壁配置使用的測試專案腳本副本，不是另一個專案。

## 指標
- 最大角度缺口：以玩家為中心，敵人方位角排序後最大相鄰間隔（含環狀首尾）。
- 最近鄰距離：每隻敵人至其他敵人的最小中心距離，取平均。
- 距玩家距離：每隻敵人至玩家的中心距離，取平均。
- summary.csv 為每關的 20 個位置截面平均值，min/max 為這些截面指標的極值，非信賴區間。
- formal_blended 欄位記錄最近一次目標決策是否混合 Formal；不是每個物理影格的決策比例。
- 此為固定玩家的描述性比較，不等同移動玩家測試，也不代表統計顯著或任何情境下的策略優劣。不同系統或引擎版本的重跑數值可能略有差異。position_comparison.png 是實測座標重繪，不是遊戲截圖。

## 檔案
- compare.log、import.log：本次執行與匯入原始紀錄。
- raw_positions.csv：原始座標與決策欄位；sample_metrics.csv：每次取樣的指標；summary.csv：各關彙整。
- compare.gd、compare_original.gd、metrics.py、plot_positions.py：執行與重算腳本。
- position_comparison.png：報告圖 4.5 的來源。
