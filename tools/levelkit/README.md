# Level kit

Tools for building, editing and testing Haven levels. Godot ignores this folder (`.gdignore`),
so nothing here ends up in the game or in exports. Run commands from the `haven-project` folder.

Set this once per PowerShell window (path to your Godot console build):

```powershell
$G = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
```

## Make levels from text grids — `levels.py` + `gen.py`

Each level is a function in `levels.py` that draws on a grid. Add yours to the `LEVELS` dict at the
bottom, then generate:

```powershell
python tools/levelkit/levels.py Levels
```

Without a folder it only prints the ASCII maps and checks them (one `P`, one `F`, spikes attached to walls,
flag standing on something, no red magnet within 3 cells of the flag, arrows not inside blocks).
Add `--show` to print the maps while generating, and level names after the folder to build only those:
`python tools/levelkit/levels.py Levels RedRise Skyway`.
Then add the new scene to the `levels` list in `Code/GameManager.gd` (path + name shown on the level select).

Helpers on a grid: `ground(x0, x1, top)` solid ground down to the floor, `plat(x, y, w)` a 1-thick platform,
`wall(x, y0, y1)`, `spikes(x0, x1, y, '^')` (for `<`/`>`: `spikes(x, y0, y1, '<')`), `rect(...)`, `set(x, y, ch)`,
`label(x, y, text)` a sign, and `arrow(x, y, 'r')` a glowing guide arrow
(`r l u d ur ul dr dl`). Put arrows in route order: the bot uses them as waypoints, and players follow them.
Keep signs within ~6 rows of where the player stands, or the camera won't show them.

| Char | Meaning | Char | Meaning |
|---|---|---|---|
| `#` | wall | `x` | glass (breakable) |
| `s` | heal / slow block | `B` / `R` | blue / red magnet |
| `8 2 4 6` | cannon firing up / down / left / right | `^ v < >` | spikes pointing that way |
| `P` | player start | `F` | flag |

Note: regenerating overwrites the generated files (OpenFields, Ricochet, Canyon, SpikeAlley, ThornGarden,
Shatter, Glasshouse, BlueDrift, RedRise, MagnetLift, MagnetMaze, Cannonade, Skyway, Finale). Edit those in
`levels.py`, not in the Godot editor, or your editor changes will be lost on the next run.

## Level select and progress

`level_select.tscn` shows every level in `GameManager.levels`. Beating a level unlocks the next; progress is
saved to `user://progress.cfg`. Esc in a level returns to the level select. To open every level while
testing, set `unlock_all = true` in `Code/GameManager.gd`;
`GameManager.reset_progress()` clears the save.

## See a level as text — `render.py`

```powershell
python tools/levelkit/render.py Levels/Level3.tscn
```

Works on any level, including hand-made ones with rotated tile layers. Column/row numbers are 32px cells.

## Edit an existing level by cell — `edit.py`

Python helper used to fix Level6 and Level5 without disturbing the rest of the scene:
`Scene(path)`, `.wall_rect(x0,y0,x1,y1)`, `.clear(x,y)`, `.set(layer,x,y,tile)`,
`.set_node_position(name,x,y)`, `.append(tscn_text)`, `.save()`; plus `spike_nodes(...)`.

## Test a level with the bot — `bot.gd`

Plays the level with the real `player.gd` physics, trying 48 launches from every spot it reaches,
until it touches a flag:

```powershell
& $G --headless --fixed-fps 60 --path . --script "$PWD/tools/levelkit/bot.gd" -- res://Levels/Shatter.tscn 2500
```

Prints `SOLVED launches=N ...` with the route, or `UNSOLVED ... closest_cell=...` (how close it got).
The last number caps the search; big levels (Tutorial, Level2) need 6000+ and can take a while.
The bot aims perfectly, so it shows whether a level *can* be beaten, not how hard it feels.

## Other helpers

- `check.gd` — loads every level in GameManager's list and prints tiles / spikes / player. Quick sanity check.
  `& $G --headless --path . --script "$PWD/tools/levelkit/check.gd"`
- `trace.gd` — replay one shot: `-- <scene> <x> <y> <vx> <vy> [frames] [cracks]`, prints position every 4 frames.
- `probe.gd` — print the real collision map: `-- <scene> <col0> <col1> <row0> <row1>`.
- `typed.gd` — list special tiles (magnets, glass, cannons) near the bottom-right of a level.

## Backups

`backups/` has the original Level5 and Level6 from before the fixes, renamed `.tscn.bak` so Godot
doesn't load them. To undo a fix, copy one back over the level file and drop the `.bak`.

## Progression, speedrun, achievements (added 2026-12-04)
- `Code/GameManager.gd` — `levels` is `[path, name, par seconds]`. The first 20 are the main game
  (every mechanic is introduced by level 10); entry 21, `Levels/Core.tscn`, is the secret level. It unlocks
  once every main level has a best time at or under its par. Best times, stats and achievements are saved
  in `user://progress.cfg`. `unlock_all = true` opens everything for testing.
- `Code/overlay.gd` (autoload `Overlay`) — Esc pause menu (Resume / Restart / Level Select / Main Menu),
  R = instant restart, level-name banner, speedrun timer (always on), achievement toasts.
- `achievements.tscn` — achievements screen; the list lives in `GameManager.ACHIEVEMENTS`.
- Level timer counts real time from entering a level, deaths included; R / Restart resets it.
- Par times: `python tools/levelkit/par_runs.py <logdir> 20` runs the bot 20 times per level with
  different seeds (`bot.gd ... <scene> <nodes> <seed>` jitters aim and search order), then
  `python tools/levelkit/set_pars.py <logdir>` takes each level's fastest run (flight time + 1.2s aim per
  launch), adds 5s and rounds to the nearest 5, and writes it into GameManager.
- Blue magnets now pull with `blue_magnet_force` (player.gd), weaker than the red push.
- Level text was removed everywhere except the Tutorial; originals are in `backups/*.pretext.bak`.
