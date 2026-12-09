# Deferred observations — not approved tasks

Record only observations found during approved work. An item here is **not** permission to implement or add to the current objective.

| Date | Observation | Context |
| --- | --- | --- |
| 2026-12-07 | Simulation cost limits unit counts: about 800 units in one battle cost ~30+ ms per 10 Hz tick in GDScript (unit control, target acquisition and fog stamping dominate; see `docs/PERFORMANCE.md`). Larger battles or 4+ armies would need a decision on a faster approach (e.g. a GDExtension/C# core, coarser fog updates, or spatial-hash acquisition). | Vertical Slice 001 benchmark |
| 2026-12-07 | The map generator and AI support exactly two armies; eight-army play (a roadmap item) needs multi-start maps, alliances/victory rules and AI target selection between several enemies. | Vertical Slice 001 benchmark / roadmap |
| 2026-12-07 | AI first-attack timing depends on its economy: in the unit-test world (seed 3, passive opponent) the first wave formed at ~20 minutes; in AI-vs-AI matches waves start soon after the 9-minute grace period. Difficulty settings and tuning were not part of the slice. | `tests/unit/test_ai.gd` |
| 2026-12-07 | Audio covers weapons, explosions, UI and wind ambience. Engine/movement sounds, unit voice acknowledgements and music are not included (paid generation services were not used). | Vertical Slice 001 audio |
| 2026-12-07 | Rendering was verified only with a software Vulkan rasteriser (Mesa lavapipe) in a headless container; frame rate and visual quality on real GPUs (Windows/Linux) are not yet measured. | Vertical Slice 001 screenshots |
| 2026-12-07 | No save/load, options menu (key rebinding, graphics quality, volume) or difficulty selection. | Vertical Slice 001 UX |
| 2026-12-07 | `.github/workflows/build.yml` builds on every push to `claude/**` and `main`; the user may want it narrowed (e.g. manual runs only) once development pace increases. | Vertical Slice 001 build |
| 2026-12-07 | The exported build logs "Image format RGB8 not supported by hardware, converting to RGBA8" repeatedly (fog-of-war/overlay textures, software Vulkan renderer); using RGBA8 images would avoid a per-update conversion on such drivers. | Exported Linux build check |
| 2026-12-07 | Overnight Build 001 added one quick-save slot; the options menu and difficulty selection from the entry above remain open. Named save slots, autosave and save-version migration would be needed for long multi-session skirmishes (roadmap). | Overnight Build 001 save/load |
| 2026-12-07 | Wreck and rubble props and particle effects are view-only and are not saved; after a load, recent battle debris is gone. | Overnight Build 001 save/load |
| 2026-12-08 | GitHub Actions artifact storage quota is full (14 build artifacts, ~463 MB, 30-day retention), so the 0.2.1 export jobs could not upload. Options: delete superseded artifacts, shorten retention, or build only on demand (see the 2026-12-07 workflow entry). Usage is recalculated every 6–12 hours. | Keyboard-only test mode build |
| 2026-12-09 | Starting an automatic or manual build order runs up to four reachability searches (`UnitControl.approach_point`), each a full path search when the site is cut off. Auto Assist now skips unreachable targets for 60 s, but a 15-minute AI match still spends about 1 ms per tick on it late in the game. A cached connectivity (region) map in `Navigation` would make "reachable?" checks cheap. | Operation 002 performance comparison |
| 2026-12-09 | At close zoom the terrain dominates rendered primitives (about 4 million of 4.8 million in the voxel-detail scene); voxel unit and structure models are a small share. Terrain chunk LOD would help weaker GPUs more than further model work. | Operation 002 #008 measurements |
| 2026-12-09 | Tools that quit while sounds play (e.g. `tools/game_shot.gd`) log "resources still in use at exit" for active audio playbacks. Console only; no effect on the game. | Operation 002 #007 |
| 2026-12-09 | Audio was checked numerically only (loop seams, levels, spectra) in a container without sound output; a listening pass on real speakers is needed. | Operation 002 #007 |
| 2026-12-09 | The AI does not use paving, factory assistance or drag formations; it benefits from Auto Assist only through its constructors' default setting. | Operation 002 |
| 2026-12-09 | The near-LOD voxel models (#008) are built in the background during the first seconds of a match (about 3 s of work on 4 cores); until a type is ready, close views show the original model. | Operation 002 #008 |
