# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

Recorded from the user's Vertical Slice 001 and Overnight Build 001 requests (2026-12-07) and
the Operation 002 request (2026-12-09). The requests are described in [DESIGN.md](DESIGN.md) (implemented game) and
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
  - **Operation 002 (2026-12-09):** shared deposits, persistent harvester assignments, factory
    assistance, Auto Assist with a reserve, paving, drag formations, Z and X shortcuts,
    rare-earth guidance, progressive construction, finer close-up voxels and an audio pass.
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

**Status:** Operation 002 "Industrial Foundations", requested by the user in conversation on
2026-12-09 and worked through autonomously at their instruction. Delivered on branch
`claude/cool-newton-syqcly` (version 0.3.0). A later task needs fresh approval. Earlier
objectives on the same branch: Keyboard-only Test Mode (0.2.1, 2026-12-08) and Overnight Build
001 (2026-12-07).

- **User approval (reference / summary):** "BASTION — Operation 002: Industrial Foundations":
  make Bastion more satisfying to build, command, watch and listen to.
- **Objectives (numbered as in the request):**
  - **Implement 001–012:**
    - 001 multiple harvesters per deposit;
    - 002 factory assistance by constructors;
    - 003 Z same-type selection;
    - 004 drag formations with a preview and N to cycle;
    - 005 persistent harvester assignments;
    - 006 rare-earth acquisition guidance;
    - 007 an audio pass with a prioritised ElevenLabs manifest;
    - 008 a moderate voxel detail increase;
    - 009 X stance cycling;
    - 010 paving;
    - 011 Auto Assist with a reserve policy;
    - 012 progressive voxel construction.
  - **Document only:** 013–015 (underground hardened infrastructure, anti-artillery defence,
    escalating warfare modes) go in the roadmap. Timed play must not replace conquest or add
    mandatory time pressure.
- **Constraints recorded from the request:**
  - Preserve save/load and document incompatibilities.
  - Preserve and update the keyboard-only test mode.
  - No paid external service credits without approval (ElevenLabs and Suno not used).
  - No eight-army claim without evidence.
  - Reference repositories are read-only.
- **Deliverables:**
  - a playable Windows build;
  - updated controls and field manual;
  - screenshots of paving, formations, voxel detail and progressive construction;
  - a performance comparison with the previous build;
  - updated design docs and roadmap;
  - a numbered implementation report and playtest checklist;
  - known issues.
- **Where delivered:**
  - [IMPLEMENTATION_REPORT.md](IMPLEMENTATION_REPORT.md#operation-002-industrial-foundations-030)
  - [KNOWN_ISSUES_AND_PLAYTEST.md](KNOWN_ISSUES_AND_PLAYTEST.md)
  - [PERFORMANCE.md](PERFORMANCE.md)
  - [CONTROLS.md](CONTROLS.md)
  - [ROADMAP.md](ROADMAP.md)
  - [FEATURE_CHECKLIST.md](FEATURE_CHECKLIST.md)
  - `docs/screenshots/op002/`
- **Relevant tests:**
  - the full unit and integration suites (`tests/README.md`);
  - in particular `test_harvesting.gd`, `test_production.gd`, `test_formation.gd`,
    `test_paving.gd`, `test_rare_earth_guide.gd`, `test_voxel_refine.gd`,
    `test_game_audio.gd`, `test_audio_mix.gd`, `test_player_interface.gd` and
    `test_keyboard_mode.gd`.

## Proposals awaiting user approval

None. Out-of-scope observations from the slice are in `docs/BACKLOG.md`; they are not proposals
or tasks.
