class_name TrafficCar
extends CharacterBody3D

@export var cruise_speed: float = 8.5
@export var top_speed: float = 18.5
@export var acceleration: float = 6.2
@export var braking: float = 16.0
@export var steering_speed: float = 1.15
@export var drift_grip: float = 5.4
@export var model_faces_backwards: bool = false

var traffic_manager: Node = null
var current_waypoint_idx: int = -1
var target_waypoint_idx: int = -1
var prev_waypoint_idx: int = -1

var is_player_driven: bool = false
var has_npc_driver: bool = true
var is_phone_spawned: bool = false
var is_destroyed: bool = false
var health: float = 140.0

var player: Node3D = null
var player_cam: Camera3D = null
var car_cam: Camera3D = null
var horn_btn: Control = null
var light_btn: Control = null
var speed_label: Label = null
var camera_btn: Control = null

var interact_cooldown: float = 0.0
var ram_cooldown: float = 0.0
var current_forward_speed: float = 0.0
var current_steering: float = 0.0
var ai_steer_angle: float = 0.0
var stuck_timer: float = 0.0
var obstacle_check_timer: float = 0.0
var cached_blocked: bool = false
var airtime_accum: float = 0.0
var last_pos_check: Vector3 = Vector3.ZERO
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var npc_driver_visual: Node3D = null
var headlights: Array[MeshInstance3D] = []
var brakelights: Array[MeshInstance3D] = []
var brakelight_mat: StandardMaterial3D = null
var drift_particles: CPUParticles3D = null
var car_bounds: AABB = AABB(Vector3(-1, 0, -2), Vector3(2, 1.5, 4))
var car_visual_root: Node3D = null
var dmg_sys: VehicleDamageSystem = null

func setup_vehicle(visual_root: Node3D, bounds: AABB, manager: Node, start_wp: int, next_wp: int, faces_backwards: bool):
	traffic_manager = manager
	current_waypoint_idx = start_wp
	target_waypoint_idx = next_wp
	car_bounds = bounds
	model_faces_backwards = faces_backwards

	car_visual_root = visual_root
	add_child(visual_root)

	# Build solid collision box matching the car's exact bounds
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(
		clampf(bounds.size.x, 1.4, 3.2),
		clampf(bounds.size.y, 1.0, 3.2),
		clampf(bounds.size.z, 2.5, 9.0)
	)
	col.shape = box
	col.position = Vector3(0, box.size.y * 0.5, 0)
	add_child(col)

	# Create third-person chase camera for when the player hijacks this car
	car_cam = Camera3D.new()
	car_cam.name = "Camera3D"
	car_cam.far = 180.0
	var cam_z := - (box.size.z * 0.5 + 4.5) if model_faces_backwards else (box.size.z * 0.5 + 4.5)
	car_cam.position = Vector3(0, box.size.y + 1.8, cam_z)
	if model_faces_backwards:
		car_cam.rotation_degrees = Vector3(-14, 180, 0)
	else:
		car_cam.rotation_degrees = Vector3(-14, 0, 0)
	car_cam.current = false
	add_child(car_cam)

	# Spawn lightweight visible NPC driver inside the cabin
	_build_npc_driver(box.size)
	# Build glowing headlights & reactive brake lights (zero shadow cost!)
	_build_vehicle_lights(box.size)
	# Drift particles are built lazily only when the player enters this car

	# Attach automatic WheelRotator so all 4 tires spin and front wheels steer!
	var rotator := WheelRotator.new()
	rotator.name = "WheelRotator"
	rotator.model_faces_backwards = model_faces_backwards
	add_child(rotator)

	if not is_instance_valid(dmg_sys):
		dmg_sys = VehicleDamageSystem.new()
		dmg_sys.name = "VehicleDamageSystem"
		add_child(dmg_sys)
		dmg_sys.setup(self, 280.0)
	last_pos_check = global_position

func set_parked_for_player(owner_player: Node3D = null):
	has_npc_driver = false
	is_phone_spawned = true
	if is_instance_valid(owner_player):
		player = owner_player
	if is_instance_valid(npc_driver_visual):
		npc_driver_visual.queue_free()
		npc_driver_visual = null

