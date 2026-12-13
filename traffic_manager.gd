class_name TrafficManager
extends Node3D

@export var city_map: Node3D
@export var max_traffic_cars: int = 8
@export var min_spawn_dist: float = 28.0
@export var max_spawn_dist: float = 110.0
@export var despawn_dist: float = 135.0
@export var convert_static_cars: bool = true

const CAR_KEYWORDS := [
	"car", "bus", "truck", "van", "taxi", "ambulance", "suv", "sedan",
	"jeep", "pickup", "vehicle", "coupe", "hatchback", "fire truck",
	"garbage", "delivery", "police car", "school bus", "limo", "beetle", "sport"
]
const EXCLUDE_KEYWORDS := [
	"building", "house", "shop", "store", "garage", "parking", "sign",
	"road", "street", "light", "pole", "tree", "ground", "floor", "park",
	"billboard", "stop", "station", "wash", "dealership", "carpet", "card", "cart"
]
const ROAD_KEYWORDS := ["road", "street", "asphalt", "highway", "intersection", "crosswalk", "lane", "avenue"]

class CarTemplate:
	var name: String
	var root_node: Node3D
	var bounds: AABB
	var faces_backwards: bool = false

var templates: Array[CarTemplate] = []
var waypoints: Array[Vector3] = []
var adjacency: Array = [] # Array[Array[int]]
var active_cars: Array[TrafficCar] = []
var spawn_timer: float = 0.0
var is_ready_to_spawn: bool = false

func _ready():
	if not city_map and get_tree().current_scene:
		city_map = get_tree().current_scene.find_child("maincity", true, false)
	if not city_map:
		return
	call_deferred("_initialize_traffic_system")

func _initialize_traffic_system():
	# Wait a few frames so baked collisions & map transforms are settled
	for _i in range(4):
		await get_tree().physics_frame
		if not is_inside_tree(): return

	if convert_static_cars:
		await _harvest_and_remove_static_cars()
		if not is_inside_tree(): return

	await _build_road_waypoint_graph()
	if not is_inside_tree(): return

	is_ready_to_spawn = (not templates.is_empty() and waypoints.size() >= 2)
	print("TrafficManager: Ready! Harvested %d unique car models, traced %d road waypoints." % [templates.size(), waypoints.size()])

# ==============================================================================
# 1. HARVEST STATIC CARS FROM MAP, BUNDLE BODY + TIRES, AND REMOVE FROM MAP
# ==============================================================================
func _harvest_and_remove_static_cars():
	var root_container := city_map.find_child("GLTF_SceneRootNode", true, false)
	if not root_container:
		root_container = city_map

	# Group nodes by car prefix (e.g. "School Bus_1" groups body + FL/FR/BL/BR tires!)
	var groups: Dictionary = {} # base_key -> Array[Node3D]
	var all_children := root_container.get_children()
	var scanned := 0

	for child in all_children:
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		var lname := child.name.to_lower()
		if not _is_static_car_node(lname):
			continue

		var key := _extract_car_group_key(child.name)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(child)

		scanned += 1
		if scanned % 40 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return

	var seen_model_types: Dictionary = {}
	var removed_count := 0

	for key in groups.keys():
		var parts: Array = groups[key]
		if parts.is_empty(): continue

		# Compute combined world AABB of this car's body + tires
		var primary: Node3D = parts[0]
		for p in parts:
			var ln := p.name.to_lower()
			if not ("tire" in ln or "wheel" in ln):
				primary = p
				break

		# Deduplicate template by model family name (e.g. "School Bus", "Police Car", "Sedan")
		var family_name := _extract_family_name(key)
		if not seen_model_types.has(family_name) and templates.size() < 18:
			var tmpl := _build_template_from_parts(family_name, primary, parts)
			if tmpl != null:
				seen_model_types[family_name] = true
				templates.append(tmpl)

		# Remove the static car + its tires from the map!
		for p in parts:
			if is_instance_valid(p):
				p.queue_free()
				removed_count += 1

		if removed_count % 25 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return

	print("TrafficManager: Converted & removed %d static car parts (%d unique vehicle types)." % [removed_count, templates.size()])

