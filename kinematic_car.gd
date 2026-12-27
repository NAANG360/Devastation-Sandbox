extends CharacterBody3D

@export var top_speed: float = 19.5
@export var acceleration: float = 6.0
@export var braking: float = 22.0
@export var steering_speed: float = 1.15
@export var drift_grip: float = 4.6 
@export var model_faces_backwards: bool = false

@onready var car_cam = get_node_or_null("Camera3D")
@onready var interior_cam = get_node_or_null("InteriorCam")
@onready var horn = get_node_or_null("HornSound")
@onready var engine_sound = get_node_or_null("EngineSound")
@onready var left_light = get_node_or_null("LeftHeadlight")
@onready var right_light = get_node_or_null("RightHeadlight")

var player = null
var player_cam = null

var horn_btn = null
var light_btn = null
var speed_label = null
var camera_btn = null

var in_car = false
var interact_cooldown = 0.0
var is_third_person = true
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

var current_forward_speed: float = 0.0 
var current_steering: float = 0.0

var health: float = 300.0
var dmg_sys: VehicleDamageSystem = null
var is_destroyed: bool = false
var ram_cooldown: float = 0.0
var airtime_accum: float = 0.0
var drift_particles: CPUParticles3D = null

func _ready():
	if car_cam:
		car_cam.current = false
		car_cam.far = 180.0
	if interior_cam:
		interior_cam.current = false
		interior_cam.far = 180.0
	if left_light:
		left_light.visible = false
		left_light.shadow_enabled = false
	if right_light:
		right_light.visible = false
		right_light.shadow_enabled = false
	if not has_node("WheelRotator"):
		var wr := WheelRotator.new()
		wr.name = "WheelRotator"
		wr.model_faces_backwards = model_faces_backwards
		add_child(wr)
	_setup_drift_smoke()
	dmg_sys = VehicleDamageSystem.new()
	dmg_sys.name = "VehicleDamageSystem"
	add_child(dmg_sys)
	dmg_sys.setup(self, 300.0)

