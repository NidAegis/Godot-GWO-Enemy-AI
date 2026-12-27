# 審查用範例與功能測試重現

## 目錄與版本

- 原始碼位於 repo 根目錄 addons/；審查用專案新增根目錄 project.godot、examples/、review_evidence/，不覆蓋 addons/。
- 四大模組共用 14 檔（9 個 .gd，其中 1 個未實作設定預留檔；1 個 .tscn；4 個 .md）。封存 R6 與 R7 的 14 個共同檔案逐位元相同。
- 合併驗證用專案由封存 GWO_Complete_R6.zip 及 P28_GWO_Complete_Package_R7.zip 的 addons/ 組成：合計 46 個原始檔案。根目錄 project.godot 以 R6 原始設定為底，加入 R7 碰撞層名稱，沒有修改 addon 檔案。此專案用於重現測試，不是組員最終遊戲或 L01–L04 成果。
- 與 GitHub root addons 的完整逐位元比對需在下載儲存庫後執行 verify_addons.py。原始檔的 SHA-256 位於 addons_sha256.json；.uid 等額外生成檔不列入封存比對。

## 如何執行

1. 下載公開儲存庫（唯讀查閱不需登入），解壓縮後切換至同時含 project.godot、addons、examples、review_evidence 的根目錄。
2. 可先執行 `python review_evidence/verify_addons.py`；若有 DIFFERENT 或 MISSING，請比對檔案並確認版本，不要直接覆蓋原版套件。
3. 使用 Godot 4.6 相容版本匯入根目錄 project.godot，F5 為無牆範例；若要查看有牆範例，開啟 addons/gwo_host_presets/examples/wall_arena_example.tscn，按 F6 執行。請注意根目錄視窗設定以無牆範例為主。
4. 若要重現第 4.4 節的 headless 功能檢查，開啟終端機，將下面的 godot 替換為本機 Godot 執行檔名稱或完整路徑（Windows 可使用 Godot 的 console 版，PowerShell 下完整路徑前加 &）。已使用 Godot 4.8.stable.official.6b1d9928d 實測，其他版本請自行確認。

```sh
godot --headless --path . --editor --import
godot --headless --path . --script res://examples/smoke_test.gd
godot --headless --path . --script res://examples/full_wiring_test.gd
godot --headless --path . --script res://examples/audit_probe.gd
```

| 測試腳本 | 預期結果 | 驗證範圍 |
|---|---|---|
| examples/smoke_test.gd | 27 個 PASS；SMOKE FAILURES: 0 | 無牆基本接線、生成、上限、階級、死亡、無敵狀態 |
| examples/full_wiring_test.gd | 31 個 PASS；FULL WIRING FAILURES: 0 | 無牆完整接線、速度取樣、Prediction、真實碰撞傷害及生命週期 |
| examples/audit_probe.gd | 12 個 PASS；AUDIT PROBE CHECKS=12 FAILURES=0 | 有牆兩種傷害接線、登記、無敵、死亡、遊戲結束 |

每支腳本退出碼為 0 代表該腳本所有檢查通過。full_wiring_test.gd 中的 invalid explicit Area2D velocity 是刻意測試錯誤接線，出現一次 GWO Defaults configure 錯誤訊息屬預期現象，應同時顯示拒絕錯誤輸入的 PASS；不可忽略其他未預期的錯誤。

補充診斷（不計入 70 項功能檢查）：

```sh
godot --headless --path . --script res://examples/rank_interval_probe.gd
```

診斷重現預設 5 秒、0.5 秒讀回不支援、1.5 秒讀回有效、2.5 秒的 setter 拒絕及 2 秒設定成功。5 項診斷通過只表示如實重現現有介面不一致，不代表限制已修正。

## 紀錄

logs/：
- R6-smoke.log、R6-wiring.log、R7-audit-probe.log：2026/12/21 封存版本分開測試的原始紀錄。
- merged-smoke_test.log、merged-full_wiring_test.log、merged-audit_probe.log：以兩套封存來源組成合併專案，重新執行 70 項功能檢查的紀錄。
- merged-rank_interval_probe.log：補充診斷原始紀錄。

GWO_30_Enemies.csv：組員以 Godot 4.7.2 stable、RTX 4060 Laptop GPU、Compatibility 渲染模式進行 30 隻敵人測試匯出的原始 CSV。Profiler 區段 category_frame_time 欄位共有 3,599 個有效樣本與 1 個空值；秒換算毫秒後平均 6.874 ms。與 headless 測試不同，此為單次實際圖形環境測試，非跨硬體效能保證。

## 程式節錄來源

報告程式 3.5 的兩個檔案位於 examples/clean_host/gwo_example_main.gd（8–16 行）及 examples/clean_host/gwo_example_player.gd（17–22 行），皆與 R6 封存來源逐位元一致。報告程式 3.6 的來源為 addons/gwo_host_presets/examples/fixed_hit_host.gd（10–25 行）。

本目錄中的 2026/12/21 資料為功能檢查與效能量測；不要將個別自動檢查的 PASS 解讀為涵蓋所有遊戲與導航情境。

## L01–L04 四關量化驗證（2026/12/26）

報告書第 4.3 節新增四關對照量測，請見 [L01-L04/README.md](L01-L04/README.md)。此資料夾包含原始座標、分析腳本、彙整結果、圖 4.5 的實測位置對照圖、完整測試紀錄及用於重現的獨立四關專案 ZIP。

四關測試與本 repo 的 70 項功能檢查為不同驗證範圍；完整 GWO 相對 DIRECT 增加最近鄰距離，但未證明包圍角度更均勻。完整展示專案及原始紀錄另存於此目錄，根目錄 addons/ 與 project.godot 不變。
