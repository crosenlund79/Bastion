# Bastion — Known issues and morning playtest checklist (Overnight Build 001)

## Known issues and limitations

| Area | Issue |
| --- | --- |
| **Hardware** | Rendering, frame rate and visual quality were checked only with a software Vulkan renderer (Mesa lavapipe) in a headless container. The build has not run on a real Windows GPU yet; that is the first thing to check. |
| **Hand testing** | Controls and UI were exercised by an automated test that drives the real game scene with synthetic input, not by a person. Feel, readability and pacing are unverified. |
| **Balance** | Costs, ranges and AI timing are first-pass values. The AI's first wave comes after the 9-minute grace period at the earliest; depending on its economy it can come as late as ~20 minutes. No difficulty setting. |
| **Scale** | Simulation cost grows with unit count: about 800 units in one battle cost ~36 ms per 10 Hz tick (see [PERFORMANCE.md](PERFORMANCE.md)). Normal matches cost ~1.3 ms per tick. Only two armies are supported; **no eight-army claim**. |
| **Save/load** | One quick-save slot only (F5/F9). Saves from a later version may not load in an earlier one. Loading restores the match paused. Projectiles in flight are saved, but particle effects (smoke, fire, wreck and rubble props) start afresh. |
| **Destruction** | Wrecks, rubble, scorch marks and smoke show destruction, but terrain is not destructible; strip mines are ground decals over unchanged terrain. |
| **Audio** | Weapons, explosions, UI and wind only. No engine sounds, voice acknowledgements or music (paid generation services were not used). |
| **Options** | No options menu: no key rebinding, volume or graphics-quality settings. |
| **Logs** | On software renderers the game logs "Image format RGB8 not supported by hardware, converting to RGBA8" repeatedly. Harmless, but noisy. |
| **Platforms** | Windows x64 and Linux x86_64 builds only. |

## Morning playtest checklist

Recommended order, about 45–60 minutes. The full feel checklist is in
[tests/MANUAL_CHECKS.md](../tests/MANUAL_CHECKS.md).

### 1. Get the build (5 min)

- [ ] Download the `Bastion_windows_…` artifact from the latest **Actions → Build** run on
      branch `claude/cool-newton-syqcly`, extract it and run `Bastion.exe`.
- [ ] Note the frame rate and any visual problems on your GPU, at close and at strategic zoom.

### 2. First match with the objectives panel only (20–30 min)

Do not read the docs first: the point is to check that the game explains itself.

- [ ] Start a **New skirmish**. Follow the objectives panel (top right) and use F1 only when
      stuck. Note every place where you did not know what to do.
- [ ] Power → Refinery → Factory: is the heartland placement rule clear from the green/red
      ghost?
- [ ] Fortify with two guns at a ramp. Do walls and guns read clearly?
- [ ] Airfield → Survey aircraft → find a rare-earth deposit (F2 geology overlay helps).
- [ ] Secure it: run pylons out, build a Defence Node next to it, then a gun or AA there.
- [ ] Harvest rare earths, research Composite Armour, build a Heavy Tank.
- [ ] Hold off the first AI wave. Does a fortified perimeter feel strong enough? Too strong?

### 3. Controls sweep (10 min)

- [ ] Box, Shift, Ctrl/double-click selection; control groups (Ctrl+1, 1, double-tap 1).
- [ ] Formation move, attack-move (A), queued waypoints (Shift), patrol (P), guard (G),
      hold (H), stances (Z/X/B), rally points.
- [ ] Tactical pause (Space) with orders; speed (+/-).

### 4. Systems under stress (10 min)

- [ ] Destroy one of your own pylons (or let the AI do it): the outpost goes dark and silent,
      and a notification appears. Rebuild it.
- [ ] Watch the F4 personnel overlay after a gun is lost: crew losses, reserve refill.
- [ ] Watch a deposit over time: its piles shrink but it never runs dry.

### 5. Save, load, restart (5 min)

- [ ] F5 mid-match, play on a little, then F9: the match returns to the saved moment, paused.
- [ ] Quit to title: "Continue saved game" appears and works.
- [ ] Esc → Restart skirmish starts a fresh match.

### What to note for the next task

- Confusing steps or missing explanations.
- Balance: is anything too cheap, too strong or useless? Is the AI too passive or too fast?
- Visual readability at each zoom level.
- Performance on your machine.
- Anything that felt broken.
