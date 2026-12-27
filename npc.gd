extends CharacterBody3D

@export var model_faces_backwards: bool = false

var health: float = 240.0
var max_health: float = 240.0
var walk_speed: float = 1.85
var patrol_axis: Vector3 = Vector3.FORWARD
var patrol_dir_sign: float = 1.0
var patrol_half_len: float = 16.0
var run_speed: float = 4.6
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var state: String = "WALK"
var target_pos: Vector3
var state_timer: float = 0.0
var flee_roll_timer: float = 0.0
var flee_dir: Vector3 = Vector3.FORWARD
var anim_clock: float = 0.0

var traffic_manager: Node = null
var current_fp_idx: int = -1
var prev_fp_idx: int = -1

@onready var start_pos: Vector3 = global_position
var anim: AnimationPlayer = null
var stylized_rig: Node3D = null
var use_stylized_rig: bool = false

var idle_anim_name: String = "Animation"
var walk_anim_name: String = "walk"
var chat_label: Label3D = null
var _react_timer: float = 0.0
var is_ragdolled: bool = false
var _lod_tick: int = 0

const PANIC_LINES := [
	"ARRE BAAP RE!", "Hey, watch it!", "Whoa, chill out!", "Call the cops!", "Not again!",
	"Wrong guy, bhai!", "My new kurta!", "BHAGO BHAI!", "Are you crazy?!", "Somebody stop him!"
]
const IDLE_LINES := [
	"Nice day out.", "Thinking about WacDonald's.", "Need a garam chai break.",
	"Traffic is wild today.", "Anyone seen a plane?", "Heading to the cricket pitch.",
	"Phone's at 2 percent.", "Heard there's a shrine nearby.", "Mela Ferris wheel looks sick!"
]
const NEAR_PLAYER_LINES := [
	"Kya haal hai bhai!", "Watch where you're going.", "Don't start anything.",
	"You look like trouble.", "Payphone's got missions!", "Nice day for a walk."
]
const CAR_NEAR_LINES := [
	"Watch the road!", "I'm walking here!", "Slow down bhai!", "Nice ride, man!", "Easy on the gas!"
]

static var _active_bubbles: int = 0

func _ready() -> void:
	add_to_group("npcs")
	anim_clock = randf() * 10.0
	_react_timer = randf_range(2.0, 6.0)
	anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_setup_npc_visual()
	if get_tree() and get_tree().current_scene:
		traffic_manager = get_tree().current_scene.find_child("TrafficManager", true, false)
	pick_new_wander_target()

func _setup_npc_visual() -> void:
	# Keep ~35% as original NPC_Idle.gltf untouched; ~65% get brand-new Dude Theft Wars blocky characters!
	if randi() % 100 < 65:
		use_stylized_rig = true
		var old_model: Node = get_node_or_null("NPC_Idle")
		if is_instance_valid(old_model):
			old_model.visible = false
			if is_instance_valid(anim):
				anim.stop()
		stylized_rig = StylizedCharacterBuilder.build_npc_rig(randi())
		add_child(stylized_rig)
		stylized_rig.position = Vector3.ZERO
		model_faces_backwards = false
	else:
		use_stylized_rig = false
		if is_instance_valid(anim):
			if anim.has_animation("walk"):
				walk_anim_name = "walk"
			elif anim.has_animation("Animation"):
				walk_anim_name = "Animation"

