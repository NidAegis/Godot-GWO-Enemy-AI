# GWO AI Addon — Step37 OpenField Integration Boundary

## Package status

This directory contains the current OpenField GWO addon core used by the leader project after I-2 Step37 integration-boundary cleanup. The core is active in Runtime through the project's composition root, but this is still a script/module addon rather than a complete Godot `EditorPlugin`.

Step37 makes the OpenField integration boundary explicit and testable. It does **not** claim that copying `addons/gwo_ai/` alone has already passed cross-project acceptance. The next formal portability proof is the second OpenField project acceptance step.

## Addon core files

- `gwo_manager.gd` — authoritative GWO Rank producer, Fitness/Top-3, Rank application, Formal Omega raw target result, Rank/target cadence, OpenField host handoff sync, and lifecycle cleanup.
- `gwo_bridge.gd` — external Enemy intake, Adapter creation/reuse, Player reference/position forwarding, invalid-state maintenance, and true-death intake.
- `gwo_enemy_adapter.gd` — base `GWOEnemyAdapter` contract and formal `enemy_died` signal.
- `gwo_enemy_adapter_open_field.gd` — OpenField Adapter and portable Host behavior handoff.
- `gwo_enemy_adapter_astar.gd` — Obstacle/AStar placeholder; not used by OpenField.
- `gwo_config.gd` — configuration placeholder only; Step37 does not implement a Resource or Autoload configuration system.

## Addon core vs. Host gameplay

The addon owns GWO data/control responsibilities such as Fitness, deterministic Top-3 Rank, authoritative Alpha/Beta/Delta/Omega assignment, Rank cadence, Formal Omega raw target calculation, Adapter registration, and lifecycle management.

The Host project remains responsible for project-specific gameplay policy and movement consumption. In the current leader project, `mob.gd` keeps:

- Alpha target gameplay policy.
- Beta/Delta side-surround target policy.
- Omega Safe/Simple target policy.
- Omega Slot/Surround policy.
- Step33 Safe + Slot + fresh Formal hybrid composition.
- Player prediction.
- entering/start-delay behavior.
- separation.
- velocity smoothing.
- actual physics movement.
- animation/debug display.

This is intentional. OpenField portability is provided by a formal Host handoff contract rather than by moving all gameplay into the generic addon core.

## Single authoritative GWO Rank

In GWO mode, the only authoritative Alpha/Beta/Delta/Omega producer is:

`addons/gwo_ai/gwo_manager.gd`

Data flow:

`Addon GWOManager -> Fitness -> Top-3 -> Rank Result -> apply_rank_assignments() -> GWOEnemyAdapter.set_wolf_rank() -> OpenField Adapter -> Host gameplay Rank`

The root `GWOManager.gd` is retained only as a Host compatibility/settings/demo shell. It may keep Runtime UI, Host settings, spawn cap, attack helpers, and Direct-mode `Chaser` display overlay, but it must not independently sort and create a second GWO Alpha/Beta/Delta/Omega truth.

## OpenField Host Behavior Handoff Contract

An external OpenField Enemy accepted by `gwo_enemy_adapter_open_field.gd` must provide the following Host methods:

```gdscript
func apply_gwo_authoritative_rank(rank: StringName) -> bool
func apply_gwo_pack_context(
    alpha: Node2D,
    beta: Node2D,
    delta: Node2D,
    slot_index: int,
    slot_total: int
) -> bool
func apply_gwo_fresh_formal_target(pos: Vector2) -> bool
func clear_gwo_fresh_formal_target() -> bool
func uses_host_gwo_movement_consumer() -> bool
```

The OpenField Adapter validates these capabilities and fails closed when a required capability is missing.

The contract means:

- Rank handoff: Addon authoritative Rank reaches Host gameplay.
- Leader context handoff: Host can receive current Alpha/Beta/Delta Host references.
- Omega slot context: Host receives slot index and total.
- Fresh Formal target handoff: Addon raw Formal result reaches Host target composition.
- Formal clear: stale injected Formal input can be invalidated explicitly.
- Movement ownership: `uses_host_gwo_movement_consumer()` must confirm that the Host remains the production movement consumer.

The base `GWOEnemyAdapter` API remains unchanged:

- `get_world_position() -> Vector2`
- `set_target_position(pos: Vector2) -> void`
- `clear_target_position() -> void`
- `set_move_speed(speed: float) -> void`
- `set_wolf_rank(rank: StringName) -> bool`
- `get_wolf_rank() -> StringName`
- `despawn_by_manager() -> void`

Step37 does not reactivate production Full Movement Takeover.

# Minimal portable bootstrap

The target project may use its own composition-root script. It does not need the leader project's root `GWOManager.gd` as an addon dependency.

## Bootstrap 1 — Nodes

Minimum references:

- Addon GWOManager using `addons/gwo_ai/gwo_manager.gd`.
- GWO Bridge using `addons/gwo_ai/gwo_bridge.gd`.
- Player reference.
- External Enemy/Spawner hook.

Connect Bridge spawn notification to the addon Manager:

```gdscript
gwo_bridge.enemy_spawned.connect(gwo_addon_manager.register_enemy)
```