func _is_static_car_node(lname: String) -> bool:
	for ex in EXCLUDE_KEYWORDS:
		if ex in lname:
			return false
	for kw in CAR_KEYWORDS:
		if kw in lname:
			return true
	return false

func _extract_car_group_key(raw_name: String) -> String:
	# Strip tire & material suffixes like " FL Tire_Color_0_1322" or "_Color_0_1060"
	var s := raw_name
	var color_idx := s.find("_Color")
	if color_idx > 0:
		s = s.substr(0, color_idx)
	for suffix in [" FL Tire", " FR Tire", " BL Tire", " BR Tire", " FL Wheel", " FR Wheel", " BL Wheel", " BR Wheel", " Tire", " Wheel"]:
		var idx := s.find(suffix)
		if idx > 0:
			s = s.substr(0, idx)
	return s.strip_edges()

func _extract_family_name(group_key: String) -> String:
	# Strip trailing instance index like "_1", "_2", " 3"
	var parts := group_key.split("_")
	if parts.size() > 1 and parts[parts.size() - 1].is_valid_int():
		parts.remove_at(parts.size() - 1)
		return "_".join(parts)
	return group_key

func _build_template_from_parts(family_name: String, primary: Node3D, parts: Array) -> CarTemplate:
	var basis_no_scale := primary.global_transform.basis.orthonormalized()
	var ref_xform := Transform3D(basis_no_scale, primary.global_position)
	var inv_ref := ref_xform.affine_inverse()

	var has_box := false
	var bounds := AABB()

	for p in parts:
		if not is_instance_valid(p): continue
		var meshes: Array = []
		if p is MeshInstance3D and p.mesh != null:
			meshes.append(p)
		meshes.append_array(p.find_children("*", "MeshInstance3D", true, false))
		for m in meshes:
			if not (m is MeshInstance3D) or m.mesh == null: continue
			var m_local := inv_ref * m.global_transform
			var aabb := m.mesh.get_aabb()
			for c_idx in range(8):
				var pt := m_local * aabb.get_endpoint(c_idx)
				if not has_box:
					bounds = AABB(pt, Vector3.ZERO)
					has_box = true
				else:
					bounds = bounds.expand(pt)

	if not has_box:
		return null
	# Filter out tiny props or giant buildings
	if bounds.size.length() < 2.0 or bounds.size.y > 6.0 or bounds.size.x > 12.0 or bounds.size.z > 15.0:
		return null

	# Build normalized template root centered horizontally with wheels resting on Y = 0
	var wrapper := Node3D.new()
	wrapper.name = "VehicleVisual"
	var center_offset := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)

	# If car is longer along X than Z, rotate 90 deg so forward is along Z!
	var rotate_90 := bounds.size.x > bounds.size.z * 1.15
	var align_basis := Basis(Vector3.UP, PI * 0.5) if rotate_90 else Basis.IDENTITY
	var norm_bounds := bounds
	if rotate_90:
		norm_bounds = AABB(Vector3(-bounds.size.z * 0.5, 0.0, -bounds.size.x * 0.5), Vector3(bounds.size.z, bounds.size.y, bounds.size.x))
	else:
		norm_bounds = AABB(Vector3(-bounds.size.x * 0.5, 0.0, -bounds.size.z * 0.5), bounds.size)

	for p in parts:
		if not is_instance_valid(p): continue
		var dup: Node3D = p.duplicate(Node.DUPLICATE_USE_INSTANTIATION)
		# Strip any static bodies from duplicated map car meshes
		for col_obj in dup.find_children("*", "CollisionObject3D", true, false):
			col_obj.queue_free()
		# Disable shadows on traffic car sub-meshes for mobile FPS
		if dup is GeometryInstance3D:
			dup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for gi in dup.find_children("*", "GeometryInstance3D", true, false):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var rel := inv_ref * p.global_transform
		rel.origin -= center_offset
		if rotate_90:
			rel = Transform3D(align_basis, Vector3.ZERO) * rel
		dup.transform = rel
		dup.visible = true
		wrapper.add_child(dup)

	var tmpl := CarTemplate.new()
	tmpl.name = family_name
	tmpl.root_node = wrapper
	tmpl.bounds = norm_bounds
	tmpl.faces_backwards = false
	return tmpl

