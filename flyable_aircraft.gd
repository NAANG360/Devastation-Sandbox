class_name FlyableAircraft
extends CharacterBody3D

# Adapts planes/*.glb (ComPlaneV1/V2/V3, EaglePlane, LightPlane, HelicopterV1/V2)
# into fully flyable aircraft with takeoff, pitch/roll/yaw, boost, rotor/prop animation,
# smoke -> fire -> KABOOM damage, plus the Airport Travel Fly-Away Cinematic!

@export var model_path: String = "res://planes/EaglePlane.glb"
@export var is_helicopter: bool = false
@export var max_air_speed: float = 54.0
@export var cruise_accel: float = 22.0

var pilot: Node3D = null
var pilot_cam: Camera3D = null
var plane_cam: Camera3D = null
var visual_root: Node3D = null
var rotor_nodes: Array[Node3D] = []
var dmg_sys: VehicleDamageSystem = null

var in_aircraft: bool = false
var is_destroyed: bool = false
var interact_cooldown: float = 0.0
var throttle: float = 0.0
var pitch_angle: float = 0.0
var roll_angle: float = 0.0
var hud_label: Label = null

const AIRCRAFT_CATALOG := {
	"eagle": {"path": "res://planes/EaglePlane.glb", "heli": false, "speed": 62.0, "scale": 1.35, "name": "Eagle Stunt Plane"},
	"light": {"path": "res://planes/LightPlane.glb", "heli": false, "speed": 48.0, "scale": 1.4, "name": "Village Crop Duster"},
	"jet1": {"path": "res://planes/ComPlaneV1.glb", "heli": false, "speed": 78.0, "scale": 1.65, "name": "Commercial Jet V1"},
	"jet2": {"path": "res://planes/ComPlaneV2.glb", "heli": false, "speed": 82.0, "scale": 1.65, "name": "Airliner V2"},
	"jet3": {"path": "res://planes/ComPlaneV3.glb", "heli": false, "speed": 74.0, "scale": 1.65, "name": "Cargo Jet V3"},
	"heli1": {"path": "res://planes/HelicopterV1.glb", "heli": true, "speed": 44.0, "scale": 1.45, "name": "City Chopper V1"},
	"heli2": {"path": "res://planes/HelicopterV2.glb", "heli": true, "speed": 52.0, "scale": 1.45, "name": "Attack Chopper V2"}
}

static func spawn_aircraft(parent: Node, key: String, pos: Vector3, yaw_rad: float = 0.0) -> FlyableAircraft:
	var cfg: Dictionary = AIRCRAFT_CATALOG.get(key, AIRCRAFT_CATALOG["eagle"])
	var craft := FlyableAircraft.new()
	craft.name = "Aircraft_" + key + "_" + str(Time.get_ticks_msec())
	craft.model_path = str(cfg["path"])
	craft.is_helicopter = bool(cfg["heli"])
	craft.max_air_speed = float(cfg["speed"])
	craft.set_meta("aircraft_scale", float(cfg["scale"]))
	craft.set_meta("aircraft_label", str(cfg["name"]))
	parent.add_child(craft)
	craft.global_position = pos
	craft.rotation.y = yaw_rad
	return craft

