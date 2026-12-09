# Bastion — Known issues and playtest checklist (Operation 002, version 0.3.0)

Observation numbers (001–015) match the Operation 002 brief and
[IMPLEMENTATION_REPORT.md](IMPLEMENTATION_REPORT.md). The general feel checklist from earlier
builds is in [tests/MANUAL_CHECKS.md](../tests/MANUAL_CHECKS.md).

## Known issues and limitations

| Area | Issue |
| --- | --- |
| **Hardware** | Rendering was checked only with a software Vulkan renderer (Mesa lavapipe) in a headless container. Frame rate on a real GPU, including the higher-detail models (008), is unmeasured. |
| **Audio (007)** | Every sound is procedural and was checked numerically (loop seams, levels, spectra) without speakers. Levels, character and the zoom mix need a listening pass. Recorded or generated replacements are listed in [AUDIO_MANIFEST.md](AUDIO_MANIFEST.md); none were generated, since no paid credits were spent. No music or voice acknowledgements. |
| **Hand testing** | Controls were exercised by automated tests that drive the real game scene with synthetic input. Feel, readability and pacing are unverified, especially formation dragging (004) and paving tools (010). |
| **Near-LOD models (008)** | They are built in the background in the first seconds of a match. Until then (about 3 s of work on 4 cores), close views show the original models. The switch distance is fixed: 26 world units for units, 46 for structures. |
| **AI** | The AI does not pave, assist factories or use drag formations. Its constructors do Auto Assist (011) by default, so AI construction is faster than in 0.2.1. |
| **Auto Assist (011)** | The reserve (400 ore) and range (36 tiles) are fixed values in `Defs`, not player settings. A site out of reach is skipped for 60 s without a message; a manual order to it still reports "cannot be reached". |
| **Formations (004)** | Slots snap to free tiles, so in tight terrain a formation bends to fit instead of keeping its exact shape. Units travel to their slots individually (no shared formation speed after a drag). |
| **Scale** | Large battles cost the same as 0.2.1 (about 36 ms per tick at 800 units). A typical 15-minute match costs about 1.9 ms per tick (1.6 in 0.2.1, with a larger AI economy now). Only two armies are supported; **no eight-army claim**. See [PERFORMANCE.md](PERFORMANCE.md). |
| **Save/load** | 0.2.x quick saves load in 0.3.0; 0.3.0 saves do not load in 0.2.x. One slot only. Particle effects, wrecks and rubble are not saved. |
| **Destruction** | Terrain is not destructible; strip mines are ground decals. |
| **Options** | No options menu: no key rebinding, volume or graphics-quality settings. |
| **Logs** | Software renderers log "Image format RGB8 not supported by hardware". Tools that quit while sounds play log "resources still in use at exit". Both are harmless. |
| **Platforms** | Windows x64 and Linux x86_64 builds only. |

## Playtest checklist (about 60 minutes)

Each check names its observation number.

### Setup (5 min)

- [ ] Unzip the Windows build (`Bastion_windows_0.3.0`) and run `Bastion.exe`.
- [ ] Start a skirmish and check the frame rate on your GPU at close, mid and strategic zoom.

### Economy and construction (20 min)

- [ ] **001** Build a second refinery and four or more harvesters. They share one deposit,
  spread over the pit, and unload without jamming.
- [ ] **005** Select a harvester and right click another known deposit:
  - The panel shows the assignment and the overlay links the two.
  - After unloading it goes back there, also after fleeing an attack.
  - **Auto-harvest** clears the assignment.
- [ ] **002** Queue heavy tanks and right click the factory with two constructors:
  - Beams and sparks show the helpers.
  - The panel says "Assisted by 2 constructors — production speed ×2.0".
  - Ore drains faster, but each tank costs the same.
  - Helpers stop when the queue is empty.
- [ ] **011** Place a structure with one constructor while others stand idle with Auto Assist
  on: they join without being ordered.
  - Turn Auto Assist off on one; it stays put.
  - Spend ore below 400: no new automatic work starts.
  - Give a helper a manual order: it obeys at once.
- [ ] **006**
  - Hover and click the RARE EARTHS counter; the guide shows ticks and the next step.
  - Try to research or build something that needs rare earths: the hint points to the guide.
  - Build a survey aircraft and follow the tip to the geology overlay.

### Controls (10 min)

- [ ] **003** Select one light tank and press Z: all light tanks on the map are selected. Try a
  mixed selection, and Shift+Z.
- [ ] **009** Press X repeatedly: the card shows Aggressive → Defensive → Hold fire for all
  selected units; H still holds position.
- [ ] **004** With a dozen units selected, right drag on open ground:
  - The preview shows slots, the front line and the facing.
  - N cycles Line / Column / Wedge / Block.
  - On release they move and face the drag direction.
  - Try it through a canyon or between buildings: no deadlock.
- [ ] **Keyboard-only mode** (Esc menu): hold Q and move the camera to drag a formation. Use
  B, then F and Enter, to pave; Z, X and N work.

### Ground preparation (10 min)

- [ ] **010** Select constructors and press B:
  - **Area:** drag an area; the preview shows tiles, cost and time.
  - **Road:** press B again, click a few points, then Enter.
  - **Outline:** press B again, click corners and close the shape; **Fill Area** appears.
  - Commit each shape and watch constructors lay glowing slabs.
  - Tanks drive visibly faster on the concrete.
  - Paving refuses structures, deposits and cliffs.

### Visuals and audio (10 min)

- [ ] **012** Watch a structure being built:
  - It rises in voxel rows, with a light-blue edge, sparks and cooling.
  - Stop the constructor (S): the glow fades and the progress holds.
- [ ] **012** Watch a factory produce:
  - The vehicle assembles front to back at the exit.
  - With assisting constructors it visibly builds faster.
  - Nothing fades or scales into existence.
- [ ] **008** Zoom close to units and structures: bevelled edges, track treads and panel
  detail appear near the camera; silhouettes are unchanged. At strategic zoom the models look
  as before.
- [ ] **007** Listen at close zoom: engines and tracks of moving vehicles, rotor and jet sounds,
  factory, refinery and power plant machinery, harvester digging, and welding at construction
  sites.
- [ ] **007** Fight a big battle: guns and explosions stay distinct, with no wall of identical
  sounds. Select large groups repeatedly: no irritating repetition.
- [ ] **007** Zoom out to strategic: machinery fades, the battle becomes distant and muffled,
  and the wind comes up.

### Save and compatibility (5 min)

- [ ] F5 during paving and assisted production, then F9: the blueprints, paved ground,
  assignments and Auto Assist settings are back.
- [ ] If you still have a 0.2.1 quick save, load it in 0.3.0.

### 013–015 (no testing; design discussion)

- [ ] Read the roadmap notes on underground infrastructure (013), anti-artillery defence (014)
  and escalating warfare (015), and decide which, if any, to take further.

### What to note for the next task

- Which observations feel right and which need tuning: the assist rate, paving speed and cost,
  Auto Assist reserve and range, formation spacing.
- Audio levels and character, and which sounds to replace first.
- Readability of the construction glow and the higher-detail models on your GPU.
- Performance on your machine at each zoom level.
