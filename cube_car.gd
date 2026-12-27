extends VehicleBody3D

@export var horsepower: float = 240.0
@export var max_steering: float = 0.34

@onready var car_cam = $Camera3D
@onready var interior_cam = $InteriorCam
@onready var horn = $HornSound
@onready var engine_sound = $EngineSound
@onready var left_light = $LeftHeadlight
@onready var right_light = $RightHeadlight

var player
var player_cam
var horn_btn
var light_btn
var speed_label
var camera_btn

var in_car = false
var interact_cooldown = 0.0
var is_third_person = true
var health: float = 150.0
var is_destroyed: bool = false

func _ready():
	if car_cam: car_cam.far = 180.0
	if interior_cam: interior_cam.far = 180.0
	if left_light:
		left_light.visible = false
		left_light.shadow_enabled = false
	if right_light:
		right_light.visible = false
		right_light.shadow_enabled = false
	if not has_node("WheelRotator"):
		var wr := WheelRotator.new()
		wr.name = "WheelRotator"
		add_child(wr)
	
	# Setup Hit-and-Run Damage!
	contact_monitor = true
	max_contacts_reported = 5
	body_entered.connect(_on_impact)

	_find_local_player()
	
	# Force the car to sleep on boot instead of jittering
	engine_force = 0
	steering = 0

func _process(delta):
	if not is_inside_tree(): return
	
	# Fallback just in case the player was dynamically spawned
	if not is_instance_valid(player):
		_find_local_player()
	elif not is_instance_valid(player_cam):
		player_cam = player.find_child("Camera3D", true, false)

	if interact_cooldown > 0:
		interact_cooldown -= delta
		
	if Input.is_action_just_pressed("ui_accept") and interact_cooldown <= 0:
		interact_cooldown = 0.5
		if in_car:
			_exit_car()
		elif not is_destroyed and is_instance_valid(player) and player.visible and global_position.distance_to(player.global_position) < 5.0:
			in_car = true
			if is_instance_valid(player_cam): player_cam.current = false
			if car_cam: car_cam.rotation = Vector3.ZERO
			if interior_cam: interior_cam.rotation = Vector3.ZERO
			
			if is_instance_valid(horn_btn): horn_btn.visible = true
			if is_instance_valid(light_btn): light_btn.visible = true
			if is_instance_valid(speed_label): speed_label.visible = true
			if is_instance_valid(camera_btn): camera_btn.visible = true
			
			if is_third_person and car_cam:
				car_cam.current = true
			elif interior_cam:
				interior_cam.current = true
			
			player.set("current_car", self)
			if player.has_method("set_driving_ui"):
				player.set_driving_ui(true)
			player.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
			player.visible = false
			# Keep player high above map instead of -1000 (which triggers the Backrooms void net!)
			player.global_position = Vector3(0, 5000, 0)
				
	if in_car and Input.is_action_just_pressed("ui_focus_next"):
		is_third_person = !is_third_person
		if car_cam: car_cam.current = is_third_person
		if interior_cam: interior_cam.current = !is_third_person
		
	if in_car and Input.is_action_just_pressed("ui_page_up"):
		if horn: horn.play()
		
	if in_car and Input.is_action_just_pressed("ui_home"):
		if left_light: left_light.visible = !left_light.visible
		if right_light: right_light.visible = !right_light.visible

func _physics_process(delta):
	if not is_inside_tree(): return

	var current_speed = linear_velocity.length()
	
	if in_car:
		if speed_label:
			speed_label.text = str(int(current_speed * 3.6)) + " KM/H"
		
		var gas_input = Input.get_axis("ui_up", "ui_down")
		var target_engine = gas_input * horsepower
		var speed_gate: float = clampf((current_speed - 1.0) / 5.0, 0.0, 1.0)
		var target_steer = Input.get_axis("ui_right", "ui_left") * max_steering * speed_gate
		
		if engine_sound:
			var target_pitch = 1.0 + (current_speed / 15.0) + (abs(gas_input) * 0.8)
			target_pitch = clamp(target_pitch, 1.0, 3.0)
			engine_sound.pitch_scale = lerp(engine_sound.pitch_scale, target_pitch, 8.0 * delta)
		
		engine_force = lerp(engine_force, target_engine, 2.4 * delta)
		steering = lerp(steering, target_steer, 2.0 * delta)
	else:
		# INSTANTLY CUT POWER. LET THE PHYSICS ENGINE SLEEP.
		engine_force = 0
		steering = 0

