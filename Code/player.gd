extends RigidBody2D

@export var max_launch_power = 1200
@export var max_drag_dist = 200
@export var min_drag_dist = 12.0
@export var hover_while_aiming = true
@export var aim_hover_damp = 8.0
@export var trajectory_dots = 12
@export var max_air_charges = 1
@export var max_aim_time = 1.2
@export var refill_grace = 0.1
@export var magnet_radius = 100
@export var magnet_force = 6500
@export var blue_magnet_force = 3200   # blue pull is gentler than the red push
@export var spike_knockback = 500.0
@export var bounce_sfx_min_speed = 120.0
@export var bounce_sfx_cooldown = 0.06
@export var cannon_speed = 1800.0
@export var cannon_hold_time = 0.15
@export var cannon_break_time = 0.6
@export var break_bounce_factor = 0.25
@export var cannon_plows_through = true
@export var debug_tiles = false

@onready var bounce_particles: CPUParticles2D = $BounceParticle
@onready var bounce_sfx: AudioStreamPlayer2D = $BounceSFX
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var is_in_cannon = false
var cannon_pos = Vector2.ZERO
var cannon_dir = Vector2.UP
var cannon_fire_ms = 0
var cannon_fired = false
var cannon_break_until_ms = 0
var cannon_id = 0
var last_cannon_cell = Vector2i(999999, 999999)

var is_dragging = false
var drag_start_screen = Vector2.ZERO
var drag_current_screen = Vector2.ZERO

var cracks_level = 0
var max_cracks: int = 3
var base_scale: Vector2
var is_dead = false
var level_complete = false
var can_take_damage = true
var base_gravity_scale: float = 1.0

var air_charges = 1
var aim_start_ms = 0
var last_launch_ms = 0

var was_touching = false
var last_bounce_sfx_ms = 0
var last_contact_normal = Vector2.UP
var current_contact_normal = Vector2.UP
var broke_this_step = false

func _ready() -> void:
	sprite.play("default")
	contact_monitor = true
	max_contacts_reported = 4
	# Cannon shots move ~1 tile per frame; without this the ball can tunnel through 1-tile walls.
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body_entered.connect(on_body_entered)
	var bounce_mat := PhysicsMaterial.new()
	bounce_mat.friction = 0.0
	bounce_mat.bounce = 0.65
	physics_material_override = bounce_mat
	base_scale = sprite.scale
	base_gravity_scale = gravity_scale
	air_charges = max_air_charges
	add_to_group("Player")

func _process(_delta: float) -> void:
	if is_dragging:
		queue_redraw()
		if Time.get_ticks_msec() - aim_start_ms > max_aim_time * 1000.0:
			release_aim()
	if is_dragging and hover_while_aiming:
		linear_damp = aim_hover_damp
	elif Input.is_action_pressed("slow"):
		linear_damp = 6.0
	else:
		linear_damp = 0.0
	var a: float = 1.0 if air_charges > 0 else 0.5
	if is_cannon_powered():
		sprite.self_modulate = Color(1.0, 1.0, 0.4, a)
	else:
		sprite.self_modulate = Color(1.0, 1.0, 1.0, a)

var aim_touch := -1   # finger index aiming on a touchscreen (-1 = mouse / none)

func _input(event: InputEvent) -> void:
	if is_dead or level_complete or is_in_cannon:
		return
	# Touch: handled per finger so the on-screen Slow button can be held while aiming.
	# Mouse events emulated from touch are skipped (they only ever follow the first finger).
	if event is InputEventScreenTouch:
		if event.pressed and not is_dragging and not _touch_on_ui(event.position):
			if _begin_aim(event.position):
				aim_touch = event.index
		elif not event.pressed and is_dragging and event.index == aim_touch:
			drag_current_screen = event.position
			aim_touch = -1
			release_aim()
		return
	if event is InputEventScreenDrag:
		if is_dragging and event.index == aim_touch:
			drag_current_screen = event.position
			queue_redraw()
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not _touch_on_ui(event.position):
				_begin_aim(event.position)
		elif is_dragging:
			drag_current_screen = event.position
			release_aim()
	elif event is InputEventMouseMotion and is_dragging:
		drag_current_screen = event.position
		queue_redraw()

