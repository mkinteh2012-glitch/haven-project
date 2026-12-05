extends CanvasLayer
## Autoload drawn over every scene: pause menu (Esc), quick restart (R), level-name banner,
## speedrun timer (always on), achievement toasts, fade transitions, the shared animated backdrop,
## and touch buttons (Slow / Pause / Restart) on touchscreens.

const FONT := preload("res://Art/PixelifySans-VariableFont_wght.ttf")
const COL_BTN := Color(0.0, 0.70, 0.94)
const COL_EDGE := Color(0.05, 0.25, 0.40)
const COL_GOLD := Color(1.0, 0.85, 0.3)

var pause_root: Control
var pause_first: Button
var banner: Label
var timer_label: Label
var split_label: Label
var toast_box: VBoxContainer
var _scene_id := 0
var fade: ColorRect
var backdrop: CanvasLayer
var touch_root: Control
var touch_slow: Control
var touch_slow2: Control
var touch_pause: Control
var touch_restart: Control
var touch_back: Control
var _slow_finger := -1
## Force the touch buttons on (for testing on desktop).
var force_touch_ui := false

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_backdrop()
	_build_hud()
	_build_touch()
	_build_pause()
	_build_fade()
	GameManager.achievement_unlocked.connect(_toast)
	GameManager.level_cleared.connect(_on_cleared)

# ---------------------------------------------------------------- building
func _label(size: int, outline := 8) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", COL_EDGE)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _box(col: Color, edge: Color = COL_EDGE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = edge
	s.set_border_width_all(4)
	s.set_corner_radius_all(10)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 54)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 24)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_stylebox_override("normal", _box(COL_BTN))
	b.add_theme_stylebox_override("hover", _box(COL_BTN.lightened(0.25)))
	b.add_theme_stylebox_override("focus", _box(COL_BTN.lightened(0.15), Color.WHITE))
	b.add_theme_stylebox_override("pressed", _box(COL_BTN.darkened(0.2)))
	b.pressed.connect(cb)
	return b

func _build_hud() -> void:
	banner = _label(40, 10)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.position = Vector2(-300, 40)
	banner.size = Vector2(600, 60)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0
	add_child(banner)

	timer_label = _label(26)
	timer_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	timer_label.position = Vector2(-330, 12)
	timer_label.size = Vector2(316, 80)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(timer_label)

	split_label = _label(34, 10)
	split_label.set_anchors_preset(Control.PRESET_CENTER)
	split_label.position = Vector2(-300, -120)
	split_label.size = Vector2(600, 60)
	split_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	split_label.modulate.a = 0.0
	add_child(split_label)

	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)   # under the timer, clear of the touch buttons
	toast_box.position = Vector2(-380, 96)
	toast_box.size = Vector2(360, 240)
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)

func _build_pause() -> void:
	pause_root = Control.new()
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.visible = false
	add_child(pause_root)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.15, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	center.add_child(col)
	var title := _label(52, 10)
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	pause_first = _button("Resume", _resume)
	col.add_child(pause_first)
	col.add_child(_button("Restart  (R)", func(): _resume(); GameManager.restart_level()))
	col.add_child(_button("Level Select", func(): _resume(); GameManager.open_level_select()))
	col.add_child(_button("Main Menu", func(): _resume(); GameManager.open_main_menu()))

func _build_fade() -> void:
	fade = ColorRect.new()
	fade.color = Color(0.10, 0.06, 0.22)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	add_child(fade)

## Purple gradient with slowly rising squares, drawn behind levels and the menus.
func _build_backdrop() -> void:
	backdrop = CanvasLayer.new()
	backdrop.layer = -10
	add_child(backdrop)
	var g := Gradient.new()
	g.set_color(0, Color(0.20, 0.13, 0.45))
	g.set_color(1, Color(0.42, 0.32, 0.84))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var bg := TextureRect.new()
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(bg)
	var parts := CPUParticles2D.new()
	parts.amount = 40
	parts.lifetime = 14.0
	parts.preprocess = 14.0
	parts.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	parts.emission_rect_extents = Vector2(900, 10)
	parts.position = Vector2(576, 700)
	parts.direction = Vector2(0, -1)
	parts.spread = 12.0
	parts.gravity = Vector2.ZERO
	parts.initial_velocity_min = 25.0
	parts.initial_velocity_max = 60.0
	parts.angular_velocity_min = -20.0
	parts.angular_velocity_max = 20.0
	parts.scale_amount_min = 4.0
	parts.scale_amount_max = 14.0
	parts.color = Color(1, 1, 1, 0.07)
	backdrop.add_child(parts)

func _round_button(text: String, size: Vector2, font: int) -> Control:
	var p := Panel.new()
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(int(min(size.x, size.y) / 2))
	p.add_theme_stylebox_override("panel", sb)
	var l := _label(font, 6)
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

func _build_touch() -> void:
	touch_root = Control.new()
	touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.visible = false
	add_child(touch_root)
	# Slow buttons in both bottom corners so either thumb can hold one.
	touch_slow = _round_button("SLOW", Vector2(150, 150), 30)
	touch_slow.anchor_top = 1.0
	touch_slow.anchor_bottom = 1.0
	touch_slow.offset_left = 28
	touch_slow.offset_right = 178
	touch_slow.offset_top = -178
	touch_slow.offset_bottom = -28
	touch_root.add_child(touch_slow)
	touch_slow2 = _round_button("SLOW", Vector2(150, 150), 30)
	touch_slow2.anchor_left = 1.0
	touch_slow2.anchor_right = 1.0
	touch_slow2.anchor_top = 1.0
	touch_slow2.anchor_bottom = 1.0
	touch_slow2.offset_left = -178
	touch_slow2.offset_right = -28
	touch_slow2.offset_top = -178
	touch_slow2.offset_bottom = -28
	touch_root.add_child(touch_slow2)
	# Top-left: Back (level select), Pause (menu with Main Menu / Level Select), Restart.
	touch_back = _round_button("<", Vector2(76, 76), 34)
	touch_back.position = Vector2(16, 16)
	touch_root.add_child(touch_back)
	touch_pause = _round_button("II", Vector2(76, 76), 30)
	touch_pause.position = Vector2(104, 16)
	touch_root.add_child(touch_pause)
	touch_restart = _round_button("R", Vector2(76, 76), 30)
	touch_restart.position = Vector2(192, 16)
	touch_root.add_child(touch_restart)

