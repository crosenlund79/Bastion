# Bastion — Manual checks (Overnight Build 001)

Headless tests cannot judge the feel of presentation, controls and audio. Go through this list
on a real machine (editor F5, or an exported build) after changes to the view, UI, audio or
controls. Record the date, platform and result in the task report.

## Start and camera

- [ ] The title menu appears. "New skirmish" begins a match. Seed, Reveal and Observer (AI vs AI)
      work. "Continue saved game" appears only when a quick save exists.
- [ ] Panning works with the arrow keys, the screen edges and a middle drag. Q/E and Alt+middle
      drag rotate.
- [ ] The wheel zooms smoothly from one vehicle to the whole map. At strategic zoom the haze is
      light, icons replace models and the map stays readable.
- [ ] Home returns to the Industrial Command; C centres on the selection.

## Guidance, help and save/load

- [ ] The objectives panel (top right) shows the current step with a hint; "All" lists every
      step; "–" collapses it. Completing a step raises "Objective complete" with a sound.
- [ ] F1 opens the field manual and pauses; F1 or Esc closes it and resumes.
- [ ] Esc opens the pause menu; Esc again closes it.
- [ ] F5 saves (a notification confirms). F9, or "Load saved game" in the menu, restores the
      match paused: units, structures, resources, fog, control groups, camera and objectives
      are as saved.
- [ ] Known deposits look like terraced strip mines; their spoil piles shrink as they decline.

## Selection and orders

- [ ] Click, Shift-click, box, Shift-box, Ctrl-click and double-click select as described in
      `docs/CONTROLS.md`. Selection rings and health bars appear.
- [ ] Ctrl+1 assigns, 1 recalls, and a double tap of 1 centres.
- [ ] Right-click move. A group forms a block and arrives together.
- [ ] Right-click on an enemy attacks it. A + click attack-moves.
- [ ] Shift-queued waypoints show as lines and are followed in order.
- [ ] Patrol, guard and hold work; S stops.
- [ ] The Z/X/B stances change behaviour: hold fire does not shoot.
- [ ] Space pauses the game. Orders given while paused are carried out on resume. +/- changes
      the speed.
- [ ] A rally point set on a factory is used by new units.

## Construction, power and economy

- [ ] The placement ghost is green or red with a reason. Walls and pylons drag as lines.
- [ ] Constructors walk to the site and build it. An unfinished site can be resumed by
      right-clicking it.
- [ ] Harvesters work without orders. The ore counter rises when they unload.
- [ ] The power bar turns red when demand exceeds generation, and industry slows.
- [ ] The F3 power overlay shows the cables. Destroying a pylon darkens the defences downstream,
      which stop firing, and a notification appears.
- [ ] The F2 geology overlay shows the survey signal. A survey flight over a flank reveals a rare
      earth deposit, with a notification and a sound.

## Combat and presentation

- [ ] Muzzle flashes, tracers, ballistic artillery arcs, impacts, explosions, smoke and scorch
      marks look right and are not excessive at strategic zoom.
- [ ] Destroyed vehicles leave burning wrecks; structures leave rubble.
- [ ] Aircraft bank in turns, and gunship rotors spin.
- [ ] Unpowered structures look dark (their lights are off).
- [ ] Fog of war: unexplored ground is dark, explored ground is grey, and enemy structures stay
      remembered.

## Personnel and engineering

- [ ] The F4 personnel overlay shows crew and experience.
- [ ] The selection panel shows crew, average XP and efficiency.
- [ ] Losing a gun emplacement reduces personnel, and the reserve refills vacancies.
- [ ] The engineering panel (T) shows the programmes with their requirements. A queued
      programme progresses and completes with a notification.
- [ ] A rare-earth unit cannot be built without both the programme and the rare earths.

## Audio

- [ ] Weapon, explosion and UI sounds play, attenuated with distance. Wind ambience loops.
- [ ] Alerts ("under attack", "structure lost") do not spam.

## Asset overrides (exported build)

- [ ] Put a PNG at `custom/graphics/icons/light_tank.png` next to the executable, then restart:
      the command card shows it.
- [ ] Put an OGG or WAV at `custom/audio/sfx/cannon.ogg`, then restart: cannon fire uses it.
- [ ] An invalid file (e.g. a text file renamed to `.png`) logs a warning, and the game uses the
      built-in asset.

## End of match

- [ ] Destroying the enemy Industrial Command shows the victory screen with statistics. Losing
      your own shows defeat. Restart and Menu work.

## Keyboard-only test mode (no mouse)

Do these without touching the mouse, ideally in the streamed browser session the mode is for.

- [ ] On the title screen, Tab, Shift+Tab, the arrows and Enter reach every control. Switching
      the mode on and restarting the game keeps it on.
- [ ] In game, the amber aim marker sits at the screen centre. Held arrows move it smoothly.
      Ctrl+arrows and Page Up / Down rotate and zoom. [ and ] change the speed.
- [ ] A mouse resting at a screen edge does not pan; clicks and the wheel do nothing on the
      battlefield.
- [ ] F selects; hold F, move and release box-selects; Q moves units and sets rally points.
- [ ] Build a power plant, a wall line (hold F and move) and a factory, queue a unit, remove
      one with Q on the focused button, and research a programme. Use only Tab, the arrows,
      Enter, F and Q.
- [ ] Esc leaves the interface, closes the engineering panel and opens / closes the menu. The
      help text scrolls with the arrows.
- [ ] Turning the mode off in the Esc menu restores the standard mouse controls.
