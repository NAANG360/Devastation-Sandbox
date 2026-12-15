extends DirectionalLight3D

var day_speed: float = 0.015
var is_night: bool = false
var manager: Node = null
var world_env: Environment = null
var time_preset: int = 0 # 0 = Sunny Day, 1 = Golden Sunset, 2 = Neon Night

func _ready():
	var env_node = get_node_or_null("../WorldEnvironment")
	if env_node and "environment" in env_node:
		world_env = env_node.environment
	if get_tree().current_scene:
		manager = get_tree().current_scene.find_child("BackroomsManager", true, false)
	_apply_vibrant_atmosphere()

func _apply_vibrant_atmosphere():
	# Kill the washed-out / eerie / liminal vibe with punchy IBD3D / Dude Theft Wars saturation!
	if world_env:
		world_env.adjustment_enabled = true
		world_env.adjustment_saturation = 1.32
		world_env.adjustment_contrast = 1.08
		world_env.adjustment_brightness = 1.05
		world_env.fog_enabled = true
		world_env.fog_density = 0.0020
		world_env.fog_light_color = Color(0.62, 0.85, 1.0)
		world_env.fog_light_energy = 1.05
		world_env.ambient_light_color = Color(0.88, 0.94, 1.0)
		world_env.ambient_light_energy = 1.15
	light_color = Color(1.0, 0.94, 0.82)
	light_energy = 1.35

func cycle_time_preset() -> String:
	time_preset = (time_preset + 1) % 3
	if time_preset == 0:
		rotation_degrees.x = -52.0
		_apply_vibrant_atmosphere()
		return "☀️ SUNNY VIBRANT DAY!"
	elif time_preset == 1:
		rotation_degrees.x = -14.0
		light_color = Color(1.0, 0.64, 0.32)
		light_energy = 1.25
		if world_env:
			world_env.adjustment_saturation = 1.38
			world_env.fog_light_color = Color(1.0, 0.66, 0.42)
			world_env.ambient_light_color = Color(1.0, 0.78, 0.58)
			world_env.ambient_light_energy = 1.05
			world_env.background_energy_multiplier = 0.95
		return "🌅 GOLDEN SUNSET!"
	else:
		rotation_degrees.x = -215.0
		light_color = Color(0.55, 0.68, 1.0)
		light_energy = 0.48
		if world_env:
			world_env.adjustment_saturation = 1.4
			world_env.fog_light_color = Color(0.18, 0.14, 0.34)
			world_env.ambient_light_color = Color(0.38, 0.42, 0.72)
			world_env.ambient_light_energy = 0.95
			world_env.background_energy_multiplier = 0.35
		return "🌃 NEON NIGHT!"

func _process(delta):
	rotation_degrees.x -= day_speed * delta
	if rotation_degrees.x <= -360.0:
		rotation_degrees.x += 360.0

	if rotation_degrees.x < -180.0:
		# VIBRANT NEON NIGHT (not eerie pitch-black!)
		light_energy = 0.48
		light_color = Color(0.55, 0.68, 1.0)
		if world_env:
			world_env.ambient_light_energy = 0.95
			world_env.ambient_light_color = Color(0.38, 0.42, 0.72)
			world_env.background_energy_multiplier = 0.35
			world_env.fog_light_color = Color(0.18, 0.14, 0.34)
		if not is_night:
			is_night = true
			if manager and manager.has_method("spawn_night_door"):
				if randi() % 3 == 0:
					manager.spawn_night_door()
	else:
		# VIBRANT SUNNY / GOLDEN DAY
		var is_sunset: bool = rotation_degrees.x > -22.0 or rotation_degrees.x < -158.0
		if is_sunset:
			light_color = Color(1.0, 0.66, 0.36)
			light_energy = 1.25
			if world_env:
				world_env.fog_light_color = Color(1.0, 0.68, 0.45)
				world_env.ambient_light_color = Color(1.0, 0.8, 0.6)
				world_env.ambient_light_energy = 1.05
				world_env.background_energy_multiplier = 0.95
		else:
			light_color = Color(1.0, 0.94, 0.82)
			light_energy = 1.35
			if world_env:
				world_env.fog_light_color = Color(0.62, 0.85, 1.0)
				world_env.ambient_light_color = Color(0.88, 0.94, 1.0)
				world_env.ambient_light_energy = 1.15
				world_env.background_energy_multiplier = 1.1
		if is_night:
			is_night = false
			if manager and manager.has_method("remove_night_door"):
				manager.remove_night_door()