func _begin_aim(pos: Vector2) -> bool:
	if air_charges <= 0:
		return false
	is_dragging = true
	aim_start_ms = Time.get_ticks_msec()
	drag_start_screen = pos
	drag_current_screen = pos
	Engine.time_scale = 0.1 + (cracks_level * 0.15)
	if hover_while_aiming:
		gravity_scale = 0.0
	return true

func _touch_on_ui(pos: Vector2) -> bool:
	var ov := get_node_or_null("/root/Overlay")
	return ov != null and ov.has_method("touch_blocked") and ov.touch_blocked(pos)

func release_aim() -> void:
	is_dragging = false
	aim_touch = -1
	Engine.time_scale = 1.0
	gravity_scale = base_gravity_scale
	launch_player()
	queue_redraw()

func get_drag_vector() -> Vector2:
	var screen_vec: Vector2 = drag_start_screen - drag_current_screen
	var world_vec: Vector2 = get_viewport().get_canvas_transform().affine_inverse().basis_xform(screen_vec)
	return world_vec.limit_length(max_drag_dist)

func get_launch_velocity() -> Vector2:
	var drag_vector: Vector2 = get_drag_vector()
	if drag_vector.length() < min_drag_dist:
		return Vector2.ZERO
	var launch_strength: float = (drag_vector.length() / max_drag_dist) * max_launch_power * (1.0 + (cracks_level * 0.2))
	return drag_vector.normalized() * launch_strength / mass

func launch_player():
	var v: Vector2 = get_launch_velocity()
	if v == Vector2.ZERO:
		return
	air_charges -= 1
	Audio.play("launch", 1.0 + cracks_level * 0.1, -2.0)
	last_launch_ms = Time.get_ticks_msec()
	angular_velocity = 0.0
	linear_velocity = v

func _draw() -> void:
	if not is_dragging:
		return
	var aim: Vector2 = get_drag_vector()
	if aim.length() < min_drag_dist:
		return
	for i in range(1, trajectory_dots + 1):
		var t: float = float(i) / trajectory_dots
		var p: Vector2 = aim * t
		draw_circle(p.rotated(-global_rotation), lerp(4.0, 1.5, t), Color(1, 1, 1, 1.0 - t * 0.7))

func on_body_entered(body: Node):
	if is_dead or level_complete:
		return
	if body.is_in_group("Hazards") and can_take_damage:
		if cracks_level >= max_cracks:
			die()
		else:
			change_crack_level(1)
			GameManager.stat("hurt")
			Audio.play("hurt", 1.0 + cracks_level * 0.08)
			linear_velocity = last_contact_normal * spike_knockback
			trigger_camera_shake(15.0)
			can_take_damage = false
			await get_tree().create_timer(0.4).timeout
			can_take_damage = true
	elif body.is_in_group("shard"):
		change_crack_level(-1)
		body.queue_free()

func change_crack_level(amount: int):
	cracks_level = clamp(cracks_level + amount, 0, max_cracks)
	var shrink_factor: float = 1.0 - (cracks_level * 0.1)
	sprite.scale = base_scale * shrink_factor
	collision_shape.scale = Vector2.ONE * shrink_factor
	physics_material_override.bounce = 0.65 + (cracks_level * 0.1)
	sprite.modulate = Color(1.0, 1.0 - (cracks_level * 0.25), 1.0 - (cracks_level * 0.25))