Explicit references are the primary bootstrap path. Group lookup is not the only supported path.

## Bootstrap 2 — Spawn

After the Host creates an OpenField Enemy:

```gdscript
var adapter := gwo_bridge.accept_external_open_field_enemy(enemy)
```

Flow:

`External Enemy spawn -> Bridge.accept_external_open_field_enemy(enemy) -> Adapter created/reused -> enemy_spawned(adapter) -> Addon Manager.register_enemy(adapter)`

The same valid raw Enemy is not registered twice.

## Bootstrap 3 — Player

Set the Player explicitly:

```gdscript
gwo_bridge.set_player_reference(player)
```

The Player must provide:

```gdscript
func get_world_position() -> Vector2
```

Each Runtime frame, forward the current snapshot:

```gdscript
gwo_bridge.forward_player_world_position(gwo_addon_manager)
```

`gwo_player` may be used later as a formal group/fallback, but the explicit reference path is sufficient for OpenField Step37.

## Bootstrap 4 — Cadence

The Host supplies `delta`; the addon Manager owns the actual cadence state:

```gdscript
gwo_addon_manager.process_rank_update(delta)
gwo_addon_manager.process_omega_formal_gwo_target_update(delta)
```

The target project must not create a second GWO Rank cadence truth.

The current accepted defaults remain:

- Rank cadence: 5.0 seconds.
- Formal target cadence: 0.5 seconds.

## Bootstrap 5 — Rank / Leader / Slot handoff

Normal Rank application already forwards authoritative Rank through the Adapter. After a Rank application, the addon Manager synchronizes OpenField Host pack context from the same applied Rank snapshot.

A Host may temporarily display a mode overlay such as the leader project's Direct `Chaser`, but that overlay must not erase or replace the Adapter-authoritative GWO Rank/pack context. No second Host Rank cadence is required. `sync_open_field_host_handoffs()` remains a public reassertion seam for explicit integration/testing needs, but normal bootstrap relies on Rank application to perform the handoff.

## Bootstrap 6 — Formal target

When Formal GWO is enabled and the target cadence is due:

`Addon raw Formal Result -> Adapter.set_target_position() -> Host apply_gwo_fresh_formal_target() -> Host Safe/Slot hybrid final target -> Host movement consumer`

The raw Addon target is input data to Host gameplay composition; the Adapter does not become the production physics writer.

## Bootstrap 7 — Formal OFF

Use the addon Manager public setting API:

```gdscript
gwo_addon_manager.set_setting(&"formal_gwo_for_omega", false)
```

The Manager stops Formal query/application and clears Adapter targets. The Adapter forwards clear to the Host through `clear_gwo_fresh_formal_target()`. The Host then uses its existing non-Formal Safe/Slot fallback.

Re-enabling uses the same public API and waits for the normal fresh target cadence; stale Formal input is not restored.

## Bootstrap 8 — Lifecycle

### True death

A true combat death must be notified **before** the raw Host Enemy is `queue_free()`d:

```gdscript
gwo_bridge.notify_external_open_field_enemy_died(enemy)
enemy.queue_free()
```

Flow:

`Host true-death notification -> OpenField Adapter.enemy_died -> Addon Manager unregister/rank lifecycle`

The Manager removes each dead Adapter immediately. Rank refresh is deferred once to the end of the current frame, so a same-frame/batch multi-kill first removes the complete dead cohort and then performs one Rank reassignment.

`enemy_died` means true death only. Death animation, score, drops, and raw Enemy `queue_free()` remain Host responsibilities.

### Non-death removal

Screen exit, scene cleanup, Max Count removal, invalid raw Enemy state, and other non-death removals must not emit `enemy_died`.

When the Host still has the valid Adapter returned by `accept_external_open_field_enemy()`, use the existing formal Manager removal command with one of the existing reason literals:

```gdscript
gwo_addon_manager.remove_enemy(adapter, &"scene_cleanup")
# or &"max_count_reduced" / &"manual_despawn" as appropriate
```

`remove_enemy()` removes the Adapter from Manager registration, emits `enemy_removed`, and calls `adapter.despawn_by_manager()`. For the OpenField Adapter, `despawn_by_manager()` owns the raw Host Enemy and Adapter `queue_free()` for this formal non-death path. Do not also report the same removal as `enemy_died`.

If the raw external Enemy has already become invalid unexpectedly, Bridge maintenance uses the existing fail-safe path:

```gdscript
gwo_bridge.process_invalid_open_field_adapter_states(gwo_addon_manager)
```

That path removes the still-valid Adapter with `&"invalid_adapter_state"`. No new removal reason literals are introduced by Step37.

## Bootstrap 9 — Settings

A target project may use addon Manager public settings directly. The current Step37 public `set_setting()` path carries the Formal Omega ON/OFF state; the accepted Manager-owned Rank/target cadences remain 5.0 s / 0.5 s and are not redefined by this cleanup. Host gameplay settings such as Safe/Slot blend policy remain Host responsibilities.

The current leader project may continue to mirror its validated Host setting owner into addon settings as a composition policy. The addon does not require the root legacy `GWOManager.gd` to operate.