func _ready() -> void:
	add_to_group("vehicles")
	add_to_group("aircraft")

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.2, 2.2, 5.2)
	col.shape = box
	col.position = Vector3(0.0, 1.2, 0.0)
	add_child(col)

	visual_root = Node3D.new()
	visual_root.name = "AircraftVisual"
	add_child(visual_root)

	if ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			var sc: float = float(get_meta("aircraft_scale", 1.4))
			inst.scale = Vector3(sc, sc, sc)
			visual_root.add_child(inst)
			for child in inst.find_children("*", "Node3D", true, false):
				var ln: String = child.name.to_lower()
				if "prop" in ln or "rotor" in ln or "blade" in ln or "fan" in ln:
					rotor_nodes.append(child as Node3D)

	# Floating label so players spot flyable planes easily
	var lbl := Label3D.new()
	lbl.text = "✈️ " + str(get_meta("aircraft_label", "Plane")) + "\n[Enter/Jump to Fly]"
	lbl.position = Vector3(0.0, 3.6, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.modulate = Color(1.0, 0.92, 0.25)
	lbl.outline_size = 6
	add_child(lbl)

	# Chase camera
	plane_cam = Camera3D.new()
	plane_cam.name = "PlaneCamera"
	plane_cam.position = Vector3(0.0, 4.4, 12.5)
	plane_cam.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	plane_cam.far = 360.0
	plane_cam.current = false
	add_child(plane_cam)

	dmg_sys = VehicleDamageSystem.new()
	dmg_sys.name = "VehicleDamageSystem"
	add_child(dmg_sys)
	dmg_sys.setup(self, 360.0)

func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	if interact_cooldown > 0.0:
		interact_cooldown -= delta

	# Spin propellers / rotors when flying or idling
	var spin_rate: float = (26.0 if in_aircraft else 2.5) * delta
	for r in rotor_nodes:
		if is_instance_valid(r):
			if is_helicopter:
				r.rotation.y += spin_rate
			else:
				r.rotation.z += spin_rate

	if not is_instance_valid(pilot):
		var uid := str(multiplayer.get_unique_id())
		if get_tree().current_scene:
			pilot = get_tree().current_scene.find_child(uid, true, false) as Node3D
			if is_instance_valid(pilot):
				pilot_cam = pilot.find_child("Camera3D", true, false) as Camera3D

	var near_pilot: bool = (not is_destroyed and is_instance_valid(pilot) and pilot.visible and global_position.distance_to(pilot.global_position) < 11.0)
	if Input.is_action_just_pressed("ui_accept") and (in_aircraft or near_pilot) and interact_cooldown <= 0.0:
		interact_cooldown = 0.55
		if in_aircraft:
			_exit_aircraft()
		else:
			_enter_aircraft()

	if in_aircraft and not is_destroyed:
		_process_flight(delta)
	else:
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		else:
			velocity.x = lerpf(velocity.x, 0.0, 3.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 3.0 * delta)
		move_and_slide()

func _enter_aircraft() -> void:
	if not is_instance_valid(pilot):
		return
	in_aircraft = true
	if is_instance_valid(pilot_cam):
		pilot_cam.current = false
	if is_instance_valid(plane_cam):
		plane_cam.current = true
	pilot.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	pilot.visible = false
	pilot.global_position = Vector3(0.0, 5000.0, 0.0)
	if pilot.has_method("set_driving_ui"):
		pilot.set_driving_ui(true)
	var fun: Node = pilot.get("fun_manager")
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("✈️ FLIGHT CONTROLS: Up/Down = Throttle | Left/Right = Bank | Jump = Climb!", Color(0.35, 0.9, 1.0))

func _exit_aircraft() -> void:
	in_aircraft = false
	if is_instance_valid(plane_cam):
		plane_cam.current = false
	if is_instance_valid(pilot):
		pilot.global_position = global_position + Vector3(3.5, 1.5, 0.0)
		pilot.visible = true
		pilot.set_deferred("process_mode", Node.PROCESS_MODE_INHERIT)
		if pilot.has_method("set_driving_ui"):
			pilot.set_driving_ui(false)
		var fun: Node = pilot.get("fun_manager")
		if is_instance_valid(fun) and fun.has_method("grant_fall_safety"):
			fun.grant_fall_safety(6.0)
	if is_instance_valid(pilot_cam):
		pilot_cam.current = true

func _process_flight(delta: float) -> void:
	var gas: float = Input.get_axis("ui_down", "ui_up")
	var steer: float = Input.get_axis("ui_right", "ui_left")
	var climb_up: bool = Input.is_action_pressed("ui_select") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var dive_down: bool = Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_Q)
	var fun: Node = pilot.get("fun_manager") if is_instance_valid(pilot) else null
	var nitro: bool = is_instance_valid(fun) and fun.has_method("is_nitro_active") and bool(fun.is_nitro_active())

	var dmg_mult: float = dmg_sys.speed_penalty if is_instance_valid(dmg_sys) else 1.0
	var eff_max: float = max_air_speed * (1.45 if nitro else 1.0) * dmg_mult

	if is_helicopter:
		throttle = lerpf(throttle, gas * eff_max, 3.0 * delta)
		rotation.y += steer * 1.9 * delta
		var v_speed: float = 0.0
		if climb_up:
			v_speed = 16.0
		elif dive_down:
			v_speed = -14.0
		else:
			v_speed = 0.2
		var fwd := -global_transform.basis.z.normalized()
		velocity.x = lerpf(velocity.x, fwd.x * throttle, 4.0 * delta)
		velocity.z = lerpf(velocity.z, fwd.z * throttle, 4.0 * delta)
		velocity.y = lerpf(velocity.y, v_speed, 5.0 * delta)
		if is_instance_valid(visual_root):
			visual_root.rotation.x = lerpf(visual_root.rotation.x, -clampf(throttle / maxf(eff_max, 1.0), -1.0, 1.0) * 0.25, 5.0 * delta)
			visual_root.rotation.z = lerpf(visual_root.rotation.z, steer * 0.32, 5.0 * delta)
	else:
		if gas > 0.0 or nitro:
			throttle = move_toward(throttle, eff_max, cruise_accel * (1.8 if nitro else 1.0) * delta)
		elif gas < 0.0:
			throttle = move_toward(throttle, 0.0, cruise_accel * 1.5 * delta)
		else:
			throttle = move_toward(throttle, eff_max * 0.35 if not is_on_floor() else 0.0, 4.0 * delta)

		rotation.y += steer * 1.55 * delta
		var target_pitch: float = 0.0
		if climb_up or (throttle > 20.0 and gas > 0.35):
			target_pitch = 0.36 if climb_up else 0.16
		elif dive_down:
			target_pitch = -0.35
		pitch_angle = lerpf(pitch_angle, target_pitch, 4.5 * delta)
		roll_angle = lerpf(roll_angle, steer * 0.55, 5.0 * delta)

		var fwd := -global_transform.basis.z.normalized()
		velocity.x = fwd.x * throttle
		velocity.z = fwd.z * throttle
		if throttle > 14.0:
			velocity.y = lerpf(velocity.y, sin(pitch_angle) * throttle * 0.95, 5.0 * delta)
		else:
			velocity.y -= 14.0 * delta

		if is_instance_valid(visual_root):
			visual_root.rotation.x = pitch_angle
			visual_root.rotation.z = roll_angle

	if is_instance_valid(plane_cam):
		plane_cam.fov = lerpf(plane_cam.fov, clampf(74.0 + absf(throttle) * 0.4, 74.0, 98.0), 4.0 * delta)

	move_and_slide()