func _build_npc_driver(size: Vector3):
	npc_driver_visual = Node3D.new()
	npc_driver_visual.name = "NPCDriver"
	var shirt_colors := [Color(0.85, 0.2, 0.2), Color(0.2, 0.45, 0.85), Color(0.2, 0.75, 0.35), Color(0.9, 0.7, 0.15), Color(0.65, 0.25, 0.85)]
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.86, 0.68, 0.54)
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_colors[randi() % shirt_colors.size()]

	var torso := MeshInstance3D.new()
	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.38, 0.45, 0.24)
	torso.mesh = torso_mesh
	torso.material_override = shirt_mat
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	npc_driver_visual.add_child(torso)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.15
	head_mesh.height = 0.3
	head_mesh.radial_segments = 8
	head_mesh.rings = 4
	head.mesh = head_mesh
	head.material_override = skin_mat
	head.position = Vector3(0, 0.36, 0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	npc_driver_visual.add_child(head)

	var seat_x := -size.x * 0.22
	var seat_y := size.y * 0.55
	var seat_z := size.z * 0.05 if model_faces_backwards else -size.z * 0.05
	npc_driver_visual.position = Vector3(seat_x, seat_y, seat_z)
	add_child(npc_driver_visual)

func _build_vehicle_lights(size: Vector3):
	var front_z := (size.z * 0.5) if model_faces_backwards else -(size.z * 0.5)
	var rear_z := -front_z
	var light_y := clampf(size.y * 0.35, 0.45, 1.0)
	var light_x := size.x * 0.36

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.96, 0.8)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.75)
	head_mat.emission_energy_multiplier = 3.0
	head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	brakelight_mat = StandardMaterial3D.new()
	brakelight_mat.albedo_color = Color(0.5, 0.02, 0.02)
	brakelight_mat.emission_enabled = true
	brakelight_mat.emission = Color(1.0, 0.05, 0.05)
	brakelight_mat.emission_energy_multiplier = 0.8
	brakelight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.28, 0.14, 0.08)

	for sx in [-1.0, 1.0]:
		var hl := MeshInstance3D.new()
		hl.mesh = lamp_mesh
		hl.material_override = head_mat
		hl.position = Vector3(sx * light_x, light_y, front_z)
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hl)
		headlights.append(hl)

		var bl := MeshInstance3D.new()
		bl.mesh = lamp_mesh
		bl.material_override = brakelight_mat
		bl.position = Vector3(sx * light_x, light_y, rear_z)
		bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bl)
		brakelights.append(bl)

func _build_drift_particles(size: Vector3):
	drift_particles = CPUParticles3D.new()
	drift_particles.name = "DriftSmoke"
	drift_particles.emitting = false
	drift_particles.amount = 16
	drift_particles.lifetime = 0.55
	drift_particles.local_coords = false
	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.22
	smoke_mesh.height = 0.44
	smoke_mesh.radial_segments = 6
	smoke_mesh.rings = 3
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.85, 0.85, 0.85, 0.45)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mesh.material = smat
	drift_particles.mesh = smoke_mesh
	drift_particles.direction = Vector3(0, 1, 0)
	drift_particles.spread = 35.0
	drift_particles.initial_velocity_min = 1.0
	drift_particles.initial_velocity_max = 2.5
	drift_particles.gravity = Vector3(0, 1.5, 0)
	var rear_z := -(size.z * 0.42) if model_faces_backwards else (size.z * 0.42)
	drift_particles.position = Vector3(0, 0.25, rear_z)
	add_child(drift_particles)

func _find_local_player():
	var current_map := get_tree().current_scene
	if not current_map: return
	var local_id := str(multiplayer.get_unique_id())
	player = current_map.find_child(local_id, true, false)
	if not is_instance_valid(player):
		player = current_map.find_child("Player", true, false)
	if is_instance_valid(player):
		player_cam = player.find_child("Camera3D", true, false)
		horn_btn = player.find_child("HornBtn", true, false)
		light_btn = player.find_child("LightBtn", true, false)
		speed_label = player.find_child("SpeedLabel", true, false)
		camera_btn = player.find_child("CameraBtn", true, false)

