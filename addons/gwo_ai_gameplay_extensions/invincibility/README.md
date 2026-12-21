# InvincibilityController: API and safe usage

Script: `res://addons/gwo_ai_gameplay_extensions/invincibility/invincibility_controller.gd` (`extends Node`, intentionally no `class_name`).

## Host supplied Callables

- `capability_cb()` returns a Dictionary with `supported: bool`, `coverage: String` (exactly `player_hit_death_gate` for this release), `host_consumer: String` (nonempty) and optional `reason`.
- `readback_cb()` returns a **bool** from Host's true hit/death protection state.
- `setter_cb(value: bool)` returns a **bool** telling whether Host accepted the state change.

Host owns damage/death and the actual state. A true setter return alone **never** proves success: the controller calls the Host readback after the action. Incompatible callback signatures, invalid objects, missing coverage and non-bool readbacks fail safe. Do not bind this to an arbitrary `test_mode_no_death` property; the Reference Fixture's adapter is merely one concrete Host implementation.

## Controller API

- `install(capability_cb: Callable, readback_cb: Callable, setter_cb: Callable) -> bool`: validate contract; capture original baseline; apply current Inspector request only when supported.
- `@export var enable_invincibility = true`: **Requested**, default ON; shown on **Remote Inspector > OptionalInvincibilityController** while running. Not actual gameplay truth.
- `request_enabled(value: bool) -> Dictionary`: same Requested field as Inspector, with action and readback; safe to call from Host-owned UI if needed. No F7 is supplied by the Extension.
- `get_status() -> Dictionary`: `requested`, `supported`, `actual_enabled`, `reason`, `coverage`, `host_consumer`, `installed`.
- `uninstall() -> bool`: conditional baseline restoration if current Host state still equals this controller's last confirmed write. If not, returns false and preserves external Host state; Host must not remove controller until resolved.

The baseline and last-applied value are conflict guards only. Actual game state always comes from Host readback. Writes by an outside actor to the **same** value cannot be detected without a stronger Host version/token contract; this is a known limitation.

## Removal

1. During live testing turn Host `Install Invincibility Extension` OFF and verify `uninstall()` succeeds and readback matches pre-install baseline.
2. Stop Godot. Remove the entire `invincibility/` folder. Keep the Host dynamic `ResourceLoader.exists` check.
3. Restart/import the project and run; missing module must not cause parser failure or hidden invincibility effect.

If the Host lacks these callbacks, the module must remain Unsupported and must never claim actual invincibility. This version only protects the Player Hit -> Game Over gate when bound to a matching Host consumer.
