# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

Recorded from the user's Vertical Slice 001 and Overnight Build 001 requests (2026-12-07). The
requests are described in [DESIGN.md](DESIGN.md) (implemented game) and
[ROADMAP.md](ROADMAP.md) (future directions: documented only).

- **Game title:** Bastion
- **Godot version (pin minor, e.g. 4.x):** 4.7 (developed and tested with 4.7.2-stable)
- **Premise / core player loop:**
  - A singleplayer, defence-focused voxel RTS on near-future Earth, with grounded military and
    industrial technology only.
  - The loop is Survey → Discover → Secure → Fortify → Harvest → Research → Manufacture: one
    human against one AI on a large desert map.
- **Perspective / art direction:**
  - A 3D voxel style with an RTS camera, zooming continuously from close inspection to a
    strategic view.
  - Desert battlefield: plateaus, rock formations, canyons and bottlenecks.
- **Confirmed mechanics and constraints:**
  - **Industry:**
    - Centralised industry: construction vehicles, power plants, refineries, research, ground
      and air production; major production restricted to the original territory.
    - Power distribution with physical connections to remote defences.
  - **Defence:** walls, guns, AA, radar, remote defensive nodes and vulnerable power lines.
  - **Economy:**
    - Autonomous harvesters; common minerals plus one advanced mineral.
    - Energy as an infrastructure resource.
    - Compact, exceptionally rich strip-mining deposits that decline but are never exhausted.
    - Advanced deposits are revealed by survey aircraft, with a geology overlay.
  - **Engineering:** a small tech tree in which knowledge and materials are separate
    prerequisites.
  - **Units:** constructor, harvester, light tank, heavy tank, mech, artillery, mobile AA, survey
    aircraft, fighter, gunship.
  - **RTS controls:** as listed in DESIGN.md and CONTROLS.md.
  - **Development utility:** a keyboard-only test mode (persisted setting; layout in
    CONTROLS.md).
  - **Personnel:** pool, staffing, passive XP, casualties, replenishment, expertise lost on
    death, optional overlay.
  - **AI:** same rules as the player, no omniscience, gives the player time to establish
    defences.
- **Explicitly out of scope:**
  - Infantry, multiplayer and space.
  - Naval is parked.
  - Aliens and magic.
  - Commander units.
  - Future directions in ROADMAP.md, which are documented only.
- **Existing modules / boundaries:**
  - **Simulation:** `src/sim` (world, map, navigation, entities), `src/orders` (Commands API,
    unit control, formations), `src/economy`, `src/power`, `src/personnel`, `src/research`,
    `src/intel` (fog, survey), `src/combat`.
  - **AI:** `src/ai`.
  - **Presentation and UI:** `src/view`, `src/ui`, `src/audio`, `src/assets` (resolver).
  - **Persistence:** `src/save` (quick save/load).
  - **Scene glue:** `src/game` (match and title menu).
  - **Architecture:** see IMPLEMENTATION_REPORT.md.
- **Testing framework (GUT or GdUnit4) and commands:** GUT 9.7.1; commands in
  `tests/README.md`.
- **Target platforms:**
  - Windows x64 and Linux x86_64 (export presets in `export_presets.cfg`).
  - Other platforms are undecided.
- **Asset override notes:**
  - Implemented in `src/assets/asset_resolver.gd`: PNG graphics, and OGG/WAV audio.
  - Override folders: `custom/graphics/...` and `custom/audio/...`, mirroring
    `assets/graphics` and `assets/audio` without the `template_` prefix.

## Current approved development objective

**Status:** Keyboard-only Test Mode, approved by the user in conversation on 2026-12-08. Delivered
on branch `claude/cool-newton-syqcly` (version 0.2.1). A later task needs fresh approval. The
previous objective, Overnight Build 001 (2026-12-07), was delivered on the same branch.

- **User approval (reference / summary):** "Implement a separate Keyboard-only Test Mode":
  - a development and playtesting utility for Shadow PC in a browser, where the mouse cannot
    be captured;
  - lightweight; not a commercial alternative control scheme or an accessibility initiative.
- **Objective (one by default):** a persistent, selectable keyboard-only test mode.
- **In scope:**
  - A setting in the game's settings (title screen and Esc menu), persisted, with adjustable
    keyboard look sensitivity.
  - Arrow keys replace relative mouse movement for camera rotation and directional aiming;
    holding them moves smoothly and continuously.
  - F and Q replace the primary and secondary mouse actions; Tab / Shift+Tab navigate the
    interface, Enter activates, Escape goes back or pauses.
  - Every relevant interaction, menu and interface usable without a mouse or controller.
  - No virtual cursor; no dependency on mouse position, capture or clicks while the mode is
    on.
  - Existing standard controls and keyboard bindings kept; conflicts resolved sensibly.
  - The keyboard layout documented and included in the next playable build.
- **Out of scope:** unrelated changes; a player-facing control scheme.
- **Interpretation for this RTS** (recorded so it can be reviewed):
  - **Aim point:** the fixed screen centre, moved with the camera; a marker, not a cursor.
  - **WASD:** keeps its existing roles (A attack-move, S stop); Bastion has no WASD movement.
  - **Q:** is the secondary action in this mode, so camera rotation moves to Ctrl+Left/Right
    (E still rotates).
- **Done when:**
  - The mode works through the real game scene with keys only.
  - The standard profile is unchanged.
  - Tests pass.
  - The layout is documented in CONTROLS.md.
  - The build is pushed.
- **Relevant tests:**
  - `tests/unit/test_keyboard_mode.gd`;
  - `tests/integration/test_keyboard_mode.gd`;
  - `tests/integration/test_player_interface.gd` (standard profile);
  - `tests/MANUAL_CHECKS.md` (keyboard-only section).

## Proposals awaiting user approval

None. Out-of-scope observations from the slice are in `docs/BACKLOG.md`; they are not proposals
or tasks.