func _physics_process(delta: float):
	if not is_inside_tree(): return
	if interact_cooldown > 0.0: interact_cooldown -= delta
	if ram_cooldown > 0.0: ram_cooldown -= delta

	if not is_instance_valid(player):
		_find_local_player()

	var fun_node: Node = player.get("fun_manager") if is_instance_valid(player) else null
	var grav_mult: float = float(fun_node.get_gravity_multiplier()) if (is_instance_valid(fun_node) and fun_node.has_method("get_gravity_multiplier")) else 1.0
	if not is_on_floor():
		velocity.y -= gravity * grav_mult * delta
		if is_player_driven:
			airtime_accum += delta
	else:
		if is_player_driven and airtime_accum >= 0.7 and is_instance_valid(fun_node) and fun_node.has_method("register_airtime"):
			fun_node.register_airtime(airtime_accum)
		airtime_accum = 0.0
		velocity.y = minf(velocity.y, 0.0)

	# Check player hijack / exit input
	var player_close := false
	if not is_destroyed and is_instance_valid(player) and player.visible:
		if global_position.distance_to(player.global_position) < 6.0:
			player_close = true

	if Input.is_action_just_pressed("ui_accept") and (is_player_driven or player_close) and interact_cooldown <= 0.0:
		interact_cooldown = 0.5
		if is_player_driven:
			_exit_car()
		elif not is_destroyed:
			_enter_car()

	if is_destroyed:
		velocity.x = move_toward(velocity.x, 0.0, braking * delta)
		velocity.z = move_toward(velocity.z, 0.0, braking * delta)
		move_and_slide()
		return

	if is_player_driven:
		_process_player_driving(delta)
	elif has_npc_driver:
		_process_ai_driving(delta)
	else:
		current_forward_speed = move_toward(current_forward_speed, 0.0, braking * delta)
		velocity.x = move_toward(velocity.x, 0.0, braking * delta)
		velocity.z = move_toward(velocity.z, 0.0, braking * delta)
		_set_brakelights(false)
		if drift_particles: drift_particles.emitting = false

	move_and_slide()

func _enter_car():
	is_player_driven = true
	var was_npc_driven: bool = has_npc_driver
	if has_npc_driver:
		has_npc_driver = false
		if is_instance_valid(npc_driver_visual):
			npc_driver_visual.queue_free()
		_eject_npc_driver()
		# Grand Theft Auto: instant wanted star + Hijack Struggle QTE!
		if is_instance_valid(player):
			var fun_h: Node = player.get("fun_manager")
			if is_instance_valid(fun_h) and fun_h.has_method("register_event"):
				fun_h.register_event("hijack", 180, "🚗 HIJACK!")
			if player.has_method("rpc_add_star"):
				player.rpc("rpc_add_star")
		if is_instance_valid(player):
			var qte = player.get("qte_manager")
			if is_instance_valid(qte) and qte.has_method("start_qte"):
				qte.start_qte(
					"CAR HIJACK!",
					"🔥 YANK & BOOST!",
					3,
					2.5,
					func(): current_forward_speed = top_speed * 1.15,
					func(): current_forward_speed = 0.0
				)

	if not is_instance_valid(drift_particles):
		_build_drift_particles(car_bounds.size)
	if is_instance_valid(player_cam): player_cam.current = false
	if is_instance_valid(car_cam): car_cam.make_current()
	if is_instance_valid(speed_label): speed_label.visible = true
	if is_instance_valid(light_btn): light_btn.visible = true

	if is_instance_valid(player):
		player.set("current_car", self)
		if player.has_method("set_driving_ui"):
			player.set_driving_ui(true)
		player.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
		player.visible = false
		player.global_position = Vector3(0, 5000, 0)

func _eject_npc_driver():
	var npc_scene = load("res://npc.tscn")
	if not npc_scene or not get_parent(): return
	var ejected = npc_scene.instantiate()
	get_parent().add_child(ejected)
	var side_pos := to_global(Vector3(-2.5, 0.5, 0))
	ejected.global_position = side_pos
	if ejected.has_method("take_damage"):
		# Trigger their flee animation/state without killing them
		ejected.take_damage(1.0)

