# Bastion — Performance (Vertical Slice 001, valid for Overnight Build 001)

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

## Options for later (not approved work; see BACKLOG.md)

- Move unit control, acquisition and fog stamping to a GDExtension (C++) or C# module, or
  spread the unit update over several ticks (time slicing).
- Update fog of war at a lower rate or incrementally.
- Run the simulation on a worker thread so ticks do not cause frame spikes.
