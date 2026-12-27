extends DirectionalLight3D

var day_speed: float = 0.015
var is_night: bool = false
var manager: Node = null
var world_env: Environment = null
var sky_mat: ProceduralSkyMaterial = null
var time_preset: int = 0
var applied_mode: int = -1 # 0 = Day, 1 = Sunset, 2 = Night (prevents per-frame sky re-bake!)

func _ready():
	var env_node = get_node_or_null("../WorldEnvironment")
	if env_node and "environment" in env_node:
		world_env = env_node.environment
		if world_env and world_env.sky and world_env.sky.sky_material is ProceduralSkyMaterial:
			sky_mat = world_env.sky.sky_material as ProceduralSkyMaterial
	if get_tree().current_scene:
		manager = get_tree().current_scene.find_child("BackroomsManager", true, false)
	_apply_mode(0, true)
	if get_tree() and get_tree().current_scene:
		WaterAndGraphicsEnhancer.call_deferred("upgrade_scene_water_and_atmosphere", get_tree().current_scene)

func _apply_mode(mode: int, force: bool = false):
	if not force and applied_mode == mode:
		return
	applied_mode = mode
	if mode == 0:
		# Clean, sunny Dude Theft Wars daylight (no washed-out grey)
		light_color = Color(1.0, 0.96, 0.86)
		light_energy = 1.55
		shadow_enabled = true
		shadow_blur = 1.6
		if world_env:
			world_env.adjustment_enabled = true
			world_env.adjustment_saturation = 1.44
			world_env.glow_enabled = true
			world_env.glow_intensity = 0.45
			world_env.glow_bloom = 0.14
			world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
			world_env.tonemap_exposure = 1.08
			world_env.adjustment_contrast = 1.1
			world_env.adjustment_brightness = 1.06
			world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			world_env.ambient_light_color = Color(0.84, 0.92, 1.0)
			world_env.ambient_light_energy = 1.2
			world_env.background_energy_multiplier = 1.12
			world_env.fog_enabled = true
			world_env.fog_mode = Environment.FOG_MODE_DEPTH
			world_env.fog_density = 0.28
			world_env.fog_depth_begin = 120.0
			world_env.fog_depth_end = 240.0
			world_env.fog_light_color = Color(0.58, 0.85, 1.0)
			world_env.fog_light_energy = 1.05
		if sky_mat:
			sky_mat.sky_top_color = Color(0.14, 0.56, 0.96)
			sky_mat.sky_horizon_color = Color(0.62, 0.88, 1.0)
			sky_mat.ground_horizon_color = Color(0.58, 0.84, 0.95)
			sky_mat.ground_bottom_color = Color(0.32, 0.56, 0.36)
			sky_mat.sun_curve = 0.08
			sky_mat.sky_energy_multiplier = 1.18
			sky_mat.ground_energy_multiplier = 1.05
	elif mode == 1:
		light_color = Color(1.0, 0.66, 0.34)
		light_energy = 1.28
		if world_env:
			world_env.adjustment_saturation = 1.38
			world_env.ambient_light_color = Color(0.98, 0.78, 0.58)
			world_env.ambient_light_energy = 1.05
			world_env.background_energy_multiplier = 0.98
			world_env.fog_light_color = Color(0.96, 0.66, 0.42)
		if sky_mat:
			sky_mat.sky_top_color = Color(0.28, 0.38, 0.72)
			sky_mat.sky_horizon_color = Color(0.98, 0.6, 0.32)
			sky_mat.ground_horizon_color = Color(0.9, 0.56, 0.34)
	else:
		light_color = Color(0.62, 0.74, 0.95)
		light_energy = 0.52
		if world_env:
			world_env.adjustment_saturation = 1.2
			world_env.ambient_light_color = Color(0.38, 0.44, 0.66)
			world_env.ambient_light_energy = 0.92
			world_env.background_energy_multiplier = 0.45
			world_env.fog_light_color = Color(0.14, 0.16, 0.28)
		if sky_mat:
			sky_mat.sky_top_color = Color(0.06, 0.08, 0.18)
			sky_mat.sky_horizon_color = Color(0.16, 0.2, 0.34)
			sky_mat.ground_horizon_color = Color(0.12, 0.14, 0.24)

func cycle_time_preset() -> String:
	time_preset = (time_preset + 1) % 3
	if time_preset == 0:
		rotation_degrees.x = -52.0
		_apply_mode(0, true)
	if get_tree() and get_tree().current_scene:
		WaterAndGraphicsEnhancer.call_deferred("upgrade_scene_water_and_atmosphere", get_tree().current_scene)
		return "Sunny Day"
	elif time_preset == 1:
		rotation_degrees.x = -14.0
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
		var is_sunset: bool = rotation_degrees.x > -22.0 or rotation_degrees.x < -158.0
		_apply_mode(1 if is_sunset else 0)
		if is_night:
			is_night = false
			if manager and manager.has_method("remove_night_door"):
				manager.remove_night_door()