func _exit_car():
	if not is_player_driven: return
	is_player_driven = false
	if is_instance_valid(car_cam): car_cam.current = false
	if is_instance_valid(speed_label): speed_label.visible = false
	if is_instance_valid(light_btn): light_btn.visible = false
	if drift_particles: drift_particles.emitting = false

	if is_instance_valid(player):
		player.set("current_car", null)
		player.set_deferred("process_mode", Node.PROCESS_MODE_INHERIT)
		player.visible = true
		if player.has_method("set_driving_ui"):
			player.set_driving_ui(false)
		var eject_pos := to_global(Vector3(3.0, 0.0, 0.0))
		eject_pos.y = global_position.y + 1.0
		player.global_position = eject_pos
		var exit_spd: float = absf(current_forward_speed)
		if exit_spd > 16.0:
			var fwd_ej: Vector3 = global_transform.basis.z.normalized()
			if not model_faces_backwards:
				fwd_ej = -fwd_ej
			player.velocity = fwd_ej * minf(exit_spd * 0.75, 28.0) + Vector3(0.0, 10.5, 0.0)
			var fun_ej: Node = player.get("fun_manager")
			if is_instance_valid(fun_ej):
				if fun_ej.has_method("grant_fall_safety"):
					fun_ej.grant_fall_safety(3.5)
				if fun_ej.has_method("register_event"):
					fun_ej.register_event("stunt", 150, "🪂 STUNT EJECT!")
		else:
			player.velocity = Vector3.ZERO
		if "last_y_velocity" in player:
			player.last_y_velocity = 0.0
		if is_instance_valid(player_cam):
			player_cam.make_current()

func _exit_tree():
	if is_player_driven:
		_exit_car()