func _physics_process(delta):
	if not is_inside_tree(): return
	
	# =========================================================
	# MULTIPLAYER FIX: ONLY LOOK FOR *YOUR* LOCAL PLAYER & UI!
	# =========================================================
	if not is_instance_valid(player):
		var local_id = multiplayer.get_unique_id()
		var current_map = get_tree().current_scene
		if current_map:
			player = current_map.find_child(str(local_id), true, false)
			if player: 
				player_cam = player.find_child("Camera3D", true, false)
				horn_btn = player.find_child("HornBtn", true, false)
				light_btn = player.find_child("LightBtn", true, false)
				speed_label = player.find_child("SpeedLabel", true, false)
				camera_btn = player.find_child("CameraBtn", true, false)
	
	if interact_cooldown > 0: interact_cooldown -= delta
	if ram_cooldown > 0: ram_cooldown -= delta
	
	var fun_node: Node = player.get("fun_manager") if is_instance_valid(player) else null
	var grav_mult: float = float(fun_node.get_gravity_multiplier()) if (is_instance_valid(fun_node) and fun_node.has_method("get_gravity_multiplier")) else 1.0
	if not is_on_floor():
		velocity.y -= gravity * grav_mult * delta
		if in_car:
			airtime_accum += delta
	else:
		if in_car and airtime_accum >= 0.7 and is_instance_valid(fun_node) and fun_node.has_method("register_airtime"):
			fun_node.register_airtime(airtime_accum)
		airtime_accum = 0.0
		
	var player_close = false
	if not is_destroyed and is_instance_valid(player) and player.visible and global_position.distance_to(player.global_position) < 15.0:
		player_close = true
		
	if Input.is_action_just_pressed("ui_accept") and (in_car or player_close) and interact_cooldown <= 0:
		interact_cooldown = 0.5
		if in_car:
			_exit_car()
		elif not is_destroyed:
			in_car = true
			if player_cam: player_cam.current = false
			
			if horn_btn: horn_btn.visible = true
			if light_btn: light_btn.visible = true
			if speed_label: speed_label.visible = true
			if camera_btn: camera_btn.visible = true
			
			if is_third_person and car_cam: car_cam.current = true
			elif interior_cam: interior_cam.current = true
			
			if player:
				player.set("current_car", self) # Connect the car for the phone spray app!
				if player.has_method("set_driving_ui"):
					player.set_driving_ui(true)
				
				player.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
				player.visible = false
				player.global_position = Vector3(0, 5000, 0)
				
	var visual_speed = abs(current_forward_speed)
				
	if in_car:
		if speed_label: speed_label.text = str(int(visual_speed * 3.6)) + " KM/H"
		
		if Input.is_action_just_pressed("ui_focus_next"):
			is_third_person = !is_third_person
			if car_cam: car_cam.current = is_third_person
			if interior_cam: interior_cam.current = !is_third_person
			
		if Input.is_action_just_pressed("ui_page_up") and horn: horn.play()
		if Input.is_action_just_pressed("ui_home"):
			if left_light: left_light.visible = !left_light.visible
			if right_light: right_light.visible = !right_light.visible

		var gas = Input.get_axis("ui_down", "ui_up") 
		var steer = Input.get_axis("ui_right", "ui_left") 
		var nitro_on: bool = is_instance_valid(fun_node) and fun_node.has_method("is_nitro_active") and bool(fun_node.is_nitro_active())
		if is_instance_valid(fun_node) and fun_node.has_method("consume_hop_request") and bool(fun_node.consume_hop_request()):
			velocity.y = 13.0
			rotation.x = 0.0
			rotation.z = 0.0
			fun_node.trigger_shake(0.12, 0.12)
		var eff_top: float = top_speed * 1.6 if nitro_on else top_speed
		var eff_acc: float = acceleration * 2.2 if nitro_on else acceleration
		
		if gas > 0 or nitro_on: 
			var drive_in: float = 1.0 if nitro_on else gas
			if current_forward_speed < -0.1: current_forward_speed = move_toward(current_forward_speed, 0.0, braking * 2.0 * delta)
			else: current_forward_speed = move_toward(current_forward_speed, drive_in * eff_top, eff_acc * delta)
		elif gas < 0: 
			if current_forward_speed > 0.1: current_forward_speed = move_toward(current_forward_speed, 0.0, braking * 2.0 * delta)
			else: current_forward_speed = move_toward(current_forward_speed, gas * (top_speed / 2.0), acceleration * delta)
		else: 
			current_forward_speed = move_toward(current_forward_speed, 0.0, braking * delta)

		var speed_gate: float = clampf((visual_speed - 1.2) / 5.5, 0.0, 1.0)
		var target_steering = steer * steering_speed * speed_gate
		current_steering = lerp(current_steering, target_steering, 2.1 * delta)

		if engine_sound:
			if not engine_sound.playing: engine_sound.play()
			var target_pitch = 1.0 + (visual_speed / 20.0)
			if gas != 0: target_pitch += 0.8
			engine_sound.pitch_scale = clamp(lerp(engine_sound.pitch_scale, target_pitch, 8.0 * delta), 1.0, 3.5)
		
		if visual_speed > 1.2:
			var direction_flip = 1.0 if current_forward_speed > 0 else -1.0
			rotation.y += current_steering * delta * direction_flip
			
		var forward_dir = global_transform.basis.z.normalized()
		if not model_faces_backwards: forward_dir = -forward_dir 
			
		var target_velocity = forward_dir * current_forward_speed
		velocity.x = lerp(velocity.x, target_velocity.x, drift_grip * delta)
		velocity.z = lerp(velocity.z, target_velocity.z, drift_grip * delta)
		if is_instance_valid(car_cam):
			car_cam.fov = lerpf(car_cam.fov, clampf(72.0 + visual_speed * 0.7, 72.0, 95.0), 5.0 * delta)
		var is_drifting: bool = (visual_speed > 10.0 and absf(steer) > 0.35)
		if is_instance_valid(drift_particles):
			drift_particles.emitting = is_drifting
		if is_drifting and visual_speed > 14.0 and is_instance_valid(player):
			var qte = player.get("qte_manager")
			if is_instance_valid(qte) and qte.has_method("start_qte"):
				qte.start_qte(
					"DRIFT OVERDRIVE!",
					"⚡ NITRO BOOST!",
					1,
					1.8,
					func(): current_forward_speed = top_speed * 1.3
				)
		
		if ram_cooldown <= 0.0:
			var ram_boosted: bool = nitro_on or (is_instance_valid(fun_node) and fun_node.has_method("is_invincible_rammer") and bool(fun_node.is_invincible_rammer()))
			for i in get_slide_collision_count():
				var collision = get_slide_collision(i)
				var victim = collision.get_collider()
				if victim and visual_speed > 5.0 and victim.has_method("take_damage"):
					if ram_boosted and victim is CharacterBody3D:
						(victim as CharacterBody3D).velocity += forward_dir * 28.0 + Vector3(0.0, 13.0, 0.0)
					victim.take_damage(350.0 if ram_boosted else 200.0)
					if ram_boosted and is_instance_valid(fun_node) and fun_node.has_method("register_event"):
						fun_node.register_event("wreck", 200, "💥 NITRO RAM!")
						fun_node.trigger_shake(0.24, 0.18)
					ram_cooldown = 0.45
					break
				
	else:
		current_forward_speed = move_toward(current_forward_speed, 0.0, braking * delta)
		var forward_dir = global_transform.basis.z.normalized()
		if not model_faces_backwards: forward_dir = -forward_dir
			
		var target_velocity = forward_dir * current_forward_speed
		velocity.x = lerp(velocity.x, target_velocity.x, drift_grip * delta)
		velocity.z = lerp(velocity.z, target_velocity.z, drift_grip * delta)
		
		if engine_sound and engine_sound.playing:
			engine_sound.pitch_scale = lerp(engine_sound.pitch_scale, 1.0, 5.0 * delta)
			
	move_and_slide()

