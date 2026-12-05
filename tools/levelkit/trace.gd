extends SceneTree
## trace.gd -- <scene> <x> <y> <vx> <vy> [frames] [cracks]
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var src := FileAccess.get_file_as_string("res://Code/player.gd")
	src = src.replace("Time.get_ticks_msec()", "_sim_ms()").replace("get_tree().call_deferred(\"reload_current_scene\")", "pass")
	src += "\nfunc _sim_ms() -> int:\n\treturn int(Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second)\n"
	var gs := GDScript.new(); gs.source_code = src; gs.reload()
	var inst = load(a[0]).instantiate()
	var old = inst.get_node("player"); inst.remove_child(old); old.free()
	var hit := [false]
	for f in inst.get_children():
		if f.get_script() and str(f.get_script().resource_path).ends_with("flag.gd"):
			f.set_script(null)
			f.body_entered.connect(func(b): if b.is_in_group("Player"): hit[0] = true)
	root.add_child(inst)
	var pl = load("res://player.tscn").instantiate()
	pl.set_script(gs)
	pl.position = Vector2(float(a[1]), float(a[2]))
	inst.add_child(pl)
	await physics_frame
	if a.size() > 6: pl.change_crack_level(int(a[6]))
	pl.linear_velocity = Vector2(float(a[3]), float(a[4]))
	pl.air_charges = 0
	pl.last_launch_ms = pl._sim_ms()
	var frames := int(a[5]) if a.size() > 5 else 180
	for i in frames:
		await physics_frame
		if i % 4 == 0:
			print("f", i, " cell=", Vector2i((pl.position / 32.0).floor()), " v=", pl.linear_velocity.round(), " cannon=", pl.is_in_cannon, " contacts=", pl.get_contact_count(), " cracks=", pl.cracks_level, " flag=", hit[0])
		if hit[0]:
			print("FLAG at frame ", i); break
	quit()
