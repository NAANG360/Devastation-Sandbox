extends DirectionalLight3D

var day_speed: float = 0.004
var is_night: bool = false
var manager: Node = null
var world_env: Environment = null
var sky_mat: ProceduralSkyMaterial = null
var time_preset: int = 0
var applied_mode: int = -1 # 0 = Day, 1 = Sunset, 2 = Night

func _ready():
	rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	var env_node = get_node_or_null("../WorldEnvironment")
	if env_node and "environment" in env_node:
		world_env = env_node.environment
		if world_env and world_env.sky and world_env.sky.sky_material is ProceduralSkyMaterial:
			sky_mat = world_env.sky.sky_material as ProceduralSkyMaterial
	if get_tree().current_scene:
		manager = get_tree().current_scene.find_child("BackroomsManager", true, false)
	_apply_mode(0, true)
	if get_tree() and get_tree().current_scene:
		WaterAndGraphicsEnhancer.upgrade_scene_water_and_atmosphere.call_deferred(get_tree().current_scene)

func _apply_mode(mode: int, force: bool = false):
	if not force and applied_mode == mode:
		return
	applied_mode = mode
	if mode == 0:
		# Natural crisp daylight (no overexposure / bloom blowout)
		light_color = Color(1.0, 0.97, 0.90)
		light_energy = 1.0
		shadow_enabled = true
		shadow_blur = 1.2
		if world_env:
			world_env.glow_enabled = false
			world_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			world_env.tonemap_exposure = 0.95
			world_env.adjustment_enabled = true
			world_env.adjustment_brightness = 1.0
			world_env.adjustment_contrast = 1.06
			world_env.adjustment_saturation = 1.14
			world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			world_env.ambient_light_color = Color(0.62, 0.72, 0.86)
			world_env.ambient_light_energy = 0.45
			world_env.background_energy_multiplier = 0.95
			world_env.fog_enabled = true
			world_env.fog_mode = Environment.FOG_MODE_DEPTH
			world_env.fog_density = 0.08
			world_env.fog_depth_begin = 180.0
			world_env.fog_depth_end = 420.0
			world_env.fog_light_color = Color(0.58, 0.76, 0.92)
			world_env.fog_light_energy = 0.85
		if sky_mat:
			sky_mat.sky_top_color = Color(0.14, 0.46, 0.86)
			sky_mat.sky_horizon_color = Color(0.52, 0.78, 0.96)
			sky_mat.ground_horizon_color = Color(0.44, 0.64, 0.76)
			sky_mat.ground_bottom_color = Color(0.24, 0.40, 0.26)
			sky_mat.sun_curve = 0.12
			sky_mat.sky_energy_multiplier = 0.95
			sky_mat.ground_energy_multiplier = 0.85
	elif mode == 1:
		# Warm golden hour without neon-orange clipping
		light_color = Color(1.0, 0.74, 0.48)
		light_energy = 0.85
		if world_env:
			world_env.glow_enabled = false
			world_env.tonemap_exposure = 0.92
			world_env.adjustment_saturation = 1.12
			world_env.ambient_light_color = Color(0.76, 0.60, 0.48)
			world_env.ambient_light_energy = 0.38
			world_env.background_energy_multiplier = 0.85
			world_env.fog_light_color = Color(0.82, 0.58, 0.42)
		if sky_mat:
			sky_mat.sky_top_color = Color(0.22, 0.32, 0.62)
			sky_mat.sky_horizon_color = Color(0.86, 0.54, 0.34)
			sky_mat.ground_horizon_color = Color(0.72, 0.46, 0.32)
	else:
		# Clean moonlit night
		light_color = Color(0.58, 0.70, 0.92)
		light_energy = 0.35
		if world_env:
			world_env.glow_enabled = false
			world_env.tonemap_exposure = 0.90
			world_env.adjustment_saturation = 1.04
			world_env.ambient_light_color = Color(0.24, 0.30, 0.46)
			world_env.ambient_light_energy = 0.28
			world_env.background_energy_multiplier = 0.40
			world_env.fog_light_color = Color(0.10, 0.12, 0.22)
		if sky_mat:
			sky_mat.sky_top_color = Color(0.05, 0.07, 0.15)
			sky_mat.sky_horizon_color = Color(0.12, 0.16, 0.28)
			sky_mat.ground_horizon_color = Color(0.09, 0.11, 0.20)

func cycle_time_preset() -> String:
	time_preset = (time_preset + 1) % 3
	if time_preset == 0:
		rotation_degrees.x = -48.0
		_apply_mode(0, true)
		return "Sunny Day"
	elif time_preset == 1:
		rotation_degrees.x = -16.0
		_apply_mode(1, true)
		return "Golden Sunset"
	else:
		rotation_degrees.x = -215.0
		_apply_mode(2, true)
		return "Night"

func _process(delta):
	rotation_degrees.x -= day_speed * delta
	if rotation_degrees.x <= -360.0:
		rotation_degrees.x += 360.0

	if rotation_degrees.x < -180.0:
		_apply_mode(2)
		if not is_night:
			is_night = true
			if manager and manager.has_method("spawn_night_door"):
				if randi() % 3 == 0:
					manager.spawn_night_door()
	else:
		var is_sunset: bool = rotation_degrees.x > -20.0 or rotation_degrees.x < -160.0
		_apply_mode(1 if is_sunset else 0)
		if is_night:
			is_night = false
			if manager and manager.has_method("remove_night_door"):
				manager.remove_night_door()