func _physics_process(delta: float) -> void:
	if not is_inside_tree() or is_ragdolled:
		return
	_lod_tick += 1
	var cam_lod := get_viewport().get_camera_3d()
	if is_instance_valid(cam_lod):
		var cam_d := global_position.distance_squared_to(cam_lod.global_position)
		if cam_d > 7225.0:
			return
		if cam_d > 1764.0 and (_lod_tick % 3) != 0:
			return
	anim_clock += delta

	if not is_on_floor():
		velocity.y -= gravity * delta

	if not is_instance_valid(traffic_manager) and get_tree() and get_tree().current_scene:
		traffic_manager = get_tree().current_scene.find_child("TrafficManager", true, false)

	_react_timer -= delta
	if _react_timer <= 0.0:
		_react_timer = randf_range(4.5, 9.0)
		_check_world_reactions()

	if state == "FLEE_ROLL":
		flee_roll_timer -= delta
		var roll_speed: float = run_speed * 1.25
		velocity.x = flee_dir.x * roll_speed
		velocity.z = flee_dir.z * roll_speed
		_face_direction(flee_dir, delta * 14.0)
		if use_stylized_rig and is_instance_valid(stylized_rig):
			StylizedCharacterBuilder.animate_rig(stylized_rig, "ROLL_FLEE", anim_clock, delta)
		else:
			# Original model also does a dramatic panic tumble roll!
			var old_m: Node3D = get_node_or_null("NPC_Idle") as Node3D
			if is_instance_valid(old_m):
				old_m.rotation.x = wrapf(old_m.rotation.x - delta * 13.0, -TAU, TAU)
		if flee_roll_timer <= 0.0:
			var old_m2: Node3D = get_node_or_null("NPC_Idle") as Node3D
			if is_instance_valid(old_m2):
				old_m2.rotation.x = 0.0
			state = "FLEE"
			state_timer = 5.5
	elif state == "FLEE":
		state_timer -= delta
		var threat: Node3D = _find_closest_player()
		if is_instance_valid(threat):
			var away := global_position - threat.global_position
			away.y = 0.0
			if away.length() > 0.1:
				flee_dir = flee_dir.lerp(away.normalized(), delta * 4.0).normalized()
		velocity.x = flee_dir.x * run_speed
		velocity.z = flee_dir.z * run_speed
		_face_direction(flee_dir, delta * 10.0)
		if use_stylized_rig and is_instance_valid(stylized_rig):
			StylizedCharacterBuilder.animate_rig(stylized_rig, "PANIC_SPRINT", anim_clock, delta)
		elif is_instance_valid(anim) and anim.has_animation(walk_anim_name):
			anim.speed_scale = 2.1
			if anim.current_animation != walk_anim_name:
				anim.play(walk_anim_name)
		if state_timer <= 0.0:
			state = "WALK"
			if is_instance_valid(anim):
				anim.speed_scale = 1.0
			pick_new_wander_target()
	elif state == "IDLE":
		state_timer -= delta
		velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)
		if use_stylized_rig and is_instance_valid(stylized_rig):
			StylizedCharacterBuilder.animate_rig(stylized_rig, "IDLE", anim_clock, delta)
		elif is_instance_valid(anim) and anim.has_animation(idle_anim_name):
			anim.speed_scale = 1.0
			if anim.current_animation != idle_anim_name:
				anim.play(idle_anim_name)
		if state_timer <= 0.0:
			state = "WALK"
			pick_new_wander_target()
	else:
		# STRICT FOOTPATH WAYPOINT WALKING!
		var to_target: Vector3 = target_pos - global_position
		to_target.y = 0.0
		var dist: float = to_target.length()
		if dist < 1.8 or is_on_wall():
			if randi() % 5 == 0 and not is_on_wall():
				state = "IDLE"
				state_timer = randf_range(1.5, 3.8)
			else:
				pick_new_wander_target()
		else:
			var move_dir: Vector3 = to_target / dist
			velocity.x = lerpf(velocity.x, move_dir.x * walk_speed, 7.0 * delta)
			velocity.z = lerpf(velocity.z, move_dir.z * walk_speed, 7.0 * delta)
			_face_direction(move_dir, delta * 8.0)
			var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
			var step_scale: float = clampf(horiz_spd / 1.85, 0.45, 1.35)
			if use_stylized_rig and is_instance_valid(stylized_rig):
				StylizedCharacterBuilder.animate_rig(stylized_rig, "WALK", anim_clock * step_scale, delta)
			elif is_instance_valid(anim) and anim.has_animation(walk_anim_name):
				anim.speed_scale = step_scale * 0.72
				if anim.current_animation != walk_anim_name:
					anim.play(walk_anim_name)

	move_and_slide()

func _face_direction(dir: Vector3, weight: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(dir.x, dir.z) if model_faces_backwards else atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(weight, 0.0, 1.0))

func pick_new_wander_target() -> void:
	# Strictly follow TrafficManager footpath waypoints when available!
	if is_instance_valid(traffic_manager) and traffic_manager.has_method("has_footpaths") and bool(traffic_manager.has_footpaths()):
		if current_fp_idx < 0:
			current_fp_idx = int(traffic_manager.get_nearest_footpath_waypoint(global_position))
		else:
			var nxt: int = int(traffic_manager.get_next_footpath_waypoint(current_fp_idx, prev_fp_idx))
			prev_fp_idx = current_fp_idx
			current_fp_idx = nxt
		if current_fp_idx >= 0:
			target_pos = traffic_manager.get_footpath_pos(current_fp_idx)
			return

	# Strict front-and-back footpath patrol (axis-aligned, no random wandering)
	if patrol_axis == Vector3.FORWARD and absf(start_pos.x) > 0.01:
		patrol_axis = Vector3(1.0, 0.0, 0.0) if (int(absf(start_pos.x + start_pos.z)) % 2 == 0) else Vector3(0.0, 0.0, 1.0)
	patrol_dir_sign = -patrol_dir_sign
	target_pos = start_pos + patrol_axis * (patrol_half_len * patrol_dir_sign)

