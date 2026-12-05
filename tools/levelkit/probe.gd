extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var s = load(OS.get_cmdline_user_args()[0]).instantiate()
	root.add_child(s)
	await physics_frame
	await physics_frame
	var space = s.get_world_2d().direct_space_state
	var rows := []
	var args := OS.get_cmdline_user_args()
	var x0 := int(args[1]); var x1 := int(args[2]); var y0 := int(args[3]); var y1 := int(args[4])
	for y in range(y0, y1 + 1):
		var line := "%4d " % y
		for x in range(x0, x1 + 1):
			var q := PhysicsPointQueryParameters2D.new()
			q.position = Vector2(x * 32 + 16, y * 32 + 16)
			var hit = space.intersect_point(q)
			line += "#" if hit.size() > 0 else "."
		print(line)
	quit()