# ==============================================================================
# 2. ROAD PATH TRACING — EXTRACT ROAD WAYPOINTS & CONNECT NEIGHBOR GRAPH
# ==============================================================================
func _build_road_waypoint_graph():
	waypoints.clear()
	adjacency.clear()

	var road_points: Array[Vector3] = []
	var all_meshes := city_map.find_children("*", "MeshInstance3D", true, false)
	var space_state := get_world_3d().direct_space_state
	var checked := 0

	for m in all_meshes:
		if not is_instance_valid(m) or not (m is MeshInstance3D) or m.mesh == null:
			continue
		var full_name := (m.name + (m.get_parent().name if m.get_parent() else "")).to_lower()
		var is_road := false
		for kw in ROAD_KEYWORDS:
			if kw in full_name:
				is_road = true
				break
		if not is_road:
			continue

		var aabb := m.mesh.get_aabb()
		var world_center := m.to_global(aabb.get_center())
		var world_size := (m.global_transform.basis.get_scale().abs()) * aabb.size
		if world_size.y > 2.5:
			continue

		# Sample road segments along their length if long, otherwise add center
		var max_span := maxf(world_size.x, world_size.z)
		if max_span > 22.0 and max_span < 350.0:
			var steps := clampi(int(max_span / 16.0), 2, 14)
			var axis := Vector3(1, 0, 0) if world_size.x >= world_size.z else Vector3(0, 0, 1)
			for s in range(steps):
				var t := (float(s) / float(steps - 1)) - 0.5
				var pt := world_center + axis * (t * (max_span - 4.0))
				_try_add_road_point(pt, road_points, space_state)
		else:
			_try_add_road_point(world_center, road_points, space_state)

		checked += 1
		if checked % 20 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return

	# Fallback: if city road is a single combined ground mesh, trace a street grid via downward raycasts
	if road_points.size() < 8 and space_state:
		for gx in range(-140, 141, 20):
			for gz in range(-140, 141, 20):
				var ray := PhysicsRayQueryParameters3D.create(Vector3(gx, 40.0, gz), Vector3(gx, -5.0, gz))
				var hit := space_state.intersect_ray(ray)
				if hit and hit.position.y >= -1.0 and hit.position.y <= 1.5 and hit.normal.y > 0.95:
					road_points.append(hit.position + Vector3(0, 0.2, 0))
			await get_tree().process_frame
			if not is_inside_tree(): return

	# Deduplicate nearby points (minimum 10m spacing)
	for pt in road_points:
		var too_close := false
		for existing in waypoints:
			if existing.distance_squared_to(pt) < 100.0:
				too_close = true
				break
		if not too_close:
			waypoints.append(pt)
			adjacency.append([])

	# Connect each waypoint to up to 4 nearest road neighbors (within 36m)
	for i in range(waypoints.size()):
		var p_a := waypoints[i]
		var candidates: Array = []
		for j in range(waypoints.size()):
			if i == j: continue
			var d := p_a.distance_to(waypoints[j])
			if d >= 8.0 and d <= 38.0:
				candidates.append({"idx": j, "dist": d})
		candidates.sort_custom(func(a, b): return a["dist"] < b["dist"])
		for k in range(mini(candidates.size(), 4)):
			adjacency[i].append(candidates[k]["idx"])

