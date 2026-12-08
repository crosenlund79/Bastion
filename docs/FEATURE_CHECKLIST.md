# Bastion — Feature checklist (Overnight Build 001)

Status against the Overnight Build 001 brief, as of 2026-12-07.

- ✅ implemented and covered by automated tests or render checks;
- ◐ partly implemented (what is missing is stated);
- ☐ not implemented.

"Tested" means an automated test (`tests/unit`, `tests/integration`) or, for visuals, a render
with `tools/game_shot.gd` under a software Vulkan renderer. Hand playtesting on real hardware is
still outstanding (see [KNOWN_ISSUES_AND_PLAYTEST.md](KNOWN_ISSUES_AND_PLAYTEST.md)).

## World and graphics

| Feature | Status | Notes |
| --- | --- | --- |
| Large voxel desert map | ✅ | 256 × 256 tiles, "Qasr Basin", generated deterministically from the seed |
| Canyons, plateaus, rock formations, bottlenecks | ✅ | Base plateaus reachable by two ramps each; central canyon; mesas and spires; dune fields and hardpan |
| Detailed military voxel models | ✅ | Procedural voxel models for all 10 units and every structure; distinct silhouettes; turrets track targets |
| Lighting and shadows | ✅ | Directional sun with shadows, sky, distance haze that follows the zoom |
| Dust, smoke, explosions | ✅ | Pooled particle effects: muzzle flash, tracers, explosions with lights, dust trails, damage smoke and fire |
| Visible destruction | ◐ | Burning wrecks (40 s), building rubble (90 s), scorch decals, debris; damaged objects smoke. **Terrain is not destructible** (roadmap: physical excavation) |
| Strategic zoom | ✅ | Continuous zoom from a single vehicle to the whole map; tilt towards top-down; strategic icons replace models |
| Minimap | ✅ | Click/drag to move the camera; right click to order a move |
| Fog of war | ✅ | Per army: visible / explored / unexplored; enemy structures remembered as last seen |

## Industry and power

| Feature | Status | Notes |
| --- | --- | --- |
| Centralised industrial heartland | ✅ | Industry may only be built inside the heartland around the Industrial Command |
| Construction vehicles | ✅ | Build, resume unfinished sites, repair |
| Expensive factories, power plants, refineries, research, aircraft production | ✅ | Factory 1,400 ore, Airfield 1,600, Refinery 1,000, Research 1,000, Power Plant 650 |
| Power generation, consumption, physical distribution lines | ✅ | Pylons carry power out of the heartland; F3 overlay shows the grid |
| Vulnerable power connections | ✅ | Destroying a pylon cuts every structure downstream; a notification is raised |
| Expensive remote defensive nodes | ✅ | Defence Node (1,200 ore) extends the defence zone; must be connected and powered |
| Major production restricted to the original territory | ✅ | Placement is refused outside the heartland, with the reason shown under the cursor |

## Defence

| Feature | Status | Notes |
| --- | --- | --- |
| Walls | ✅ | Cheap, high hit points, block ground movement, placed as lines |
| Guns, AA, radar | ✅ | Gun Emplacement (11 tiles, anti-armour), AA Battery (13 tiles, air only), Radar (32 tiles while powered) |
| Meaningful ranges and target types | ✅ | Six weapon kinds against six armour classes; high ground extends range |
| Defences beat numerically superior attackers | ✅ | Integration test: 3 walled guns (1,725 ore) destroy 10 light tanks (3,200 ore) with no losses |
| Defence-first balancing | ✅ | Guns (11 tiles) and AA (13) out-range the direct-fire units (6–8.5 tiles); only artillery (20) out-ranges them. The AI grants a grace period before attacking. Fine tuning needs playtesting |

## Economy

| Feature | Status | Notes |
| --- | --- | --- |
| Autonomous Dune-style harvesters | ✅ | Choose a deposit by richness, distance and crowding; return to the nearest refinery |
| Compact, exceptionally rich strip-mining deposits | ✅ | Radius 3.5–4.5 tiles; rendered as terraced open-pit mines with a haul road |
| Diminishing productivity with a permanent minimum | ✅ | Richness decays with extraction down to a 30 % floor; spoil piles shrink visibly |
| Common minerals, one advanced mineral, energy | ✅ | Ore, rare earths, power |
| Hidden advanced deposits found by survey aircraft | ✅ | Rare earths hidden until scanned |
| Geological overlay | ✅ | F2: known deposits with richness, and the survey signal |

