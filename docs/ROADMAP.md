# Bastion — Future directions (documented only, not implemented)

These directions came with the Vertical Slice 001 and Overnight Build 001 briefs **as
documentation only**. None of them is implemented, and none is an approved task: each needs
explicit user approval (see `docs/GODOT_CLAUDE_GUIDELINES.md`, guideline 7). The notes record how
the current architecture would accommodate each direction, so later decisions start from facts.

## Directions

| Direction | Status | Notes for later |
| --- | --- | --- |
| **Three asymmetric human factions:** industrial resilience, technological superiority, mass production | Future | Unit, building and tech data are tables in `src/sim/defs.gd`. A faction would select a table set (or per-faction multipliers: hit points and repair for resilience, range and accuracy for technology, cost and build time for mass production) per army. `Army` already holds per-army state. All factions stay human, near-future and grounded. |
| **Shared engineering tree with faction-exclusive branches** | Future | `Defs.TECHS` already separates knowledge (tech) from materials (costs). A faction branch is a `requires` chain gated by the army's faction. |
| **One or two selectable foreign technologies at about 4× research cost** | Future | A per-army "foreign" list; `Research` would multiply cost and time by about 4 for a tech outside the army's faction branch. The choice would be made once per match (new command, saved with the army). |
| **Expensive underground transport networks** | Future | Would need a second movement layer in `Navigation` (tunnel graph between entrances), entrances as buildings, and a view for units in transit. Not prepared now. |
| **Advanced paused battle planning:** geographical defence sectors, assigned formations, standing orders, rules of engagement | Future | Orders already go through the `Commands` API; units support queued orders, stances, guard and patrol, and the tactical pause accepts orders. A planner would add sector polygons, assign groups to them, and translate standing orders and rules of engagement into stances and automatic responses. |
| **Optional personnel transfers** | Future | `src/personnel/personnel.gd` keeps experienced crew as individuals in a reserve pool. A transfer would be an explicit command moving named crew between structures or vehicles (still optional; no experience micromanagement by default). |
| **Up to eight armies** | Future, **not supported now** | The map generator and AI support exactly two armies; the simulation and save format are army-count agnostic. The benchmark (`tools/benchmark.gd`) runs synthetic 4- and 8-army battles, and **the evidence does not support claiming eight-army play** (see PERFORMANCE.md). Needs map generation for more start positions, AI diplomacy-free targeting, and simulation optimisation (spatial partitioning of target scans). |
| **Long multi-session skirmishes** | Partly prepared | A single quick-save slot exists (F5/F9, `src/save/save_game.gd`). Multi-session play would add named slots, autosave and save-format versioning/migration. |
| **Advanced materials and geological surveying** | Future | One survey tier (Deep Geological Survey widens the scan) and one advanced mineral exist. More tiers or minerals would add data plus small rules in `survey.gd` and `harvesting.gd`. |
| **Physical terrain excavation** | Future | Terrain is a heightfield rendered as voxel chunks; strip mines are currently decals over unchanged terrain. Excavation would lower heightfield cells, rebuild the affected terrain chunks and update navigation and line-of-sight. |

## Exclusions (stay out unless the user decides otherwise)

| Item | Status |
| --- | --- |
| **Multiplayer** | Out of scope. The simulation is deterministic and command-driven, but no networking is planned. |
| **Naval warfare** | Parked. |
| **Controllable infantry** | Out of scope. |
| **Commander units** | Out of scope. |
| **Space-related content, aliens, magic** | Out of scope: contradicts the grounded near-future setting. |
