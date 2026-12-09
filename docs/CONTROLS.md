# Bastion — Controls (Overnight Build 001)

Press **F1** in game for the same reference (the field manual), and follow the objectives panel
(top right) for a guided first match.

## Camera

| Input | Action |
| --- | --- |
| Arrow keys / mouse at a screen edge | Pan |
| Middle mouse drag | Pan (grab the ground) |
| Mouse wheel | Zoom (towards the cursor). Zoom runs continuously from one vehicle to the whole map (strategic view); the camera tilts towards top-down as it rises and strategic icons replace models |
| Q / E, or Alt + middle drag | Rotate |
| Home | Back to Industrial Command |
| C | Centre on the selection |
| Click / drag on the minimap | Move the camera; right click on the minimap gives a move order |

## Selection

| Input | Action |
| --- | --- |
| Left click | Select a unit or structure |
| Shift + click | Add to / remove from the selection |
| Left drag | Box select (own units) |
| Shift + drag | Add the box to the selection |
| Ctrl + click, or double click | Select every unit of that type on screen |
| Ctrl + 0-9 | Assign a control group |
| 0-9 | Recall a control group (double tap: centre camera on it) |
| Shift + 0-9 | Add a control group to the selection |

## Orders

Right click is contextual:

| Target | Order |
| --- | --- |
| Ground | Move. A group forms a block facing the direction of travel (armour in front, artillery and AA behind) and travels at the speed of its slowest member |
| Enemy | Attack |
| Own unfinished structure (constructors) | Resume construction |
| Own damaged structure (constructors) | Repair |
| Own unit | Guard it |
| Known mineral deposit (harvesters) | Harvest there |
| Ground, with a production structure selected | Set rally point |

Hold **Shift** with any order to queue it after the current orders (waypoints).

| Key | Command (with units selected) |
| --- | --- |
| A then click | Attack-move (engage anything on the way) |
| P then click | Patrol between the current position and the point |
| G then click | Guard a unit or structure |
| R then click | Repair (constructors) |
| V then click | Survey an area (survey aircraft) |
| S | Stop |
| H | Hold position |
| Z | Select every unit of the selected type(s) across the battlefield (Shift+Z adds) |
| X | Cycle stance: aggressive → defensive → hold fire (all selected units; hold position H stays separate) |

The command card (bottom right) shows the same orders as buttons, plus construction
(constructors) and production queues (factories). Right click a queued item to cancel it.

## Construction

Select a constructor, pick a structure from the command card, then click to place it.
The ghost is green where placement is legal and red otherwise; the reason is shown under the
cursor (for example "Industry must be inside the heartland", "Unexplored ground", "Ground not level"). Walls and pylons can be
dragged as a line. Shift keeps the placement mode for several structures.

## Game

| Key | Action |
| --- | --- |
| Space | Tactical pause (orders can still be given while paused) |
| + / - | Game speed 0.5×, 1×, 1.5×, 2×, 3× |
| F1 | Help / field manual (pauses the game while open) |
| F2 | Geology overlay on/off (known deposits, richness) |
| F3 | Power overlay on/off (grid, links, unpowered structures) |
| F4 | Personnel overlay on/off (crew and experience labels) |
| F5 | Quick save (one slot) |
| F9 | Load the quick save |
| T | Engineering (research) panel |
| Esc | Cancel the current mode, else close the help, else open/close the pause menu (Resume, Save, Load, Help, Restart, Quit to title) |

## Command line

`--seed=N` (map/match seed), `--quick` (skip the title menu), `--reveal` (no fog),
`--ai-vs-ai` (observe two AI commanders), `--continue` (load the quick save directly).

## Keyboard-only test mode

A **development and playtesting utility** for sessions where the mouse cannot be captured (for
example a cloud PC streamed in a browser). It is not an alternative control scheme for players.

- **Turn it on:**
  - on the title screen with **"Keyboard-only test mode"**;
  - in game, in the Esc menu.
  The setting and the sensitivity are saved in `user://settings.cfg` and apply from then on.
- **How it works:**
  - The battlefield ignores the mouse: no edge pan, no clicks, no wheel.
  - The **aim point** is the fixed centre of the screen, marked by a small amber circle. You
    aim by moving the camera; there is no cursor to move.
  - **F** and **Q** act at the aim point exactly like a left and right click.
- **Standard controls are unchanged** while the mode is off.

### Camera and aiming

| Key | Action |
| --- | --- |
| Arrow keys (hold) | Move the aim point / pan, smoothly and continuously |
| Ctrl + Left / Right | Rotate the camera |
| E | Rotate (as in the standard profile) |
| Ctrl + Up / Down, Page Up / Page Down | Zoom in / out |
| [ / ] | Keyboard look sensitivity down / up (also a slider in the title screen and Esc menu; 0.25–3.0) |
| Home, C, double-tapped 0–9 | Jump to base, selection or group (unchanged) |

### Primary and secondary actions (at the aim point)

| Key | Action |
| --- | --- |
| F | Select what is under the aim point (left click) |
| Shift + F | Add to / remove from the selection |
| Ctrl + F, or double-tap F | Select every unit of that type on screen |
| Hold F, move the camera, release | Box select from where F went down to the aim point |
| Q | Contextual order: move / attack / repair / harvest / guard / rally (right click) |
| Shift + Q | Queue the order |
| A, P, G, R, V then F | Attack-move, patrol, guard, repair, survey at the aim point (Q cancels) |
| Construction: pick a structure on the card, aim, F | Place it (Shift + F keeps placing; hold F and move for wall / pylon lines; Q or Esc cancels) |

### Interface

| Key | Action |
| --- | --- |
| Tab / Shift + Tab | Enter the interface (command card, or the open panel or menu) and move between its controls |
| Arrow keys (while a control has focus) | Move between controls; adjust sliders; scroll the help text |
| Enter (or F) | Activate the focused control |
| Q (on a focused production button) | Remove one queued unit (right click) |
| Esc | Leave the interface or close the engineering panel; else cancel the order mode; else open / close the menu |
| Space | Tactical pause, also while a button has focus |

- **Focused controls** have a cyan frame.
- **What the focused button does** (its tooltip) is shown above the command card.
- **Menus and panels** (Esc menu, help, engineering, end screen) open with their first control
  focused. The title screen opens focused too.

### Key conflicts and how they were resolved

| Key | Standard profile | Keyboard-only test mode |
| --- | --- | --- |
| Q | Rotate camera | Secondary action (right click). Rotation: Ctrl + Left / Right (E still rotates) |
| Arrow keys | Pan | Pan the aim point; navigate the interface while a control has focus |
| W A S D | A attack-move, S stop (W and D unbound); Bastion has no WASD movement | Unchanged |
| Mouse wheel, middle drag, edge pan | Zoom, pan, rotate | Ignored; Page Up / Down or Ctrl + arrows instead |
| Tab, F, [ ] | Unbound | As above |

All other keys work as in the standard profile.

The minimap and notifications are view-only in this mode; use Home, C and control groups to
jump the camera.
