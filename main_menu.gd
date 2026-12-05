extends Control
## Main menu: Play, Options, Achievements.

const FONT := preload("res://Art/PixelifySans-VariableFont_wght.ttf")

@onready var play_button: TextureButton = $TextureButton
@onready var options_button: TextureButton = $TextureButton2

func _ready() -> void:
	Engine.time_scale = 1.0
	play_button.pressed.connect(_on_play)
	options_button.pressed.connect(_on_options)
	for b in [play_button, options_button]:
		b.pivot_offset = b.size / 2
		b.mouse_entered.connect(_hover.bind(b, 1.1))
		b.mouse_exited.connect(_hover.bind(b, 1.0))
	_add_achievements_button()
	_add_mobile_button()
	_animate_in()

func _animate_in() -> void:
	var title := get_node_or_null("PixilFrame018") as Node2D
	if title:
		var y := title.position.y
		var tw := create_tween().set_loops()
		tw.tween_property(title, "position:y", y - 10.0, 1.4).set_trans(Tween.TRANS_SINE)
		tw.tween_property(title, "position:y", y + 4.0, 1.4).set_trans(Tween.TRANS_SINE)
	var k := 0
	for c in get_children():
		if c is BaseButton:
			var end: float = c.position.y
			c.position.y = end + 260.0
			create_tween().tween_property(c, "position:y", end, 0.5 + 0.08 * k) 				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			k += 1

func _hover(b: Control, s: float) -> void:
	create_tween().tween_property(b, "scale", Vector2(s, s), 0.08)

func _on_play() -> void:
	GameManager.open_level_select()

func _on_options() -> void:
	GameManager.go_to("res://options.tscn")

## Sits where the old Quit button was, drawn in the same chunky pill style as Play / Options.
func _add_achievements_button() -> void:
	var b := _pill("Achievements", Vector2(760, 470), Vector2(300, 74), 36, Color(0.96, 0.72, 0.12), Color(0.55, 0.35, 0.02))
	b.pressed.connect(func(): GameManager.go_to("res://achievements.tscn"))

## Mobile controls: on-screen Slow / back / pause / restart buttons in levels.
func _add_mobile_button() -> void:
	var b := _pill("", Vector2(436, 560), Vector2(280, 58), 26, Color(0.62, 0.40, 0.95), Color(0.30, 0.15, 0.55))
	var refresh := func(): b.text = "Mobile: " + ("ON" if GameManager.mobile_controls else "OFF")
	refresh.call()
	b.pressed.connect(func():
		GameManager.set_mobile_controls(not GameManager.mobile_controls)
		refresh.call())

func _pill(text: String, pos: Vector2, sz: Vector2, font_size: int, c: Color, edge: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_outline_color", edge.darkened(0.2))
	b.add_theme_constant_override("outline_size", 6)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	for st in [["normal", 0.0], ["hover", 0.15], ["pressed", -0.15], ["focus", 0.05]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c.lightened(st[1]) if st[1] >= 0.0 else c.darkened(-st[1])
		sb.border_color = edge
		sb.set_border_width_all(8)
		sb.set_corner_radius_all(26)
		sb.corner_detail = 2
		b.add_theme_stylebox_override(st[0], sb)
	add_child(b)
	b.pivot_offset = b.size / 2
	b.mouse_entered.connect(_hover.bind(b, 1.1))
	b.mouse_exited.connect(_hover.bind(b, 1.0))
	return b
