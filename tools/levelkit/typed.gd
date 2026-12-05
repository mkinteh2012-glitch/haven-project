extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var s = load(OS.get_cmdline_user_args()[0]).instantiate()
	root.add_child(s)
	var tm: TileMapLayer = s.get_node("TileMapLayer")
	var pl = s.get_node("player")
	for c in tm.get_used_cells():
		var w: Vector2 = tm.to_global(tm.map_to_local(c))
		var wc := Vector2i((w / 32.0).floor())
		if wc.x >= 70 and wc.y >= 76:
			print("tile ", c, " world_cell ", wc, " type ", pl.get_block_type(tm, c))
	quit()
