# Testing baseline (Godot 4)

Testing starts with the **first implemented module**, not with speculative starter-pack scaffolding.

- Pick **GUT or GdUnit4**, compatible with the pinned Godot 4.x minor version, once in `docs/PROJECT_BRIEF.md`.
- A **module** is an implemented component with one responsibility (usually `src/<module>/`). Give its essential logic headless automated tests where feasible.
- An **important interaction** is a contract between two or more modules that affects gameplay/state. Add automated integration tests for those contracts, updating them when either side changes.
- Visual, animation, audio and control **feel** also require a short, relevant **manual checklist**, since headless tests cannot establish quality of presentation.
- Document exact commands to run logic tests headlessly, and keep tests practical. Do not claim tests passed if Godot, the runner or dependencies are unavailable; state **not run and why**.
- Asset resolver tests must cover override precedence, missing/invalid fallback, supported formats and override-root selection, using an injected temporary folder (see `assets/README.md`). Exported-game verification follows guideline 4; if no export was approved, report it as pending.

## Bastion — commands and layout

Framework: **GUT 9.7.1** (`addons/gut`), Godot **4.7.2**.

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://tests/integration -gexit
```

Run one file with `-gconfig= -gdir=res://tests/<unit|integration> -gselect=<file name>`.

- `tests/unit/`: one script per module (map, navigation, deposits, power, personnel, research,
  production, harvesting, combat, commands, intelligence, AI, definitions, asset resolver, save/load,
  objectives, keyboard-only test mode settings).
- `tests/integration/`: cross-module contracts and gameplay scenarios:
  - the full progression loop (survey → … → manufacture);
  - defensive engagements (a fortified perimeter against a superior attacker, with an
    undefended control case);
  - power interruption;
  - personnel losses and recovery;
  - a 15-minute AI-vs-AI match;
  - the player interface driving the real game scene headless (including save/load, help and
    the pause menu);
  - the keyboard-only test mode driving the same scene with keys only.
- `tests/support/`: shared fixtures (`SimFixture`) and small audio files for resolver tests.
- `tests/MANUAL_CHECKS.md`: the manual checklist for presentation, controls and audio.
- Performance: `godot --headless --path . -s tools/benchmark.gd` (see `docs/PERFORMANCE.md`).
