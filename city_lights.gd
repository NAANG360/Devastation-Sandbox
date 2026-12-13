extends Node

@export var city_map: Node3D
@export var mesh_keyword: String = "Road Light"
@export var bulb_height: float = 6.0
@export var light_color: Color = Color("ffddaa")
@export var light_energy: float = 2.5
@export var light_range: float = 16.0
@export var max_lights: int = 24

var spawned_lights: Array[SpotLight3D] = []
var sun_node: DirectionalLight3D = null
var check_timer: float = 0.0

func _ready():
	if not city_map:
		print("ERROR: You forgot to drag the City Map into the CityLights script!")
		return
	if get_tree().current_scene:
		sun_node = get_tree().current_scene.find_child("DirectionalLight3D", true, false)
	print("Scanning city for lights (mobile-optimized, no shadow casters)...")
	scan_for_lights(city_map)
	_update_day_night_lights()

func scan_for_lights(node: Node):
	if spawned_lights.size() >= max_lights:
		return
	for child in node.get_children():
		if spawned_lights.size() >= max_lights:
			return
		if mesh_keyword.to_lower() in child.name.to_lower():
			spawn_spotlight(child)
			continue
		if child.get_child_count() > 0:
			scan_for_lights(child)

func spawn_spotlight(pole: Node):
	var spot := SpotLight3D.new()
	spot.light_color = light_color
	spot.light_energy = light_energy
	spot.spot_range = light_range
	spot.spot_angle = 45.0
	spot.rotation_degrees = Vector3(-90, 0, 0)
	# Mobile FPS fix: never cast dynamic shadows from street lights, and fade them out at distance
	spot.shadow_enabled = false
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 28.0
	spot.distance_fade_length = 12.0
	pole.add_child(spot)
	spot.position = Vector3(0, bulb_height, 0)
	spawned_lights.append(spot)

func _process(delta: float):
	check_timer -= delta
	if check_timer > 0.0:
		return
	check_timer = 1.0
	_update_day_night_lights()

func _update_day_night_lights():
	var is_night := false
	if is_instance_valid(sun_node):
		is_night = (sun_node.rotation_degrees.x < -175.0 or sun_node.rotation_degrees.x > 0.0)
	for s in spawned_lights:
		if is_instance_valid(s):
			s.visible = is_night