func _find_closest_player() -> Node3D:
	var best: Node3D = null
	var best_d: float = 40.0
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p is Node3D and p.visible:
			var d: float = global_position.distance_to((p as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = p as Node3D
	return best

func take_damage_at(amount: float, _hit_pos: Vector3) -> void:
	take_damage(amount)

func take_damage(amount: float) -> void:
	health -= amount
	_say_quip(PANIC_LINES[randi() % PANIC_LINES.size()])

	# Trigger the brand-new DIVE-ROLL flee animation when hurt!
	var threat: Node3D = _find_closest_player()
	if is_instance_valid(threat):
		var away := global_position - threat.global_position
		away.y = 0.0
		flee_dir = away.normalized() if away.length() > 0.1 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	else:
		flee_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()

	state = "FLEE_ROLL"
	flee_roll_timer = 0.95
	velocity.y = 4.2

	if health <= 0.0:
		die()

func launch_ragdoll(impulse: Vector3) -> void:
	if is_ragdolled or not get_tree() or not get_tree().current_scene:
		return
	is_ragdolled = true
	visible = false
	if has_node("CollisionShape3D"): $CollisionShape3D.disabled = true
	var shirt := Color(randf_range(0.2, 0.95), randf_range(0.2, 0.95), randf_range(0.2, 0.95))
	var pants := Color(0.15, 0.2, 0.35)
	var is_lethal := health <= 0.0
	RagdollSystem.spawn_ragdoll(
		get_tree().current_scene,
		global_position,
		impulse,
		shirt,
		pants,
		Color(0.86, 0.66, 0.48),
		5.0 if is_lethal else 2.8,
		false,
		func(final_pos: Vector3):
			if not is_instance_valid(self): return
			if is_lethal or health <= 0.0:
				var launch := Vector3(randf_range(-8.0, 8.0), 9.5, randf_range(-8.0, 8.0))
				if not is_ragdolled:
					launch_ragdoll(launch)
				else:
					queue_free()
			else:
				is_ragdolled = false
				global_position = final_pos + Vector3(0.0, 0.55, 0.0)
				visible = true
				if has_node("CollisionShape3D"): $CollisionShape3D.disabled = false
				state = "FLEE_ROLL"
				flee_roll_timer = 0.9
	)

func die() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			var fm: Node = p.get("fun_manager")
			if is_instance_valid(fm) and fm.has_method("register_event"):
				fm.register_event("ko", 100, "Knockout")
			break
	# Drop cash pickup / tumble vanish
	if is_instance_valid(chat_label):
		_hide_bubble()
	queue_free()

func _exit_tree() -> void:
	_hide_bubble()

func _check_world_reactions() -> void:
	var p: Node3D = _find_closest_player()
	if not is_instance_valid(p):
		return
	var d: float = global_position.distance_to(p.global_position)
	if d < 9.0:
		_say_quip(NEAR_PLAYER_LINES[randi() % NEAR_PLAYER_LINES.size()])
	elif d < 22.0 and randi() % 3 == 0:
		_say_quip(IDLE_LINES[randi() % IDLE_LINES.size()])

func _say_quip(msg: String) -> void:
	if _active_bubbles >= 4 and not is_instance_valid(chat_label):
		return
	if not is_instance_valid(chat_label):
		chat_label = Label3D.new()
		chat_label.position = Vector3(0.0, 2.35, 0.0)
		chat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		chat_label.font_size = 20
		chat_label.modulate = Color(1.0, 1.0, 1.0)
		chat_label.outline_size = 6
		chat_label.outline_modulate = Color(0.06, 0.06, 0.1)
		add_child(chat_label)
		_active_bubbles += 1
	chat_label.text = msg
	chat_label.visible = true
	get_tree().create_timer(3.2).timeout.connect(func():
		if is_instance_valid(self):
			_hide_bubble()
	)

func _hide_bubble() -> void:
	if is_instance_valid(chat_label):
		chat_label.queue_free()
		chat_label = null
		_active_bubbles = maxi(0, _active_bubbles - 1)

@rpc("any_peer", "call_local")
func rpc_force_teleport(dest: Vector3) -> void:
	global_position = dest
