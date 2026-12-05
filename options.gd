extends Control
## Options: master / music / sound-effect volume (each plays a test sound) and fullscreen. Saved by GameManager. Esc/Back -> main menu.

const FONT := preload("res://Art/PixelifySans-VariableFont_wght.ttf")
const COL_BG := Color(0.41692057, 0.31689563, 0.8363828)
const COL_BTN := Color(0.0, 0.70, 0.94)
const COL_EDGE := Color(0.05, 0.25, 0.40)
const TEST_SOUND := preload("res://Music/jump.wav")

var beep: AudioStreamPlayer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	beep = AudioStreamPlayer.new()
	beep.stream = TEST_SOUND
	add_child(beep)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	center.add_child(col)
	col.add_child(_label("OPTIONS", 52, 10))

	col.add_child(_slider_row("Volume", GameManager.volume, GameManager.set_volume))
	col.add_child(_slider_row("Music", GameManager.music_volume, GameManager.set_music_volume))
	col.add_child(_slider_row("Sound effects", GameManager.sfx_volume, GameManager.set_sfx_volume))

	var fs := _button("", func(): pass)
	fs.pressed.connect(func():
		GameManager.set_fullscreen(not GameManager.fullscreen)
		fs.text = "Fullscreen: " + ("ON" if GameManager.fullscreen else "OFF"))
	fs.text = "Fullscreen: " + ("ON" if GameManager.fullscreen else "OFF")
	col.add_child(fs)
	var back := _button("Back", _back)
	col.add_child(back)
	back.grab_focus()

func _slider_row(title: String, value: float, setter: Callable) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var l := _label("", 24, 6)
	box.add_child(l)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(460, 36)
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = round(value * 100.0)
	slider.add_theme_icon_override("grabber", _dot(Color.WHITE))
	slider.add_theme_icon_override("grabber_highlight", _dot(Color(1, 1, 0.7)))
	var track := StyleBoxFlat.new()
	track.bg_color = COL_EDGE
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_BTN
	fill.set_corner_radius_all(6)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	var refresh := func(v: float): l.text = "%s  %d%%" % [title, int(v)]
	refresh.call(slider.value)
	slider.value_changed.connect(func(v: float):
		setter.call(v / 100.0)
		refresh.call(v)
		if title == "Music":
			return
		Audio.play("bounce", 1.0, 0.0, 0.05, 120)
		if not Audio.sfx.has("bounce") and not beep.playing:
			beep.play())
	box.add_child(slider)
	return box

func _dot(c: Color) -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		for x in 28:
			var d := Vector2(x - 13.5, y - 13.5).length()
			if d <= 13.5:
				img.set_pixel(x, y, COL_EDGE if d > 10.0 else c)
	return ImageTexture.create_from_image(img)

func _label(text: String, size: int, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", COL_EDGE)
	l.add_theme_constant_override("outline_size", outline)
	return l

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 56)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 26)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	for st in [["normal", 0.0], ["hover", 0.25], ["pressed", -0.2], ["focus", 0.12]]:
		var s := StyleBoxFlat.new()
		s.bg_color = COL_BTN.lightened(st[1]) if st[1] >= 0.0 else COL_BTN.darkened(-st[1])
		s.border_color = Color.WHITE if st[0] == "focus" else COL_EDGE
		s.set_border_width_all(4)
		s.set_corner_radius_all(10)
		b.add_theme_stylebox_override(st[0], s)
	b.pressed.connect(cb)
	return b

func _back() -> void:
	GameManager.go_to(GameManager.MAIN_MENU)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
