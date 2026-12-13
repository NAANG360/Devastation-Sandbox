class_name TrafficManager
extends Node3D

@export var city_map: Node3D
@export var max_traffic_cars: int = 8
@export var min_spawn_dist: float = 28.0
@export var max_spawn_dist: float = 110.0
@export var despawn_dist: float = 135.0
@export var convert_static_cars: bool = true

const CAR_KEYWORDS: Array[String] = [
	"car", "bus", "truck", "van", "taxi", "ambulance", "suv", "sedan",
	"jeep", "pickup", "vehicle", "coupe", "hatchback", "fire truck",
	"garbage", "delivery", "police car", "school bus", "limo", "beetle", "sport"
]
const EXCLUDE_KEYWORDS: Array[String] = [
	"building", "house", "shop", "store", "garage", "parking", "sign",
	"road", "street", "light", "pole", "tree", "ground", "floor", "park",
	"billboard", "stop", "station", "wash", "dealership", "carpet", "card", "cart"
]
const ROAD_KEYWORDS: Array[String] = ["road", "street", "asphalt", "highway", "intersection", "crosswalk", "lane", "avenue"]
const FOOTPATH_KEYWORDS: Array[String] = ["sidewalk", "footpath", "walkway", "pavement", "curb", "pedestrian", "path"]

class CarTemplate:
	var name: String = ""
	var root_node: Node3D = null
	var bounds: AABB = AABB()
	var faces_backwards: bool = false

var templates: Array[CarTemplate] = []
var waypoints: Array[Vector3] = []
var adjacency: Array = []
var footpath_waypoints: Array[Vector3] = []
var footpath_adjacency: Array = []
var active_cars: Array[TrafficCar] = []
var spawn_timer: float = 0.0
var is_ready_to_spawn: bool = false

func _ready():
	if not city_map and get_tree().current_scene:
		city_map = get_tree().current_scene.find_child("maincity", true, false) as Node3D
	if not city_map:
		return
	call_deferred("_initialize_traffic_system")

func _initialize_traffic_system():
	for _i in range(4):
		await get_tree().physics_frame
		if not is_inside_tree(): return

	if convert_static_cars:
		await _harvest_and_remove_static_cars()
		if not is_inside_tree(): return

	await _build_road_and_footpath_graphs()
	if not is_inside_tree(): return

	is_ready_to_spawn = (not templates.is_empty() and waypoints.size() >= 2)
	print("TrafficManager: Ready! Cars=%d, RoadWPs=%d, FootpathWPs=%d" % [templates.size(), waypoints.size(), footpath_waypoints.size()])

# ==============================================================================
# 1. HARVEST STATIC CARS FROM MAP, BUNDLE BODY + TIRES, AND REMOVE FROM MAP
# ==============================================================================
func _harvest_and_remove_static_cars():
	var root_container: Node = city_map.find_child("GLTF_SceneRootNode", true, false)
	if not root_container:
		root_container = city_map

	var groups: Dictionary = {}
	var stack: Array[Node] = [root_container]
	var scanned: int = 0

	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if not is_instance_valid(cur): continue
		for child in cur.get_children():
			if not is_instance_valid(child): continue
			var child_name: String = str(child.name)
			var lname: String = child_name.to_lower()
			if child is Node3D and _is_static_car_node(lname):
				var key: String = _extract_car_group_key(child_name)
				if not groups.has(key):
					groups[key] = []
				var arr: Array = groups[key]
				arr.append(child)
				# Don't descend inside a matched car node
				continue
			if child.get_child_count() > 0:
				stack.append(child)
			scanned += 1
			if scanned % 60 == 0:
				await get_tree().process_frame
				if not is_inside_tree(): return

	var seen_model_types: Dictionary = {}
	var removed_count: int = 0

	for key_var in groups.keys():
		var key: String = str(key_var)
		var parts: Array = groups[key]
		if parts.is_empty(): continue

		var primary: Node3D = parts[0] as Node3D
		for p_var in parts:
			var p_node: Node3D = p_var as Node3D
			if not is_instance_valid(p_node): continue
			var ln: String = str(p_node.name).to_lower()
			if not ("tire" in ln or "wheel" in ln):
				primary = p_node
				break

		if not is_instance_valid(primary): continue

		var family_name: String = _extract_family_name(key)
		if not seen_model_types.has(family_name) and templates.size() < 18:
			var tmpl: CarTemplate = _build_template_from_parts(family_name, primary, parts)
			if tmpl != null:
				seen_model_types[family_name] = true
				templates.append(tmpl)

		# Remove the static car + its tires from the map!
		for p_var in parts:
			var p_node: Node = p_var as Node
			if is_instance_valid(p_node):
				p_node.queue_free()
				removed_count += 1

		if removed_count % 30 == 0:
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
	var s: String = raw_name
	var color_idx: int = s.find("_Color")
	if color_idx > 0:
		s = s.substr(0, color_idx)
	for suffix in [" FL Tire", " FR Tire", " BL Tire", " BR Tire", " FL Wheel", " FR Wheel", " BL Wheel", " BR Wheel", " Tire", " Wheel"]:
		var idx: int = s.find(suffix)
		if idx > 0:
			s = s.substr(0, idx)
	return s.strip_edges()

