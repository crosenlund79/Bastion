# BASTION — Operation 002: Industrial Foundations (0.3.0)

A singleplayer, defence-focused **voxel real-time strategy** game set on near-future Earth.
Build a centralised industrial base on a desert plateau, run power lines out to remote
defences, survey for rare earths, and hold a perimeter against an AI that plays by your rules.

![Intermediate zoom](docs/screenshots/intermediate.png)

| Close | Strategic |
| --- | --- |
| ![Close zoom](docs/screenshots/close.png) | ![Strategic zoom](docs/screenshots/strategic.png) |

More screenshots, including the overlays, the objectives panel and the field manual, are in
[docs/screenshots/](docs/screenshots/).

Operation 002 adds shared deposits and persistent harvester assignments, constructors that
speed up factories and assist on their own, paving, drag formations, rare-earth guidance,
progressive voxel construction, more detailed close-up models and a fuller soundscape. See
[docs/screenshots/op002/](docs/screenshots/op002/) and the numbered
[implementation report](docs/IMPLEMENTATION_REPORT.md#operation-002-industrial-foundations-030).

| Paving | Progressive construction |
| --- | --- |
| ![Paving](docs/screenshots/op002/paving.png) | ![Construction](docs/screenshots/op002/construction_progressive.png) |

## Play

- **From source:** open the folder in **Godot 4.7** (developed with 4.7.2-stable) and press F5,
  or run `godot --path .`.
- **Exported build:**
  1. Download the `Bastion_windows_…` or `Bastion_linux_…` artifact from the repository's
     **Actions → Build** run for a branch.
  2. Extract it and run `Bastion.exe` or `Bastion.x86_64`. No Godot installation is needed.
- **Options:** `--seed=N`, `--quick` (skip the menu), `--continue` (load the quick save),
  `--reveal` (no fog), `--ai-vs-ai`
  (observe).

The objectives panel (top right) guides a first match through the whole loop, and **F1**
opens the in-game field manual. Full controls are in [docs/CONTROLS.md](docs/CONTROLS.md). In short:

- **Select:** left click or drag.
- **Order:** right click.
- **Command modes:** A (attack-move), P (patrol), G (guard).
- **Formations:** right drag sets the front line and facing; N cycles the shape.
- **Selection and stance:** Z selects every unit of the selected type; X cycles the stance.
- **Constructors:** right click a factory to assist it; B paves.
- **Camera:** wheel zooms all the way out to the strategic view; arrows or screen edges pan.
- **Pause:** Space (tactical pause; orders still work).
- **Speed:** + and -.
- **Overlays:** F2 geology, F3 power, F4 personnel.
- **Save / load:** F5 quick save, F9 load (also in the Esc menu and on the title screen).
- **Keyboard-only test mode** (development utility, for streamed sessions without mouse
  capture): switch it on in the title screen or Esc menu. See
  [docs/CONTROLS.md](docs/CONTROLS.md#keyboard-only-test-mode).
- **Engineering:** T.

## Documentation

| Document | Content |
| --- | --- |
| [docs/DESIGN.md](docs/DESIGN.md) | What the slice implements: battlefield, economy, power, defence, engineering, units, personnel, AI, UX |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Future directions (documented only, not implemented) |
| [docs/FEATURE_CHECKLIST.md](docs/FEATURE_CHECKLIST.md) | Implemented versus outstanding, against the Overnight Build 001 and Operation 002 briefs |
| [docs/KNOWN_ISSUES_AND_PLAYTEST.md](docs/KNOWN_ISSUES_AND_PLAYTEST.md) | Known issues and the playtest checklist, numbered 001–015 |
| [docs/IMPLEMENTATION_REPORT.md](docs/IMPLEMENTATION_REPORT.md) | Architecture, decisions, deviations, limitations, test results |
| [docs/PERFORMANCE.md](docs/PERFORMANCE.md) | Benchmark method and results, and the comparison with 0.2.1 |
| [docs/AUDIO_MANIFEST.md](docs/AUDIO_MANIFEST.md) | Prioritised prompts for replacement sounds (none generated) |
| [docs/CONTROLS.md](docs/CONTROLS.md) | Full controls |
| [docs/PROJECT_BRIEF.md](docs/PROJECT_BRIEF.md) | Confirmed decisions and the approved objective |
| [docs/BACKLOG.md](docs/BACKLOG.md) | Deferred observations (not tasks) |
| [tests/README.md](tests/README.md), [tests/MANUAL_CHECKS.md](tests/MANUAL_CHECKS.md) | Test commands and the manual checklist |
| [assets/README.md](assets/README.md) | Replaceable graphics/audio (`custom/` overrides) |

## Development

These project rules still apply: `CLAUDE.md` and
[docs/GODOT_CLAUDE_GUIDELINES.md](docs/GODOT_CLAUDE_GUIDELINES.md) (approval, scope, branches,
tests).

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://tests/integration -gexit
```

```bash
godot --headless --path . -s tools/benchmark.gd
```

Development tools in `tools/`:

- `game_shot.gd`: screenshots of the real game scene.
- `ai_match.gd`: headless AI-vs-AI matches.
- `model_sheet.gd`: a voxel model sheet (`--detail=1` for the refined models).
- `model_stats.gd`: triangle counts and build times of the voxel models.
- `render_icons.gd`: regenerates the template icons.
- `gen_audio.py`: regenerates the procedural template sounds.

`export_presets.cfg` holds the **Windows** and **Linux** presets.
`.github/workflows/build.yml` runs the tests and exports both on pushes to `claude/**` and
`main`.

## Replace art and sound

Put PNG or OGG/WAV files in `custom/graphics/…` or `custom/audio/…`. In the project they go in
`custom/`; for an exported build, put them in a `custom/` folder next to the executable. Mirror
the paths under `assets/` and drop the `template_` prefix, then restart the game. For example,
`custom/graphics/icons/heavy_tank.png` or `custom/audio/sfx/cannon.ogg`. See
[assets/README.md](assets/README.md).
