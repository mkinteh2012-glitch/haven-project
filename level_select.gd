extends Control
## Level select: a grid of every level in GameManager.levels.
## Locked levels are greyed out; cleared ones are marked. Esc or Back returns to the main menu.

const FONT := preload("res://Art/PixelifySans-VariableFont_wght.ttf")
const COLUMNS := 6

const COL_BG := Color(0.41692057, 0.31689563, 0.8363828)   # same purple as the game's clear color
const COL_BTN := Color(0.0, 0.70, 0.94)
const COL_BTN_HOVER := Color(0.35, 0.85, 1.0)
const COL_DONE := Color(0.30, 0.80, 0.45)
const COL_LOCKED := Color(0.32, 0.30, 0.45)
const COL_EDGE := Color(0.05, 0.25, 0.40)
const COL_GOLD := Color(0.95, 0.72, 0.15)
const COL_SECRET := Color(0.18, 0.10, 0.30)

func _ready() -> void:
	Engine.time_scale = 1.0
	set_anchors_preset(Control.PRESET_FULL_RECT)


	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	var title := Label.new()
	title.text = "SELECT LEVEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_outline_color", COL_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	root.add_child(title)

	var done_count := 0
	var par_count := 0
	for i in GameManager.MAIN_COUNT:
		if GameManager.completed.has(i): done_count += 1
		if GameManager.beat_par(i): par_count += 1
	var sub := Label.new()
	sub.text = "%d / %d cleared     %d / %d par times" % [done_count, GameManager.MAIN_COUNT, par_count, GameManager.MAIN_COUNT]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", FONT)
	sub.add_theme_font_size_override("font_size", 22)
	root.add_child(sub)

	var center := CenterContainer.new()
	root.add_child(center)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	center.add_child(grid)

	var first_focus: Button = null
	var shown := GameManager.floors.size()
	if not GameManager.secret_unlocked() and not GameManager.completed.has(GameManager.MAIN_COUNT - 1):
		shown = GameManager.MAIN_COUNT      # the secret tile appears once level 20 is cleared
	for i in shown:
		var b := _level_button(i)
		grid.add_child(b)
		b.modulate.a = 0.0
		b.scale = Vector2(0.8, 0.8)
		var tw := b.create_tween()
		tw.tween_interval(0.02 * i)
		tw.tween_property(b, "modulate:a", 1.0, 0.15)
		tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if first_focus == null and not b.disabled and not GameManager.completed.has(i):
			first_focus = b

	var back := _make_button("Back", COL_BTN, Vector2(180, 52), 24)
	back.pressed.connect(_back)
	var ach := _make_button("Achievements", COL_GOLD, Vector2(220, 52), 24)
	ach.pressed.connect(func(): GameManager.go_to("res://achievements.tscn"))
	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	back_row.add_theme_constant_override("separation", 16)
	back_row.add_child(back)
	back_row.add_child(ach)
	root.add_child(back_row)

	if first_focus:
		first_focus.grab_focus()

func _level_button(i: int) -> Button:
	var unlocked: bool = GameManager.is_unlocked(i)
	var done: bool = GameManager.completed.has(i)
	var secret: bool = i >= GameManager.MAIN_COUNT
	var text: String
	var col: Color
	if secret and not unlocked:
		text = "???
Beat every
par time"
		col = COL_SECRET
	else:
		text = "%s
%s" % ["?" if secret else str(i + 1), GameManager.level_name(i) if unlocked else "Locked"]
		var bt := GameManager.best_time(i)
		if unlocked:
			text += "
%s / par %ds" % ["%.1fs" % bt if bt >= 0.0 else "--", int(GameManager.par(i))]
		col = COL_GOLD if GameManager.beat_par(i) else (COL_DONE if done else (COL_BTN if unlocked else COL_LOCKED))
		if secret and not done:
			col = COL_SECRET.lightened(0.15)
	var b := _make_button(text, col, Vector2(180, 84), 15)
	b.disabled = not unlocked
	if secret and not unlocked:
		b.add_theme_stylebox_override("disabled", _box(COL_SECRET, COL_GOLD))
	b.pressed.connect(GameManager.start_level.bind(i))
	return b

func _make_button(text: String, col: Color, min_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 0.7))
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.73, 0.85))
	b.add_theme_stylebox_override("normal", _box(col))
	b.add_theme_stylebox_override("hover", _box(col.lerp(COL_BTN_HOVER, 0.45)))
	b.add_theme_stylebox_override("focus", _box(col.lerp(Color.WHITE, 0.25), Color.WHITE))
	b.add_theme_stylebox_override("pressed", _box(col.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", _box(COL_LOCKED))
	b.pivot_offset = min_size / 2
	b.mouse_entered.connect(func(): if not b.disabled: create_tween().tween_property(b, "scale", Vector2(1.06, 1.06), 0.08))
	b.mouse_exited.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.08))
	return b

func _box(col: Color, edge: Color = COL_EDGE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = edge
	s.set_border_width_all(4)
	s.set_corner_radius_all(10)
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s

func _back() -> void:
	GameManager.go_to(GameManager.MAIN_MENU)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
