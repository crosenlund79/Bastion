# Bastion — Future directions (documented only, not implemented)

These directions came with the Vertical Slice 001, Overnight Build 001 and Operation 002 briefs
**as documentation only**. None of them is implemented, and none is an approved task: each needs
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

## Operation 002 observations 013–015 (design exploration, not this milestone)

Recorded from the Operation 002 brief (2026-12-09). The brief says all three need further design
discussion and are outside the milestone. Nothing below is decided.

### 013 — Underground hardened infrastructure

- **Idea:** underground buildings that are exceptionally resistant to conventional attack.
- **Candidates:** hardened research facilities, personnel shelters, radar and command
  installations, power distribution, underground logistics, possibly other industrial buildings.
- **Counterplay:** heavy artillery and specialised siege equipment.
- **Undecided:** which buildings are eligible, costs, terrain restrictions, and dependencies on
  surface access.
- **Notes for later:**
  - Buildings are data in `Defs.BUILDINGS`, with armour classes in the damage table
    (`Defs.DAMAGE`).
  - A "hardened" armour class with a high multiplier against everything but `he` / siege
    weapons would be the smallest step.
  - Surface access points could be ordinary small structures that the underground building
    requires (the power grid already models dependencies of this kind).
  - Rendering could use the progressive-construction clip (Operation 002 #012) to show a
    structure set into the ground.
  - Relates to the existing roadmap entry on underground transport networks.

### 014 — Anti-artillery defence

- **Idea:** defensive countermeasures against artillery.
- **Explore:** counter-battery detection and return fire; dedicated installations that intercept
  projectiles; advanced interception engineering.
- **Constraint:** artillery must remain a viable siege weapon. Exact mechanics and balancing are
  undecided.
- **Notes for later:**
  - Artillery shells are simulated projectiles (`world.projectiles`, `Combat`), so interception
    can pick a projectile in flight. A chance per interceptor within range, limited by a
    cooldown, keeps saturation fire effective.
  - Counter-battery detection could record the origin of incoming `he` fire for radar-covered
    areas and hand it to guns and artillery in range as a target point.
  - Both fit the existing tech tree: knowledge in `Defs.TECHS`, materials in costs.

### 015 — Escalating warfare (alternative modes)

- **Idea:** alternative game modes in which enemy military capacity grows, with external
  resource influxes at certain thresholds.
- **Candidates:** traditional Conquest (the current mode); a Defensive Bastion mode with
  escalating opposition and an eventual victory; an endless Last Stand survival mode;
  time-based versus progression-based escalation.
- **Player preference:** reservations about timed gameplay.
  - Conquest stays the default and is not replaced.
  - No mode introduces mandatory time pressure.
  - Escalation tied to progression (thresholds the player reaches) fits this better than a
    clock.
- **Notes for later:**
  - The AI commander already reads its own economy and has a grace period and wave
    structure (`src/ai`).
  - A mode could scale its income and wave size from progression thresholds and grant resource
    influxes, without new simulation systems.
  - Victory conditions live in `SimWorld` (Industrial Command loss).

## Exclusions (stay out unless the user decides otherwise)

| Item | Status |
| --- | --- |
| **Multiplayer** | Out of scope. The simulation is deterministic and command-driven, but no networking is planned. |
| **Naval warfare** | Parked. |
| **Controllable infantry** | Out of scope. |
| **Commander units** | Out of scope. |
| **Space-related content, aliens, magic** | Out of scope: contradicts the grounded near-future setting. |
