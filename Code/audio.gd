extends Node
## Autoload "Audio": Music + SFX buses, named sound effects, menu/level music with crossfade,
## and click/hover sounds for every button in the game (hooked automatically).
## Sounds live in res://Audio/sfx/<name>.(wav|ogg); music in res://Audio/music/<name>.(ogg|wav).
## A missing file is simply silent, so names can be added before the sound exists.

const SFX_NAMES := ["launch", "bounce", "hurt", "glass", "heal", "cannon", "magnet", "death",
	"goal", "click", "hover", "achievement", "pause"]
const MUSIC_MENU := "menu"     # main theme for every menu
const MUSIC_LEVEL := "level"   # one theme for every main level
const MUSIC_CORE := "core"     # The Core gets its own theme

var sfx: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_name := ""
var _music_cur: AudioStreamPlayer = null   # the player carrying the current theme
var _last_play_ms: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for n in SFX_NAMES:
		var s := _load_stream("res://Audio/sfx/" + n)
		if s:
			sfx[n] = s
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music_a = _make_music_player()
	_music_b = _make_music_player()
	get_tree().node_added.connect(_on_node_added)
	apply_volumes()

func _make_music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -80.0
	add_child(p)
	# Safety net: if a track ever reaches its end, start it again (fading-out players are stopped, not finished).
	p.finished.connect(func(): if p == _music_cur and p.stream: p.play(0.0))
	return p

func _load_stream(base: String) -> AudioStream:
	for ext in [".ogg", ".wav", ".mp3"]:
		if ResourceLoader.exists(base + ext):
			return load(base + ext)
	return null

# ---------------------------------------------------------------- volume
func apply_volumes() -> void:
	_set_bus("Master", GameManager.volume)
	_set_bus("Music", GameManager.music_volume)
	_set_bus("SFX", GameManager.sfx_volume)

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(max(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)

# ---------------------------------------------------------------- sfx
## Play a named effect. pitch_jitter adds variety; min_gap_ms stops machine-gun repeats.
func play(name: String, pitch: float = 1.0, volume_db: float = 0.0, pitch_jitter: float = 0.06, min_gap_ms: int = 40) -> void:
	if not sfx.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play_ms.get(name, -1000)) < min_gap_ms:
		return
	_last_play_ms[name] = now
	for p in _players:
		if not p.playing:
			p.stream = sfx[name]
			p.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
			p.volume_db = volume_db
			p.play()
			return

# ---------------------------------------------------------------- music
func play_music(name: String) -> void:
	if name == _music_name:
		return
	_music_name = name
	var stream := _load_stream("res://Audio/music/" + name) if name != "" else null
	var old := _music_a if _music_a.playing else _music_b
	var new := _music_b if old == _music_a else _music_a
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, 0.8)
		tw.tween_callback(old.stop)
	if stream:
		if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
			stream.loop = true
		new.stream = stream
		new.volume_db = -40.0
		_music_cur = new
		new.play()
		create_tween().tween_property(new, "volume_db", -6.0, 1.0)
	else:
		_music_cur = null

## Menu theme in menus, level theme in levels (keeps playing across level changes and restarts),
## and the Core theme in The Core.
func music_for_scene() -> void:
	if not GameManager.in_level():
		play_music(MUSIC_MENU)
	elif GameManager.current_floor >= GameManager.MAIN_COUNT:
		play_music(MUSIC_CORE)
	else:
		play_music(MUSIC_LEVEL)

# ---------------------------------------------------------------- automatic hooks
func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.pressed.connect(func(): play("click", 1.0, -4.0, 0.03))
		n.mouse_entered.connect(func(): if not n.disabled: play("hover", 1.0, -12.0, 0.05, 60))
	elif n is AudioStreamPlayer2D or (n is AudioStreamPlayer and n.get_parent() != self):
		if n.bus == &"Master":
			n.bus = "SFX"
