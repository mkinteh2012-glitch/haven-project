extends SceneTree
## Haven level bot: best-first search over launch points using the game's real player physics.
## A node = a spot where the player touched something (refills the air charge) + crack level
## + which special tiles are destroyed. From each node it tries 16 directions x 3 strengths.
## Usage: godot --headless --fixed-fps 60 --path <proj> --script bot.gd -- <scene> [max_nodes] [seed]
## seed > 0 jitters aim angles, powers and search order, so repeated runs find different routes.

const DIRS := 16
const POWERS := [0.45, 0.75, 1.0]
const SPACING := 20000.0
const GRID_W := 8
const MAX_FRAMES := 240
const Q := 32.0

var player_script: GDScript
var player_scene: PackedScene
var scene: PackedScene
var scene_path: String
var max_nodes := 1500
var rng := RandomNumberGenerator.new()
var seeded := false

var nodes: Array = []
var expanded: Array = []
var seen := {}
var goal_node := -1
var trials_run := 0
var flags: Array = []
var guides: Array = []        # [pos, remaining path length to flag]
var pool: Array = []          # {inst, tm, hit:[bool]}
var orig_typed := {}          # cell -> [src, atlas, alt]

func _init() -> void:
	call_deferred("_main")

func _patched_player() -> GDScript:
	var src := FileAccess.get_file_as_string("res://Code/player.gd")
	src = src.replace("Time.get_ticks_msec()", "_sim_ms()")
	src = src.replace("get_tree().call_deferred(\"reload_current_scene\")", "pass")
	src += "\nfunc _sim_ms() -> int:\n\treturn int(Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second)\n"
	var gs := GDScript.new()
	gs.source_code = src
	assert(gs.reload() == OK)
	return gs

func _main() -> void:
	var args := OS.get_cmdline_user_args()
	scene_path = args[0]
	if args.size() > 1:
		max_nodes = int(args[1])
	if args.size() > 2 and int(args[2]) > 0:
		seeded = true
		rng.seed = int(args[2])
	player_script = _patched_player()
	player_scene = load("res://player.tscn")
	scene = load(scene_path)
	var start := Vector2.ZERO
	for slot in DIRS * POWERS.size():
		var inst = scene.instantiate()
		inst.position = Vector2((slot % GRID_W) * SPACING, (slot / GRID_W) * SPACING) + Vector2(SPACING, SPACING)
		var old = inst.get_node("player")
		start = old.position
		inst.remove_child(old)
		old.free()
		var entry := {inst = inst, tm = inst.get_node("TileMapLayer"), hit = [false], pl = null}
		for f in inst.get_children():
			if f.get_script() and str(f.get_script().resource_path).ends_with("flag.gd"):
				if slot == 0:
					flags.append(f.position)
				f.set_script(null)       # the bot detects the goal itself
				var h: Array = entry.hit
				f.body_entered.connect(func(b): if b.is_in_group("Player"): h[0] = true)
		if slot == 0:
			# Route points: hidden Waypoint markers if the level has them, else the visible Guide arrows.
			var gs := []
			var prefix := "Guide"
			for g in inst.get_children():
				if g.name.begins_with("Waypoint"):
					prefix = "Waypoint"
			for g in inst.get_children():
				if g.name.begins_with(prefix):
					gs.append([int(str(g.name).substr(prefix.length())), g.position])
			gs.sort_custom(func(a, b): return a[0] < b[0])
			var rem := 0.0
			for k in range(gs.size() - 1, -1, -1):
				var nxt: Vector2 = flags[0] if k == gs.size() - 1 else gs[k + 1][1]
				rem += gs[k][1].distance_to(nxt)
				guides.push_front([gs[k][1], rem])
		root.add_child(inst)
		pool.append(entry)
	var tm0: TileMapLayer = pool[0].tm
	for c in tm0.get_used_cells():
		orig_typed[c] = [tm0.get_cell_source_id(c), tm0.get_cell_atlas_coords(c), tm0.get_cell_alternative_tile(c)]
	await physics_frame
	_add_node(start, 0, [], 0, -1, Vector2.ZERO)
	var t0 := Time.get_ticks_msec()
	while goal_node == -1 and nodes.size() < max_nodes:
		var i := _pick()
		if i == -1:
			break
		expanded[i] = true
		await _expand(i)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	if goal_node != -1:
		var path := []
		var n := goal_node
		while n != -1:
			path.push_front(nodes[n])
			n = nodes[n].parent
		var max_cracks := 0
		var frames := 0
		for p in path:
			max_cracks = max(max_cracks, p.cracks)
			frames += int(p.get("fr", 0))
		print("RESULT ", scene_path, " SOLVED launches=", path.size() - 1, " nodes=", nodes.size(),
			" trials=", trials_run, " max_cracks=", max_cracks, " flight_secs=", snapped(frames / 60.0, 0.1), " secs=", snapped(secs, 0.1))
		for p in path:
			print("  cell ", Vector2i((p.pos / 32.0).floor()), " cracks=", p.cracks, " pos=", p.pos.round(), " launch=", p.launch.round())
	else:
		var best := INF
		var bestp := Vector2.ZERO
		for nd in nodes:
			if _dist(nd.pos) < best:
				best = _dist(nd.pos); bestp = nd.pos
		print("RESULT ", scene_path, " UNSOLVED nodes=", nodes.size(), " trials=", trials_run,
			" closest_cell=", Vector2i((bestp / 32.0).floor()), " dist_px=", round(best), " secs=", snapped(secs, 0.1))
	quit()

