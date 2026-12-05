extends Node
## Level order, progress, best times, achievements and the secret level.
## Saved to user://progress.cfg. The Overlay autoload draws the pause menu, timer and toasts.

signal achievement_unlocked(title: String, desc: String)
signal level_cleared(time: float, best: float, par: float)

const LEVEL_SELECT := "res://level_select.tscn"
const MAIN_MENU := "res://main_menu.tscn"
const SAVE_PATH := "user://progress.cfg"

# Ordered by difficulty. Every mechanic is introduced by level 10:
# launch/refill 1, spikes + healing 3, glass 5, blue magnets 7, red magnets 8, cannons 9.
# Levels 11-20 mix them. [scene path, name, par seconds]
var levels: Array = [
	["res://Levels/Tutorial.tscn", "Tutorial", 35],
	["res://Levels/OpenFields.tscn", "Burrow", 20],
	["res://Levels/Level1.tscn", "Cracks", 15],
	["res://Levels/SpikeAlley.tscn", "Spike Alley", 20],
	["res://Levels/Shatter.tscn", "Shatter", 20],
	["res://Levels/Level2.tscn", "Speed Demon", 39],
	["res://Levels/Level3.tscn", "Blue Magnets", 20],
	["res://Levels/RedRise.tscn", "Red Rise", 20],
	["res://Levels/Cannonade.tscn", "Cannonade", 15],
	["res://Levels/Level5.tscn", "Red Magnets", 30],
	["res://Levels/Ricochet.tscn", "Ricochet", 25],
	["res://Levels/Canyon.tscn", "Undertow", 20],
	["res://Levels/ThornGarden.tscn", "Thorn Tunnels", 20],
	["res://Levels/Glasshouse.tscn", "Glass Maze", 10],
	["res://Levels/BlueDrift.tscn", "Blue Drift", 20],
	["res://Level6.tscn", "Cannon Loop", 15],
	["res://Levels/MagnetLift.tscn", "Magnet Lift", 20],
	["res://Levels/MagnetMaze.tscn", "Magnet Maze", 30],
	["res://Levels/Skyway.tscn", "Relay", 15],
	["res://Levels/Finale.tscn", "Finale", 25],
	# Secret: unlocked by beating every par time above.
	["res://Levels/Core.tscn", "The Core", 40],
]
const MAIN_COUNT := 20

const ACHIEVEMENTS := [
	["first", "First Bounce", "Clear the Tutorial"],
	["half", "Halfway Haven", "Clear 10 levels"],
	["all", "Cleared Out", "Clear all 20 levels"],
	["par", "Under Par", "Beat a par time"],
	["allpar", "Par Excellence", "Beat every par time"],
	["secret", "Something Below", "Unlock the secret level"],
	["core", "Haven", "Clear The Core"],
	["glass", "Glass Cannon", "Break 100 glass blocks"],
	["cannon", "Human Cannonball", "Fire out of 50 cannons"],
	["heal", "Patched Up", "Heal 25 cracks"],
	["close", "Close Call", "Clear a level with 3 cracks"],
	["flawless", "Untouchable", "Clear level 10+ with no cracks"],
	["deaths", "Persistence", "Shatter 50 times"],
]

## Set true while testing to open every level on the level select screen.
var unlock_all := false

var floors: Array[String] = []
var current_floor: int = 0
var unlocked: int = 1            # how many main levels are playable, counted from the first
var completed: Dictionary = {}   # level index -> true
var best: Dictionary = {}        # scene path -> best seconds
var stats: Dictionary = {}       # counter name -> int
var earned: Dictionary = {}      # achievement id -> true


var volume := 0.8                # master volume, 0..1
var music_volume := 0.7
var sfx_volume := 0.9
var return_scene := MAIN_MENU     # where Back goes from the achievements screen
var fullscreen := true
## On-screen mobile buttons (Slow, back, pause, restart). Switched on the main menu.
## The first launch on a phone or tablet starts with them on.
var mobile_controls := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

var level_time := 0.0            # real seconds in the current level, deaths included
var timing := false
var attempt_hurt := false
var _last_us := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for l in levels:
		floors.append(l[0])
	_load()
	_apply_options()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if timing and in_level() and not get_tree().paused:
		level_time += (now - _last_us) / 1000000.0
	_last_us = now

# ---------------------------------------------------------------- queries
func level_name(i: int) -> String:
	return levels[i][1]

func par(i: int) -> float:
	return float(levels[i][2])

func best_time(i: int) -> float:
	return float(best.get(floors[i], -1.0))

func beat_par(i: int) -> bool:
	var b := best_time(i)
	return b >= 0.0 and b <= par(i)

func secret_unlocked() -> bool:
	if unlock_all:
		return true
	for i in MAIN_COUNT:
		if not beat_par(i):
			return false
	return true

func is_unlocked(i: int) -> bool:
	if i >= MAIN_COUNT:
		return secret_unlocked()
	return unlock_all or i < unlocked

## True only during real play in a level scene (the test bot and menus don't count).
func in_level() -> bool:
	var s := get_tree().current_scene
	return s != null and floors.has(s.scene_file_path)

# ---------------------------------------------------------------- flow
func start_level(i: int) -> void:
	current_floor = i
	Engine.time_scale = 1.0
	get_tree().paused = false
	timing = false
	attempt_hurt = false
	_change(floors[i], func():
		level_time = 0.0
		timing = true)

func restart_level() -> void:
	start_level(current_floor)