func _process_player_driving(delta: float):
	var gas := Input.get_axis("ui_down", "ui_up")
	var steer := Input.get_axis("ui_right", "ui_left")
	var fun_drv: Node = player.get("fun_manager") if is_instance_valid(player) else null
	var nitro_on: bool = is_instance_valid(fun_drv) and fun_drv.has_method("is_nitro_active") and bool(fun_drv.is_nitro_active())
	if is_instance_valid(fun_drv) and fun_drv.has_method("consume_hop_request") and bool(fun_drv.consume_hop_request()):
		velocity.y = 12.5
		rotation.x = 0.0
		rotation.z = 0.0
		fun_drv.trigger_shake(0.12, 0.12)

	var eff_top: float = top_speed * 1.6 if nitro_on else top_speed
	var eff_acc: float = acceleration * 2.2 if nitro_on else acceleration

	var is_braking := false
	if gas > 0.0 or nitro_on:
		var drive_in: float = 1.0 if nitro_on else gas
		if current_forward_speed < -0.1:
			current_forward_speed = move_toward(current_forward_speed, 0.0, braking * 2.0 * delta)
			is_braking = true
		else:
			current_forward_speed = move_toward(current_forward_speed, drive_in * eff_top, eff_acc * delta)
	elif gas < 0.0:
		if current_forward_speed > 0.1:
			current_forward_speed = move_toward(current_forward_speed, 0.0, braking * 2.0 * delta)
			is_braking = true
		else:
			current_forward_speed = move_toward(current_forward_speed, gas * (top_speed * 0.45), acceleration * delta)
	else:
		current_forward_speed = move_toward(current_forward_speed, 0.0, braking * 0.6 * delta)

	_set_brakelights(is_braking)

	var visual_speed := absf(current_forward_speed)
	if is_instance_valid(speed_label):
		speed_label.text = str(int(visual_speed * 3.6)) + " KM/H"

	# Dynamic FOV speed boost for cooler driving feel
	if is_instance_valid(car_cam):
		var target_fov := clampf(72.0 + (visual_speed * 0.65), 72.0, 94.0)
		car_cam.fov = lerpf(car_cam.fov, target_fov, 5.0 * delta)

	var dmg_pull: float = dmg_sys.steering_pull if is_instance_valid(dmg_sys) else 0.0
	var dmg_spd_mult: float = dmg_sys.speed_penalty if is_instance_valid(dmg_sys) else 1.0
	current_forward_speed = clampf(current_forward_speed, -top_speed * 0.45 * dmg_spd_mult, eff_top * dmg_spd_mult)
	# Speed-gated, effortful steering: zero turn at standstill, ramps smoothly with speed
	var speed_gate: float = clampf((visual_speed - 1.2) / 5.5, 0.0, 1.0)
	var high_spd_weight: float = clampf(1.0 - (visual_speed / maxf(top_speed * 1.3, 1.0)) * 0.45, 0.42, 1.0)
	var target_steer_rate: float = (steer + dmg_pull * 0.35) * steering_speed * speed_gate * high_spd_weight
	current_steering = lerpf(current_steering, target_steer_rate, 2.2 * delta)
	if visual_speed > 1.2:
		var dir_flip := 1.0 if current_forward_speed > 0.0 else -1.0
		rotation.y += current_steering * delta * dir_flip
	if is_instance_valid(car_visual_root):
		var target_roll: float = -steer * clampf(visual_speed / 24.0, 0.0, 1.0) * 0.095
		var target_pitch: float = (-0.045 if is_braking else (0.032 if gas > 0.1 else 0.0))
		car_visual_root.rotation.z = lerpf(car_visual_root.rotation.z, target_roll, 7.0 * delta)
		car_visual_root.rotation.x = lerpf(car_visual_root.rotation.x, target_pitch, 7.0 * delta)

	var forward_dir := global_transform.basis.z.normalized()
	if not model_faces_backwards:
		forward_dir = -forward_dir

	var target_vel := forward_dir * current_forward_speed
	velocity.x = lerpf(velocity.x, target_vel.x, drift_grip * delta)
	velocity.z = lerpf(velocity.z, target_vel.z, drift_grip * delta)

	var is_drifting: bool = (visual_speed > 10.0 and absf(steer) > 0.4)
	if drift_particles:
		drift_particles.emitting = is_drifting
	if is_drifting and visual_speed > 14.0 and is_instance_valid(player):
		var qte = player.get("qte_manager")
		if is_instance_valid(qte) and qte.has_method("start_qte"):
			qte.start_qte(
				"DRIFT OVERDRIVE!",
				"⚡ NITRO BOOST!",
				1,
				1.8,
				func(): current_forward_speed = top_speed * 1.35
			)

	# Hit-and-run damage
	if ram_cooldown <= 0.0 and visual_speed > 6.0:
		var ram_boosted: bool = nitro_on or (is_instance_valid(fun_drv) and fun_drv.has_method("is_invincible_rammer") and bool(fun_drv.is_invincible_rammer()))
		for i in get_slide_collision_count():
			var victim = get_slide_collision(i).get_collider()
			if victim and victim != self and victim.has_method("take_damage"):
				var ram_dmg: float = 350.0 if ram_boosted else 150.0
				if victim.has_method("launch_ragdoll"):
					victim.launch_ragdoll(forward_dir * maxf(visual_speed * 1.45, 16.0) + Vector3(0.0, 11.0, 0.0))
				elif victim.has_method("rpc_trigger_ragdoll") and victim != player:
					victim.rpc("rpc_trigger_ragdoll", forward_dir * maxf(visual_speed * 1.45, 16.0) + Vector3(0.0, 11.0, 0.0))
				elif ram_boosted and victim is CharacterBody3D:
					(victim as CharacterBody3D).velocity += forward_dir * 28.0 + Vector3(0.0, 13.0, 0.0)
				victim.take_damage(ram_dmg)
				if ram_boosted and is_instance_valid(fun_drv) and fun_drv.has_method("register_event"):
					fun_drv.register_event("wreck", 200, "💥 NITRO RAM!")
					fun_drv.trigger_shake(0.24, 0.18)
				ram_cooldown = 0.45
				break