## Engineering

| Feature | Status | Notes |
| --- | --- | --- |
| Functional tech tree | ✅ | Engineering panel (T); knowledge prerequisites separate from material costs |
| Material-dependent progression | ✅ | Advanced techs and units need rare earths |
| Survey → discovery → securing → fortification → harvesting → research → advanced manufacturing loop | ✅ | Integration test `test_progression_loop`; the in-game objectives panel guides the player through the same steps |

## Units

| Unit | Status |
| --- | --- |
| Constructor, harvester, light tank, heavy tank, combat mech, mobile artillery, mobile AA, survey aircraft, fighter, attack gunship | ✅ All 10, each with its own model, movement and weapons (artillery has a minimum range; mech carries cannon plus rockets with partial anti-air; aircraft fly over terrain) |

## RTS controls

| Feature | Status |
| --- | --- |
| Single, multi, box, additive and same-type selection | ✅ |
| Control groups | ✅ |
| Attack-move, formation movement | ✅ |
| Queued orders (Shift) | ✅ |
| Patrol, guard, hold | ✅ |
| Aggressive, defensive, hold-fire stances | ✅ |
| Rally points | ✅ |
| Tactical pause with orders | ✅ |
| Adjustable speed (0.5×–3×) | ✅ |

## Personnel

| Feature | Status | Notes |
| --- | --- | --- |
| Pool and staffing | ✅ | 70 people at start, room for up to 160 |
| Passive XP with modest benefits | ✅ | Up to +15 % at veteran level |
| Casualties and automatic replenishment | ✅ | |
| Experience stays with survivors | ✅ | Lost on death |
| Optional overlay | ✅ | F4 |
| No experience micromanagement | ✅ | Staffing is automatic |

## AI

| Feature | Status | Notes |
| --- | --- | --- |
| One opponent, same rules | ✅ | Uses the same Commands API, costs, placement and fog |
| Base construction, economy, research, surveying, production, defence, attacks | ✅ | |
| No omniscience | ✅ | Tested: attacks only what it has seen |
| Allows defensive preparation | ✅ | 9-minute grace period before the first wave |

## UX

| Feature | Status | Notes |
| --- | --- | --- |
| Readable interface | ✅ | Top bar with resources, power and personnel (with tooltips); notifications; selection panel; command card |
| Contextual construction, production and commands | ✅ | Command card changes with the selection |
| Engineering interface | ✅ | T |
| New game | ✅ | Title screen: New skirmish (seed selectable) |
| Pause | ✅ | Space (tactical), Esc (menu) |
| Save/load | ✅ | One quick-save slot: F5 / F9, Esc menu, "Continue" on the title screen |
| Restart | ✅ | Esc menu |
| Understandable without external documentation | ✅ | Objectives panel guiding the whole loop; F1 field manual; tooltips; placement reasons |
| Keyboard-only test mode (development utility) | ✅ | Title screen / Esc menu; persisted; layout in [CONTROLS.md](CONTROLS.md#keyboard-only-test-mode) |
| Options menu (rebinding, volume, graphics) | ☐ | Not requested; in BACKLOG |
| Difficulty settings | ☐ | Not requested; in BACKLOG |
| Multiple named save slots, autosave | ☐ | One slot only |

## Delivery

| Item | Status | Notes |
| --- | --- | --- |
| Playable Windows build | ✅ | Built by GitHub Actions (`.github/workflows/build.yml`) as the `Bastion_windows_…` artifact; Linux too |
| Screenshots at close, intermediate and strategic zoom | ✅ | `docs/screenshots/` |
| Performance benchmarks at increasing unit counts | ✅ | [PERFORMANCE.md](PERFORMANCE.md); **no eight-army claim** |
| Updated project brief and roadmap | ✅ | [PROJECT_BRIEF.md](PROJECT_BRIEF.md), [ROADMAP.md](ROADMAP.md) |
| Known issues and morning playtest checklist | ✅ | [KNOWN_ISSUES_AND_PLAYTEST.md](KNOWN_ISSUES_AND_PLAYTEST.md) |

## Future directions (documented only)

Factions, faction branches, foreign technologies, underground networks, battle planning,
personnel transfers, eight armies, multi-session play, advanced materials and surveying, and
terrain excavation are ☐ by design. See [ROADMAP.md](ROADMAP.md).