func _extract_family_name(group_key: String) -> String:
	var parts: PackedStringArray = group_key.split("_")
	if parts.size() > 1 and parts[parts.size() - 1].is_valid_int():
		parts.remove_at(parts.size() - 1)
		return "_".join(parts)
	return group_key

func _build_template_from_parts(family_name: String, primary: Node3D, parts: Array) -> CarTemplate:
	var basis_no_scale: Basis = primary.global_transform.basis.orthonormalized()
	var ref_xform: Transform3D = Transform3D(basis_no_scale, primary.global_position)
	var inv_ref: Transform3D = ref_xform.affine_inverse()

	var has_box: bool = false
	var bounds: AABB = AABB()

	for p_var in parts:
		var p: Node3D = p_var as Node3D
		if not is_instance_valid(p): continue
		var meshes: Array[MeshInstance3D] = []
		if p is MeshInstance3D and (p as MeshInstance3D).mesh != null:
			meshes.append(p as MeshInstance3D)
		for child_m in p.find_children("*", "MeshInstance3D", true, false):
			if child_m is MeshInstance3D and (child_m as MeshInstance3D).mesh != null:
				meshes.append(child_m as MeshInstance3D)

		for m in meshes:
			var m_local: Transform3D = inv_ref * m.global_transform
			var aabb: AABB = m.mesh.get_aabb()
			for c_idx in range(8):
				var pt: Vector3 = m_local * aabb.get_endpoint(c_idx)
				if not has_box:
					bounds = AABB(pt, Vector3.ZERO)
					has_box = true
				else:
					bounds = bounds.expand(pt)

	if not has_box:
		return null
	if bounds.size.length() < 1.8 or bounds.size.y > 6.5 or bounds.size.x > 13.0 or bounds.size.z > 16.0:
		return null

	var wrapper: Node3D = Node3D.new()
	wrapper.name = "VehicleVisual"
	var center_offset: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)

	var rotate_90: bool = bounds.size.x > bounds.size.z * 1.15
	var align_basis: Basis = Basis(Vector3.UP, PI * 0.5) if rotate_90 else Basis.IDENTITY
	var norm_bounds: AABB = bounds
	if rotate_90:
		norm_bounds = AABB(Vector3(-bounds.size.z * 0.5, 0.0, -bounds.size.x * 0.5), Vector3(bounds.size.z, bounds.size.y, bounds.size.x))
	else:
		norm_bounds = AABB(Vector3(-bounds.size.x * 0.5, 0.0, -bounds.size.z * 0.5), bounds.size)

	for p_var in parts:
		var p: Node3D = p_var as Node3D
		if not is_instance_valid(p): continue
		var dup: Node3D = p.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
		if not is_instance_valid(dup): continue
		for col_obj in dup.find_children("*", "CollisionObject3D", true, false):
			col_obj.queue_free()
		if dup is GeometryInstance3D:
			(dup as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for gi in dup.find_children("*", "GeometryInstance3D", true, false):
			if gi is GeometryInstance3D:
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var rel: Transform3D = inv_ref * p.global_transform
		rel.origin -= center_offset
		if rotate_90:
			rel = Transform3D(align_basis, Vector3.ZERO) * rel
		dup.transform = rel
		dup.visible = true
		wrapper.add_child(dup)

	var tmpl: CarTemplate = CarTemplate.new()
	tmpl.name = family_name
	tmpl.root_node = wrapper
	tmpl.bounds = norm_bounds
	tmpl.faces_backwards = false
	return tmpl

# ==============================================================================
# 2. ROAD & FOOTPATH WAYPOINT GRAPHS
# ==============================================================================
func _build_road_and_footpath_graphs():
	waypoints.clear()
	adjacency.clear()
	footpath_waypoints.clear()
	footpath_adjacency.clear()

	var road_points: Array[Vector3] = []
	var raw_footpath_points: Array[Vector3] = []
	var all_meshes: Array[Node] = city_map.find_children("*", "MeshInstance3D", true, false)
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var checked: int = 0

	for m_node in all_meshes:
		if not is_instance_valid(m_node) or not (m_node is MeshInstance3D):
			continue
		var m: MeshInstance3D = m_node as MeshInstance3D
		if m.mesh == null:
			continue
		var parent_name: String = str(m.get_parent().name) if m.get_parent() else ""
		var full_name: String = (str(m.name) + " " + parent_name).to_lower()

		var is_road: bool = false
		for kw in ROAD_KEYWORDS:
			if kw in full_name:
				is_road = true
				break

		var is_footpath: bool = false
		if not is_road:
			for fkw in FOOTPATH_KEYWORDS:
				if fkw in full_name:
					is_footpath = true
					break

		if not is_road and not is_footpath:
			continue

		var aabb: AABB = m.mesh.get_aabb()
		var world_center: Vector3 = m.to_global(aabb.get_center())
		var world_size: Vector3 = (m.global_transform.basis.get_scale().abs()) * aabb.size
		if world_size.y > 2.5:
			continue

		var target_arr: Array[Vector3] = road_points if is_road else raw_footpath_points
		var max_span: float = maxf(world_size.x, world_size.z)
		if max_span > 20.0 and max_span < 350.0:
			var steps: int = clampi(int(max_span / 16.0), 2, 14)
			var axis: Vector3 = Vector3(1, 0, 0) if world_size.x >= world_size.z else Vector3(0, 0, 1)
			var side_axis: Vector3 = Vector3(0, 0, 1) if world_size.x >= world_size.z else Vector3(1, 0, 0)
			for s in range(steps):
				var t: float = (float(s) / float(steps - 1)) - 0.5
				var pt: Vector3 = world_center + axis * (t * (max_span - 4.0))
				_try_add_ground_point(pt, target_arr, space_state)
				# Also sample parallel sidewalk edges alongside roads for NPC footpaths!
				if is_road:
					var side_offset: float = clampf(minf(world_size.x, world_size.z) * 0.5 + 1.8, 4.5, 8.0)
					_try_add_ground_point(pt + side_axis * side_offset, raw_footpath_points, space_state)
					_try_add_ground_point(pt - side_axis * side_offset, raw_footpath_points, space_state)
		else:
			_try_add_ground_point(world_center, target_arr, space_state)

		checked += 1
		if checked % 25 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return

	# Fallback street grid via raycast if city road is a single combined ground mesh
	if road_points.size() < 8 and space_state:
		for gx in range(-140, 141, 20):
			for gz in range(-140, 141, 20):
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(gx, 40.0, gz), Vector3(gx, -5.0, gz))
				var hit: Dictionary = space_state.intersect_ray(ray)
				if not hit.is_empty():
					var hpos: Vector3 = hit["position"]
					var hnorm: Vector3 = hit["normal"]
					if hpos.y >= -1.0 and hpos.y <= 1.8 and hnorm.y > 0.95:
						road_points.append(hpos + Vector3(0, 0.2, 0))
						raw_footpath_points.append(hpos + Vector3(5.5, 0.2, 0))
			await get_tree().process_frame
			if not is_inside_tree(): return

	_build_graph_from_points(road_points, waypoints, adjacency, 10.0, 38.0)
	_build_graph_from_points(raw_footpath_points, footpath_waypoints, footpath_adjacency, 7.0, 26.0)