`GWOConfig` is still a placeholder in Step37. No Resource/Autoload configuration migration is required for the next OpenField cross-project acceptance step.

# Groups

Formal addon groups:

- `gwo_enemies` — required in Step37. An independent OpenField Adapter joins this group; its raw Host Enemy must not join it at the same time.
- `gwo_manager` — the addon Manager joins this group as an identity marker. Explicit references remain the primary bootstrap path.
- `gwo_player` — optional in Step37; explicit `set_player_reference()` is sufficient.
- `gwo_pathfinder` — not used by OpenField and not touched in Step37.

Legacy Host groups such as `mobs` may remain for Host gameplay compatibility, but they are not the addon core registration contract.

# Signals

Formal lifecycle/event boundaries used by the OpenField package:

- `enemy_spawned(enemy: GWOEnemyAdapter)` — emitted by Bridge after Adapter creation/reuse and used for Manager registration.
- `enemy_died(enemy: GWOEnemyAdapter)` — emitted by `GWOEnemyAdapter` for true death only and received by the addon Manager.
- `enemy_removed(enemy: GWOEnemyAdapter, reason: StringName)` — emitted by the addon Manager for formal non-death removal results.
- `rank_changed(enemy: GWOEnemyAdapter, old_rank: StringName, new_rank: StringName)` — emitted after successful Adapter Rank application.
- `settings_changed(setting_name: StringName, value: Variant)` — current Host/settings path may continue to mirror validated settings into addon public setting APIs.

Existing removal reason literals remain unchanged:

- `&"max_count_reduced"`
- `&"scene_cleanup"`
- `&"manual_despawn"`
- `&"invalid_adapter_state"`

Step37 does not add a new reason literal for death because true death already has its own `enemy_died` event.

# OpenField scope

OpenField mode does not require Pathfinder, AStar, walkability checks, or Constraint Handling. `gwo_enemy_adapter_astar.gd` and `gwo_pathfinder` belong to the later Obstacle phase.

# Second OpenField project checklist

After Step37 local QA is closed, the second OpenField project acceptance should verify at minimum:

1. Copy/install the `addons/gwo_ai/` module at the expected `res://addons/gwo_ai/` path.
2. Create or reference an addon GWOManager and GWO Bridge.
3. Connect `enemy_spawned` to `register_enemy`.
4. Provide a Player with `get_world_position() -> Vector2` and call `set_player_reference()`.
5. Make each external Enemy satisfy the OpenField Host Behavior Handoff Contract.
6. Call `accept_external_open_field_enemy()` from that project's spawn path.
7. Forward Player position and drive Rank/Formal cadence every frame.
8. Use addon-authoritative Rank as the Host GWO Rank source; do not add a second Rank sorter.
9. Notify true death before raw Enemy `queue_free()` and keep non-death removal separate.
10. Verify `gwo_enemies` contains Adapters rather than duplicate raw Enemy + Adapter entries.
11. Verify GWO mode Rank-differentiated behavior and Formal target flow through that project's own movement consumer.
12. Verify the target project does not need to copy the leader project's root `GWOManager.gd` or entire `main.gd`.

Passing this checklist is still future cross-project evidence. Step37 only prepares the integration boundary and local package documentation.

# Not included in Step37

- Complete `EditorPlugin` / plugin UI.
- `GWOConfig` Resource or Autoload implementation.
- Obstacle/AStar/Pathfinder integration.
- Constraint Handling.
- Full warning cleanup or full static-typing cleanup.
- Changes to Formal GWO Formula, Fitness, Top-3, Rank Formula, Step33 hybrid math, Step34 rank-differentiated gameplay, or Step36 small-population behavior.

---

## Package P-01 documentation entry (draft; NOT READY FOR MEMBER TESTING)

The Step37 integration boundary above is preserved without changes. For the
source leader-project's **documentation-only Package P-01 candidate**, follow:

- `res://docs/README.md` — documentation index and status.
- `res://docs/Preinstallation_Checklist.md` — Host preflight and baseline.
- `res://docs/Host_Integration_Contract.md` — real API, five Host methods, lifecycle and authority.
- `res://docs/Installation_Guide.md` — ordered Core-only installation steps.
- `res://docs/Host_Reference_Example.md` — non-Core Host policy example (NOT runtime-QA accepted).
- `res://docs/Operation_Guide.md` — Rank/Formal/Movement observable results.
- `res://docs/Troubleshooting.md` — diagnosis and rollback.
- `res://docs/QA_Checklist.md` — static and future dry-run QA evidence.
- `res://MANIFEST.txt` and `res://VERSION.txt` — draft package classification and limits.

These `docs/` paths belong to this **full source-project documentation candidate**;
when only `addons/gwo_ai/` is copied to a new Host, these documents **do not
magically come along** and must be provided separately. The final standalone
portable package, the optional `addons/gwo_ai_tools/` Runtime Toolkit, the
Inspector `enable_runtime_panel` implementation, clean-Host installation QA,
and Package Ready acceptance are **not completed by P-01**. The Host remains
the only accepted production movement writer.
