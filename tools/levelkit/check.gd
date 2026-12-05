extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	for p in GameManagerPaths():
		var ps: PackedScene = load(p)
		if ps == null:
			print("FAIL load ", p); continue
		var s = ps.instantiate()
		root.add_child(s)
		for i in 30: await physics_frame
		var tm: TileMapLayer = s.get_node("TileMapLayer")
		var tm2: TileMapLayer = s.get_node("TileMapLayer2")
		var pl = s.get_node("player")
		var types := {}
		for c in tm.get_used_cells():
			var t: String = pl.get_block_type(tm, c)
			if t == "portal":
				t += str(pl.get_cannon_dir(tm, c))
			types[t] = types.get(t, 0) + 1
		var spikes := 0
		for n in s.get_children():
			if n.is_in_group("Hazards"): spikes += 1
		print(p, " walls=", tm2.get_used_cells().size(), " typed=", types, " spikes=", spikes,
			" player=", pl.global_position, " dead=", pl.is_dead)
		s.queue_free()
		await process_frame
	quit()
func GameManagerPaths() -> Array:
	return root.get_node("GameManager").floors