func get_block_type(tilemap: TileMapLayer, coords: Vector2i) -> String:
	if tilemap.tile_set == null or tilemap.tile_set.get_custom_data_layer_by_name("Block_type") == -1:
		return ""
	var data: TileData = tilemap.get_cell_tile_data(coords)
	if data == null:
		return ""
	return str(data.get_custom_data("Block_type")).to_lower()

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if is_in_cannon and not cannon_fired:
		hold_in_cannon(state)
		return

	var current_tilemap = get_parent().get_node_or_null("TileMapLayer")
	if current_tilemap is TileMapLayer:
		var player_cell: Vector2i = current_tilemap.local_to_map(current_tilemap.to_local(global_position))
		for x in range(-3, 4):
			for y in range(-3, 4):
				var check_cell: Vector2i = player_cell + Vector2i(x, y)
				var b_type: String = get_block_type(current_tilemap, check_cell)
				if b_type == "rmagnet" or b_type == "bmagnet":
					var cell_world_pos: Vector2 = current_tilemap.to_global(current_tilemap.map_to_local(check_cell))
					var dist: float = global_position.distance_to(cell_world_pos)
					if dist < magnet_radius and dist > 2.0:
						var away_dir: Vector2 = (global_position - cell_world_pos).normalized()
						var falloff: float = 1.0 - (dist / magnet_radius)
						var force_dir: Vector2 = away_dir if b_type == "rmagnet" else -away_dir
						var mf: float = magnet_force if b_type == "rmagnet" else blue_magnet_force
						apply_central_force(force_dir * mf * (0.5 + falloff))

	var impact_speed: float = state.linear_velocity.length()
	var contact_count: int = state.get_contact_count()
	var touching: bool = contact_count > 0
	var new_contact: bool = touching and not was_touching
	was_touching = touching

	if not touching:
		return

	last_contact_normal = state.get_contact_local_normal(0)
	if Time.get_ticks_msec() - last_launch_ms > refill_grace * 1000.0:
		air_charges = max_air_charges

	var contact_pos: Vector2 = state.get_contact_collider_position(0)

	if new_contact and impact_speed > bounce_sfx_min_speed:
		play_bounce_sfx(impact_speed)

	if new_contact and impact_speed > 150.0:
		bounce_particles.global_position = contact_pos
		bounce_particles.restart()

	if new_contact and impact_speed > 450.0:
		var shake_amount: float = clamp((impact_speed - 700.0) / 50.0, 4.0, 20.0)
		trigger_camera_shake(shake_amount)

	var hit_non_breakable: bool = false
	broke_this_step = false
	for i in range(contact_count):
		var col = state.get_contact_collider_object(i)
		var bt: String = ""
		var cell: Vector2i = Vector2i.ZERO
		if col is TileMapLayer:
			var n: Vector2 = state.get_contact_local_normal(i)
			current_contact_normal = n
			var probe: Vector2 = state.get_contact_collider_position(i) - n * 4.0
			cell = col.local_to_map(col.to_local(probe))
			bt = get_block_type(col, cell)
			if debug_tiles:
				print("contact ", i, " cell ", cell, " type '", bt, "'")
		if bt != "breakable":
			hit_non_breakable = true
		if bt != "":
			_apply_tile_effect(state, bt, col, cell, impact_speed)
		if is_in_cannon and not cannon_fired:
			return

	if is_cannon_powered() and hit_non_breakable:
		cannon_break_until_ms = 0

func _apply_tile_effect(state: PhysicsDirectBodyState2D, block_type: String, tilemap: TileMapLayer, coords: Vector2i, speed: float) -> void:
	match block_type:
		"breakable":
			var cracked_break: bool = speed >= 500.0 and cracks_level >= 1
			var cannon_break: bool = is_cannon_powered()
			if cracked_break or cannon_break:
				tilemap.erase_cell(coords)
				GameManager.stat("glass")
				Audio.play("glass", 1.0, 0.0, 0.12)
				trigger_camera_shake(12.0)
				if broke_this_step:
					return
				broke_this_step = true
				if cannon_break and cannon_plows_through:
					state.linear_velocity = cannon_dir * cannon_speed
				else:
					var v: Vector2 = state.linear_velocity
					if v.dot(current_contact_normal) < 0.0:
						v = v.bounce(current_contact_normal)
					state.linear_velocity = v * break_bounce_factor
					cannon_break_until_ms = 0
		"slow":
			if cracks_level > 0:
				change_crack_level(-1)
				GameManager.stat("heal")
				Audio.play("heal")
				tilemap.erase_cell(coords)
				bounce_particles.global_position = tilemap.to_global(tilemap.map_to_local(coords))
				bounce_particles.restart()
				trigger_camera_shake(4.0)
		"rmagnet":
			var tile_pos: Vector2 = tilemap.to_global(tilemap.map_to_local(coords))
			state.linear_velocity = (global_position - tile_pos).normalized() * 1200.0
			Audio.play("magnet", 1.0, -3.0, 0.08, 120)
		"portal":
			enter_cannon(tilemap, coords)

func is_cannon_powered() -> bool:
	return Time.get_ticks_msec() < cannon_break_until_ms

