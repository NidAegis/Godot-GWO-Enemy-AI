# P-08 Optional Runtime Toolkit — Developer View Master + Opt-in Host Visual Contract

> **P-08 RD CANDIDATE / independent QA pending.** P-07 minimal shell is **PASS/CLOSED and accepted**; P-06 documents and P-05-C1 Core remain accepted. This P-08 candidate has NOT been tested in Godot 4.6 by RD. **Package Ready for Member Testing: NO / NOT READY.** Other Godot 4.x versions: NOT VERIFIED.

This is **optional** `res://addons/gwo_ai_tools/`, not part of required `res://addons/gwo_ai/`. The Core and an unmodified Host may run without Toolkit. No EditorPlugin, Autoload, fixed Host Enemy node name, Sprite path, or extra Core signal is required.

## Install and Inspector: P-08 behavior

1. Back up the working Godot 4.6 stable Host. Copy `addons/gwo_ai_tools/` intact to `res://addons/gwo_ai_tools/`. Instance `gwo_runtime_panel.tscn` as a scene child; keep your own Player/Enemy/Gameplay unchanged. See `docs/Toolkit_Integration_Guide.md` for optional Host visual wiring.
2. The scene instance exports three `bool` Inspector properties, all **true** by default:
   - `enable_developer_view` — master developer observation / player-view mode.
   - `enable_runtime_panel` — P-07 Panel-only preference.
   - `show_gwo_debug_visuals` — opt-in developer visuals preference.
3. Panel visible permission: `enable_developer_view AND enable_runtime_panel`. If permitted, the retained P-07 `_expanded` state selects the **Close** panel or the collapsed **Open** button; master or panel OFF hides both, and does not reset `_expanded`.
4. Effective Host developer-visual permission: `enable_developer_view AND show_gwo_debug_visuals`. Visual-only OFF does not close the Panel; Panel-only OFF does not change effective Host visual permission. Master OFF wins over both sub-options. Master ON restores their prior settings.
5. If changing Inspector values while the game is stopped, use fresh F5. In the *same running session* use Godot's **Remote Inspector** or an authorized caller; no runtime keyboard shortcut is installed. Decorative Controls ignore input, and hidden UI does not intercept gameplay.
6. Disconnect the optional Host display observer and remove its Host-owned integration if present, then remove the Toolkit scene instance and `addons/gwo_ai_tools/` to roll back. Do not remove or change `addons/gwo_ai/`, Host movement, Rank, or collision.

## P-08 Toolkit-only public interface — NOT a Core API

```gdscript
signal gwo_debug_visual_visibility_changed(enabled: bool)
func are_gwo_debug_visuals_enabled() -> bool
```

The getter returns the **effective** master/visual conjunction, **not** whether a Host has integrated the optional contract. The signal is emitted only when that effective bool **changes** after initialization; a Host must **connect first and immediately read the getter** to apply Inspector OFF at startup. No redundant signals are emitted when a setting changes without changing effective permission. No `settings_changed` or Core Rank signal is added. The Toolkit never searches Host enemies or changes Sprite, Shader, modulate, Material, Rank, Fitness, or Gameplay.

Host integration is **opt-in**. Its own display adapter subscribes and performs initial readback, then applies presentation-only state to its own enemy/debug/guide visuals; it must apply the current state to new spawns and keep it across Rank changes and lifecycle transitions. Host is the sole owner of base art and display effects. If no Host integration exists, classify GWO developer visual hiding as **UNSUPPORTED / INTEGRATION PENDING**; do not claim Master OFF magically removes Host-created ABD colors.

The P-08 *controlled QA Host* demonstrates this optional contract with `host_debug_visual_adapter.gd` and a minimal `enemy.gd` `_draw` display gate. The existing Host orange base body remains visible with visuals OFF; visuals ON preserve the earlier rank-colored body exactly. This is **not** a drop-in adapter for every member Host; their Sprite/Node/Shader implementation differs. It changes no authoritative Rank or movement. The controlled Host is not a clean member Host.

## Scope limitations

**Implemented in P-08 RD candidate:** three Inspector properties, master/suboption precedence, retained P-07 Open/Close preference, Toolkit signal+getter, test-only Host opt-in demonstration. **Not implemented:** full F2–F9 controls, numeric +/- values, Session Runtime, settings/rank readback, Guide or Debug Labels UI, Invincible/J/Reset, automatic Host visual hiding when not connected. Actual clean-member-Host installation: **NOT EXECUTED**. Independent V-S01–V-S06 and Godot 4.6 V-R01–V-R08 QA: **PENDING**. Rollback to the unchanged formally accepted `P07_ToolkitShell_CorePackage_RD.zip`.

## P-09 accepted-baseline extension — RD candidate, awaiting independent QA

P-01 through P-08, including the P-08-C1-F scene persistence correction, have been **formally PASS/CLOSED**. This P-09 revision is **RD CANDIDATE ONLY** and not yet QA accepted; the preexisting historical paragraphs above are source-time records. Package Ready for Member Testing: **NO / NOT READY**. Target: Godot **4.6 stable**; other Godot 4.x versions are not verified.

The *single* Inspector developer/player display Master is `enable_developer_view: bool = true`. Existing children `enable_runtime_panel: bool = true` and `show_gwo_debug_visuals: bool = true` retain separate preferences. Panel permission = `enable_developer_view AND enable_runtime_panel`; GWO debug visual permission = `enable_developer_view AND show_gwo_debug_visuals`. Open/Close expansion (`_expanded`) persists within a running session; this does not change GWO Rank/Gameplay.

P-09 introduces a **Toolkit-only** public opt-in Host Diagnostics contract:

- `signal developer_view_visibility_changed(enabled: bool)` — fires **only when the Master state changes**, not when only a child toggle changes. No per-frame/duplicate emission.
- `func is_developer_view_enabled() -> bool` — returns the current sole `enable_developer_view` value, **not** an AND of child options.
- Existing P-08 visual signal `gwo_debug_visual_visibility_changed(enabled: bool)` and `are_gwo_debug_visuals_enabled() -> bool` are independent and unchanged; visual notifications still reflect Master AND visual child.

A Host **may opt in** its own developer-only Diagnostics root. It must connect to the Master signal **first**, then read the getter and immediately apply that value, including when Inspector starts OFF. The Toolkit neither finds nor hides unknown Host HUD nodes. In the controlled QA fixture, `host_developer_diagnostics_adapter.gd` subscribes to this contract with exported `toolkit_path` / `diagnostics_path`; `Main/Diagnostics` contains only developer test `Left` and `Right` Labels, including `RESULT` and `LIVE GATES`. Its visibility changes, but `main.gd` continuously computes and emits QA/Output results. Normal player HUD, where present in another Host, must stay *outside* the opted-in root.

**Preserving Host display preferences:** the controlled Observer remembers preexisting `Diagnostics.visible`, captures it when switching Master ON→OFF, and restores that value on OFF→ON. Host code that additionally owns a diagnostics visibility preference should call the observer's Host-only `set_diagnostics_visibility_preference(bool)` instead of directly competing over `.visible`. This method is **not** a Toolkit or Core API and does not install itself in any other Host.

