extends CharacterBody3D

@export var model_faces_backwards: bool = false

var health: float = 100.0
var walk_speed: float = 3.0
var run_speed: float = 8.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var state: String = "IDLE"
var target_pos: Vector3
var state_timer: float = 0.0

var traffic_manager: Node = null
var current_fp_idx: int = -1
var prev_fp_idx: int = -1

@onready var start_pos: Vector3 = global_position
var anim: AnimationPlayer

var idle_anim_name: String = "Animation"
var walk_anim_name: String = "walk"
var chat_label: Label3D = null
const PANIC_LINES := ["AEYO CHILL!!", "BHAI KYA KAR RAHA HAI!", "MUMMY!! 🏃", "CALL 100!!", "NOT AGAIN!!", "MY BACK!! 😭", "WHOA BRO!!"]

func _ready():
	anim = find_child("AnimationPlayer", true, false)
	if get_tree().current_scene:
		traffic_manager = get_tree().current_scene.find_child("TrafficManager", true, false)
	pick_new_wander_target()

func _physics_process(delta: float):
	if not is_on_floor():
		velocity.y -= gravity * delta

	if state == "DEAD":
		move_and_slide()
		return

	state_timer -= delta

	if state == "IDLE":
		velocity.x = move_toward(velocity.x, 0.0, walk_speed)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed)
		if anim and anim.current_animation != idle_anim_name: anim.play(idle_anim_name)
		if state_timer <= 0.0: pick_new_wander_target()

	elif state == "WANDER":
		var dir: Vector3 = global_position.direction_to(target_pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()

		if is_on_wall():
			var wall_normal: Vector3 = get_wall_normal()
			dir = (dir + wall_normal).normalized()
			if state_timer < 6.0: pick_new_wander_target()

		velocity.x = dir.x * walk_speed
		velocity.z = dir.z * walk_speed
		if anim and anim.current_animation != walk_anim_name: anim.play(walk_anim_name)

		if Vector2(velocity.x, velocity.z).length() > 0.1:
			var look_dir: Vector3 = -velocity if model_faces_backwards else velocity
			var look_target: Vector3 = global_position + look_dir
			look_target.y = global_position.y
			if global_position.distance_to(look_target) > 0.05:
				look_at(look_target, Vector3.UP)

		var horiz_dist: float = Vector2(global_position.x - target_pos.x, global_position.z - target_pos.z).length()
		if horiz_dist < 1.6 or state_timer <= 0.0:
			# Brief pause occasionally on footpath, otherwise keep walking smoothly
			if randf() < 0.25:
				state = "IDLE"
				state_timer = randf_range(1.2, 3.0)
			else:
				pick_new_wander_target()

	elif state == "FLEE":
		var dir: Vector3 = global_position.direction_to(target_pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()

		if is_on_wall():
			var wall_normal: Vector3 = get_wall_normal()
			dir = (dir + wall_normal * 2.0).normalized()

		velocity.x = dir.x * run_speed
		velocity.z = dir.z * run_speed

		if anim:
			if anim.current_animation != walk_anim_name: anim.play(walk_anim_name)
			anim.speed_scale = 1.5

		if Vector2(velocity.x, velocity.z).length() > 0.1:
			var look_dir: Vector3 = -velocity if model_faces_backwards else velocity
			var look_target: Vector3 = global_position + look_dir
			look_target.y = global_position.y
			if global_position.distance_to(look_target) > 0.05:
				look_at(look_target, Vector3.UP)

		if state_timer <= 0.0:
			if anim: anim.speed_scale = 1.0
			state = "WANDER"
			pick_new_wander_target()

	move_and_slide()

func pick_new_wander_target():
	state = "WANDER"
	state_timer = randf_range(6.0, 12.0)

	if not is_instance_valid(traffic_manager) and get_tree().current_scene:
		traffic_manager = get_tree().current_scene.find_child("TrafficManager", true, false)

	# 92% of the time: stick strictly to the footpath graph! Very rarely (~8%) wander slightly off
	if is_instance_valid(traffic_manager) and traffic_manager.has_method("has_footpaths") and traffic_manager.has_footpaths():
		if randf() < 0.92:
			if current_fp_idx < 0:
				current_fp_idx = traffic_manager.get_nearest_footpath_waypoint(global_position)
			var next_idx: int = traffic_manager.get_next_footpath_waypoint(current_fp_idx, prev_fp_idx)
			if next_idx >= 0:
				prev_fp_idx = current_fp_idx
				current_fp_idx = next_idx
				target_pos = traffic_manager.get_footpath_pos(current_fp_idx) + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
				return
		else:
			# Rare slight wander off footpath, then snap back next cycle
			current_fp_idx = -1
			target_pos = global_position + Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(-6.0, 6.0))
			state_timer = randf_range(2.5, 4.5)
			return

	# Fallback if no footpath waypoints exist on this map
	var rand_x: float = randf_range(-10.0, 10.0)
	var rand_z: float = randf_range(-10.0, 10.0)
	target_pos = start_pos + Vector3(rand_x, 0.0, rand_z)

func _find_closest_player() -> Node3D:
	if not get_tree().current_scene:
		return null
	var closest_player: Node3D = null
	var min_dist: float = 999.0
	var all_nodes: Array[Node] = get_tree().current_scene.find_children("*", "CharacterBody3D", true, false)
	for node in all_nodes:
		if node is CharacterBody3D and node.name.is_valid_int() and node.has_method("rpc_add_star"):
			var ref_pos: Vector3 = (node as Node3D).global_position
			var car_obj = node.get("current_car")
			if is_instance_valid(car_obj) and car_obj is Node3D:
				ref_pos = (car_obj as Node3D).global_position
			var dist: float = global_position.distance_to(ref_pos)
			if dist < min_dist:
				min_dist = dist
				closest_player = node as Node3D
	return closest_player

func take_damage(amount: float):
	if state == "DEAD": return
	health -= amount
	if health <= 0.0:
		die()
		return

	state = "FLEE"
	state_timer = 4.0
	_say_quip(PANIC_LINES[randi() % PANIC_LINES.size()])

	var closest_player: Node3D = _find_closest_player()
	if closest_player:
		var ref_pos: Vector3 = closest_player.global_position
		var car_obj = closest_player.get("current_car")
		if is_instance_valid(car_obj) and car_obj is Node3D:
			ref_pos = (car_obj as Node3D).global_position
		var flee_dir: Vector3 = ref_pos.direction_to(global_position)
		flee_dir.y = 0.0
		target_pos = global_position + (flee_dir.normalized() * 20.0)
	else:
		pick_new_wander_target()

func die():
	if state == "DEAD": return
	state = "DEAD"
	velocity = Vector3.ZERO
	if anim: anim.stop()

	var col = get_node_or_null("CollisionShape3D")
	if col: col.set_deferred("disabled", true)

	# Arcade flyback launch!
	var fly_dir: Vector3 = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	var closest_p: Node3D = _find_closest_player()
	if is_instance_valid(closest_p):
		var away: Vector3 = global_position - closest_p.global_position
		away.y = 0.0
		if away.length() > 0.1:
			fly_dir = away.normalized()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", global_position + fly_dir * 4.5 + Vector3(0.0, 1.6, 0.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation_degrees:x", 90.0, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "rotation_degrees:y", rotation_degrees.y + randf_range(-180.0, 180.0), 0.35)

	if is_instance_valid(closest_p):
		var fun = closest_p.get("fun_manager")
		if is_instance_valid(fun) and fun.has_method("register_event"):
			fun.register_event("kill", 100, "👊 KNOCKOUT!")
			fun.flash_hitmarker(true)

	if is_multiplayer_authority():
		if is_instance_valid(closest_p):
			closest_p.rpc("rpc_add_star")

	if is_inside_tree():
		await get_tree().create_timer(4.0).timeout
	queue_free()

func _say_quip(msg: String):
	if not is_instance_valid(chat_label):
		chat_label = Label3D.new()
		chat_label.position = Vector3(0.0, 2.35, 0.0)
		chat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		chat_label.font_size = 34
		chat_label.outline_size = 8
		chat_label.modulate = Color(1.0, 0.92, 0.35)
		chat_label.outline_modulate = Color.BLACK
		chat_label.pixel_size = 0.008
		add_child(chat_label)
	chat_label.text = msg
	chat_label.visible = true

@rpc("any_peer", "call_local")
func rpc_force_teleport(dest: Vector3):
	global_position = dest
	velocity = Vector3.ZERO
