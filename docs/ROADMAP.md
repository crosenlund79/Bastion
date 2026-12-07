# Bastion — Future directions (documented only, not implemented)

These directions came with the Vertical Slice 001 brief **as documentation only**. None of them is
implemented in the slice, and none is an approved task: each needs explicit user approval (see
`docs/GODOT_CLAUDE_GUIDELINES.md`, guideline 7). The notes record how the slice's architecture
would accommodate each direction, so later decisions start from facts.

| Direction | Status | Notes for later |
| --- | --- | --- |
| **Asymmetric factions** | Future | Unit, building and tech data are data tables in `src/sim/defs.gd`. A faction would select a table set per army (`Army` already holds per-army state). |
| **Shared tech tree with faction branches; foreign specialisations at ~4× cost** | Future | `Defs.TECHS` already separates knowledge (tech) from materials (costs). A faction branch is a `requires` chain; a foreign specialisation multiplies the cost for an army of another faction. |
| **Underground transport** | Future | Would need a second movement layer in `Navigation` and the view. Not prepared in the slice. |
| **Battle planner** | Future | Orders already go through the `Commands` API and units support queued orders. A planner would issue timed command batches. |
| **Personnel transfers** | Future | `src/personnel/personnel.gd` keeps people with experience as individual crew members in a reserve pool. Transfers between structures would be a new command. |
| **Eight armies and long sessions** | Future, **not supported now** | The map generator and AI support exactly two armies. The simulation itself is army-count agnostic. The benchmark (`tools/benchmark.gd`) runs synthetic 4- and 8-army battles. **The evidence does not support claiming eight-army play** (see PERFORMANCE.md). |
| **Advanced surveying and metallurgy** | Future | The slice has one survey tier (Deep Geological Survey widens the scan) and one metallurgy programme. More tiers would add data plus small rules in `survey.gd` and `harvesting.gd`. |
| **Voxel destruction** | Future | Terrain is a heightfield rendered as voxels; structures leave rubble props. Destructible terrain would need terrain-mesh chunk rebuilds and navigation updates. |
| **Naval** | Parked | Not planned until the user decides otherwise. |
| **Multiplayer** | Out of scope | The simulation is deterministic and command-driven, but no networking is planned. |
| **Space** | Out of scope | Contradicts the grounded near-future setting. |
| **Infantry** | Out of scope | — |