No Observer or no Toolkit Master API = **UNSUPPORTED / INTEGRATION PENDING** for automatic Host Diagnostics hiding, not Core failure. This does not install F2–F9 controls, numeric sliders, Session Runtime, full developer/player view for arbitrary Host UI, or Clean Host integration. Uninstall by removing the opt-in Observer node, any Host-owned adapter script and optionally the Toolkit instance; preserve original Core. See `docs/Toolkit_Integration_Guide.md` and `docs/QA_Checklist.md`. P-09 N-S01–N-S06 and N-R01–N-R09 require independent QA; RD source check is not Runtime PASS.

## P-10 Developer-only control permission contract (RD candidate, QA pending)

**Source:** accepted P-09 Core+Toolkit or accepted P-09 controlled Host, respectively. P-01–P-09 are formally PASS/CLOSED; P-10 is a new **RD STATIC CANDIDATE**, not accepted by independent QA. Godot **4.6 stable** is targeted; Godot Runtime/Editor P10-R01..R12 is **NOT EXECUTED by RD**. Clean member Host testing, fully implemented Runtime Toolkit, and complete cross-Host player mode remain **NOT COMPLETE**; Package Ready **NO/NOT READY**.

The sole authority is the existing Toolkit `GWORuntimePanel.is_developer_view_enabled() -> bool`, which reads `enable_developer_view` only. This step **does not change any Toolkit GDScript, Toolkit Scene, the GWO Core, or either Visual/Diagnostics observer**. Toolkit panel visibility and opted-in Host visuals still follow P-09; *control permission is a separate Host-owned opt-in responsibility*. Master OFF must hide supported developer UI **and** prevent its linked developer commands, without pausing GWO AI or the QA result calculations.

In the controlled QA Host, only these keys are development/test commands: `SPACE` (Direct/GWO), `F` (Formal toggle), `T` (TRUE_DEATH QA), `N` (INVALID_STATE QA), `M` (MANUAL_DESPAWN QA). `Main._unhandled_key_input` checks the live getter before dispatch; `_set_formal_mode`, `_start_lifecycle` and `_start_manual_despawn` have independent entry guards. Missing Toolkit node, missing getter or non-bool return **fail-closed** for these commands and produce a one-time `P10 INTEGRATION PENDING` trace. Denied keys produce bounded `P10 BLOCKED` traces (one per key per session). These diagnostics are **not** authorization state caches. Normal movement (`WASD`/arrows in `player.gd`), spawn/physics, Core rank, Formal computation, Output/Debugger and the original true QA Gate/RESULT booleans are unaffected.

**Host opt-in, not automatic protection:** each future Host must classify its own developer vs normal/shared keys, UI callbacks and accessible command methods; gate the final command entry with the live Master getter and preserve normal Gameplay. Do not globally disable SPACE/F for unrelated Hosts. A Host with no integration is **INTEGRATION PENDING**; Toolkit UI being hidden does not automatically disable its Host-specific development hotkeys. Separate legitimate F5 sessions are needed to test T/N/M; initial Fresh F5 Master OFF may truthfully yield `RESULT: WAIT`. This is not a QA failure merely because normal development test prerequisites were not triggered. Do not insert bypass to force PASS. See the P-10 QA/installation addenda and rollback SHA in VERSION.


## P-11 optional read-only Session Runtime / Mode foundation (RD candidate; independent QA pending)

**Source identity:** P-10 accepted Core+Toolkit ZIP `5b577fd39eedb4e18226eef710b02912730dd389fab289c6465377ac61581f75`; P-10 accepted controlled Host `738f9ddfeb60e655bad1f7fe512b23ceb778c58d94a81d19b1a1ab14a89291bc`. Historical sections above describe their original candidate dates; **P-01 through P-10 are now formally PASS/CLOSED**. P-11 itself is **RD candidate only**. Godot **4.6 stable** is the QA target; other 4.x is not verified. P-11 runtime and new member Clean Host installation are **NOT EXECUTED by RD**. Package Ready = NO/NOT READY.