# ==========================================
# DAMAGE LOGIC
# ==========================================
func take_damage_at(amount: float, hit_pos: Vector3):
	if is_instance_valid(dmg_sys):
		dmg_sys.apply_damage(amount, hit_pos)
		health = dmg_sys.hp
		if dmg_sys.is_exploded and not is_destroyed:
			is_destroyed = true
			if in_car: _exit_car()
			get_tree().create_timer(7.0).timeout.connect(func(): if is_instance_valid(self): queue_free())
	else:
		rpc("rpc_take_car_damage", amount)

func take_damage(amount):
	take_damage_at(amount, global_position + Vector3(0.0, 0.8, 0.0))

func _legacy_take_damage_unused(amount):
	rpc("rpc_take_car_damage", amount)

@rpc("any_peer", "call_local")
func rpc_take_car_damage(amount):
	if is_destroyed: return
	health -= amount
	
	if health <= 0:
		is_destroyed = true
		if in_car:
			_exit_car()
		
		if get_tree() and get_tree().current_scene:
			var fun_w: Node = get_tree().current_scene.find_child("SandboxFunManager", true, false)
			if is_instance_valid(fun_w) and fun_w.has_method("register_event"):
				fun_w.register_event("wreck", 250, "🔥 CAR WRECK!")
				fun_w.trigger_shake(0.32, 0.22)
		var pop = create_tween().set_parallel(true)
		pop.tween_property(self, "global_position:y", global_position.y + 8.0, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		pop.tween_property(self, "rotation_degrees:x", rotation_degrees.x + randf_range(90, 180), 0.6)
		pop.tween_property(self, "rotation_degrees:z", rotation_degrees.z + randf_range(-180, 180), 0.6)
		
		var meshes = find_children("*", "MeshInstance3D", true, false)
		for m in meshes:
			var burnt_mat = StandardMaterial3D.new()
			burnt_mat.albedo_color = Color(0.15, 0.15, 0.15) 
			burnt_mat.roughness = 1.0
			m.material_override = burnt_mat

# ==========================================
# PHONE APP PAINT LOGIC
# ==========================================
@rpc("any_peer", "call_local")
func set_car_color(new_color: Color):
	var meshes = find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if m.mesh and m.mesh.get_surface_count() > 0 and ("body" in m.name.to_lower() or "mesh" in m.name.to_lower()):
			var material = StandardMaterial3D.new()
			material.albedo_color = new_color
			m.set_surface_override_material(0, material)

func _exit_car():
	if not in_car: return
	in_car = false
	if car_cam: car_cam.current = false
	if interior_cam: interior_cam.current = false
	if is_instance_valid(horn_btn): horn_btn.visible = false
	if is_instance_valid(light_btn): light_btn.visible = false
	if is_instance_valid(speed_label): speed_label.visible = false
	if is_instance_valid(camera_btn): camera_btn.visible = false
	if is_instance_valid(player):
		player.set("current_car", null)
		player.set_deferred("process_mode", Node.PROCESS_MODE_INHERIT)
		player.visible = true
		if player.has_method("set_driving_ui"):
			player.set_driving_ui(false)
		var eject_pos = to_global(Vector3(3, 0, 0))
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
	if in_car:
		_exit_car()

func _setup_drift_smoke():
	drift_particles = CPUParticles3D.new()
	drift_particles.name = "DriftSmoke"
	drift_particles.emitting = false
	drift_particles.amount = 14
	drift_particles.lifetime = 0.5
	drift_particles.local_coords = false
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.85, 0.85, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	drift_particles.mesh = sm
	drift_particles.direction = Vector3(0, 1, 0)
	drift_particles.spread = 35.0
	drift_particles.initial_velocity_min = 1.0
	drift_particles.initial_velocity_max = 2.5
	drift_particles.gravity = Vector3(0, 1.5, 0)
	drift_particles.position = Vector3(0, 0.25, -1.8 if model_faces_backwards else 1.8)
	add_child(drift_particles)
