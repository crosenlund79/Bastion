# Bastion — Vertical Slice 001: implementation report

Branch `claude/cool-newton-syqcly`. Engine: Godot 4.7.2-stable. Tests: GUT 9.7.1.
For what the slice contains, see [DESIGN.md](DESIGN.md); for performance, see
[PERFORMANCE.md](PERFORMANCE.md).

## Architecture

The game is split into a **headless, deterministic simulation** and a **presentation layer**
that only reads it.

```
            Commands API (src/orders/commands.gd)   ← the only way to change the simulation
              ▲                     ▲
  PlayerController (src/ui)     AICommander (src/ai)
              │                     │ (reads only its own army's knowledge)
              ▼                     ▼
  SimWorld (src/sim) — fixed 10 Hz tick
    ├─ map / navigation / entities   (src/sim)
    ├─ power grid                    (src/power)
    ├─ personnel                     (src/personnel)
    ├─ research                      (src/research)
    ├─ intel: fog of war, survey     (src/intel)
    ├─ production, harvesting        (src/economy)
    ├─ unit control, formations      (src/orders)
    └─ combat, projectiles           (src/combat)
              │ events (fire, impact, destroyed, built, notify, discovered …)
              ▼
  Match (src/game) → WorldView / effects / models (src/view), Hud / minimap / overlays (src/ui),
                     GameAudio (src/audio), AssetResolver (src/assets)
```

- **One authority:**
  - `SimWorld` owns all game state.
  - The player's interface and the AI both act only through `Commands.issue()`, which validates
    ownership, knowledge, costs, territory and technology. The AI cannot do anything the player
    cannot.
- **Deterministic and headless:**
  - The simulation runs without a scene tree, which is how the tests, the AI-vs-AI matches and
    the benchmark run it.
  - Randomness comes from the world's seeded RNG.
- **Events, not coupling:** the simulation emits plain event dictionaries. The view, HUD and
  audio consume them each tick.
- **Interpolated presentation:**
  - The view interpolates positions between ticks for smooth motion at any frame rate.
  - Tactical pause stops ticks, while the camera and UI keep running.
- **No Autoload singletons** (guideline 1). `AssetResolver.shared()` is a static, lazily
  created instance.
- **Data-driven definitions:** units, buildings, weapons, armour and the tech tree are tables
  in `src/sim/defs.gd`.

### Presentation

- **Voxel terrain:**
  - Built from the heightfield in chunks, with greedy-merged faces.
  - The terrain shader reconstructs the per-voxel look (bevels, sandstone strata, sand
    variation).
  - Fog of war and overlays are textures sampled in the same shader.
- **Voxel models:**
  - 31 hand-authored procedural models (`src/view/models/`): units, buildings and props.
  - Meshed with baked ambient occlusion; turrets, rotors, radar dishes and mech legs are
    animated.
  - Per-instance shader parameters set team paint, damage, construction progress, ghost state
    and power glow.
- **Effects:** pooled MultiMesh particles and tracers, light flashes and scorch decals, sized
  down at strategic zoom.
- **Strategic zoom:** one continuous camera from about 7 to 330 units of distance. The pitch
  tilts towards top-down, haze scales with distance, and strategic icons appear when zoomed
  out.

### Assets

`AssetResolver` (`src/assets/asset_resolver.gd`) implements the `assets/README.md` contract:

- **Override order:** a user override in `custom/graphics` or `custom/audio` beats the
  packaged `template_` fallback.
- **Formats:** PNG; OGG Vorbis or WAV.
- **Loading:** runtime loading; an invalid file produces a `push_warning` and falls back to the
  template; results are cached for the session.
- **Override root:** the project's `custom/` in the editor, or `custom/` next to the executable
  in exported builds.
- **Claude-made defaults:**
  - 22 icons rendered from the voxel models (`tools/render_icons.gd`).
  - 21 procedural sounds (`tools/gen_audio.py`).

## Decisions and interpretations

These are the places where the brief left room and a choice was made. They are flagged so the
user can confirm or change them.

1. **Map scale:**
   - 256 × 256 tiles, one tile ≈ 4 m.
   - Base plateaus have two ramps each. Heartland radius is 34 tiles; a Defence Node's zone is
     14 tiles; a pylon link is up to 12 tiles.
2. **Rare earths** are the single advanced mineral. Energy is a flow (MW generation versus
   demand), not a stockpile.
3. **Deposits** fall to a floor of 30 % richness ("decline but never exhausted").
4. **Knowledge versus materials:**
   - Programmes cost ore (and rare earths for the advanced ones).
   - Each advanced vehicle also costs rare earths. Heavy Tank, Combat Mech and Attack Gunship
     need both the programme and the material.
5. **Personnel experience:**
   - Each crew member carries their own experience; it is lost on death.
   - The bonus is deliberately modest (up to +15 %), so personnel matter without dominating
     combat.
6. **AI knowledge:**
   - The AI knows the terrain and both start locations, which is standard knowledge for a 1v1
     map.
   - It does not know unexplored deposits or unseen enemy structures. Tests check this.
7. **Grace period:** the AI never attacks before 9 minutes, and its first wave needs a minimum
   strength.
8. **Formations:** one block formation (armour in front, support behind) moving at group
   speed. There is no formation picker.
9. **Camera panning** uses the arrow keys, screen edges and middle drag. WASD is not used,
   because A and S are unit commands.
10. **Template audio** is procedurally synthesised WAV (no paid services were used). It is
    functional placeholder sound, not final audio.

## Deviations and limitations

- **No eight-army support is claimed:**
  - The map generator and AI support exactly two armies (one human, one AI).
  - The simulation can hold more armies; the benchmark runs synthetic 4- and 8-army battles.
  - Larger battles cost tens of milliseconds per tick, so an eight-army session at scale is
    not supported by the evidence (see [PERFORMANCE.md](PERFORMANCE.md)).
- **Rendering checks:**
  - Rendering was checked only with a software Vulkan rasteriser (Mesa lavapipe) in a headless
    container.
  - Frame rate on real GPUs is not measured. The screenshots come from that renderer.
- **Not yet checked by hand:**
  - Manual feel checks (`tests/MANUAL_CHECKS.md`) need a person at a real machine.
  - Controls and UI were exercised by an automated interface test that drives the real game
    scene with synthetic input, not by hand.
- **Not implemented** (none was requested for this slice):
  - save/load;
  - options menu (key rebinding, volume, graphics quality);
  - difficulty settings.
- **Audio scope:** weapons, explosions, UI and wind. No engine sounds, voices or music.
- **Terrain is not destructible:** voxel destruction is a roadmap item.
- **Future directions** in [ROADMAP.md](ROADMAP.md) are documented only.

## Test results

RESULTS_PLACEHOLDER

## Remaining work

Not tasks: each needs user approval. Observations are in [BACKLOG.md](BACKLOG.md).

- Manual play-testing on Windows and Linux hardware (`tests/MANUAL_CHECKS.md`), including frame
  rate on real GPUs.
- Balance and AI tuning after play-testing.
- A performance decision before larger battles or more armies (see PERFORMANCE.md).
- The future directions in ROADMAP.md, if and when approved.