**New Inspector property on `GWORuntimePanel`:** `status_provider_path: NodePath` (default empty). Optional Host-owned node at that path must implement exactly `func get_gwo_runtime_readback() -> Dictionary` and return independent keys `"session_seconds": float` (finite, nonnegative seconds since the true Host session began) and `"mode": String` (either `"DIRECT"` or `"GWO"`, from the Host's actual current Mode). The Toolkit resolves **only this explicitly configured node**. It never reads arbitrary Host private fields, never supplies default 0/GWO, never starts its own Host session clock, never changes Mode, and never touches GWO Core. Read-only display updates about four times per second with no logging each frame. A wholly missing Provider shows `Not connected`; invalid/missing return fields show `N/A` independently. A valid elapsed time of **0.0 s** is possible at the genuine beginning of a session and is distinct from unknown data.

**Controlled QA Host wiring (NOT a universal Host script):** Under `Main`, add a separate `HostRuntimeStatusAdapter` Node with script `res://host_runtime_status_adapter.gd` and `host_path = NodePath("..")`. Set sibling `Main/GWORuntimePanel.status_provider_path = NodePath("../HostRuntimeStatusAdapter")`. The Host-specific Provider reads existing P-10 `Main._elapsed` (the accumulated `_process(delta)` timer) and `Main._gwo_mode` (the actual boolean changed by authorized SPACE). These are **Host-owned internals**, used by its own Provider; other games must implement their own Provider mappings, not copy these member names. Toolkit does not depend on `Main`, `main.gd`, Scene instance names, Host Gameplay or static Host paths. It requires neither EditorPlugin nor Autoload.

The P-07 Open/Close `_expanded` preference, P-08 GWO visual opt-in, P-09 sole `enable_developer_view` Master/Diagnostics, and P-10 **developer-only command guard** remain in force. `enable_developer_view=false` (or `enable_runtime_panel=false`) hides the entire Panel and new status rows; neither resets Host elapsed time or changes Mode. Re-showing the panel reads the **same Host session**, not a restarted Toolkit clock. No F2–F9, +/- settings, extra Mode toggle, Session write API, Rank/Surround/etc. is included. A Host with no Provider remains healthy but **not connected**, not falsely verified. Remove the optional Provider/Panel nodes to revert the display; for formal rollback restore untouched P-10 accepted archives. See `docs/Toolkit_Integration_Guide.md` and `docs/QA_Checklist.md`.


---

## P-12 — Read-only Pack Summary (RD candidate, 2026-10-20)

P-11 Session Runtime / Mode is **formally PASS/CLOSED** per the latest 4. Technical Integration decision. P-12 changes only the optional read-only display; **P-12 independent QA is pending** and Package Ready for Member Testing remains **NO / NOT READY**. The previous P-11 RD-pending paragraphs are historical as originally packaged, not the current acceptance status.

**Single Host opt-in contract** (same P-11 method, not a second provider):

```gdscript
func get_gwo_runtime_readback() -> Dictionary:
    # Existing required P-11 keys: session_seconds: float, mode: "DIRECT" | "GWO"
    # P-12 new optional keys:
    # "mob_count": int >= 0
    # "rank_counts": {"Alpha": int >= 0, "Beta": int >= 0,
    #                 "Delta": int >= 0, "Omega": int >= 0}
    return {}
```

The P-12 columns are **Mobs Current** and **Ranks A/B/D/O**. `0` is a valid zero; absent Provider => `Not connected`; invalid/missing individual field => `N/A` while other valid fields remain readable. No setting writes, new Mode/Registry/Rank authority, +/- adjustment, or F2–F9 controls are introduced. If even one applied Rank is not yet valid, a compliant Host can omit `rank_counts` until handoff settles; the panel must not display an invented candidate distribution.

**Controlled Host-only implementation:** existing `HostRuntimeStatusAdapter` accesses the same actual Manager-owned `registered_adapters` snapshot used for existing Host diagnostics. It counts valid, still-registered, non-queued Adapter objects and reads their **applied** `GWOEnemyAdapter.get_wolf_rank()`. Transient `get_rank_assignments()` candidate output, Scene Tree child counts, Sprite colors, and the Host test-only raw cohort must **not** replace those values. Manager's `registered_adapters` is documented as **internal implementation detail**, **not** a stable Core public cross-project API; this narrow lookup is supported only by the supplied controlled Host Source and is not a generic member-Host installation instruction. A different Host must adapt its own legitimate authoritative read-only source behind the same opt-in method, or report N/A. Never modify the Core to force the display to match an expected count.

**Controlled Host paths** remain `GWORuntimePanel.status_provider_path = ../HostRuntimeStatusAdapter` and `HostRuntimeStatusAdapter.host_path = ..`; P-12 adds a script default `HostRuntimeStatusAdapter.manager_path = ../GWOAddonManager` without changing `main.tscn`. Any host with a different Manager topology must explicitly configure the Host-owned Provider, not rely on Toolkit node scanning.

**Consistency/timing:** Core Registration and Lifecycle can change Registry entries ahead of periodic Rank application; the Provider does not apply/reorder Rank, advance cadence, or cache counts. It outputs valid currently applied assignments, or N/A for an unsettled/unsupported Rank. On the next ordinary read, all rows reflect the latest snapshot, including after Master OFF/ON and Close/Open. Master OFF conceals the entire Toolkit while Core/GWO/QA continue; P-10 protected developer-only commands remain forbidden. The Controlled Host remains test-only; clean member Host installation is **NOT EXECUTED**; Godot target is 4.6 stable, other 4.x **NOT VERIFIED**.

**Rollback:** keep the accepted P-11 pair untouched. Revert to exactly `P11_ReadOnlyStatus_CoreToolkit_RD.zip` SHA-256 `412f9cc67257cc6b57d27a4fbc2a9482ea3e2b0f089a6ff1d1b00854d147c604` plus `P11_ReadOnlyStatus_HostFixture_RD.zip` SHA-256 `9bdeb35261a6a78746245b55a3db2118f968a6c82cdd2963e6c798da23ee03e1`. Do not mix versions and claim an accepted pairing. Earlier P-10 and P-09 versions remain historical rollback options.


## P-13 — F2 Mode toggle via optional Host-owned action (RD candidate; independent QA pending)

P-01–P-12 are **formally PASS/CLOSED** under the latest 2026-10-21 integration decision. Earlier stage-specific "no F2" or P-12 "QA pending" statements in this cumulative README describe those earlier deliverables, not P-13. This candidate adds only **F2 Mode**; F3–F9, +/- and other settings remain unimplemented. Godot 4.6 stable Runtime P13-R01..R10 **NOT EXECUTED by RD**; P-13 **NOT CLOSED** and Package Ready **NO**.

`GWORuntimePanel` uses the existing explicit `status_provider_path`, which must point to a Host-owned Provider offering `get_gwo_runtime_readback() -> Dictionary` and, optionally, `request_gwo_mode_toggle() -> bool`. The new F2 Button says `F2 Mode: GWO` or `F2 Mode: DIRECT` based on the real Host readback, **not** click count. The F2 keyboard input is received only in `gwo_runtime_panel.gd::_unhandled_key_input`; Button `pressed` and the key share `_request_f2_mode_toggle()`, which checks Master/Panel/action/readback, protects reentry, requests once, and rereads the authoritative mode. Only a **strict Boolean true** from the Provider means accepted success. Missing Provider = `Not connected`; present Provider without action = `Unsupported`; damaged readback = `N/A`; the button is disabled for all three. An unsupported F2 key event remains unconsumed for other Host Gameplay. Other games must intentionally opt in and coordinate their own F2 key bindings; no global InputMap or input injection is installed.

The Toolkit NEVER writes Host `_gwo_mode`, calls `Enemy.set_gwo_mode()`, or creates its own authority. The supplied controlled Host Provider forwards the optional Action to the one Host Main `_request_developer_gwo_mode_toggle()` method; **Host itself checks `_p10_developer_command_allowed()` immediately before writing** and guards reentry. Original SPACE calls that same Host method and retains the exact `P03 HOST | mode=` Output. The Host Master is the sole source of developer permission: **Master OFF** hides Panel/Open/Close, denies F2 Button, F2 key and direct Host/Provider calls; **Panel-only OFF** denies the new F2 controls but preserves original SPACE permission; **Visual-only OFF** does not disable otherwise permitted Mode controls. Provider Action is optional; unknown Hosts can keep functioning read-only without implementing it. Uninstalled Toolkit means controlled Host's developer commands fail closed under P-10, not Gameplay failure.

P-11 Session Runtime and Mode plus P-12 Mob/Applied Rank readbacks retain their exact keys, type rules, and ownership. Mode change never resets the Host clock, rewrites Rank/Fitness/Movement, forces Lifecycle, or changes QA RESULT Gates. There is one shared Mode writer, no new Core API, no scene rewiring, no member-Host assumptions. Install by adding the unchanged `addons/gwo_ai/`, optional `addons/gwo_ai_tools/`, a Host-selected Provider and a **separately guarded** Host Mode method. The included `host_runtime_status_adapter.gd` and `main.gd` are controlled test-fixture examples, not a universal Host integration.

**Rollback:** restore the *untouched accepted P-12 pair together*: Core `P12_ReadOnlyPack_CoreToolkit_RD.zip` SHA256 `24efa6d6aa4515f74b126b998675e1012e9a9df85a777066fafebca912fa08ef`; Host `P12_ReadOnlyPack_HostFixture_RD.zip` SHA256 `b53a1bcf39a2deb3e47b5d6b2bb7de5955e86aa8501db63c487dff2c3fbdffb6`. P-11 is direct historical rollback; P-10/P-09 older historical references. Do not mix accepted pairs or overwrite accepted ZIPs. Full Toolkit and clean member Host installation remain incomplete/unexecuted.


## P-13-C1 — F2 mouse-button reliability correction (RD candidate; independent QA pending)

The previous P-13 Candidate passed independent Static QA 10/10 but **failed Runtime R02**: a legal F2 mouse click sometimes failed to switch the Host Mode. The exact Runtime root cause is **not proven**. Source inspection found `_sync_f2_button()` repeatedly wrote `disabled = true` and then `false` at each 0.25-second readback poll, even with unchanged legitimate Provider/mode/permission. This is a plausible Button mouse-down/up interruption; do **not** claim a verified runtime fix until C1-R02 independently passes.

C1 computes `expected_label` and `expected_disabled` together, then writes each Button property **only when its effective value has changed**. Provider absence and unsupported/malformed mode still disable the control; the Developer Master/Panel-only gates are unchanged. The scene (`gwo_runtime_panel.tscn`), Host Mode Writer, Provider and Core are unchanged. Existing mouse `pressed` and F2 hotkey continue calling the same one Toolkit request; SPACE remains Host-owned.

**Optional F2-only diagnostic (default OFF):** Inspector `Enable F2 Input Trace` (`enable_f2_input_trace`) can be enabled for an isolated Godot 4.6 QA session. It prints `P13C1 F2TRACE` lines for actual Button `button_down`, `button_up`, `pressed`, Provider call and strict Boolean return, with separate cumulative counters and the before/after **real Host readback**. The trace is silent unless `Enable Developer View` AND `Enable Runtime Panel` are also ON. It does not intercept input, change action dispatch, create Host authority, change QA RESULT, or monitor all Gameplay keys. The Button signals only count events delivered to that Control; a physical click missed before reaching the Button will not appear. QA **must independently record the physical click count** (notes/video) and reconcile it with `P03 HOST | mode=`; the trace does not expose Host's internal Guard decision because protected `main.gd` is unchanged.

**Required QA:** C1-R02 at least **3 fresh F5 sessions × 10 valid F2 mouse clicks** (30 total), including normal clicks, slower clicks, a mouse hold crossing the ~0.25 s poll boundary, and one Close→Open. Every legal click must produce one `pressed`, one accepted Provider action and one true Host Mode transition, with no loss, duplicate or delayed toggle. Any missing legal click is R02 FAIL, not a pass percentage. Recheck F2 key, SPACE (preserve historical intermittent report), Master OFF direct-call denial, Panel-only OFF/Visual-only OFF, missing/unsupported Provider, live Session/Mode/Mob/Rank, Scene Reload and original QA Gates. Runtime **NOT EXECUTED BY RD**; only independent QA and the 4. integration role may close P-13.

**Rollback:** Restore the untouched paired P-12 Accepted Core+Toolkit/Host ZIPs. Do not overwrite or promote the original P-13 FAIL files; this C1 is a new candidate.


## P-14 F3 Formal / F2-F3 equal two-column row

**Current P-14 status (2026-10-23): RD candidate; NOT QA CLOSED.** P-01–P-13 are formally CLOSED, with the untouched P-13-C1 accepted Core/Host pair as the **only** direct implementation baseline and rollback. Old P-13 and C1 candidate/pending paragraphs above are historical, not the current verdict.

Only F3 Formal GWO and the equal-width F2/F3 two-column UI row are new. Inspector `Enable Developer View` is the single Master. `Enable Runtime Panel` gates both F2/F3 controls and their hotkeys; `Show Gwo Debug Visuals` does not gate valid commands. F3 Button and F3 unhandled non-echo key both call `_request_f3_formal_toggle()`. This checks opt-in methods `get_gwo_formal_readback() -> Dictionary` (exact Boolean `formal_enabled`) and `request_gwo_formal_toggle() -> bool`, then requests once and rereads actual Host state. Mouse/keyboard use one request and a reentry guard. Unsupported providers never consume the F3 key. Missing Provider => `Not connected`; missing capability => `Unsupported`; malformed data => `N/A`. These statuses disable the button; polling updates the F3 label and disabled flag **only upon change** to protect mouse down/up reliability. F2 remains the previously accepted request/trace logic, with only its NodePath moved into the new `ModeControlRow`.

The provided Controlled Host Provider **only forwards** the readback to `_p14_formal_control_readback()` and action to `_request_developer_formal_toggle()`. The Host validates Master and Panel **again at the method boundary**, then calls its existing `_set_formal_mode(not before)` exactly once. That preexisting method is the only Formal writer: Core Manager `set_setting(&"formal_gwo_for_omega", enabled)`, Host `_formal_enabled`, then live Enemy `set_formal_enabled(enabled)`; the existing legacy `F` entry remains enabled under its original P-10 Master-only policy. Host readback comes from `_formal_enabled` after the Manager accepted the setting, not a Toolkit cached state. Neither Toolkit nor Provider has a second Formal writer or changes Core. A strict Boolean true plus changed true readback is needed for an accepted Toolkit transition. Direct Host F3 action and direct Provider action fail closed when Master OFF or Panel-only OFF. This optional extension is not a mandatory GWO Core interface or a universal Host implementation.

F4–F9, six `+/-` rows, Move Speed, fixed Close, Surround Guide, diagnostics deduplication, Editor F9 ownership and removal of legacy SPACE/F are **not in this P-14 candidate**. Original P-11/P-12 read-only Session/Mode/Mob/Rank, QA RESULT, GWO Core and Gameplay stay unchanged. Godot target **4.6 stable**; RD static self-check is NOT independent QA and runtime has **NOT EXECUTED**. Full Toolkit and member Clean Host installation remain NOT COMPLETE; Package Ready **NO**.

**Rollback:** restore both original, unmodified P-13-C1 Accepted ZIPs together (Core SHA256 `63d79d3035495792ed5a8e604402f4bbc1d83296df0c113a030fbf8cf8697333`, Host SHA256 `defa80283f8ad9dfd74af35157190309609cdc87636e0224b232d80ac863268e`). Do not replace them with the Try files or mix unrelated versions.


## P-15 optional Move Speed numeric control (RD candidate; independent QA pending)

Only one +/- row is introduced. It requests `get_gwo_move_speed_readback() -> Dictionary` and `request_gwo_move_speed_step(direction: int) -> bool` on the opt-in Host provider. Missing provider displays **Not connected**; missing methods **Unsupported**; malformed, inconsistent or permission-denied readback **N/A**. The Toolkit never writes Enemy properties and does not cache an independent speed value. The row has step 50 px/s and Host bounds 20..1500 px/s in this controlled fixture; the Host may clamp the last step (36 -> 20, 1486 -> 1500). Boundary buttons are disabled. No Move Speed hotkey was added. All previous F2/F3 and P11/P12 readbacks remain.

Developer Master OFF hides all developer UI and denies direct Host and provider requests; Panel-only OFF denies this new Action; Visual-only OFF does not. Unknown Hosts must explicitly opt into the numeric capability; this is not a required GWO Core API. Godot 4.6 real runtime and measured movement are **NOT EXECUTED by RD**.

## P-16: Host Move Speed 100 / zero-boundary calibration (RD candidate, runtime QA pending)

P-15 was formally **PASS/CLOSED** and promoted by the 4th technical integration lead. P-16 changes **only the controlled Host's active default and lower bound**: default **100 px/s**, minimum **0 px/s**, increment/decrement **50 px/s**, maximum **1500 px/s**. Earlier P-15 documentation describing 86 / 20 remains a historical record, not the P-16 runtime contract. The **unmodified** `enemy.gd` / `enemy.tscn` still declare the previous export default of 86, but the controlled Host writes its authoritative 100 (or subsequent chosen value) to each eligible spawned raw Enemy **after instance creation, before Bridge intake and the first physics frame**. Its `velocity = direction.normalized() * move_speed` physics consumer is not modified.

`0.0` is a finite, legitimate speed; it must not be treated as missing/false/unsupported. It means **stop movement only**, NOT death, despawn, rank reset, Registry removal, Formal/GWO shutdown or paused AI computation. Existing or future legal live Enemy Consumers must match the Host value. With the existing step/clamp, the required path is **100 -> 50 -> 0 -> 50 -> 100**; at 0, Minus is disabled, Plus is enabled. Readback value is explicitly numeric 0, so the Panel shows **0.0 px/s**, and all successful actions require a new Host readback. Current Host controls remain method-guarded by Developer Master and Runtime Panel settings, while Visual-only OFF must not block authorized updates. Unsupported/missing/malformed Providers fail closed.

**QA scope:** verify initial 100 (Host/Panel/Enemy), zero-boundary, reasonable observable stop/resume in both Direct and GWO, existing and future Enemy Consumers, permissions and fail-closed paths, save/reload, real Output/Debugger. While the developer intentionally sets 0, pre-existing movement-based QA gates may truthfully report FAIL; do not suppress or rewrite them, and restore positive speed for movement-related regression assertions. **Do not repeat P-15's already-accepted positive-speed displacement/time measurement.** Godot 4.6 P16-R01..R10: **NOT EXECUTED BY RD**. Roll back the *unchanged paired P-15 Accepted* archives, Core SHA-256 `616afbb9a3c37a8efe64136fba472e57a8e2a0ff12617210e09b090c4fc7590f`, Host SHA-256 `c0cfaeaf66d40fb89b5608153b5dd84477ccd3f4d877c19d9671ef4b0ca491e4`. P-16 is NOT CLOSED; Package Ready remains NO.

## P-17 current controlled Host key map (supersedes historical SPACE/F instructions)

In the P-17 **controlled fixture**, Mode is requested via the existing F2 Toolkit Button/Hotkey, and Formal via F3; both use their existing Provider-to-Host permission-checked actions and real readbacks. The Host Main `_unhandled_key_input` intentionally dispatches **T/N/M only** for QA/lifecycle, and no longer dispatches `KEY_SPACE` or `KEY_F`. This is **not** a change to the public Portable Core API or a required mapping for another Host. Master OFF still blocks all developer actions; Panel-only OFF blocks F2/F3, and Visual-only OFF does not. All original Mode/Formal writers and GWO behavior are retained.

**Unverified GUI focus exception:** Godot's focused Button can receive SPACE through `ui_accept` even without a Host SPACE key branch. The accepted Toolkit focus configuration remains unchanged; whether focused F2/F3 still responds to SPACE requires Godot 4.6 R06. Do not claim that the SPACE physical key is globally suppressed. If it does trigger a Button unexpectedly, do not patch Toolkit focus/input without additional integration authorization. Historical P-10 through P-16 instructions below remain archived verification history, not active P-17 key instructions.

## P-17-C1: Focused F2/F3 physical SPACE suppression (RD candidate; Godot runtime pending)

This amendment addresses the **confirmed P-17 R06 blocking defect**: after a mouse click focuses F2, physical SPACE may activate `Button.pressed` through Godot's `ui_accept` GUI path, even though the controlled Host no longer dispatches `KEY_SPACE`. The F3 focused case must be separately tested. The proposed mechanism is a small Toolkit-local `CanvasLayer._input(event)` handler: for a physical/logical SPACE **only while F2ModeButton or F3FormalButton owns GUI focus**, consume the key event *before* `Control._gui_input`; track an intercepted key-down to also consume its matching key-up if focus changes mid-press. Without F2/F3 focus, SPACE is **not** consumed. The existing `focus_mode`, `ui_accept`, project InputMap, Tab/Enter focus navigation, F2/F3 button signals, dedicated F2/F3 key handling, Provider, and Host writers are left intact. This is not a global SPACE ban and does not alter unknown Hosts' gameplay when neither F2 nor F3 is focused.

Master OFF / Panel-only OFF remain fail-closed; Visual-only OFF does not block authorized F2/F3. No protected GWO Core, Host action, Move Speed, T/N/M, Rank, Gameplay, or QA RESULT is modified. The exact Godot 4.6 event order and focus behavior, including key-down/up, focus lost mid-key, F2/F3 mouse clicks, hotkeys, Tab/Enter navigation, and no-focus SPACE gameplay, **REQUIRE REAL RUNTIME QA**. This is Source-level reasoning, **not proof** that P17-C1-R06 passes. P-17 remains FAIL/OPEN until independently verified and formally closed. Rollback is the unchanged paired P-16 Accepted Core/Host archives; never promote this candidate on RD static checks alone.


## P-18 — Pinned Close Header and Scrollable Runtime Panel (RD candidate)

Source baseline: P-17-C1 formally PROMOTED / ACCEPTED by the 4th Technical Integration Lead on 2026-10-25. P-18 remains a new RD-only CANDIDATE; independent QA / Promotion are pending.

The expanded Toolkit Panel now has `ExpandedPanel/MarginContainer/PanelColumn/FixedHeader` (the `GWO Runtime Control Panel` title above the ONE fixed left-aligned Close button), followed by a non-scrolling separator and a bounded `ScrollContainer/Content`. The header/Close stays in place when content scrolls; Close hides the full expanded panel, leaving only Open. The `OpenButton` remains a sibling of `ExpandedPanel` under `UI`. Scrolling never installs alternate Mode/Formal/Speed authority.

Existing supported functions only: F2/F3 mouse and keyboard, one Move Speed +/- row, Session/Mode/Mobs/Ranks readbacks. The original Focused SPACE guard is retained with updated F2/F3 NodePaths. F4-F9, five additional numeric control rows, Surround Score and other leader-host-specific features shown in historical drawings are NOT implemented as part of P-18. No dummy enabled button or simulated Host truth is added. This panel remains portable and opt-in; unsupported Host capabilities remain disabled/N/A.

`enable_developer_view=false` hides the complete developer view and forbids Toolkit developer actions; `enable_runtime_panel=false` hides both Open and Expanded UI and disables panel actions; `show_gwo_debug_visuals=false` affects visuals without disabling permitted controls. Collapse/expand is separate from Inspector disable. Core/Host gameplay and QA Gate truth never depend on visible UI.

QA: in Godot 4.6 open the Controlled Host `project.godot`, Fresh F5, scroll content fully down and verify Title/Close remain fixed and clickable; Close then Open, F2/F3 action with genuine Host readback, F2/F3 Focus then SPACE inert, move speed, live status, Inspector Master/Panel/Visual variants and scene save/reopen. Record Output/Debugger. If contents do not overflow at some viewport sizes, verify with QA-only constrained viewport; do not ship temporary controls. P18-S01..S10 source self-check is distinct from independent P18-R01..R10 Godot Runtime evidence.

P-18 direct Accepted / rollback originals: Core ea5227c831034468d7b33ab44a9c3dce331dc5f55f1378239d98ff72f4eb3648; Controlled Host c1c8483d4d6996f6424d63d4abf20dad0e7945bc6ea93d6d3dbe2df5c431c377. Never overwrite these original Accepted ZIPs; P-18 direct rollback restores both unmodified P-17-C1 originals. Package Ready: NO / NOT READY; clean member Host install: NOT EXECUTED.


## P-18 UI correction — user-requested revised RD candidate (NOT ACCEPTED)

The original P-18 QA stopped at Fresh F5 (B4/B5/B6): the 310 logical-pixel-tall ExpandedPanel was too short, and a full-width Close did not match Open. The revised optional Toolkit scene requests a 450 logical-pixel expanded height and the presentation-only method `_refresh_panel_geometry()` positions it inside the current viewport (12 px minimum edge margin). In the 1280×720 controlled Host, whose panel CanvasLayer offset is y=310 and whose UI origin y=20, the expected source-geometry top/bottom are y=255/705. This arithmetic is not a Godot screenshot and must be verified with Fresh F5. In an unoffset Host, the normal y=20 origin remains when it fits, rather than going above the screen. Resizing the viewport reapplies geometry through the viewport `size_changed` signal.

The non-scrollable `FixedHeader` still contains Title on top, now followed by a `CloseRow (HBoxContainer)` with ONE `CloseButton`; Close is `190×52`, font size 22, shrink-begin (not full width), same target width/height and font as `OpenButton`. Open's left offset advances from 0 to 12 logical pixels so that its x-position equals Close's x-position through Panel's existing 12 px inner margin. Only `ScrollContainer/Content` moves when scrolling; Close stays outside the scroller and remains clickable even at the bottom. Open/Close state and Master/Panel/Visual permissions are unchanged.

This correction is not authorization to enable F4–F9 or extra +/- settings, change Core/Host Gameplay, claim Godot 4.6 R01–R10 PASS, or promote P-18. The supplied QA correction report explicitly requests fourth-role repair authorization and independent QA; this deliverable is therefore a user-requested *RD revision candidate*, pending that governance. QA should capture fresh B4-equivalent expanded and B5-equivalent collapsed screenshots and B6 relative placement in a current F5, plus Output and Debugger.


## P19-V1 (RD Candidate): Optional F9 Surround Guide Host Preview
- `F11 Surround Guide (Host Preview)` supports BOTH a clickable Runtime Panel control and physical KEY_F11. Both pass through the same Provider/Host action and actual readback. No KEY_F9 or InputMap modification; when the editor has focus F11 may invoke editor debugging instead.
- This portable Toolkit owns no radius/Guide state or GWO truth. If a Host opts in, the status Provider implements `get_gwo_surround_guide_readback() -> Dictionary` and `request_gwo_surround_guide_toggle() -> bool`. Unsupported/malformed/absent Host => disabled button.
- Mandatory readback: `supported: bool`, `enabled: bool`, `visible: bool`, `kind: "host_visual_preview"`, `radius_px: positive finite number`. `enabled` reflects Host preference; `visible` reflects actual Master/Visual permissions, so they may differ.
- The Controlled Host example draws a **visual-only illustrative 160 px** pale-yellow circle around Player. It is NOT Omega Slot Radius, Separation Radius, AI target, Fitness or a GWO Core parameter.
- Master OFF hides everything, Panel-only OFF blocks new requests (even via direct Provider/Host method call), Visual-only OFF hides the circle and disables the button. The previously enabled Host preference may persist and appear again when visuals are re-enabled.
- No Toolkit installation is required for `addons/gwo_ai/` Core-only operation. Remove `addons/gwo_ai_tools/` and Host opt-in hookups when uninstalling optional Toolkit. Godot 4.6 Runtime has NOT been executed by RD for this candidate.

## P19-V1 UI correction (user-requested; RD CANDIDATE, Runtime NOT EXECUTED)

- F9 is now the right-hand button of a two-column F9ControlRow, using the F2/F3 44 px height, 16 px type, same style and half-width allocation; short on-button labels such as `F9 Host Preview: ON/OFF` keep the status readable. `FutureControlSpace` is an inert, non-clickable empty cell, NOT a functional F4–F8 placeholder. F4–F8 buttons were **not** added because the current fourth-role P19-V1 authorization expressly prohibits them; additional approval is needed.
- The user's explicitly supplied `OpenButton` position is **(15,-25)** logical px with **190×52** size, hence scene offsets L15/T-25/R205/B27. Do NOT revert these values when updating the Toolkit in future. `FixedHeader`, the single `CloseButton`, the original `ScrollContainer`, and F2/F3 SPACE focus protection remain unchanged.
- This is a layout correction only. Host-owned F9 Preview remains a 160 px visual-only illustrative guide, not GWO Omega/Separation/Fitness truth. No keyboard F9 is present.
- Godot 4.6 runtime screenshot and interaction have **NOT EXECUTED** in this RD environment. Do not infer QA PASS from source checks.

## P19-V1 F11 Panel naming + Open/Close sizing correction (2026-10-26, RD candidate)

- The Host-owned Guide Preview is now exposed as **F11 Surround Guide (Host Preview)** for both Panel click and physical keyboard F11. The two-column button reads the actual Host state (`F11 Surround Guide: ON/OFF/N/A`, `F11: Unsupported/Master OFF/Visuals OFF`). Both input routes share one verified Provider/Host action and the same ON/OFF readback. The internal F9 NodePath, Provider action, Host readback, preview enabled state and 160 px **illustrative-only** radius are unchanged.
- **Current F11 correction:** Panel click and physical F11 both trigger the same Host-authoritative Guide Preview toggle. No physical F10 mapping, InputMap change, Editor shortcut interception or F10 Debug Labels feature has been added. Old F8 Debug Labels is a *future naming concept* only.
- **User-protected OpenButton:** Position=(15,-25), Custom Minimum Size=(150,47), actual scene offsets L15/T-25/R165/B22 -> 150×47 logical px at unchanged anchors. **CloseButton:** Custom Minimum Size=(150,47), remains one left-aligned item in FixedHeader outside ScrollContainer; container behavior should be confirmed at Fresh F5.
- F2/F3, SPACE Focus Guard, scroll, Move Speed, readbacks, Developer Master/Panel/Visual checks, GWO Core and Gameplay remain unchanged. **Godot 4.6 runtime still NOT EXECUTED by RD.** F11 is a debugger shortcut when the Godot editor has focus; test in the running game window, not the editor. The original F9 pause cause is unverified; key routing is now implemented, not just relabeled.
- This is an **RD correction candidate**, not independent QA PASS or an Accepted release. Latest direct Accepted/Rollback is the original P-18 pair. The QA correction document calls for additional member-4 authorization before a formal production promotion; do not claim that approval has already been issued.

## P19-V1 F11 Keyboard + Panel Parity (RD correction candidate; Godot Runtime NOT EXECUTED)

- ReferenceLeader historical F9 supports both keyboard and Panel click. This portable P19-V1 adaptation now recognizes **physical F11** in the optional Toolkit's `_unhandled_key_input()`, while the existing Panel button calls the exact same `_p19_request_guide_toggle()`. Only an accepted Host request followed by a changed Host `enabled` readback counts as a successful toggle.
- Press **F11** with the running game window focused; F11 with editor focus may invoke Godot debugger Step Into instead. No InputMap/editor shortcut override is installed, and F10 Debug Labels is NOT implemented. If the game view doesn't receive F11, test an external game window and check keyboard Fn mode.
- Master OFF, Panel-only OFF, Visuals OFF and Unsupported all fail closed; UI displays ON/OFF (or disabled reason) from the Host, never from a Toolkit-owned bool.
- Guide is Host-owned *160 px VISUAL-ONLY PREVIEW*, not ReferenceLeader's true Omega Slot/Separation radius. ReferenceLeader is behavior inspiration only. Full reference drawing is outside this work item.
- User-protected Open Position (15,-25), Open and Close 150x47; fixed Header, scroller, F2/F3 SPACE guard must remain unchanged.
- Godot 4.6 Runtime: **NOT EXECUTED by RD**. P19-V1 remains RD CANDIDATE / NOT ACCEPTED pending independent QA and fourth-role ruling.


### P20-BATCH-01 optional Host debug labels (F10)
On a Host explicitly exposing `get_p20_debug_labels_readback()` and `request_p20_debug_labels_toggle()`, the Runtime Panel shows `F10 Debug Labels: ON/OFF`, and physical F10 (when delivered to the game window) calls the exact same Provider request. Provider must be optional and fail closed. The controlled Host's `HostDebugVisualAdapter` owns visibility preference and dynamically renders true **applied** Enemy ranks (Alpha/Beta/Delta/Omega) as child Label visuals. No Core Rank, movement or Enemy source changes. Unlike ReferenceLeader's original rank-plus-action-state labels, this Host **only provides rank**; an unavailable Action State is not invented. Master/Panel/Visual guards apply both at Toolkit and Host method boundaries. Physical F10 can collide with Godot Editor's Step Over if the editor receives the event; no editor shortcut is intercepted. F4/F5/F6/F7 are NOT implemented. F11 Host Preview and its keyboard binding are retained unchanged.


## P20-BATCH02 — Host Consumer controls (RD candidate)

This optional Toolkit now exposes three **real Host-provided** controls, only when the
Host Provider offers a valid `get_p20_behavior_readback(feature)` /
`request_p20_behavior_toggle(feature)` capability. Feature IDs are `omega_slots`,
`separation`, and `prediction`. The Toolkit does not own a second enabled boolean.

- **F4 Omega Slots**: in GWO mode, Omega Consumer slot fallback targeting can be
  enabled/disabled. ON retains original angular slot placement and blend; OFF
  uses existing leader-informed fallback. When Formal GWO is ON, its fresh
  candidate remains active and is not replaced by a fabricated target.
- **F5 Separation**: Host Enemy movement adds local repulsion from nearby Enemy
  Consumers closer than 80 px, weight 0.6, in GWO mode only. Default OFF to
  preserve P19 behavior. This is NOT a GWO Core parameter.
- **F6 Prediction**: only Alpha's Host fallback target leads the real Player
  velocity by 0.30s, capped at 75 px and fixture world bounds, in GWO mode.
  Default OFF to preserve P19 behavior. Not a GWO Core API.

Host default F4=ON, F5=OFF, F6=OFF. New enemies inherit the current Host choices.
Panel click and physical F4/F5/F6 dispatch the **same** action. Physical keys
require the game window to own focus; Godot Editor Run shortcuts may intercept
keys before the game receives them. No InputMap modifications are made.

Readbacks report `kind="host_consumer_behavior"`, `feature`, `supported`,
`enabled`, and `consumer_count`. Missing Host, absent Provider, malformed fields,
missing Enemy methods, or divergent Consumer values disable controls and reject
writes (fail closed). Host action rechecks Developer Master plus Runtime Panel
permission, even if called directly. `Show GWO Debug Visuals` is visual-only
and does not block this movement-control action while Master/Panel are ON.

F7 Invincible remains DEFER: there is no real Player damage/death system in
this controlled fixture. Existing F10 applied rank labels, accepted F11 Host
Preview, GWO Core, QA RESULT, Open/Close layout and SPACE focus guard unchanged.

QA: in Godot 4.6, validate both panel and physical keys, true Consumer movement
with controllable distances/player motion, all Developer permission combinations,
unsupported Provider paths, spawn inheritance, regression of F2/F3/F10/F11,
scene reopen, and original QA Gate unchanged. Source-only RD self-checks do not
establish Godot Runtime PASS. P19 Accepted is the development baseline and
operational rollback; P18 is the prior accepted historical fallback.


## P20-BATCH02-C1: Focused SPACE guard (candidate; Godot 4.6 runtime pending)

Source-only change: the Toolkit `CanvasLayer._input` now recognizes a focused F10 Debug Labels or F11 Surround Guide button in addition to F2/F3, intercepts the SPACE key-down before GUI `ui_accept`, and latches only an intercepted down for matching echo/up even if focus changes. Unfocused SPACE without a pending guarded pair is **not** consumed. F4/F5/F6 buttons remain `focus_mode=0` by design, so clicking them after F10/F11 does not necessarily transfer focus; the existing focused SPACE target remains protected. F2/F3, F4/F5/F6 and physical F10/F11 input requests, Tab/Enter navigation, Preview/Labels readback, Inspector permissions, Open/Close layout and global InputMap are unchanged.

**QA required, not claimed:** on a Fresh Godot 4.6 F5, click F10 then SPACE down/up/hold (no additional labels toggle); repeat F11 (no extra Guide toggle); repeat F10/F11 then click F4, F5 or F6 before SPACE; test F2/F3 focused guard, focus-changing between down and release, unrelated no-focus SPACE gameplay, Tab/Enter and physical function keys, Master/Panel/Visual-only states, Open/Close/Scroll and QA RESULT. Capture Output/Debugger and real readbacks. The Code-level hypothesis is consistent with the reported R08 behavior; no complete RAW GUI event trace yet proves the sole root cause. Runtime remains **NOT EXECUTED** by RD; R08 is not resolved until independent QA and fourth-role formal acceptance.

Rollback for production: original P19-V1 F11Keyboard accepted Core/Host pair (SHA in VERSION). The unmodified P20-BATCH02 pair is retained as defect comparison; do not mistake it for Accepted.


## P21-PANEL-BATCH — five opt-in numeric controls (RD candidate; runtime not verified)

The five new rows live inside ScrollContainer; FixedHeader/Close/Open and existing F2–F6/F10/F11/SPACE Focus Guard are unchanged. Every row requires an opt-in Provider with `get_p21_numeric_readback(feature)` and `request_p21_numeric_step(feature, direction)`; missing/malformed readback is Unsupported with both buttons disabled. Provider never caches state. Host rechecks Master + Panel-only permissions on every action, including direct calls. Visual-only OFF does not block non-visual numeric controls when Master/Panel are ON. Controls use mouse +/- only; no new keyboard shortcuts.

| Feature | Owner & actual consumer | Initial | Minimum | Maximum | Step | Unit | Policy |
|---|---|---:|---:|---:|---:|---:|---|
| `omega_slot_radius` | Host; Enemy Omega fallback slot computation (blended target) | 190 | 50 | 350 | 10 | px | Existing and future enemies; not final distance |
| `separation_radius` | Host; Enemy neighbor repulsion in GWO when F5 enabled | 80 | 20 | 300 | 20 | px | Existing and future enemies; Strength stays 0.6 |
| `enemy_start_delay` | Host; Enemy physics start delay | 0 | 0 | 5 | 0.5 | s | FUTURE SPAWNS ONLY; register immediately; do not reset existing countdowns |
| `rank_update_interval` | GWO Core Manager, sole Rank cadence timer | 5 | 1 | 10 | 1 | s | Setter resets `_rank_update_elapsed=0`; next rank update occurs after full new interval; no forced rank change |
| `max_mob_count` | Host active population/spawn limit | 8 | 4 | 32 | 1 | mobs | New spawns obey cap; reductions that exceed active count trim farthest eligible applied Omega via the formal lifecycle before Cap commit; increasing cap does not auto-spawn |

No numeric setting is a second GWO fitness/rank algorithm. F11's 160 px circle is VISUAL-ONLY and unrelated to Omega Slot/Separation Radius. N01/N02 only affect actual movement under their enabled circumstances. N03 snapshots a per-spawn delay while Bridge intake/registration proceed normally. N05 checks `_p20_behavior_consumers()` before instantiation: a declined spawn does not mutate registry or existing population.

**Readback:** `{supported:bool, value:number, minimum:number, maximum:number, step:number, unit:String, owner:String, consumer_count:int}` plus Host policy for applicable features. Numeric action accepts direction `-1`/`1`, checks permission, clamps at bounds, changes the sole owner, and verifies the resulting readback. On unsupported Host, malformed values, bad metadata or rejected action the Panel does not guess a value. Only change a Host that has explicitly adopted these method contracts; other Hosts remain safely unsupported.

**Verification pending:** Godot 4.6 Fresh F5, each +/- at boundaries and in true Consumer contexts; N03 isolate a new spawn from the QA fixture; N05 attempt spawn at cap in a separate QA session; validate normal four-enemy intake, Rank/Registry/Lifecycle/RESULT, Master OFF, Panel-only OFF, Visual-only OFF, Save/Reopen and F2/F3/F10/F11 SPACE regression. RD source checks do not replace independent Runtime QA.

**Rollback:** P20-BATCH02-C1 Accepted original paired ZIPs, SHA Core `59965da4ad049eb6179ae3871d81c44cca096521e651ed250251da6efff52138`, Host `a19a9a41d378be6faf701df0b353e1405c55a8af0ddf1724ae25229942fb12e9`. Do not overwrite the Accepted archives.


## P21-N05-C1: Max Mob Count applied-Omega trim (RD candidate)

The Controlled Host owns N05 (`4..32`, step `1`, units `mobs`). Lowering below
its active population requires a complete read-only preflight of Host raw enemies,
registered Adapters, Bridge mapping IDs, Player position and **applied**
Adapter/Host Rank. Alpha, Beta and Delta are never candidates. Qualified,
nonqueued Omega enemies are selected by **descending squared distance** from
the current Player position (equal distances: ascending Adapter instance ID).
No fresh `get_rank_assignments()` result is used to choose victims.

After selecting the entire batch, the Host calls the existing
`GWOManager.remove_enemy(adapter, &"max_count_reduced")` for each Omega.
The Manager emits `enemy_removed`, then its Adapter schedules both Raw and
Adapter for deletion. The Host does not directly free Raw enemies, emit
`enemy_died`, or write Bridge-private mappings. One explicit existing Rank
Application follows the batch. The Bridge's public Maintenance continues once
per process frame. Until **Raw and Adapter are actually freed and the mapping
is absent**, the Host reports `PENDING` with the *old* cap and refuses another
N05 change or Spawn. Only after final counts agree is the new cap committed and
`COMPLETE` reported. Rejection preserves cap; unexpected partial removal reports
`ERROR`, locks further N05 changes and does **not** claim atomic rollback.

N05 readback includes: supported, value, minimum, maximum, step, unit,
active_count (including queued Raw), registered_count, policy, pending, status,
reason. Provider validates the fields; Toolkit never owns Cap/Rank, shows
`pending` / `rejected` / `error` with a diagnostic tooltip, and disables controls
while pending or error. Increasing Cap only allows future Spawn; it does not
create enemies. `Direct`/`GWO` selection does not bypass N05. Existing F4/F5/F6,
N01..N04 and QA booleans are unchanged.

**Verification limit:** Source-only preflight is not Godot Runtime acceptance.
User-paused E-2, G-2 and H-2 QA-only scenarios remain paused. P21-N05-C1 is not
Accepted; use the original, intact P20-BATCH02-C1 Core + Host Accepted pair for
formal rollback. Do not use ReferenceLeader or Try as Production baselines.


### P21-EH-BATCH-C1 (2026-10-28) — H-2 fail-closed hardening
Numeric N03 (Enemy Start Delay) stays a **future-spawn-only** Host snapshot: existing enemies retain assigned and remaining timers. Host now rejects the N03 readback if any live enemy is missing its getter/setter or provides nonnumeric/nonfinite/negative/over-limit or remaining > assigned values. E-2 entry/exit timing was reviewed against ReferenceLeader; controlled Host spawns directly within its world area, so no entry-stage movement was imported.

N05 uses the *existing* Applied Omega trim lifecycle, unchanged. Its readback is now unsupported if Registry Count authority is absent/invalid; Provider/Panel reject missing or contradictory Pending/Status fields, including any PENDING without pending=true or COMPLETE/REJECTED with pending=true. ERROR may legitimately retain pending=true for manual inspection. No Core, QA Gate, movement, scene or InputMap behavior was changed. Godot Runtime not executed; E-2/G-2/H-2 QA-only remains paused.


## P23-F7 optional visual-only capability (candidate)

The F7 white Separation Radius reference overlay is Host-owned. The Toolkit adds an opt-in Panel F7 button and physical F7 binding, both using `get_gwo_separation_guide_readback()` and `request_gwo_separation_guide_toggle()` on its explicitly configured Provider. No F7 state or Radius is maintained in the Toolkit. Unsupported Hosts keep F2–F6/F10/F11 operational and disable F7. See `docs/P23_F7_Separation_Visual_Integration.md` in the Controlled Host package.
