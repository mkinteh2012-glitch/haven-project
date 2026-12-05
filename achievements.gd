extends Control
## Achievements screen: every achievement with its description, earned ones in gold. Esc/Back -> main menu.

const FONT := preload("res://Art/PixelifySans-VariableFont_wght.ttf")
const COL_BG := Color(0.41692057, 0.31689563, 0.8363828)
const COL_EDGE := Color(0.05, 0.25, 0.40)
const COL_GOLD := Color(0.95, 0.72, 0.15)
const COL_LOCKED := Color(0.32, 0.30, 0.45)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var n := GameManager.earned.size()
	root.add_child(_label("ACHIEVEMENTS", 44, 10))
	root.add_child(_label("%d / %d" % [n, GameManager.ACHIEVEMENTS.size()], 22, 6))

	var center := CenterContainer.new()
	root.add_child(center)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	center.add_child(grid)
	for a in GameManager.ACHIEVEMENTS:
		var got: bool = GameManager.earned.has(a[0])
		var secret: bool = a[0] in ["secret", "core"] and not got
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(366, 62)
		var s := StyleBoxFlat.new()
		s.bg_color = COL_GOLD if got else COL_LOCKED
		s.border_color = COL_EDGE
		s.set_border_width_all(4)
		s.set_corner_radius_all(10)
		s.content_margin_left = 12
		s.content_margin_top = 6
		p.add_theme_stylebox_override("panel", s)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		p.add_child(v)
		var t := _label("???" if secret else a[1], 20, 6)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(t)
		var d := _label("Hidden" if secret else a[2], 15, 4)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(d)
		grid.add_child(p)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(180, 52)
	back.add_theme_font_override("font", FONT)
	back.add_theme_font_size_override("font_size", 24)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.0, 0.70, 0.94)
	bs.border_color = COL_EDGE
	bs.set_border_width_all(4)
	bs.set_corner_radius_all(10)
	for k in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(k, bs)
	back.pressed.connect(_back)
	var row := CenterContainer.new()
	row.add_child(back)
	root.add_child(row)
	back.grab_focus()

func _label(text: String, size: int, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", COL_EDGE)
	l.add_theme_constant_override("outline_size", outline)
	return l

func _back() -> void:
	GameManager.go_to(GameManager.return_scene)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