func _dist(p: Vector2) -> float:
	var d := INF
	# With route markers, follow the route only: straight-line flag distance lures the search into walls.
	for f in flags:
		if guides.is_empty() or p.distance_to(f) < 160.0:
			d = min(d, p.distance_to(f))
	for g in guides:
		d = min(d, p.distance_to(g[0]) + g[1])
	return d

func _pick() -> int:
	var best := -1
	var bs := INF
	for i in nodes.size():
		if expanded[i]:
			continue
		var s: float = nodes[i].depth * 1.0 + _dist(nodes[i].pos) / 500.0 - nodes[i].erased.size() * 0.3
		if seeded:
			s += rng.randf() * 0.6
		if s < bs:
			bs = s; best = i
	return best

func _key(pos: Vector2, cracks: int, erased: Array) -> String:
	var e := erased.duplicate()
	e.sort()
	return "%d,%d,%d,%s" % [int(floor(pos.x / Q)), int(floor(pos.y / Q)), cracks, str(e)]

func _add_node(pos: Vector2, cracks: int, erased: Array, depth: int, parent: int, launch: Vector2, fr: int = 0) -> void:
	var k := _key(pos, cracks, erased)
	if seen.has(k):
		return
	seen[k] = true
	nodes.append({pos = pos, cracks = cracks, erased = erased, depth = depth, parent = parent, launch = launch, fr = fr})
	expanded.append(false)

func _expand(idx: int) -> void:
	var nd: Dictionary = nodes[idx]
	await process_frame
	var slot := 0
	var ang0 := rng.randf() * TAU / DIRS if seeded else 0.0
	for d in DIRS:
		for pw in POWERS:
			var e: Dictionary = pool[slot]
			slot += 1
			var tm: TileMapLayer = e.tm
			for c in orig_typed:
				var t: Array = orig_typed[c]
				tm.set_cell(c, t[0], t[1], t[2])
			for c in nd.erased:
				tm.erase_cell(c)
			e.hit[0] = false
			var pl = player_scene.instantiate()
			pl.set_script(player_script)
			pl.position = nd.pos
			e.inst.add_child(pl)
			if nd.cracks > 0:
				pl.change_crack_level(nd.cracks)
			e.pl = pl
			var maxv: float = float(pl.max_launch_power) * (1.0 + pl.cracks_level * 0.2) / pl.mass
			var p: float = min(1.0, pw * rng.randf_range(0.88, 1.12)) if seeded else pw
			e.v = Vector2.from_angle(TAU * d / DIRS + ang0) * maxv * p
			e.alive = true
			e.still = 0
			e.last_touch = false
			e.erased = nd.erased.duplicate()
			e.cells = tm.get_used_cells().size()
	await physics_frame
	for e in pool:
		e.pl.linear_velocity = e.v
		e.pl.angular_velocity = 0.0
		e.pl.air_charges = 0
		e.pl.last_launch_ms = e.pl._sim_ms()
	trials_run += pool.size()
	for f in MAX_FRAMES:
		await physics_frame
		var any_alive := false
		for e in pool:
			if not e.alive:
				continue
			var pl = e.pl
			if e.hit[0]:
				goal_node = nodes.size()
				nodes.append({pos = pl.position, cracks = pl.cracks_level, erased = e.erased, depth = nd.depth + 1, parent = idx, launch = e.v, fr = f})
				expanded.append(true)
				e.alive = false
				continue
			if pl.is_dead:
				e.alive = false
				continue
			any_alive = true
			var touching: bool = pl.get_contact_count() > 0
			if touching and not pl.is_in_cannon and (not e.last_touch or pl.linear_velocity.length() < 40.0):
				var cells: int = e.tm.get_used_cells().size()
				if cells != e.cells:
					e.cells = cells
					e.erased = _erased(e.tm)
				var p: Vector2 = pl.position + pl.last_contact_normal.normalized() * 4.0
				if not _solid_at(e, p):
					_add_node(p, pl.cracks_level, e.erased, nd.depth + 1, idx, e.v, f)
			e.last_touch = touching
			if touching and pl.linear_velocity.length() < 5.0:
				e.still += 1
				if e.still > 15:
					e.alive = false
			else:
				e.still = 0
		if goal_node != -1 or not any_alive:
			break
	await process_frame
	for e in pool:
		e.pl.free()
		e.pl = null

func _solid_at(e: Dictionary, p: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = 13.0
	q.shape = c
	q.transform = Transform2D(0.0, e.inst.position + p)
	q.exclude = [e.pl.get_rid()]
	for r in e.inst.get_world_2d().direct_space_state.intersect_shape(q, 4):
		if r.collider is TileMapLayer:
			return true
	return false

func _erased(tm: TileMapLayer) -> Array:
	var out := []
	for c in orig_typed:
		if tm.get_cell_source_id(c) == -1:
			out.append(c)
	return out
