# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

Recorded from the user's Vertical Slice 001 request (2026-12-07). The full request lives in
[DESIGN.md](DESIGN.md) (implemented slice) and [ROADMAP.md](ROADMAP.md) (future directions:
document only).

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
      and air production.
    - Power distribution with physical connections to remote defences.
  - **Defence:** walls, guns, AA, radar, remote defensive nodes and vulnerable power lines.
  - **Economy:**
    - Autonomous harvesters; common minerals plus one advanced mineral.
    - Energy as an infrastructure resource.
    - Deposits decline but are never exhausted.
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

**Status:** Vertical Slice 001, approved by the user in conversation on 2026-12-07. Delivered on
branch `claude/cool-newton-syqcly`. A later task needs fresh approval.

- **User approval (reference / summary):** "BASTION — Vertical Slice 001" request: build the
  playable vertical slice (not merely a proposal), with tests, benchmarks, screenshots, a
  playable build and documentation, and push to GitHub.
- **Objective (one by default):** Vertical Slice 001 as described in DESIGN.md.
- **In scope:**
  - The battlefield, industry, defence, economy, engineering, units, RTS controls, personnel,
    AI and UX listed above.
  - Automated and gameplay tests.
  - A large-unit-count benchmark.
  - Screenshots at three zoom levels.
  - A playable build.
  - Documentation.
- **Out of scope:**
  - Implementing any ROADMAP.md direction.
  - Spending paid external service credits.
  - Modifying the reference repositories.
- **Acceptance criteria / done when:**
  - The loop Survey→…→Manufacture is demonstrable.
  - A fortified perimeter beats a superior attacker.
  - Power interruptions and personnel losses/recovery work.
  - The AI plays by the same rules.
  - Tests pass.
  - Performance is measured and reported honestly, with no eight-army claim without evidence.
  - Screenshots and a build exist.
  - The work is pushed.
- **Relevant module tests:** `tests/unit/*`.
- **Relevant integration/manual checks:**
  - `tests/integration/*`.
  - `tests/MANUAL_CHECKS.md`.

## Proposals awaiting user approval

None. Out-of-scope observations from the slice are in `docs/BACKLOG.md`; they are not proposals
or tasks.
