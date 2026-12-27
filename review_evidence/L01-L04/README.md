# L01–L04 四關行為量化驗證（2026/12/26）

本資料對應報告書第 4.3 節、表 4.3 與圖 4.5。完整測試條件、指標定義及指令見 [README_重現方式.md](README_重現方式.md)。

## 報告書表 4.3

| 關卡 | 模式與開關 | 最大角度缺口（°） | 最近鄰距離（px） | 距玩家距離（px） |
| --- | --- | ---: | ---: | ---: | ---: |
| L01 | GWO；Formal ON、Slots ON | 105.04 | 55.56 | 79.70 |
| L02 | DIRECT；Formal ON、Slots ON | 56.79 | 17.91 | 18.72 |
| L03 | GWO；Formal OFF、Slots ON | 73.75 | 94.23 | 106.97 |
| L04 | GWO；Formal OFF、Slots OFF | 146.84 | 55.06 | 111.03 |

四關均使用相同地圖與起始位置、8 隻敵人、移動速度 225、Slots Radius 150、Separation Radius 70、Rank Update Interval 10 秒。玩家固定在 (680, 400)，不移動、不攻擊、無敵。Godot 4.8.stable.official.6b1d9928d、Linux headless、固定模擬幀率 60。種子 101–105，每關重複 5 次，每次 4 個時間點，共 80 個位置截面、640 筆敵人位置紀錄。

圖 4.5 為 [實測位置對照圖](position_comparison.png)，由原始座標繪製，並非遊戲截圖。

結果僅證明本次固定玩家條件下完整 GWO 相較 DIRECT 增加最近鄰及玩家距離；最大角度缺口反而較大，不能宣稱包圍角度更均勻。Formal OFF 與 Slots OFF 的對照也不能將所有分散效果歸功於 Formal GWO。此為描述性比較，不代表統計顯著。

## 驗算與重現

- [原始座標](raw_positions.csv)、[截面指標](sample_metrics.csv)、[彙整結果](summary.csv) 與 [原始測試 log](compare.log) 均為 2026/12/26 封存紀錄。
- 不必執行 Godot 即可驗算：下載本目錄的本機副本，在同目錄執行 `python metrics.py`。輸出會覆寫本機副本的兩個指標 CSV，請不要覆寫封存原始檔。
- 完整重跑：下載 [四關卡展示_敵人1.5倍大_速度225.zip](四關卡展示_敵人1.5倍大_速度225.zip)，另行解壓至獨立資料夾，將 `compare.gd` 複製至解壓後的 `wall_arena/project.godot` 同層，再依重現說明執行。勿把展示專案覆蓋至主儲存庫的 addons/ 或 project.godot。本次封存專案 ZIP SHA-256：`0e196ee1050e6397bb3549af2b9278b84f74f3829aeef13ffdeb4dc4005e5b71`。
- 需要重畫比對圖時，依原說明安裝 matplotlib 並執行 `python plot_positions.py`。

新舊驗證互相獨立：此處的四關比較不是審查用合併專案的 70 項功能檢查，不將兩者合計為新增測試案例數。
