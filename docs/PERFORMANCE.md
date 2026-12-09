# Bastion — Performance

The [Operation 002 comparison](#operation-002-comparison-with-the-previous-build-021) at the
end compares version 0.3.0 with 0.2.1. The sections before it are the original Vertical Slice
001 measurements.

Measured for Vertical Slice 001. Overnight Build 001 changed no simulation code (`src/sim`,
`src/combat`, `src/orders`, `src/economy`, `src/power`, `src/personnel`, `src/intel`,
`src/research`, `src/ai`), so these numbers still describe the simulation. The new features
(save/load, objectives, deposit visuals) run outside the simulation tick.

## Method

To reproduce:

```bash
godot --headless --path . -s tools/benchmark.gd
```

- **Machine:** a cloud container with an Intel Xeon @ 2.10 GHz and 4 cores. Godot
  4.7.2-stable; the simulation runs single-threaded in GDScript.
- **Scenario:**
  - A synthetic battle with N armies spaced around the map centre.
  - Each army has a small fortified position (HQ, guns, AA) and its share of the units: a mix
    of light and heavy tanks, artillery, mobile AA, mechs, gunships and fighters.
  - Every army attack-moves to the centre, and they fight for 60 simulated seconds (600 ticks).
- **Simulation cost:** wall-clock time per 10 Hz tick (mean, 95th percentile, maximum). This
  includes fog of war, the spatial index, power, personnel, pathfinding, unit control, combat
  and projectiles.
- **View cost:** CPU time of `WorldView.sync` per frame for the same battle. This covers model
  instances, interpolation, effects and power lines. GPU time is **not** measured (headless).
- **Normal play:** a 15-minute AI-vs-AI match (`tests/integration/test_ai_match.gd`), with
  about 40–80 units on the map.

## Results

| Scenario | Armies | Units at start | Sim ms/tick, mean | p95 | max | View ms/frame |
| --- | --- | --- | --- | --- | --- | --- |
| Normal match (AI vs AI, 15 min) | 2 | ~40–80 | **≈1.4** | — | — | — |
| Battle | 2 | 100 | 3.3 | 6.0 | 18.6 | 3.8 |
| Battle | 2 | 200 | 7.4 | 13.3 | 34.1 | 4.4 |
| Battle | 2 | 400 | 15.7 | 29.4 | 57.0 | 5.6 |
| Battle | 2 | 800 | 36.4 | 61.3 | 191.5 | 8.5 |
| Battle | 4 | 400 | 14.9 | 26.5 | 37.4 | 5.8 |
| Battle | 8 | 400 | 15.2 | 27.5 | 42.8 | 6.7 |
| Battle | 8 | 800 | 34.2 | 58.8 | 79.3 | 11.2 |

Cost grows roughly linearly with the number of units in contact; the number of armies matters
little.

**Profile:** a 2 × 200 battle over 600 ticks, after the optimisations.

| Area | Share of the time |
| --- | --- |
| Unit control (orders, movement, separation, engagement) | ≈53 % |
| Combat (target acquisition, firing, projectiles) | ≈30 % |
| Fog of war | ≈14 % |

Optimisations made during the slice:

| Change | Effect |
| --- | --- |
| A cache for unreachable path goals | Removed ~280 ms late-game spikes |
| Separation every other tick | Unit control −24 % in the profile |
| Reusing weapon targets, plus a cheaper range check | Combat −9 % in the profile (both changes together) |

In the benchmark battles the means changed within noise: more units survive and keep fighting.

## What this supports

- **At 1× speed the simulation needs 10 ticks per second.** Each tick runs inside one rendered
  frame.
  - **Normal matches (≈1.4 ms/tick):** smooth at every game speed.
  - **About 200 units in a large battle (≈7 ms/tick):** comfortable.
  - **About 400 units (≈15 ms/tick, p95 ≈29 ms):** plays at 1×, but each tick causes a visible
    frame-time spike, and 3× speed approaches the limit.
  - **About 800 units (≈35 ms/tick, p95 ≈60 ms, spikes to 190 ms):** noticeable stutter at 1×;
    2× and 3× cannot keep up. **Not a supported scale.**
- **Eight armies:**
  - The simulation code is army-count agnostic, and synthetic 8-army battles cost the same as
    2-army battles with the same unit count.
  - The **slice does not support eight-army play**: the map generator, start positions, victory
    rules and AI handle two armies.
  - Eight armies with meaningful forces would put 400–800+ units on the map. By the numbers
    above, that is beyond what the current GDScript simulation sustains smoothly.
  - **No eight-army support is claimed.**
- **Long sessions:** not benchmarked beyond the 30-minute AI-vs-AI matches used during
  development. After the pathfinding cache was added, late-game ticks in those matches stayed around 4 ms.

## Operation 002: comparison with the previous build (0.2.1)

Measured on 2026-12-09 on the same container (Intel Xeon @ 2.10 GHz, 4 cores, Godot 4.7.2).
- **Previous build:** commit `1fbc413` (0.2.1), checked out in a separate worktree.
- **New build:** this branch (0.3.0).
- **Runs:** one run per scenario; the container's timing noise is about ±15 %.

### Large battles (`tools/benchmark.gd`, 600 ticks)

| Scenario | 0.2.1 sim ms/tick (mean / p95 / max) | 0.3.0 sim ms/tick (mean / p95 / max) | View ms/frame 0.2.1 → 0.3.0 |
| --- | --- | --- | --- |
| 2 × 50 | 3.8 / 7.2 / 22.5 | 3.2 / 5.6 / 18.5 | 4.2 → 2.6 |
| 2 × 100 | 7.0 / 13.0 / 34.2 | 7.7 / 13.9 / 23.8 | 4.4 → 4.9 |
| 2 × 200 | 16.9 / 30.6 / 60.2 | 19.2 / 35.4 / 83.3 | 6.4 → 6.4 |
| 2 × 400 | 39.4 / 70.9 / 197.8 | 38.7 / 68.0 / 241.3 | 13.5 → 12.9 |
| 4 × 100 | 19.9 / 31.0 / 57.7 | 17.0 / 29.4 / 56.4 | 5.4 → 6.8 |
| 8 × 50 | 17.5 / 31.7 / 67.1 | 16.4 / 30.9 / 39.3 | 5.8 → 5.2 |
| 8 × 100 | 34.6 / 61.0 / 100.1 | 39.8 / 68.5 / 92.0 | 10.4 → 9.1 |

- **Battle simulation unchanged:** both builds end every scenario with exactly the same
  survivors, so combat, movement and targeting behave identically. The timing differences go
  both ways and are within noise.
- **Not in these battles:** the new systems (shared deposits, factory assistance, Auto Assist,
  paving, formations) are idle here.
- **View cost:** in headless mode this is only the CPU cost of `WorldView.sync`; there is no
  camera, so no LOD switching.

### Normal match (`tools/ai_match.gd`, AI vs AI, seed 1, 15 minutes)

| Build | Wall time for 9,000 ticks | Mean ms/tick | At 15 min |
| --- | --- | --- | --- |
| 0.2.1 | 14.2 s | 1.6 | 39 units, 85 structures |
| 0.3.0 before the fix below | 20.8 s | 2.3 | 54 units, 112 structures |
| 0.3.0 | 17.1 s | 1.9 | 52 units, 111 structures |

- **The AIs build more in 0.3.0.** Auto Assist speeds up their construction and several
  harvesters share deposits, so the match itself is larger.
- **A regression was found and fixed:**
  - **Cause:** an automatic build order to a site out of reach was retried every second, each
    time with a full reachability search. It also sent the player an error notice each time.
  - **Effect:** unit control rose to 10.6 s per three minutes late in the match.
  - **Fix:** constructors now skip such sites for 60 s.
- **Remaining cost:** the reachability check when an order starts (see BACKLOG.md).

### Rendering (software Vulkan, `tools/game_shot.gd --stats`, 1600×900)

| Scene | Primitives, detail off → on | Draw calls | Objects |
| --- | --- | --- | --- |
| Close view of a base with 8 units (camera distance 16) | 4.20 M → 4.84 M (+15 %) | 190 → 190 | 1,099 → 1,099 |
| Same scene at strategic zoom (distance 200) | 0.98 M → 0.98 M (no change) | 168 → 168 | 1,130 → 1,130 |

- **How LOD works:** the refined near-LOD models (#008) are mesh swaps on the existing nodes,
  so draw calls and node counts are unchanged.
- **Where:** they only apply within 26 world units (units) or 46 (structures) of the camera.
  At the strategic view nothing changes.
- **Triangle cost:** a refined model has about 4× the triangles of the original (152 k → 612 k
  for one of every model type).
- **Terrain:** it dominates close-view primitives.
- **Frame time:** about 133 ms in both cases. That is the CPU rasteriser (lavapipe), not a
  GPU, and is not representative.
- **Mesh build:** the original meshes take 0.7 s in total (as before). The refined meshes take
  2.8–3.4 s of work, done on worker threads after the match starts; until a type is ready, its
  original model is shown.

### Progressive construction (#012) and audio (#007)

- **Construction effects:**
  - A per-instance shader clip on the existing model.
  - One shared work-beam MultiMesh and the existing pooled spark effects.
  - No per-voxel nodes.
- **Audio has a fixed voice budget whatever the army size:**
  - 24 one-shot voices, limited per sound (3–4) with priority-based replacement.
  - 10 loop emitters, at most 2 per loop sound.
  - Selecting the loops scans the units every 0.25 s; crowds raise an emitter's level instead
    of adding voices.

### What this supports

- **Typical matches:** Operation 002 keeps them at about 2 ms per tick. Large battles cost the
  same as before.
- **Eight armies:** the earlier conclusions still hold, and **no eight-army support is
  claimed**.
  - The new systems were not stress-tested with eight armies.
  - Formations, harvesting and Auto Assist are per army and scale with unit counts like the
    rest of unit control.

## Options for later (not approved work; see BACKLOG.md)

- Move unit control, acquisition and fog stamping to a GDExtension (C++) or C# module, or
  spread the unit update over several ticks (time slicing).
- Update fog of war at a lower rate or incrementally.
- Run the simulation on a worker thread so ticks do not cause frame spikes.
