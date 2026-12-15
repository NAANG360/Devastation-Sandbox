extends DirectionalLight3D

var day_speed: float = 0.015
var is_night: bool = false
var manager: Node = null
var world_env: Environment = null
var sky_mat: ProceduralSkyMaterial = null
var time_preset: int = 0 # 0 = Dude Theft Wars Sunny Day, 1 = Golden Sunset, 2 = Neon Night

func _ready():
	var env_node = get_node_or_null("../WorldEnvironment")
	if env_node and "environment" in env_node:
		world_env = env_node.environment
		if world_env and world_env.sky and world_env.sky.sky_material is ProceduralSkyMaterial:
			sky_mat = world_env.sky.sky_material as ProceduralSkyMaterial
	if get_tree().current_scene:
		manager = get_tree().current_scene.find_child("BackroomsManager", true, false)
	_apply_dude_theft_wars_day()

func _apply_dude_theft_wars_day():
	# Punchy, sunny, cartoon-bright Dude Theft Wars color profile!
	light_color = Color(1.0, 0.96, 0.84)
	light_energy = 1.45
	if world_env:
		world_env.adjustment_enabled = true
		world_env.adjustment_saturation = 1.42
		world_env.adjustment_contrast = 1.12
		world_env.adjustment_brightness = 1.08
		world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world_env.ambient_light_color = Color(0.84, 0.93, 1.0)
		world_env.ambient_light_energy = 1.25
		world_env.background_energy_multiplier = 1.15
		world_env.fog_enabled = true
		world_env.fog_mode = Environment.FOG_MODE_DEPTH
		world_env.fog_density = 0.32
		world_env.fog_depth_begin = 115.0
		world_env.fog_depth_end = 230.0
		world_env.fog_light_color = Color(0.55, 0.84, 1.0)
		world_env.fog_light_energy = 1.1
	if sky_mat:
		sky_mat.sky_top_color = Color(0.10, 0.54, 0.98)
		sky_mat.sky_horizon_color = Color(0.58, 0.88, 1.0)
		sky_mat.ground_horizon_color = Color(0.55, 0.84, 0.96)
		sky_mat.ground_bottom_color = Color(0.28, 0.56, 0.34)
		sky_mat.sun_curve = 0.12

func _apply_sunset_profile():
	light_color = Color(1.0, 0.62, 0.28)
	light_energy = 1.32
	if world_env:
		world_env.adjustment_saturation = 1.48
		world_env.ambient_light_color = Color(1.0, 0.76, 0.54)
		world_env.ambient_light_energy = 1.12
		world_env.background_energy_multiplier = 1.0
		world_env.fog_light_color = Color(1.0, 0.64, 0.38)
	if sky_mat:
		sky_mat.sky_top_color = Color(0.25, 0.32, 0.75)
		sky_mat.sky_horizon_color = Color(1.0, 0.58, 0.28)
		sky_mat.ground_horizon_color = Color(0.95, 0.54, 0.32)

func _apply_neon_night_profile():
	light_color = Color(0.55, 0.72, 1.0)
	light_energy = 0.55
	if world_env:
		world_env.adjustment_saturation = 1.45
		world_env.ambient_light_color = Color(0.36, 0.42, 0.78)
		world_env.ambient_light_energy = 1.0
		world_env.background_energy_multiplier = 0.45
		world_env.fog_light_color = Color(0.18, 0.14, 0.38)
	if sky_mat:
		sky_mat.sky_top_color = Color(0.06, 0.08, 0.24)
		sky_mat.sky_horizon_color = Color(0.24, 0.16, 0.48)
		sky_mat.ground_horizon_color = Color(0.16, 0.12, 0.32)

func cycle_time_preset() -> String:
	time_preset = (time_preset + 1) % 3
	if time_preset == 0:
		rotation_degrees.x = -52.0
		_apply_dude_theft_wars_day()
		return "☀️ DUDE THEFT SUNNY DAY!"
	elif time_preset == 1:
		rotation_degrees.x = -14.0
		_apply_sunset_profile()
		return "🌅 GOLDEN SUNSET!"
	else:
		rotation_degrees.x = -215.0
		_apply_neon_night_profile()
		return "🌃 NEON NIGHT!"

func _process(delta):
	rotation_degrees.x -= day_speed * delta
	if rotation_degrees.x <= -360.0:
		rotation_degrees.x += 360.0

	if rotation_degrees.x < -180.0:
		_apply_neon_night_profile()
		if not is_night:
			is_night = true
			if manager and manager.has_method("spawn_night_door"):
				if randi() % 3 == 0:
					manager.spawn_night_door()
	else:
		var is_sunset: bool = rotation_degrees.x > -22.0 or rotation_degrees.x < -158.0
		if is_sunset:
			_apply_sunset_profile()
		else:
			_apply_dude_theft_wars_day()
		if is_night:
			is_night = false
			if manager and manager.has_method("remove_night_door"):
				manager.remove_night_door()