func _build_graph_from_points(raw_pts: Array[Vector3], out_wps: Array[Vector3], out_adj: Array, min_spacing: float, max_link: float):
	var min_sq: float = min_spacing * min_spacing
	for pt in raw_pts:
		var too_close: bool = false
		for existing in out_wps:
			if existing.distance_squared_to(pt) < min_sq:
				too_close = true
				break
		if not too_close:
			out_wps.append(pt)
			out_adj.append([])

	for i in range(out_wps.size()):
		var p_a: Vector3 = out_wps[i]
		var candidates: Array = []
		for j in range(out_wps.size()):
			if i == j: continue
			var d: float = p_a.distance_to(out_wps[j])
			if d >= min_spacing * 0.75 and d <= max_link:
				candidates.append({"idx": j, "dist": d})
		candidates.sort_custom(func(a, b): return a["dist"] < b["dist"])
		var adj_list: Array = out_adj[i]
		for k in range(mini(candidates.size(), 4)):
			adj_list.append(int(candidates[k]["idx"]))

func _try_add_ground_point(raw_pos: Vector3, out: Array[Vector3], space_state: PhysicsDirectSpaceState3D):
	if space_state:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(raw_pos.x, raw_pos.y + 8.0, raw_pos.z), Vector3(raw_pos.x, raw_pos.y - 4.0, raw_pos.z))
		var hit: Dictionary = space_state.intersect_ray(ray)
		if not hit.is_empty():
			var hpos: Vector3 = hit["position"]
			var hnorm: Vector3 = hit["normal"]
			if hnorm.y > 0.9 and hpos.y <= 2.5:
				out.append(hpos + Vector3(0, 0.2, 0))
				return
	out.append(Vector3(raw_pos.x, maxf(raw_pos.y, 0.2), raw_pos.z))