func level_finished(cracks: int) -> void:
	if not in_level() or not timing:
		return
	timing = false
	var idx: int = floors.find(get_tree().current_scene.scene_file_path)
	if idx == -1:
		return
	current_floor = idx
	var t := level_time
	var path := floors[idx]
	if not best.has(path) or t < float(best[path]):
		best[path] = t
	completed[idx] = true
	if idx < MAIN_COUNT:
		unlocked = max(unlocked, min(idx + 2, MAIN_COUNT))
	if idx == 0: _earn("first")
	if _main_cleared() >= 10: _earn("half")
	if _main_cleared() >= MAIN_COUNT: _earn("all")
	if t <= par(idx): _earn("par")
	if cracks >= 3: _earn("close")
	if idx >= 9 and not attempt_hurt: _earn("flawless")
	if idx >= MAIN_COUNT: _earn("core")
	if secret_unlocked() and not unlock_all:
		_earn("allpar")
		_earn("secret")
	_save()
	level_cleared.emit(t, float(best[path]), par(idx))

func next_floor() -> void:
	var idx: int = floors.find(get_tree().current_scene.scene_file_path)
	if idx != -1:
		current_floor = idx
	if timing:
		level_finished(0)
	if current_floor + 1 >= MAIN_COUNT:
		open_level_select()      # after the last main level, and after the secret one
	else:
		start_level(current_floor + 1)

func restart_game() -> void:
	start_level(0)

func open_level_select() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	timing = false
	_change(LEVEL_SELECT)

func open_main_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	timing = false
	_change(MAIN_MENU)

## Any menu-to-menu change (fades through the Overlay).
func go_to(path: String) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if path == "res://achievements.tscn":
		var cur := get_tree().current_scene
		return_scene = cur.scene_file_path if cur and cur.scene_file_path != path else MAIN_MENU
	_change(path)

func _change(path: String, after: Callable = Callable()) -> void:
	var ov := get_node_or_null("/root/Overlay")
	var swap := func():
		get_tree().change_scene_to_file(path)
		if after.is_valid():
			after.call()
	if ov:
		ov.fade_through(swap)
	else:
		swap.call()

# ---------------------------------------------------------------- stats & achievements
func stat(name: String, amount: int = 1) -> void:
	if not in_level():
		return
	if name == "hurt":
		attempt_hurt = true
		return
	if name == "death":
		attempt_hurt = false
	stats[name] = int(stats.get(name, 0)) + amount
	var goals := {"glass": ["glass", 100], "cannon": ["cannon", 50], "heal": ["heal", 25], "death": ["deaths", 50]}
	if goals.has(name) and int(stats[name]) >= goals[name][1]:
		_earn(goals[name][0])

func _earn(id: String) -> void:
	if earned.has(id):
		return
	earned[id] = true
	_save()
	for a in ACHIEVEMENTS:
		if a[0] == id:
			achievement_unlocked.emit(a[1], a[2])

func _main_cleared() -> int:
	var n := 0
	for i in completed:
		if int(i) < MAIN_COUNT:
			n += 1
	return n

func reset_progress() -> void:
	unlocked = 1
	completed.clear()
	best.clear()
	stats.clear()
	earned.clear()
	_save()

static func fmt_time(t: float) -> String:
	if t < 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

# ---------------------------------------------------------------- options
func set_volume(v: float) -> void:
	volume = clamp(v, 0.0, 1.0)
	_apply_options()
	_save()

func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_options()
	_save()

func set_mobile_controls(on: bool) -> void:
	mobile_controls = on
	_save()

func set_music_volume(v: float) -> void:
	music_volume = clamp(v, 0.0, 1.0)
	_apply_options()
	_save()

func set_sfx_volume(v: float) -> void:
	sfx_volume = clamp(v, 0.0, 1.0)
	_apply_options()
	_save()

func _apply_options() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.apply_volumes()
	else:
		AudioServer.set_bus_volume_db(0, linear_to_db(max(volume, 0.0001)))
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

# ---------------------------------------------------------------- save
func _save() -> void:
	var cfg := ConfigFile.new()
	var paths := []
	for i in completed:
		paths.append(floors[int(i)])
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "completed_paths", paths)
	cfg.set_value("progress", "best", best)
	cfg.set_value("progress", "stats", stats)
	cfg.set_value("progress", "earned", earned.keys())
	cfg.set_value("options", "volume", volume)
	cfg.set_value("options", "music", music_volume)
	cfg.set_value("options", "sfx", sfx_volume)
	cfg.set_value("options", "fullscreen", fullscreen)
	cfg.set_value("options", "mobile", mobile_controls)
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	unlocked = clamp(int(cfg.get_value("progress", "unlocked", 1)), 1, MAIN_COUNT)
	for p in cfg.get_value("progress", "completed_paths", []):
		var i := floors.find(str(p))
		if i != -1:
			completed[i] = true
	best = cfg.get_value("progress", "best", {})
	stats = cfg.get_value("progress", "stats", {})
	volume = float(cfg.get_value("options", "volume", 0.8))
	music_volume = float(cfg.get_value("options", "music", 0.7))
	sfx_volume = float(cfg.get_value("options", "sfx", 0.9))
	fullscreen = bool(cfg.get_value("options", "fullscreen", true))
	mobile_controls = bool(cfg.get_value("options", "mobile", mobile_controls))
	for id in cfg.get_value("progress", "earned", []):
		earned[str(id)] = true
