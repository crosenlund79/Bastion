# Bastion — design (version 0.3.0, Operation 002)

A singleplayer, defence-focused voxel real-time strategy game set on near-future Earth.
Grounded military and industrial technology only: no aliens, magic or space.

The design draws on four kinds of game:

- classic base-building RTS games for accessibility;
- Dune-style harvesting and territory;
- large-scale strategy games for scale and strategic zoom;
- light RPG-style progression of the people who crew the base.

This document describes what is implemented: Vertical Slice 001, the Overnight Build 001
additions, and the Operation 002 "Industrial Foundations" additions (see
[Industrial foundations](#industrial-foundations-operation-002)). Future directions are recorded
separately in [ROADMAP.md](ROADMAP.md) and are **not** implemented.

## The slice in one sentence

One human holds a fortified industrial plateau against one AI on a large desert map. Both sides
**survey → discover → secure → fortify → harvest → research → manufacture**, and a well-built
perimeter lets a smaller force beat a stronger attacker.

## Battlefield — "Qasr Basin"

- 256 × 256 tiles (~1 km square), generated from a seed and point-symmetric so neither start is
  favoured (`src/sim/map_generator.gd`).
- **Two base plateaus** (two levels up), each reachable only by **two ramps**. These are the
  natural bottlenecks where defences matter.
- A meandering **canyon** along the diagonal, with three land bridges and two wide basins.
- **Mesas and rock formations** that channel movement, and spires.
- **Dune fields**, slow for wheeled vehicles, and **hardpan flats**, which are fast.
- **High ground** extends weapon range.
- **Known ore deposits** near each base and in the middle.
- **Hidden rare-earth deposits** in the canyon basins and on each flank.
- **Fog of war** per army: *visible* means seen now; *explored* means seen before. Enemy
  structures are remembered as last seen, and the player sees ghosts of structures destroyed
  out of sight.
- **Players:** one human (army 0) against one AI (army 1).

## Economy

| Resource | Role |
| --- | --- |
| **Ore** (common mineral) | Pays for nearly everything |
| **Rare earths** (advanced mineral) | A second material needed by advanced vehicles and programmes |
| **Energy** (MW) | An infrastructure resource. It is not stockpiled: generation must cover demand or structures run at reduced efficiency |

- **Autonomous harvesters** pick a known deposit (rich, near, uncrowded; rare earths are
  preferred when the army is short of them), extract, return to the nearest refinery, unload
  and repeat. They withdraw from a deposit for a while after being attacked there.
- **Compact, rich strip-mining deposits.** Each deposit covers only a few tiles (radius
  3.5–4.5) but yields fast. Known deposits are drawn as terraced open-pit mines with a spiral
  haul road: rust-coloured for ore, dark green and violet for rare earths.
- **Deposits decline but are never exhausted.** Richness falls as material is extracted, down
  to a floor of 30 %, so old fields keep producing slowly and new ones are worth contesting
  (`src/sim/deposit.gd`). The spoil piles at a pit shrink as its richness falls.
- **Rare-earth deposits are hidden** until a **Geological Survey Aircraft** scans them. Scanned
  cells also record a mineral *signal* (strong near any deposit, including undiscovered ones):
  the **geology overlay** (F2) shows this signal and points the next flight towards a hidden
  deposit.
- **Air superiority has economic value.** Survey aircraft are unarmed. Fighters protect them,
  and AA denies the enemy's surveys.

## Industry and power

- **Industrial Command (HQ):** produces constructors. Lose it and the match is lost.
- **Construction vehicles** build and repair structures; unfinished sites can be resumed.
- **Industrial buildings:**
  - power plant (+70 MW);
  - mineral refinery (comes with one harvester);
  - Armour Works (ground production);
  - Aircraft Plant (air production, needs Aviation);
  - Research Institute.
- **Territory:**
  - Industry must sit inside the **heartland**, a 34-tile radius around the HQ.
  - Defences may sit in the heartland or in the **zone of a Defence Node**, a 14-tile radius.
  - Pylons and nodes may go on any explored, buildable ground.
- **Physical power distribution:**
  - Everything in the heartland is on the base grid.
  - Beyond it, power travels only along chains of **pylons** (each link ≤ 12 tiles) to
    **Defence Nodes**; defences in a powered node's zone draw from it.
  - **Destroying a pylon cuts everything downstream.** Remote defences go dark until the line
    is repaired or rerouted.
  - Defences are supplied before industry, so a shortage causes an industrial brownout first.
- **Structures need crews** (see Personnel). An unpowered or uncrewed gun does not fire.

## Defence

- **Walls:** cheap, high hit points, block ground movement; can be placed in lines.
- **Gun Emplacement:** an anti-armour cannon with 11-tile range.
- **AA Battery:** anti-aircraft flak with 13-tile range.
- **Radar Station:** wide-area detection over 32 tiles while powered.
- **Defence Node:** a forward command post that extends the defence zone; it must be connected
  by a power line.
- Defences in the open lose to a superior attacker. **Walls at a ramp, guns behind them and
  high ground** beat a much stronger force. This is verified by automated scenario tests: see
  IMPLEMENTATION_REPORT.md.

## Engineering (research)

**Knowledge and materials are separate prerequisites.** A programme gives *knowledge*. Building
what it unlocks still needs the *materials*: for example, every Heavy Tank costs 25 rare earths
on top of Composite Armour being known. Programmes run at Research Institutes and drain their
cost while they progress.

| Programme | Requires | Unlocks / effect |
| --- | --- | --- |
| Aviation Engineering | — | Aircraft Plant, Survey Aircraft, Fighter |
| Ballistic Fire Control | — | Mobile Artillery |
| Stabilised Gun Mounts | — | Gun Emplacements +15 % range and damage |
| Reinforced Concrete | — | Structures +30 % integrity |
| Process Metallurgy | — | Harvester capacity and refinery throughput +25 % |
| Composite Armour (60 rare earths) | — | Heavy Tank |
| Deep Geological Survey | Aviation | Survey radius +50 % |
| Radar Fire Control (20 rare earths) | Aviation | AA +20 % damage and range |
| Rotary-Wing Gunships (40 rare earths) | Aviation | Attack Gunship |
| Walker Systems (120 rare earths) | Composite Armour | Combat Mech |

The slice demonstrates this chain, and an automated test plays it through:

1. **Survey:** a survey aircraft flies over the flank.
2. **Discover:** it finds a hidden rare-earth deposit.
3. **Secure:** a pylon line and a Defence Node go out to the deposit.
4. **Fortify:** guns go up in the node's zone.
5. **Harvest:** harvesters mine the rare earths.
6. **Research:** a rare-earth programme runs.
7. **Manufacture:** a rare-earth vehicle is built.

## Units

| Unit | Movement | Role |
| --- | --- | --- |
| Construction Vehicle | tracked | Builds and repairs |
| Harvester | tracked | Autonomous extraction |
| Light Tank | wheeled | Fast raider and scout |
| Heavy Tank | tracked | Main battle tank (rare earths) |
| Combat Mech | legged | Climbs rough rock; its rockets reach aircraft (rare earths) |
| Mobile Artillery | tracked | Long-range siege; has a minimum range |
| Mobile AA | wheeled | Flak escort |
| Geological Survey Aircraft | air | Reveals advanced deposits |
| Fighter | air | Air superiority |
| Attack Gunship | air | Ground attack (rare earths) |

There are no infantry, naval or commander units.

- **Armour classes:** light, medium, heavy, structure, wall, air.
- **Weapon kinds:** mg, cannon, HE, rocket, flak, AA missile. Each kind deals different damage
  against each armour class (`Defs.ARMOUR`).

## RTS controls

Implemented controls (full list in [CONTROLS.md](CONTROLS.md)):

- **Selection:** single, multi, box, additive, and same-type selection (double click, or Z
  across the map); control groups.
- **Orders:**
  - move, attack and attack-move;
  - queued orders (Shift);
  - block formations moving at group speed (plain right click);
  - drag formations: a right drag sets the front line and facing; N cycles Line, Column,
    Wedge and Block, with a live preview;
  - patrol, guard and hold.
- **Stances:** aggressive, defensive, hold fire, cycled with X.
- **Production:** rally points.
- **Time:** tactical pause with orders; adjustable speed (0.5×–3×).
- **View:** continuous strategic zoom with strategic icons; minimap.

## Industrial foundations (Operation 002)

Numbers refer to the Operation 002 observations; details are in
[IMPLEMENTATION_REPORT.md](IMPLEMENTATION_REPORT.md#operation-002-industrial-foundations-030).

- **Shared deposits (001):** any number of harvesters work one deposit side by side, on
  extraction slots spread over the pit. Busy refineries queue harvesters at waiting points.
- **Harvester assignments (005):**
  - Unassigned harvesters take the nearest known, reachable deposit.
  - A right click on a deposit assigns a harvester to it persistently, also through danger
    withdrawal, until **Auto-harvest** clears it.
- **Factory assistance (002):**
  - Constructors ordered onto an Armour Works or Aircraft Plant speed up its production by
    50 % of the base rate each.
  - Materials drain faster; the total cost of a unit is unchanged.
- **Paving (010):** constructors lay concrete in areas, roads or outlines (optionally filled).
  - Each blueprint shows its tiles, cost (5 ore a tile) and time before it is committed.
  - Ground vehicles move 1.35× faster on paved tiles. Paving is never required for building.
- **Auto Assist (011):** idle constructors (toggle per constructor, on by default) join nearby
  work within 36 tiles: construction first, then paving, then factories.
  - They start automatic work only while the army holds more than 400 ore, and drop it below
    200.
  - Manual orders always win.
- **Rare-earth guidance (006):** the rare-earths counter opens a guide to the acquisition
  chain, and contextual hints point to the next missing step.
- **Construction visuals (012):** structures rise in voxel rows from the ground, and vehicles
  assemble front to back at the factory exit.
  - The newest voxels glow light blue and cool down; sparks run along the edge.
  - Both follow the real progress, so assisted work visibly goes faster.
- **Voxel detail (008):** near the camera, models switch to a refined version at twice the
  voxel resolution, with bevelled edges, treads, panel seams and dust. The strategic view is
  unchanged.
- **Audio (007):** procedural engine, machinery, digging and welding loops, heavier weapons,
  voice limits and priorities, and a zoom-dependent mix. Replacement prompts are in
  [AUDIO_MANIFEST.md](AUDIO_MANIFEST.md).

## Personnel

- **Pool:** a pool of people (70 at start, up to 160) that grows over time while there is room.
- **Staffing:** structures need crews; under-staffed structures work at reduced efficiency.
- **Experience:** crews gain **experience** passively while their structure operates. A veteran
  crew gives a modest bonus, at most +15 % rate or accuracy.
- **Casualties:** damaged structures lose crew. Survivors of a destroyed structure return to the
  reserve, which **replenishes** vacancies, most experienced first.
- **Experience belongs to the people:** it is lost when they die and kept when they survive.
- **Overlay:** the personnel overlay (F4) shows crew counts and experience.

## AI opponent

`src/ai/ai_commander.gd` follows the same rules as the player:

- It acts only through `Commands`.
- It pays the same costs and needs the same research, materials, power and personnel.
- It sees only through its own fog of war, survey and remembered sightings. Like a human player,
  it knows the map's terrain and the two start locations.

How it plays:

- It builds an economy and fortifies its ramps.
- It researches and surveys with a fighter escort.
- It secures a rare-earth deposit with a pylon line, a Defence Node and guns.
- It attacks in growing waves of attack-move. It never attacks before a **9-minute grace
  period**, and its first wave needs a minimum strength, so the player has time to establish
  defences.

## User interface

- **Top bar:**
  - ore, rare earths, power (generation/demand bar) and personnel;
  - engineering status;
  - overlay buttons;
  - clock and speed.
- **Notifications:** clickable; a click jumps to the event.
- **Bottom row:**
  - minimap;
  - selection panel (portrait icons, health, crew, experience, power state);
  - contextual command card (orders, construction, production queues).
- **Panels:**
  - engineering panel (T);
  - pause menu (Esc): resume, save, load, help, restart, quit to title;
  - end screen with statistics.
- **Guidance:**
  - an **objectives panel** (top right) leads a new player through the whole loop in 13
    steps: power, refinery, factory, fortify, aviation, survey, discover, secure, outpost,
    harvest, research, manufacture, victory. Each step has a hint, and completed steps are
    announced;
  - a **field manual** (F1) explains the loop, resources, power, defence, units and controls
    in game, and pauses while open;
  - tooltips on the resource, power and personnel readouts.
- **Save / load:** one quick-save slot (F5 / F9, the pause menu, and "Continue" on the title
  screen). It stores the full simulation (units, structures, deposits, fog, research,
  personnel, AI plans) plus camera, control groups and objectives; a loaded match starts
  paused (`src/save/save_game.gd`).
- **Overlays:** geology, power and personnel.
- **In-world feedback:**
  - health bars and waypoints;
  - placement reasons;
  - power-link hints for pylons and nodes;
  - strategic icons when zoomed out.