# --- Road Waypoint Helpers ---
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
	for n_var in neighbors:
		var n: int = int(n_var)
		if n != prev_idx:
			forward_choices.append(n)
	if not forward_choices.is_empty():
		return forward_choices[randi() % forward_choices.size()]
	return int(neighbors[randi() % neighbors.size()])

# --- Footpath Waypoint Helpers (for NPCs!) ---
func has_footpaths() -> bool:
	return footpath_waypoints.size() >= 2

func get_nearest_footpath_waypoint(pos: Vector3) -> int:
	if footpath_waypoints.is_empty():
		return -1
	var best_idx: int = -1
	var best_sq: float = INF
	for i in range(footpath_waypoints.size()):
		var d_sq: float = footpath_waypoints[i].distance_squared_to(pos)
		if d_sq < best_sq:
			best_sq = d_sq
			best_idx = i
	return best_idx

func get_footpath_pos(idx: int) -> Vector3:
	if idx >= 0 and idx < footpath_waypoints.size():
		return footpath_waypoints[idx]
	return Vector3.ZERO

func get_next_footpath_waypoint(current_idx: int, prev_idx: int) -> int:
	if current_idx < 0 or current_idx >= footpath_adjacency.size():
		return -1
	var neighbors: Array = footpath_adjacency[current_idx]
	if neighbors.is_empty():
		return current_idx
	var forward_choices: Array[int] = []
	for n_var in neighbors:
		var n: int = int(n_var)
		if n != prev_idx:
			forward_choices.append(n)
	if not forward_choices.is_empty():
		return forward_choices[randi() % forward_choices.size()]
	return int(neighbors[randi() % neighbors.size()])