func get_cannon_dir(tilemap: TileMapLayer, coords: Vector2i) -> Vector2:
	var d := Vector2.UP
	if tilemap.is_cell_transposed(coords):
		d = Vector2(d.y, d.x)
	if tilemap.is_cell_flipped_h(coords):
		d.x = -d.x
	if tilemap.is_cell_flipped_v(coords):
		d.y = -d.y
	return d

func enter_cannon(tilemap: TileMapLayer, coords: Vector2i) -> void:
	if is_in_cannon and not cannon_fired:
		return
	if is_in_cannon and coords == last_cannon_cell:
		return
	cannon_id += 1
	last_cannon_cell = coords
	is_in_cannon = true
	cannon_fired = false
	cannon_pos = tilemap.to_global(tilemap.map_to_local(coords))
	cannon_dir = get_cannon_dir(tilemap, coords)
	cannon_fire_ms = Time.get_ticks_msec() + int(cannon_hold_time * 1000.0)
	cannon_break_until_ms = 0
	is_dragging = false
	Engine.time_scale = 1.0
	gravity_scale = base_gravity_scale
	queue_redraw()
	collision_shape.set_deferred("disabled", true)
	z_index = -1

func hold_in_cannon(state: PhysicsDirectBodyState2D) -> void:
	state.transform = Transform2D(state.transform.get_rotation(), cannon_pos)
	state.linear_velocity = Vector2.ZERO
	state.angular_velocity = 0.0
	if Time.get_ticks_msec() >= cannon_fire_ms:
		cannon_fired = true
		cannon_break_until_ms = Time.get_ticks_msec() + int(cannon_break_time * 1000.0)
		state.linear_velocity = cannon_dir * cannon_speed
		GameManager.stat("cannon")
		Audio.play("cannon")
		air_charges = max_air_charges
		trigger_camera_shake(14.0)
		bounce_particles.global_position = cannon_pos
		bounce_particles.restart()
		finish_cannon(cannon_id)

func finish_cannon(id: int) -> void:
	await get_tree().create_timer(0.1).timeout
	if id != cannon_id:
		return
	collision_shape.set_deferred("disabled", false)
	z_index = 0
	await get_tree().create_timer(0.15).timeout
	if id != cannon_id:
		return
	is_in_cannon = false
	last_cannon_cell = Vector2i(999999, 999999)

func trigger_camera_shake(intensity: float) -> void:
	var cam = get_tree().get_first_node_in_group("Camera")
	if cam and cam.has_method("apply_shake"):
		cam.apply_shake(intensity)

func reach_goal(target_pos: Vector2) -> void:
	level_complete = true
	GameManager.level_finished(cracks_level)
	is_dragging = false
	Engine.time_scale = 1.0
	gravity_scale = base_gravity_scale
	queue_redraw()
	linear_velocity = Vector2.ZERO
	set_deferred("freeze", true)
	trigger_camera_shake(8.0)
	var tween := create_tween()
	tween.tween_property(self, "global_position", target_pos, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite, "scale", base_scale * 1.4, 0.2)
	tween.tween_property(sprite, "scale", base_scale, 0.2)

func die() -> void:
	if is_dead:
		return
	is_dead = true
	GameManager.stat("death")
	Audio.play("death")
	is_dragging = false
	Engine.time_scale = 1.0
	gravity_scale = base_gravity_scale
	queue_redraw()

	linear_velocity = Vector2.ZERO
	freeze = true

	sprite.play("Death")
	await sprite.animation_finished

	sprite.visible = false

	trigger_camera_shake(22.0)
	bounce_particles.global_position = global_position
	bounce_particles.amount = 30
	bounce_particles.restart()

	await get_tree().create_timer(0.8).timeout
	get_tree().call_deferred("reload_current_scene")

func play_bounce_sfx(speed: float) -> void:
	if Time.get_ticks_msec() - last_bounce_sfx_ms < bounce_sfx_cooldown * 1000.0:
		return
	last_bounce_sfx_ms = Time.get_ticks_msec()
	var strength: float = clamp((speed - bounce_sfx_min_speed) / 1000.0, 0.0, 1.0)
	bounce_sfx.volume_db = lerp(-18.0, 0.0, strength)
	bounce_sfx.pitch_scale = 1.0 + cracks_level * 0.15 + randf_range(-0.08, 0.08)
	bounce_sfx.play()