# ==========================================
#         HIT AND RUN SYSTEM
# ==========================================
func _on_impact(body):
	var speed = linear_velocity.length()
	
	# If moving faster than ~10mph, crush whatever we hit
	if speed > 4.0:
		var damage = speed * 15.0 # Example: 20m/s speed = 300 damage
		
		if body.has_method("take_damage"): body.take_damage(damage)
		elif body.has_method("TakeDamage"): body.TakeDamage(damage)
		elif "health" in body:
			body.health -= damage
			if body.health <= 0 and body.has_method("die"): body.die()

func _find_local_player():
	var root = get_tree().root
	var current_map = get_tree().current_scene
	var local_id = str(multiplayer.get_unique_id())
	if current_map:
		player = current_map.find_child(local_id, true, false)
	if not is_instance_valid(player):
		player = root.find_child("Player", true, false)
	if not is_instance_valid(player):
		player = root.find_child("CharacterBody3D", true, false)
	if is_instance_valid(player):
		player_cam = player.find_child("Camera3D", true, false)
		horn_btn = player.find_child("HornBtn", true, false)
		light_btn = player.find_child("LightBtn", true, false)
		speed_label = player.find_child("SpeedLabel", true, false)
		camera_btn = player.find_child("CameraBtn", true, false)
	if not is_instance_valid(horn_btn): horn_btn = root.find_child("HornBtn", true, false)
	if not is_instance_valid(light_btn): light_btn = root.find_child("LightBtn", true, false)
	if not is_instance_valid(speed_label): speed_label = root.find_child("SpeedLabel", true, false)
	if not is_instance_valid(camera_btn): camera_btn = root.find_child("CameraBtn", true, false)

func _exit_car():
	if not in_car: return
	in_car = false
	if car_cam: car_cam.current = false
	if interior_cam: interior_cam.current = false
	if is_instance_valid(horn_btn): horn_btn.visible = false
	if is_instance_valid(light_btn): light_btn.visible = false
	if is_instance_valid(speed_label): speed_label.visible = false
	if is_instance_valid(camera_btn): camera_btn.visible = false
	engine_force = 0.0
	steering = 0.0
	if is_instance_valid(player):
		player.set("current_car", null)
		player.set_deferred("process_mode", Node.PROCESS_MODE_INHERIT)
		player.visible = true
		if player.has_method("set_driving_ui"):
			player.set_driving_ui(false)
		var eject_pos = to_global(Vector3(3, 0, 0))
		eject_pos.y = global_position.y + 1.0
		player.global_position = eject_pos
		player.velocity = Vector3.ZERO
		if "last_y_velocity" in player:
			player.last_y_velocity = 0.0
		if is_instance_valid(player_cam):
			player_cam.make_current()

func _exit_tree():
	if in_car:
		_exit_car()

func take_damage(amount):
	rpc("rpc_take_car_damage", amount)

@rpc("any_peer", "call_local")
func rpc_take_car_damage(amount):
	if is_destroyed: return
	health -= amount
	if health <= 0:
		is_destroyed = true
		if in_car:
			_exit_car()
		apply_central_impulse(Vector3.UP * 400.0 * mass)
		var meshes = find_children("*", "MeshInstance3D", true, false)
		var burnt_mat = StandardMaterial3D.new()
		burnt_mat.albedo_color = Color(0.15, 0.15, 0.15)
		burnt_mat.roughness = 1.0
		for m in meshes:
			m.material_override = burnt_mat

@rpc("any_peer", "call_local")
func set_car_color(new_color: Color):
	var meshes = find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if m.mesh and m.mesh.get_surface_count() > 0 and ("body" in m.name.to_lower() or "mesh" in m.name.to_lower()):
			var material = StandardMaterial3D.new()
			material.albedo_color = new_color
			m.set_surface_override_material(0, material)