func _process_ai_driving(delta: float):
	if not is_instance_valid(traffic_manager) or target_waypoint_idx < 0:
		return

	var target_pos: Vector3 = traffic_manager.get_waypoint_pos(target_waypoint_idx)
	var to_target := target_pos - global_position
	to_target.y = 0.0
	var dist := to_target.length()

	if dist < 4.5:
		var next_wp: int = traffic_manager.get_next_waypoint(target_waypoint_idx, current_waypoint_idx)
		prev_waypoint_idx = current_waypoint_idx
		current_waypoint_idx = target_waypoint_idx
		target_waypoint_idx = next_wp
		target_pos = traffic_manager.get_waypoint_pos(target_waypoint_idx)
		to_target = target_pos - global_position
		to_target.y = 0.0
		dist = to_target.length()

	# Throttled forward obstacle sensor (4Hz instead of 60Hz for mobile FPS)
	obstacle_check_timer -= delta
	if obstacle_check_timer <= 0.0:
		obstacle_check_timer = 0.25
		cached_blocked = _is_obstacle_ahead()
	var blocked: bool = cached_blocked
	var desired_speed: float = 0.0 if blocked else cruise_speed

	# Slow down slightly for sharp turns
	var forward_dir := global_transform.basis.z.normalized()
	if not model_faces_backwards:
		forward_dir = -forward_dir

	if dist > 0.1:
		var desired_dir := to_target / dist
		var target_yaw := atan2(desired_dir.x, desired_dir.z) if model_faces_backwards else atan2(-desired_dir.x, -desired_dir.z)
		var angle_diff := wrapf(target_yaw - rotation.y, -PI, PI)
		ai_steer_angle = clampf(angle_diff, -0.45, 0.45)
		if absf(angle_diff) > 0.6:
			desired_speed = minf(desired_speed, cruise_speed * 0.55)
		if absf(current_forward_speed) > 0.5:
			rotation.y = lerp_angle(rotation.y, target_yaw, 2.0 * delta)

	var rate := braking if desired_speed < current_forward_speed else acceleration
	current_forward_speed = move_toward(current_forward_speed, desired_speed, rate * delta)
	_set_brakelights(blocked or desired_speed < current_forward_speed - 1.5)

	velocity.x = forward_dir.x * current_forward_speed
	velocity.z = forward_dir.z * current_forward_speed

	# Unstuck check: NEVER despawn near the player! Only recycle if wedged far away.
	if blocked:
		stuck_timer = 0.0
		last_pos_check = global_position
	else:
		stuck_timer += delta
		if stuck_timer >= 8.0:
			stuck_timer = 0.0
			if global_position.distance_to(last_pos_check) < 0.6:
				var active_cam: Camera3D = get_viewport().get_camera_3d()
				var cam_dist: float = global_position.distance_to(active_cam.global_position) if active_cam else 999.0
				if cam_dist > 55.0:
					queue_free()
					return
			last_pos_check = global_position

func _is_obstacle_ahead() -> bool:
	var space_state := get_world_3d().direct_space_state
	if not space_state: return false
	var forward := global_transform.basis.z.normalized()
	if not model_faces_backwards:
		forward = -forward
	var origin := global_position + Vector3(0, 0.9, 0) + forward * (car_bounds.size.z * 0.5 + 0.3)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * 8.5)
	query.exclude = [self.get_rid()]
	var hit := space_state.intersect_ray(query)
	if hit and hit.collider:
		if hit.collider is CharacterBody3D or hit.collider is VehicleBody3D or hit.collider is RigidBody3D:
			return true
	return false

func _set_brakelights(bright: bool):
	if brakelight_mat:
		brakelight_mat.emission_energy_multiplier = 4.5 if bright else 0.8

func take_damage(amount: float):
	take_damage_at(amount, global_position + Vector3(0.0, 0.8, 0.0))

func take_damage_at(amount: float, hit_pos: Vector3):
	if is_destroyed: return
	if is_instance_valid(dmg_sys):
		dmg_sys.apply_damage(amount, hit_pos)
		health = dmg_sys.hp
		if dmg_sys.is_exploded:
			is_destroyed = true
			if is_player_driven:
				_exit_car()
			get_tree().create_timer(7.0).timeout.connect(func(): if is_instance_valid(self): queue_free())
	else:
		health -= amount
		if health <= 0.0:
			is_destroyed = true
			if is_player_driven: _exit_car()
			queue_free()

@rpc("any_peer", "call_local")
func set_car_color(new_color: Color):
	for m in find_children("*", "MeshInstance3D", true, false):
		var ln := m.name.to_lower()
		if "tire" in ln or "wheel" in ln: continue
		if m.mesh and m.mesh.get_surface_count() > 0:
			var material := StandardMaterial3D.new()
			material.albedo_color = new_color
			m.set_surface_override_material(0, material)