func take_damage(amount: float) -> void:
	take_damage_at(amount, global_position)

func take_damage_at(amount: float, hit_pos: Vector3) -> void:
	if is_instance_valid(dmg_sys):
		dmg_sys.apply_damage(amount, hit_pos)
		if dmg_sys.is_exploded and not is_destroyed:
			is_destroyed = true
			if in_aircraft:
				_exit_aircraft()

# ==============================================================================
# SICK AIRPORT TRAVEL PLANE FLY-AWAY CINEMATIC!
# ==============================================================================
static func play_airport_takeoff_cinematic(world_parent: Node, start_pos: Vector3, dest_name: String, on_complete: Callable) -> void:
	if not is_instance_valid(world_parent):
		on_complete.call()
		return

	var cine_root := Node3D.new()
	cine_root.name = "AirportTakeoffCinematic"
	world_parent.add_child(cine_root)
	cine_root.global_position = start_pos + Vector3(0.0, 3.0, 0.0)

	# Load Commercial Jet model (fallback to sleek procedural jet if missing)
	var plane_node := Node3D.new()
	cine_root.add_child(plane_node)
	if ResourceLoader.exists("res://planes/ComPlaneV1.glb"):
		var packed := load("res://planes/ComPlaneV1.glb") as PackedScene
		if packed:
			var m := packed.instantiate()
			m.scale = Vector3(2.2, 2.2, 2.2)
			plane_node.add_child(m)
	else:
		var fuselage := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 1.8, 9.5)
		fuselage.mesh = bm
		plane_node.add_child(fuselage)

	# Jet exhaust contrail particles
	var trail := CPUParticles3D.new()
	trail.amount = 28
	trail.lifetime = 1.1
	trail.direction = Vector3(0.0, 0.0, 1.0)
	trail.spread = 12.0
	trail.initial_velocity_min = 6.0
	trail.initial_velocity_max = 12.0
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.84
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.97, 1.0, 0.72)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	trail.mesh = sm
	trail.position = Vector3(0.0, 0.5, 4.5)
	plane_node.add_child(trail)

	# Cinematic camera watching the plane take off & soar into the sky!
	var cam := Camera3D.new()
	cam.position = Vector3(11.0, 5.5, 16.0)
	cam.far = 500.0
	cine_root.add_child(cam)
	cam.make_current()
	cam.look_at(plane_node.global_position, Vector3.UP)

	# Overlay banner showing destination
	var ui := CanvasLayer.new()
	ui.layer = 120
	var banner := Label.new()
	banner.text = "✈️ DEPARTING FOR " + dest_name.to_upper() + "..."
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 42.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 26)
	banner.add_theme_color_override("font_color", Color(1.0, 0.94, 0.35))
	banner.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	banner.add_theme_constant_override("outline_size", 6)
	ui.add_child(banner)
	cine_root.add_child(ui)

	# Animate runway roll -> nose pitch up -> steep skyward bank!
	var tw := cine_root.create_tween()
	tw.tween_property(plane_node, "position", Vector3(0.0, 0.5, -24.0), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(cam, "position", Vector3(14.0, 7.0, -8.0), 0.75)
	tw.tween_property(plane_node, "position", Vector3(14.0, 34.0, -110.0), 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(plane_node, "rotation_degrees", Vector3(24.0, -18.0, -28.0), 1.2)
	tw.parallel().tween_property(cam, "rotation_degrees", Vector3(18.0, 22.0, 0.0), 1.3)
	tw.tween_callback(func():
		if is_instance_valid(cine_root):
			cine_root.queue_free()
		on_complete.call()
	)