func get_random_footpath_near(center: Vector3, min_d: float, max_d: float) -> Vector3:
	var choices: Array[Vector3] = []
	for wp in footpath_waypoints:
		var d: float = Vector2(wp.x, wp.z).distance_to(Vector2(center.x, center.z))
		if d >= min_d and d <= max_d:
			choices.append(wp)
	if choices.is_empty():
		return Vector3.INF
	return choices[randi() % choices.size()]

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
	var active_cam: Camera3D = get_viewport().get_camera_3d()
	if not active_cam: return
	var center: Vector3 = active_cam.global_position

	for i in range(active_cars.size() - 1, -1, -1):
		var car: TrafficCar = active_cars[i]
		if not is_instance_valid(car) or car.is_queued_for_deletion():
			active_cars.remove_at(i)
			continue
		if car.is_player_driven or car.is_phone_spawned:
			continue
		var dist: float = Vector2(car.global_position.x, car.global_position.z).distance_to(Vector2(center.x, center.z))
		if dist > despawn_dist:
			car.queue_free()
			active_cars.remove_at(i)

	if active_cars.size() >= max_traffic_cars:
		return

	var valid_wps: Array[int] = []
	for idx in range(waypoints.size()):
		var adj_list: Array = adjacency[idx]
		if adj_list.is_empty(): continue
		var wp: Vector3 = waypoints[idx]
		var d: float = Vector2(wp.x, wp.z).distance_to(Vector2(center.x, center.z))
		if d >= min_spawn_dist and d <= max_spawn_dist:
			valid_wps.append(idx)

	if valid_wps.is_empty(): return
	var spawn_wp: int = valid_wps[randi() % valid_wps.size()]
	var spawn_pos: Vector3 = waypoints[spawn_wp]

	for c in active_cars:
		if is_instance_valid(c) and c.global_position.distance_squared_to(spawn_pos) < 144.0:
			return

	var next_wp: int = get_next_waypoint(spawn_wp, -1)
	var tmpl: CarTemplate = templates[randi() % templates.size()]

	var car: TrafficCar = TrafficCar.new()
	car.name = "TrafficCar_" + str(Time.get_ticks_msec())
	car.cruise_speed = randf_range(10.0, 16.0)
	var visual_copy: Node3D = tmpl.root_node.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
	add_child(car)
	car.setup_vehicle(visual_copy, tmpl.bounds, self, spawn_wp, next_wp, tmpl.faces_backwards)
	car.global_position = spawn_pos + Vector3(0, 0.35, 0)

	var look_dir: Vector3 = waypoints[next_wp] - spawn_pos
	look_dir.y = 0.0
	if look_dir.length() > 0.1:
		car.rotation.y = atan2(-look_dir.x, -look_dir.z)

	active_cars.append(car)

func get_template_count() -> int:
	return templates.size()

func spawn_parked_template_car(template_idx: int, spawn_pos: Vector3, forward_dir: Vector3, player_node: Node3D = null) -> TrafficCar:
	if templates.is_empty():
		return null
	var safe_idx: int = posmod(template_idx, templates.size())
	var tmpl: CarTemplate = templates[safe_idx]
	if tmpl == null or not is_instance_valid(tmpl.root_node):
		return null

	var car: TrafficCar = TrafficCar.new()
	car.name = "PhoneCar_" + str(Time.get_ticks_msec())
	car.cruise_speed = 14.0
	var visual_copy: Node3D = tmpl.root_node.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
	add_child(car)
	car.setup_vehicle(visual_copy, tmpl.bounds, self, -1, -1, tmpl.faces_backwards)
	car.set_parked_for_player(player_node)
	car.global_position = spawn_pos

	var flat_dir: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_dir.length() > 0.01:
		flat_dir = flat_dir.normalized()
		car.rotation.y = atan2(-flat_dir.x, -flat_dir.z)

	return car