## Player asks this before starting an aim with a finger.
func touch_blocked(pos: Vector2) -> bool:
	if not touch_root.visible:
		return false
	for c in [touch_slow, touch_slow2, touch_back, touch_pause, touch_restart]:
		if c.get_global_rect().grow(12).has_point(pos):
			return true
	return false

func _input(event: InputEvent) -> void:
	if not touch_root.visible or pause_root.visible:
		return
	# Fingers, plus a real mouse (so the buttons also work when switched on with a mouse).
	var pressed: bool
	var finger: int
	if event is InputEventScreenTouch:
		pressed = event.pressed
		finger = event.index
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pressed = event.pressed
		finger = -2
	else:
		return
	var grow := 12.0
	if pressed:
		var slow_hit: Control = null
		for b in [touch_slow, touch_slow2]:
			if b.get_global_rect().grow(grow).has_point(event.position):
				slow_hit = b
		if slow_hit:
			_slow_finger = finger
			Input.action_press("slow")
			slow_hit.modulate = Color(1.4, 1.4, 0.8)
		elif touch_back.get_global_rect().grow(grow).has_point(event.position):
			GameManager.open_level_select()
		elif touch_pause.get_global_rect().grow(grow).has_point(event.position):
			_pause()
		elif touch_restart.get_global_rect().grow(grow).has_point(event.position):
			GameManager.restart_level()
	elif finger == _slow_finger:
		_release_slow()

func _release_slow() -> void:
	_slow_finger = -1
	Input.action_release("slow")
	touch_slow.modulate = Color.WHITE
	touch_slow2.modulate = Color.WHITE

## Phone back button / back gesture: pause (or unpause) in a level, otherwise go back a screen.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if GameManager.in_level():
		if pause_root.visible:
			_resume()
		else:
			_pause()
	else:
		var s := get_tree().current_scene
		if s and s.has_method("_back"):
			s._back()

## Fade to dark, run swap (the scene change), fade back in.
func fade_through(swap: Callable) -> void:
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.18)
	await tw.finished
	swap.call()
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.28)
	await tw2.finished
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------- runtime
func _process(_delta: float) -> void:
	var playing := GameManager.in_level()
	var s := get_tree().current_scene
	var id := s.get_instance_id() if s else 0
	if id != _scene_id:
		_scene_id = id
		Audio.music_for_scene()
		if playing and GameManager.level_time < 0.5:
			_show_banner()
	touch_root.visible = playing and (force_touch_ui or GameManager.mobile_controls)
	if not touch_root.visible and _slow_finger != -1:
		_release_slow()
	timer_label.visible = playing
	if timer_label.visible:
		var i := GameManager.current_floor
		var b := GameManager.best_time(i)
		timer_label.text = "%s\npar %s   best %s" % [GameManager.fmt_time(GameManager.level_time),
			GameManager.fmt_time(GameManager.par(i)), GameManager.fmt_time(b)]
		timer_label.add_theme_color_override("font_color",
			COL_GOLD if GameManager.level_time <= GameManager.par(i) else Color(1, 0.55, 0.55))
	if not playing and pause_root.visible:
		_resume()

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.in_level():
		return
	if event.is_action_pressed("ui_cancel"):
		if pause_root.visible:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_resume()
		GameManager.restart_level()
		get_viewport().set_input_as_handled()

func _pause() -> void:
	Audio.play("pause")
	if _slow_finger != -1:
		_release_slow()
	pause_root.visible = true
	get_tree().paused = true
	pause_first.grab_focus()

func _resume() -> void:
	pause_root.visible = false
	get_tree().paused = false

func _show_banner() -> void:
	var i := GameManager.current_floor
	banner.text = "%d. %s" % [i + 1, GameManager.level_name(i)] if i < GameManager.MAIN_COUNT \
		else GameManager.level_name(i)
	banner.pivot_offset = banner.size / 2
	banner.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.6)
	tw.tween_property(banner, "modulate:a", 0.0, 0.6)

func _on_cleared(t: float, best: float, par: float) -> void:
	var txt := GameManager.fmt_time(t)
	if t <= best + 0.001:
		txt += "  PB!"
	split_label.text = txt
	split_label.add_theme_color_override("font_color", COL_GOLD if t <= par else Color.WHITE)
	var tw := create_tween()
	tw.tween_property(split_label, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.2)
	tw.tween_property(split_label, "modulate:a", 0.0, 0.4)

func _toast(title: String, desc: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.12, 0.10, 0.25, 0.92), COL_GOLD))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	p.add_child(v)
	var t := _label(22, 6)
	t.text = "Achievement: " + title
	t.add_theme_color_override("font_color", COL_GOLD)
	v.add_child(t)
	var d := _label(16, 4)
	d.text = desc
	v.add_child(d)
	toast_box.add_child(p)
	Audio.play("achievement")
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)
