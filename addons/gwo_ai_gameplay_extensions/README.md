# Optional Gameplay Extensions — independent Spawn and Invincibility modules (Godot 4.x)

**Documentation hotfix:** `P26-PRE-R10-DOC03-HOTFIX-C1`, 2026-11-03; **RD CANDIDATE**, independent QA pending; Package Ready = NO.  
**Historical Spawn source:** `P22-SPAWN-CONTROLLER-C1` (historical RD CANDIDATE text superseded by subsequent formal acceptance).  
**Current package baseline:** Stage6C A four-module candidate, whose original archive is unchanged. This README corrects installation/removal instructions only; no controller code or Host API was modified.

**Critical safety rule:** `res://addons/gwo_ai_gameplay_extensions/` is a **shared parent**, not one removable module. Spawn Controller and Invincibility are separate optional modules. **Never delete the shared parent merely to remove one of them.**

## Scope and ownership

Optional `res://addons/gwo_ai_gameplay_extensions/spawn_controller.gd` schedules requests; it does **not** spawn enemies, instantiate scenes, apply capacity changes, register adapters, set Rank, change GWO Core or modify Bridge mappings. The Host owns all gameplay decisions, including `can_spawn`, `request_spawn`, minimum distance/position selection, Enemy setup, Bridge Intake, Registry, N05 Cap and Lifecycle. `addons/gwo_ai/` and `addons/gwo_ai_tools/` do not import this extension. An integrator may retain their own spawn system and omit the extension entirely.

## Public API and callback contract

Instantiate the optional script as a **Node** after verifying the script exists. `class_name` and static `preload` are intentionally absent.

- `configure(can_spawn: Callable, request_spawn: Callable, interval_seconds: float = 2.0) -> bool`. Both callbacks must be valid **zero-argument** methods. Returns false if invalid; disabled by default; configures no additional spawn authority. Reconfiguration reuses the same Timer.
- `set_enabled(value: bool) -> bool`. Starts/stops one repeating Timer. Enabling after a stop begins a fresh complete interval. An unsupported callback return fails closed until a **false → true** re-enable after correction.
- `get_status() -> Dictionary` exposes `state`, `reason`, `enabled`, `configured`, `timer_count`, `timer_running`, `interval_seconds`, `attempts`, `accepted`, `rejected`. `state`: `OFF`, `ACTIVE`, `REJECTED`, `INTEGRATION_PENDING`, or `UNSUPPORTED`.
- `spawn_attempted(accepted: bool, reason: String)` signal is informational, not an alternative registration path.

Callback results:

1. `can_spawn()` **must** return a Dictionary containing `allowed: bool`, optionally `reason: String`. `allowed=false` is a normal `REJECTED` skip; **no** `request_spawn()` call occurs. The Host must enforce Cap, N05 pending/error, Player/scene validity and any additional policy here.
2. `request_spawn()` **must** return a **bool** that is `true` only after actual Host-confirmed successful intake, not merely after requesting or instantiating. A false result is `REJECTED`, not success. **Host performs all real spawn work and registration.**
3. Missing Callables, nonzero argument count, malformed `can_spawn` data and non-bool `request_spawn` results fail closed with `INTEGRATION_PENDING` / `UNSUPPORTED`, not a fabricated spawn success. Callback bodies must honor their own documented signatures and must not throw exceptions; such exceptions cannot be intercepted by GDScript.

## Minimal Host reference (pseudocode/GDScript)

```gdscript
const EXTENSION_PATH: String = "res://addons/gwo_ai_gameplay_extensions/spawn_controller.gd"
var spawn_controller: Node = null

func init_optional_controller() -> void:
    if not ResourceLoader.exists(EXTENSION_PATH, "Script"):
        return  # No optional extension; keep existing Host Spawn.
    var script: Script = load(EXTENSION_PATH) as Script
    if script == null or not script.can_instantiate():
        return
    spawn_controller = script.new() as Node
    if spawn_controller == null:
        return
    add_child(spawn_controller)
    if not bool(spawn_controller.call("configure", Callable(self, "host_can_spawn"),
            Callable(self, "host_request_spawn"), 2.0)):
        spawn_controller.queue_free()
        spawn_controller = null
        return
    spawn_controller.call("set_enabled", true)

func host_can_spawn() -> Dictionary:
    return {"allowed": false, "reason": "host_policy_not_implemented"}

func host_request_spawn() -> bool:
    return false  # Only return true after the Host's real Bridge Intake succeeds.
```

The complete working example resides in P22 Controlled Host `main.gd`; the short example intentionally fails closed until the integrating developer supplies real Host policies. `enabled` is false by default, including the extension's own Inspector. Do not enable two schedulers simultaneously in the same Host.