func _try_add_road_point(raw_pos: Vector3, out: Array[Vector3], space_state: PhysicsDirectSpaceState3D):
	if space_state:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(raw_pos.x, raw_pos.y + 8.0, raw_pos.z), Vector3(raw_pos.x, raw_pos.y - 4.0, raw_pos.z))
		var hit := space_state.intersect_ray(ray)
		if hit and hit.normal.y > 0.9:
			out.append(hit.position + Vector3(0, 0.2, 0))
			return
	out.append(Vector3(raw_pos.x, maxf(raw_pos.y, 0.2), raw_pos.z))

func get_waypoint_pos(idx: int) -> Vector3:
	if idx >= 0 and idx < waypoints.size():
		return waypoints[idx]
	return Vector3.ZERO

func get_next_waypoint(current_idx: int, prev_idx: int) -> int:
	if current_idx < 0 or current_idx >= adjacency.size():
		return 0
	var neighbors: Array = adjacency[current_idx]
	if neighbors.is_empty():
		return current_idx
	var forward_choices: Array[int] = []
	for n in neighbors:
		if n != prev_idx:
			forward_choices.append(n)
	if not forward_choices.is_empty():
		return forward_choices[randi() % forward_choices.size()]
	return neighbors[randi() % neighbors.size()]

# ==============================================================================
# 3. DYNAMIC TRAFFIC SPAWNER & DESPAWNER
# ==============================================================================
func _process(delta: float):
	if not is_ready_to_spawn: return
	spawn_timer -= delta
	if spawn_timer > 0.0: return
	spawn_timer = 1.2
	_manage_traffic()

func _manage_traffic():
	var active_cam := get_viewport().get_camera_3d()
	if not active_cam: return
	var center := active_cam.global_position

	# Despawn distant AI cars (never despawn a car the player is driving!)
	for i in range(active_cars.size() - 1, -1, -1):
		var car := active_cars[i]
		if not is_instance_valid(car) or car.is_queued_for_deletion():
			active_cars.remove_at(i)
			continue
		if car.is_player_driven:
			continue
		var dist := Vector2(car.global_position.x, car.global_position.z).distance_to(Vector2(center.x, center.z))
		if dist > despawn_dist:
			car.queue_free()
			active_cars.remove_at(i)

	if active_cars.size() >= max_traffic_cars:
		return

	# Pick road waypoints in the donut zone around the camera
	var valid_wps: Array[int] = []
	for idx in range(waypoints.size()):
		if adjacency[idx].is_empty(): continue
		var wp := waypoints[idx]
		var d := Vector2(wp.x, wp.z).distance_to(Vector2(center.x, center.z))
		if d >= min_spawn_dist and d <= max_spawn_dist:
			valid_wps.append(idx)

	if valid_wps.is_empty(): return
	var spawn_wp := valid_wps[randi() % valid_wps.size()]
	var spawn_pos := waypoints[spawn_wp]

	# Don't stack cars on top of each other
	for c in active_cars:
		if is_instance_valid(c) and c.global_position.distance_squared_to(spawn_pos) < 144.0:
			return

	var next_wp := get_next_waypoint(spawn_wp, -1)
	var tmpl := templates[randi() % templates.size()]

	var car := TrafficCar.new()
	car.name = "TrafficCar_" + str(Time.get_ticks_msec())
	car.cruise_speed = randf_range(10.0, 16.0)
	var visual_copy: Node3D = tmpl.root_node.duplicate(Node.DUPLICATE_USE_INSTANTIATION)
	add_child(car)
	car.setup_vehicle(visual_copy, tmpl.bounds, self, spawn_wp, next_wp, tmpl.faces_backwards)
	car.global_position = spawn_pos + Vector3(0, 0.35, 0)

	var look_dir := waypoints[next_wp] - spawn_pos
	look_dir.y = 0.0
	if look_dir.length() > 0.1:
		car.rotation.y = atan2(-look_dir.x, -look_dir.z)

	active_cars.append(car)
