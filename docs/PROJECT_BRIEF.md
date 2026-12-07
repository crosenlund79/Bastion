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

**Status:** Overnight Build 001, approved by the user in conversation on 2026-12-07 (after
Vertical Slice 001, which was delivered on the same branch). Delivered on branch
`claude/cool-newton-syqcly`. A later task needs fresh approval.

- **User approval (reference / summary):** "BASTION — Overnight Build 001" request:
  - Deliver a substantial, playable, visually impressive first vertical slice.
  - Work autonomously, without stopping for approval of routine implementation decisions.
  - Prioritise playable functionality, visual quality and delivery speed; the user does the
    extensive gameplay testing.
- **Objective (one by default):** Overnight Build 001, building on Vertical Slice 001.
- **In scope:**
  - Everything listed under "Game decisions" above, at playable quality.
  - Additions in this build:
    - save/load (one quick-save slot);
    - an in-game objectives guide through the whole loop, a help screen (F1) and tooltips;
    - compact, rich strip-mine deposits whose decline is visible.
  - Basic automated tests, integration checks and gameplay smoke tests.
- **Out of scope:**
  - Implementing any ROADMAP.md direction (documented only).
  - Multiplayer, naval warfare, controllable infantry, commander units, space-related content.
  - Spending paid external service credits.
  - Modifying the reference repositories (read-only).
- **Delivery / done when:**
  - A playable Windows build exists (GitHub Actions artifact).
  - Screenshots at close, intermediate and strategic zoom exist.
  - Basic performance benchmarks at increasing unit counts exist.
  - The project brief and roadmap are updated.
  - An implemented-versus-outstanding checklist exists: [FEATURE_CHECKLIST.md](FEATURE_CHECKLIST.md).
  - Known issues and a morning playtest checklist exist:
    [KNOWN_ISSUES_AND_PLAYTEST.md](KNOWN_ISSUES_AND_PLAYTEST.md).
  - The development branch is committed and pushed.
- **Relevant module tests:** `tests/unit/*`.
- **Relevant integration/manual checks:**
  - `tests/integration/*`.
  - `tests/MANUAL_CHECKS.md`.

## Proposals awaiting user approval

None. Out-of-scope observations from the slice are in `docs/BACKLOG.md`; they are not proposals
or tasks.