## Install, disable, remove, and rollback (independent modules)

### A. Spawn Controller only — optional

1. **Install:** Copy **only** `res://addons/gwo_ai_gameplay_extensions/spawn_controller.gd` into the matching path of a compatible Host with legitimate `can_spawn` / `request_spawn` callbacks. The shared README may be copied for reference; do **not** require or install `invincibility/`. The GWO Core and Toolkit do not depend on this scheduler. An existing Host-owned Spawn system may be used instead.
2. **Controlled Host behavior:** The optional script is discovered after initial four-enemy intake; the Host Inspector `enable_continuous_enemy_spawning` defaults OFF. When enabled, the single timer requests spawning at about 2 s intervals; Host owns N05 Cap (4–32), safety position/distance, Registry/Lifecycle and actual Bridge intake. No second timer or fallback scheduler is permitted.
3. **Disable:** Request `set_enabled(false)` (or set the connected Host Inspector flag OFF) and verify `get_status().timer_running == false` before detaching. Do not treat a missing/invalid callback as successful spawning.
4. **Remove:** Stop the timer first; disconnect/free the Host-created Controller instance and clear its Host runtime references (including signals, flags, and any hard script/scene references). Stop the project, then delete **only** `res://addons/gwo_ai_gameplay_extensions/spawn_controller.gd`. Reopen Godot and verify Core, Toolkit if installed, original Host Spawn, and **any installed Invincibility module** still work. A missing controller must not enable a fallback timer or create a hard Parser dependency.

### B. Invincibility only — optional and independent of Spawn

5. **Install:** Copy **only** `res://addons/gwo_ai_gameplay_extensions/invincibility/` (the controller script and its README) to the matching path. The Host must supply a legal Hit/Death Consumer plus capability, readback and setter callbacks. Use guarded/dynamic loading; **do not** install Spawn to make Invincibility work. Inspector Requested defaults ON only when the module is explicitly integrated; Unsupported Hosts must not claim actual protection. Coverage is limited to `player_hit_death_gate`, not universal HP/Damage immunity.
6. **Disable/Uninstall:** Request Inspector OFF to restore normal Host gameplay when supported. **Before physical removal**, call the Controller's `uninstall()` while it is still loaded; confirm that it succeeds and that Host readback reflects the legal pre-install baseline. If an external Writer conflict prevents a safe restore, **do not forcibly delete or overwrite Host state**; resolve the conflict first.
7. **Remove:** Once `uninstall()` succeeds, remove/free the Host instance and all optional references, stop/close Godot, then delete **only** `res://addons/gwo_ai_gameplay_extensions/invincibility/`. Reopen the Host and verify there is no hard Parser dependency and original Hit/Death gameplay is intact. **Do not delete `spawn_controller.gd`** if it is installed.

### Shared parent protection and rollback

8. **Never delete** the shared `res://addons/gwo_ai_gameplay_extensions/` directory merely to uninstall Spawn **or** Invincibility. The other optional module (and this README) may still be installed. Removing the parent is only appropriate if **both** extensions have been deliberately uninstalled and all Host references have been cleared.
9. For this DOC-03 **documentation-only** hotfix, restore the original **unchanged** `P26_Stage6C_A_Toolkit_UI_C1_RD.zip` if the new Candidate must be discarded. The historical P22/R1/P20 rollback notes in older documents are archival; **do not** replace the current P26 four-module pairing with an unrelated historical candidate. Formal Accepted sources remain P23 Controlled Host/Companion and P25 Invincibility within their limited coverage. See package `README.md`, `docs/CLEAN_HOST_INSTALL.md`, `docs/DEPENDENCY_MATRIX.md`, and `docs/INSTALL_DISABLE_REMOVE_ROLLBACK.md`.

**Documentation precedence:** P26's top-level README dated 2026-10-29 describes this file **before** the DOC-03 hotfix as an unchanged P22-era reference. That is historical assembly provenance, not the current removal procedure. Follow **this 2026-11-03 README** for shared-parent safety; other top-level documentation is preserved unchanged under the authorized minimal whitelist.

## Evidence boundary

Source review is not Godot Runtime evidence. Independently verify optional installation/removal; OFF/ON; repeated toggles; a single timeout; Cap full; N05 PENDING/ERROR; freed lifecycle capacity; Bridge/Registry; snapshots; Output/Debugger errors. Do not rewrite the original 4-enemy QA RESULT Boolean: continuous ON sessions can report `WAIT` under legacy exactly-four gates.
