# Bastion — implementation report (Vertical Slice 001, Overnight Build 001, Operation 002)

Branch `claude/cool-newton-syqcly`. Engine: Godot 4.7.2-stable. Tests: GUT 9.7.1.
For what the game contains, see [DESIGN.md](DESIGN.md); for performance, see
[PERFORMANCE.md](PERFORMANCE.md); for status against the brief, see
[FEATURE_CHECKLIST.md](FEATURE_CHECKLIST.md).

## Operation 002: Industrial Foundations (0.3.0)

Built on 0.2.1 on the same branch, with the observation numbers from the brief.
- **Scope:** items 001–012 are implemented; 013–015 are documented only, in
  [ROADMAP.md](ROADMAP.md#operation-002-observations-013015-design-exploration-not-this-milestone).
- **Playtest:** see [KNOWN_ISSUES_AND_PLAYTEST.md](KNOWN_ISSUES_AND_PLAYTEST.md).
- **Performance:** see [PERFORMANCE.md](PERFORMANCE.md#operation-002-comparison-with-the-previous-build-021).
- **Screenshots:** in `docs/screenshots/op002/`.

### 001 — Multiple harvesters (`src/economy/harvesting.gd`)

- **Spreading out:** each deposit has extraction slots spread over the pit
  (`Harvesting.slot_pos`), so harvesters work side by side instead of queueing for one spot.
- **Refineries:** a busy refinery queues harvesters at staggered waiting points; there is no
  hard blocking and no cap on harvesters per deposit.
- **Deposit choice:** reachability is cached, and a crowding penalty spreads unassigned
  harvesters over nearby deposits.

### 002 — Factory assistance (`src/economy/production.gd`, `src/orders/unit_control.gd`)

- **Order:** the `assist` order and command. Right click a factory or aircraft plant with
  constructors selected.
- **Speed:** each constructor in reach adds `Defs.FACTORY_ASSIST_RATE` (0.5) of the base speed.
  `Defs.FACTORY_ASSIST_MAX` caps helpers (0 = no cap).
- **Cost:** materials are drawn per unit of progress, so the drain rises with speed while the
  total cost stays the same.
- **When it stops:** no help while the factory is idle or stalled. A damaged factory is
  repaired first.
- **Visuals:**
  - dashed links in the overlay;
  - welding beams and sparks from each helper;
  - selection panel text: "Assisted by N constructors — production speed ×…".
- **Also fixed:** the factory production percentage in the selection panel.

### 003 — Same-type selection

- **Z** selects every own unit of the selected type(s) across the map. Mixed selections include
  each type; Shift+Z adds to the selection.
- **Shortcut conflict resolved:** Z had no other binding, and B moved from a stance key to
  paving (see 009, 010).
- **Also updated:** the "Select type Z" card button, CONTROLS.md, the F1 field manual and the
  keyboard-only mode.

### 004 — Formation movement (`src/orders/formation.gd`)

- **Drag:** a right drag defines the front line, its width and facing. Line, Column, Wedge and
  Block lay units out in rows, with front-line types forward.
- **Preview:** every slot, the front line, a facing arrow and the shape name.
- **Terrain:** slots snap to distinct open tiles (terrain, structures, narrow passages). Units
  move individually to their slots and turn to face on arrival, so there is no rigid block that
  can deadlock.
- **Shape:** N or the card button cycles it. A plain right click keeps the automatic group
  formation.
- **Keyboard-only mode:** hold Q and move the aim point.

### 005 — Persistent harvester assignments

- **Unassigned harvesters** take the nearest known, reachable deposit.
- **Manual assignments:** right clicking a deposit assigns the harvester persistently. It
  returns there after unloading, is not moved to richer deposits, and keeps the assignment
  through danger withdrawal (a temporary avoidance timer only).
- **Clearing:** the **Auto-harvest** card command clears the assignment.
- **Display:** the selection panel shows the assigned deposit (and "paused" while avoiding
  danger), and a dashed overlay link joins the harvester to it.

### 006 — Resource acquisition guidance (`src/ui/rare_earth_guide.gd`)

- **Counter:** the RARE EARTHS counter is a button.
  - Hover: the chain with ticks for completed steps, plus the next action.
  - Click: the guide panel (Research Institute → Aviation Engineering → Aircraft Plant →
    Geological Survey Aircraft → discover → harvest).
- **Contextual hints:** programmes and vehicles that need rare earths the player lacks point to
  the next missing step. Research stalled for rare earths offers the guide.
- **Survey aircraft:** clearer panel text, a Geology F2 card button, and a one-time tip when the
  first one is produced.
- **Also fixed:** the research progress percentage.

### 007 — Audio (`src/audio/game_audio.gd`, `tools/gen_audio.py`, [AUDIO_MANIFEST.md](AUDIO_MANIFEST.md))

- **New procedural sounds (numpy, no samples, no paid services):**
  - loops for tracked and wheeled engines (diesel firing, rumble, track clank), mech footfalls,
    gunship rotor, jet, turboprop, factory, refinery, power plant, harvester digging and
    construction welding;
  - heavier guns and explosions with debris and desert slap-back;
  - an armour-impact clang;
  - selection and unit-ready feedback;
  - gusting desert wind.
  All replaceable through `custom/audio/`.
- **Mix:**
  - **Voice limits:** each one-shot sound has a limit (`VOICE_LIMIT`). A new sound takes over
    the farthest voice of its kind, or of a less important kind (`PRIORITY`), or is skipped.
  - **Loops:** 10 emitters go to the loudest nearby engines, machines and work sites (at most 2
    per sound). Emitters are kept on their sources (hysteresis), start at random loop offsets,
    and a crowd raises its level instead of adding voices.
  - **Listener:** sits above the camera's focus point, oriented like the camera.
  - **Strategic zoom:** machinery fades, and the World bus is lowered and low-passed (18 kHz →
    1.8 kHz) while the wind rises.
  - **Repetition:** pitch and level vary per shot; acknowledgements and selection chirps are
    throttled; the selection chirp plays only when units are added.
- **ElevenLabs:** a prioritised manifest of 28 replacement prompts. No credits were spent.

### 008 — Voxel detail (`src/view/voxel/voxel_refine.gd`, `src/view/models/model_cache.gd`)

- **Refinement:** every unit and structure gets a near-LOD model at twice the voxel resolution,
  derived procedurally from the existing model. So silhouettes, colours and the voxel identity
  are unchanged, and future model edits carry over automatically.
- **Added detail:**
  - bevelled convex edges on thick bodies, which soften the stepped hull slopes (thin parts,
    lamps and glass are untouched);
  - track and tyre treads, and link shading;
  - panel seams on painted and clad surfaces;
  - fine material variation and dust on lower hulls.
- **Bevel lines:** the mesher keeps bevel lines on the original voxel grid, so both LODs shade
  alike.
- **Caching and batching:**
  - Meshes stay shared per type (`ModelCache`).
  - Refined meshes are built on worker threads (about 3 s of work) and swapped per entity by
    camera distance, with hysteresis.
  - No extra nodes and no extra draw calls; the strategic view is unchanged.
- **Before / after:**
  - `voxel_detail_before.png`, `voxel_detail_after.png`;
  - `voxel_detail_heavy_tank_before_after.png`;
  - `tools/model_sheet.gd --detail=1` renders the refined models.

### 009 — Stance cycling

- **X** cycles Aggressive → Defensive → Hold fire for all selected units, starting from the
  selection's most common stance.
- **Card:** one button shows the active stance. Hold position (H) stays separate.
- **Old shortcuts:** the separate stance keys are gone.

### 010 — Ground preparation and paving (`src/economy/paving.gd`, `src/view/paving_view.gd`)

- **Tools:** B, or the card button. Area (drag; a click paves one tile), Road (a three-tile
  corridor through clicked points; Enter finishes), Outline (corners). A closed outline is
  recognised and offers **Fill Area** or outline only.
- **Preview:** valid and blocked tiles, with the tile count, total cost and estimated time.
- **Committing:** the whole shape becomes one blueprint (`world.pave_jobs`). Constructors lay it
  tile by tile, paying per tile (`Defs.PAVE_COST`).
- **Respects:** terrain, structures, deposits and exploration.
- **Effect:**
  - Paved tiles give ground vehicles `Defs.PAVE_SPEED_MULT` (1.35×, configurable) and a lower
    path cost.
  - Paving is never required for building.
- **Visuals:** concrete slabs follow the voxel terrain, glow light blue when laid and cool down;
  loose rocks are cleared.
- **Saves:** paving is saved; older saves load without it.

### 011 — Autonomous construction assistance (`src/orders/auto_assist.gd`)

- **Toggle:** per constructor, on the card (on by default).
- **What an idle constructor joins, within `Defs.AUTO_ASSIST_RANGE` (36 tiles):**
  1. unfinished construction, with a per-site helper cap by size;
  2. then paving blueprints, with a helper cap by size;
  3. then producing factories.
- **Coordination:** a crowd penalty spreads helpers. The constructor resumes work when free.
- **Reserve policy:** `Defs.AUTO_ASSIST_RESERVE` (400 ore). Automatic work starts only above it
  and is dropped below half of it.
- **Priorities:**
  - A factory assist is dropped when a construction site needs hands.
  - Manual orders always replace automatic ones. Off = explicit orders only.
- **Unreachable targets:** skipped quietly for 60 s (performance fix, see PERFORMANCE.md).

### 012 — Progressive voxel construction (`voxel_model_core.gdshaderinc`, `world_view.gd`)

- **Buildings** reveal row by row from the ground up, quantised to voxel layers and driven by
  the real construction progress.
  - The newest rows glow light blue and cool back to their materials over depth.
  - Through the cut, the open shell shows a glowing cross-section.
  - Sparks and welding beams run along the active edge.
  - The heat fades when work stops, so a paused site visibly cools.
- **Vehicles** in production assemble front to back at the factory's exit point (on the roof
  pad for aircraft), with the same glow, sparks and cooling.
  - The reveal follows the real production progress, so assisted production visibly builds
    faster; sparks scale with the number of helpers.
- **Implementation:**
  - A per-instance clip plane in the model shader (a `BUILD` variant with culling off).
  - One shared beam MultiMesh and the pooled spark effects.
  - No fading or scaling, and no per-voxel nodes.

### 013–015 — documented only

- **013:** underground hardened infrastructure.
- **014:** anti-artillery defence.
- **015:** escalating warfare modes. Conquest stays; there is no mandatory time pressure.

These are recorded with notes on how the current code would accommodate them, in
[ROADMAP.md](ROADMAP.md). Nothing was implemented.

### Compatibility

- **Save / load:**
  - 0.2.x saves load: paving and the new unit fields (Auto Assist, assignments, avoidance) take
    their defaults.
  - A 0.3.0 save does not load in 0.2.x.
  - Save format version: unchanged (one quick-save slot).
- **Keyboard-only test mode:** updated (Q-drag formations; paving with F and Enter; Z, X and N).
  The standard profile is otherwise unchanged.
- **Tests:**
  - New: `test_voxel_refine`, `test_game_audio`, `integration/test_audio_mix`, `test_paving`
    (incl. Auto Assist), `test_formation`, `test_rare_earth_guide`, plus additions to the
    production, harvesting and interface tests.
  - Results: unit 119/119, integration 32/32.

## Overnight Build 001 additions

Built on the Vertical Slice 001 code (same branch). Version 0.2.0.

- **Save / load** (`src/save/save_game.gd`, new module):
  - A generic snapshot of script properties of the world, armies (with fog), deposits, living
    units and structures (with weapon cooldowns and targets) and AI commanders (with RNG
    state).
  - Restoring rebuilds the world from the seed (the map regenerates deterministically), then
    re-places structures and units with their original ids. Power values are restored as
    saved, not recomputed, so a restored match continues in step with the original.
  - The match adds camera, control groups, speed and objectives. One slot, `user://saves/`.
- **Guidance** (`src/ui/objectives.gd`, HUD):
  - A 13-step objectives panel that checks the live simulation state and leads through the
    loop; steps latch once done.
  - An F1 field manual that pauses the game; tooltips on the top bar.
  - Pause menu: resume, save, load, help, restart, quit to title. The title screen offers
    "Continue saved game".
  - Fixed while adding these: the pause menu could not be closed with Esc.
- **Strip-mine deposits** (`src/view/world_view.gd`):
  - A procedurally generated pit texture (terraced benches, spiral haul road, irregular rim)
    projected as a decal on the terrain only. Entity models moved to render layer 2 so decals
    do not paint them.
  - Spoil piles scale with the deposit's richness, so decline is visible.

## Keyboard-only test mode (0.2.1)

A development and playtesting utility for streamed sessions without mouse capture. The layout is
in [CONTROLS.md](CONTROLS.md#keyboard-only-test-mode).

- **Setting** (`src/ui/keyboard_mode.gd`, static, no Autoload):
  - Enabled flag and look sensitivity, persisted in `user://settings.cfg`.
  - Switched on the title screen or in the Esc menu.
- **Controller** (`PlayerController`):
  - `pointer()` returns the screen centre in this mode. Hover, picking, placement and the
    placement-reason text use it.
  - F / Q are turned into left / right button events at that point, so selection, orders,
    box select (hold F while the camera moves) and wall lines share the mouse code path.
  - Mouse events on the battlefield are ignored.
  - F / Q on a focused interface element activate it / call its secondary action.
  - Tab enters the interface, Esc steps back out, [ / ] set the sensitivity.
- **Camera** (`CameraRig`):
  - Held arrows pan the aim point, scaled by the sensitivity.
  - Ctrl+arrows and Page Up / Down rotate and zoom.
  - No edge pan, and Q does not rotate.
  - Keys pause while an interface element has focus.
- **HUD:**
  - Buttons take keyboard focus only in this mode (the standard profile keeps them
    unfocusable).
  - A theme variant draws a cyan focus frame.
  - Focus survives the periodic rebuilds of the command card and engineering panel.
  - Menus and panels open focused, and the focused button's tooltip is shown as text.
  - A fixed marker shows the aim point.
- **Standard profile unchanged:** with the mode off, all of this is inactive. The existing
  interface tests pass unchanged.
- `tools/game_shot.gd` gained `--keyboard` and `--focus=N`.

## Architecture

The game is split into a **headless, deterministic simulation** and a **presentation layer**
that only reads it.

```
            Commands API (src/orders/commands.gd)   ← the only way to change the simulation
              ▲                     ▲
  PlayerController (src/ui)     AICommander (src/ai)
              │                     │ (reads only its own army's knowledge)
              ▼                     ▼
  SimWorld (src/sim) — fixed 10 Hz tick
    ├─ map / navigation / entities   (src/sim)
    ├─ power grid                    (src/power)
    ├─ personnel                     (src/personnel)
    ├─ research                      (src/research)
    ├─ intel: fog of war, survey     (src/intel)
    ├─ production, harvesting        (src/economy)
    ├─ unit control, formations      (src/orders)
    └─ combat, projectiles           (src/combat)
              │ events (fire, impact, destroyed, built, notify, discovered …)
              ▼
  Match (src/game) → WorldView / effects / models (src/view), Hud / minimap / overlays (src/ui),
                     GameAudio (src/audio), AssetResolver (src/assets)
```

- **One authority:**
  - `SimWorld` owns all game state.
  - The player's interface and the AI both act only through `Commands.issue()`, which validates
    ownership, knowledge, costs, territory and technology. The AI cannot do anything the player
    cannot.
- **Deterministic and headless:**
  - The simulation runs without a scene tree, which is how the tests, the AI-vs-AI matches and
    the benchmark run it.
  - Randomness comes from the world's seeded RNG.
- **Events, not coupling:** the simulation emits plain event dictionaries. The view, HUD and
  audio consume them each tick.
- **Interpolated presentation:**
  - The view interpolates positions between ticks for smooth motion at any frame rate.
  - Tactical pause stops ticks, while the camera and UI keep running.
- **No Autoload singletons** (guideline 1). `AssetResolver.shared()` is a static, lazily
  created instance.
- **Data-driven definitions:** units, buildings, weapons, armour and the tech tree are tables
  in `src/sim/defs.gd`.

### Presentation

- **Voxel terrain:**
  - Built from the heightfield in chunks, with greedy-merged faces.
  - The terrain shader reconstructs the per-voxel look (bevels, sandstone strata, sand
    variation).
  - Fog of war and overlays are textures sampled in the same shader.
- **Voxel models:**
  - 31 hand-authored procedural models (`src/view/models/`): units, buildings and props.
  - Meshed with baked ambient occlusion; turrets, rotors, radar dishes and mech legs are
    animated.
  - Per-instance shader parameters set team paint, damage, construction progress, ghost state
    and power glow.
- **Effects:** pooled MultiMesh particles and tracers, light flashes and scorch decals, sized
  down at strategic zoom.
- **Strategic zoom:** one continuous camera from about 7 to 330 units of distance. The pitch
  tilts towards top-down, haze scales with distance, and strategic icons appear when zoomed
  out.

### Assets

`AssetResolver` (`src/assets/asset_resolver.gd`) implements the `assets/README.md` contract:

- **Override order:** a user override in `custom/graphics` or `custom/audio` beats the
  packaged `template_` fallback.
- **Formats:** PNG; OGG Vorbis or WAV.
- **Loading:** runtime loading; an invalid file produces a `push_warning` and falls back to the
  template; results are cached for the session.
- **Override root:** the project's `custom/` in the editor, or `custom/` next to the executable
  in exported builds.
- **Claude-made defaults:**
  - 22 icons rendered from the voxel models (`tools/render_icons.gd`).
  - 21 procedural sounds (`tools/gen_audio.py`).

## Decisions and interpretations

These are the places where the brief left room and a choice was made. They are flagged so the
user can confirm or change them.

1. **Map scale:**
   - 256 × 256 tiles, one tile ≈ 4 m.
   - Base plateaus have two ramps each. Heartland radius is 34 tiles; a Defence Node's zone is
     14 tiles; a pylon link is up to 12 tiles.
2. **Rare earths** are the single advanced mineral. Energy is a flow (MW generation versus
   demand), not a stockpile.
3. **Deposits** fall to a floor of 30 % richness ("decline but never exhausted").
4. **Knowledge versus materials:**
   - Programmes cost ore (and rare earths for the advanced ones).
   - Each advanced vehicle also costs rare earths. Heavy Tank, Combat Mech and Attack Gunship
     need both the programme and the material.
5. **Personnel experience:**
   - Each crew member carries their own experience; it is lost on death.
   - The bonus is deliberately modest (up to +15 %), so personnel matter without dominating
     combat.
6. **AI knowledge:**
   - The AI knows the terrain and both start locations, which is standard knowledge for a 1v1
     map.
   - It does not know unexplored deposits or unseen enemy structures. Tests check this.
7. **Grace period:** the AI never attacks before 9 minutes, and its first wave needs a minimum
   strength.
8. **Formations:** one block formation (armour in front, support behind) moving at group
   speed. There is no formation picker.
9. **Camera panning** uses the arrow keys, screen edges and middle drag. WASD is not used,
   because A and S are unit commands.
10. **Template audio** is procedurally synthesised WAV (no paid services were used). It is
    functional placeholder sound, not final audio.

## Deviations and limitations

- **No eight-army support is claimed:**
  - The map generator and AI support exactly two armies (one human, one AI).
  - The simulation can hold more armies; the benchmark runs synthetic 4- and 8-army battles.
  - Larger battles cost tens of milliseconds per tick, so an eight-army session at scale is
    not supported by the evidence (see [PERFORMANCE.md](PERFORMANCE.md)).
- **Rendering checks:**
  - Rendering was checked only with a software Vulkan rasteriser (Mesa lavapipe) in a headless
    container.
  - Frame rate on real GPUs is not measured. The screenshots come from that renderer.
- **Not yet checked by hand:**
  - Manual feel checks (`tests/MANUAL_CHECKS.md`) need a person at a real machine.
  - Controls and UI were exercised by an automated interface test that drives the real game
    scene with synthetic input, not by hand.
- **Not implemented** (not requested):
  - options menu (key rebinding, volume, graphics quality);
  - difficulty settings;
  - more than one save slot.
- **Audio scope:** weapons, explosions, UI and wind. No engine sounds, voices or music.
- **Terrain is not destructible:** voxel destruction is a roadmap item.
- **Future directions** in [ROADMAP.md](ROADMAP.md) are documented only.

## Test results

Final run for the keyboard-only test mode (0.2.1) on 2026-12-08: Godot 4.7.2 headless, GUT
9.7.1. The exact commands are in `tests/README.md`.

| Suite | Scripts | Tests | Passed | Failed | Asserts | Time |
| --- | --- | --- | --- | --- | --- | --- |
| Unit (`tests/unit`) | 17 | 80 | 80 | 0 | 887 | 30 s |
| Integration (`tests/integration`) | 5 | 27 | 27 | 0 | 133 | 40 s |

New for the keyboard-only test mode:

- `tests/unit/test_keyboard_mode.gd`: off by default; settings persist; sensitivity clamped.
- `tests/integration/test_keyboard_mode.gd`, using keys only:
  - the aim point is the centre and mouse clicks are ignored;
  - F selects and Q orders at the aim point; hold F and move to box-select; F places a
    structure;
  - Tab / Esc / F work the command card; Q removes a queued unit; focus survives rebuilds;
  - menus and panels open focused and Esc steps back; Space pauses while a button is focused;
  - held arrows pan, Ctrl+arrows rotate without panning, Page Down zooms;
  - sensitivity keys work; turning the mode off restores the standard profile.

Overnight Build 001 (2026-12-07): unit 78/78, integration 17/17.

New in Overnight Build 001:

- `test_save_game`: a 7-minute two-AI match saved and restored; state, occupancy, deposits and
  AI plans match; the restored match plays 2 more minutes in step with the original.
- `test_objectives`: the steps follow the loop; completed steps stay done; discover and secure
  checks.
- `test_player_interface`: save and load through the real match (F5/F9 path), and the help
  panel, Esc and pause menu behaviour.

Gameplay scenarios covered by the integration tests:

| Scenario | Result |
| --- | --- |
| **Progression loop** (`test_progression_loop`): survey → discover → secure (pylon line + Defence Node) → fortify (guns) → harvest rare earths → research Composite Armour → manufacture a Heavy Tank | Rare earths found after 18 s of surveying; loop complete at t = 464 s with 100 rare earths mined |
| **Defensive engagement** (`test_battle_scenarios`): a walled line of 3 guns (1,725 ore) against 10 light tanks (3,200 ore) | 0/10 attackers left, 3/3 guns standing, HQ at 100 % |
| **Undefended control case:** the same attack against an undefended base | The HQ is badly damaged or destroyed |
| **Power interruption:** killing the first pylon of a line | The outpost gun goes silent, one notification is raised, and the gun does not fire; rebuilding the pylon restores power and fire |
| **Personnel losses and recovery:** shelling a veteran-crewed institute | Casualties and lost experience; posts refilled from the reserve with lower experience; recruitment rebuilds numbers |
| **AI vs AI, 15 minutes** (`test_ai_match`) | Both sides develop and fight after the grace period; 1.33 ms per tick including both AIs |
| **Player interface** (`test_player_interface`, the real game scene driven with synthetic input) | Click selection and the construction card; placing a power plant; right-click move; orders while paused; control groups; production from the card; the engineering panel; overlay images |

Unit tests cover every simulation module, plus these checks:

- the AI's own fog (attack orders only target what it can see or remembers);
- the alert grouping;
- the asset resolver (precedence, missing/invalid fallback, PNG/OGG/WAV, override-root
  selection).

**Exported build checks** (`build/`, not committed):

- **Linux** (`Bastion.x86_64`, release template, embedded pack):
  - Started from a separate folder under a virtual display. It ran 300 frames of a match with
    no script errors.
  - With `custom/audio/ambient/wind.ogg` next to the executable, the override was used (verbose
    log: `AssetResolver: audio override …/custom/audio/ambient/wind.ogg`).
  - With an invalid file in the same place, the game logged the warning and used the template.
  - No rebuild was needed between these runs.
- **Windows** (`Bastion.exe`): exported successfully but **not run**; no Windows machine or
  Wine is available here.
- **Not verified:** a *graphics* override in an exported build. It uses the same code path,
  which the unit tests cover.

**GitHub Actions** (`.github/workflows/build.yml`):

- Overnight Build 001: run 47943866724 on commit dc21bc3 succeeded. The test job passed. The
  Windows and Linux export jobs passed and uploaded `Bastion_windows_x64_v0.2.0_dc21bc3`
  (≈40 MB zip) and `Bastion_linux_x64_v0.2.0_dc21bc3` (≈30 MB zip).
- Vertical Slice 001: run 47906427712 on commit d7e2209 succeeded (v0.1.0 artifacts).
- Keyboard-only test mode (0.2.1): run 48173977020 on commit fec56db.
  - The test job and both exports succeeded.
  - Both uploads failed: "Artifact storage quota has been hit" (14 artifacts, about 463 MB).
  - The Windows build was instead exported locally with the same preset and packaging
    (`Bastion_windows_x64_v0.2.1_fec56db.zip`, about 39 MB) and handed over directly.
  - The Linux build, exported the same way, ran 40 s under a virtual display with keyboard
    mode on, with no script errors.

**Not run:**

- the manual checklist (`tests/MANUAL_CHECKS.md`), which needs a person at a real machine;
- GPU frame-rate measurements;


## Remaining work

Not tasks: each needs user approval. Observations are in [BACKLOG.md](BACKLOG.md).

- Manual play-testing on Windows and Linux hardware (`tests/MANUAL_CHECKS.md`), including frame
  rate on real GPUs.
- Balance and AI tuning after play-testing.
- A performance decision before larger battles or more armies (see PERFORMANCE.md).
- The future directions in ROADMAP.md, if and when approved.
