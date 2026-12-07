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
| Z / X / B | Stance: aggressive / defensive / hold fire |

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
