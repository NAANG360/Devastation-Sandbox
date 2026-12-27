extends Node

var loaded_client_map: Node3D = null

func _ready():
	# STRICT HEADLESS CHECK: Only the Linux Server loads the universe!
	if DisplayServer.get_name() == "headless":
		var maps = [
			{"path": "res://sand_village.tscn", "pos": Vector3(10000, 0, 0)},
			{"path": "res://matatabihab.tscn", "pos": Vector3(20000, 0, 0)},
			{"path": "res://isobuhab.tscn", "pos": Vector3(25000, 0, 0)},
			{"path": "res://gokuhab.tscn", "pos": Vector3(30000, 0, 0)},
			{"path": "res://kokuohab.tscn", "pos": Vector3(35000, 0, 0)},
			{"path": "res://saikenhab.tscn", "pos": Vector3(40000, 0, 0)},
			{"path": "res://chomeihab.tscn", "pos": Vector3(45000, 0, 0)},
			{"path": "res://gyukihab.tscn", "pos": Vector3(50000, 0, 0)},
			{"path": "res://kuramahab.tscn", "pos": Vector3(55000, 0, 0)},
			{"path": "res://altarmap.tscn", "pos": Vector3(60000, 0, 0)},
			{"path": "res://backrooms.tscn", "pos": Vector3(0, -10000, 0)}
		]
		for m in maps:
			if ResourceLoader.exists(m["path"]):
				var packed = load(m["path"])
				if not packed: continue
				var scene = packed.instantiate()
				_sanitize_map(scene)
				var wrapper = Node3D.new()
				wrapper.name = m["path"].get_file().get_basename()
				wrapper.position = m["pos"]
				wrapper.add_child(scene)
				_ensure_map_floor_collision(wrapper)
				call_deferred("add_child", wrapper)

# CLIENT: Called by player.gd when they use the travel menu
func load_client_map(map_path: String, offset: Vector3):
	if DisplayServer.get_name() == "headless": return

	if is_instance_valid(loaded_client_map):
		loaded_client_map.queue_free()
		loaded_client_map = null

	if map_path != "" and ResourceLoader.exists(map_path):
		var packed = load(map_path)
		if not packed: return
		var scene = packed.instantiate()
		_sanitize_map(scene)
		var wrapper = Node3D.new()
		wrapper.name = "ClientMap_" + map_path.get_file().get_basename()
		wrapper.position = offset
		wrapper.add_child(scene)
		add_child(wrapper)
		_ensure_map_floor_collision(wrapper)
		loaded_client_map = wrapper

func _ensure_map_floor_collision(wrapper: Node3D) -> void:
	var min_y: float = INF
	var sum_x: float = 0.0
	var sum_z: float = 0.0
	var mesh_count: int = 0
	var added_trimeshes: int = 0
	for node in wrapper.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var aabb: AABB = mi.mesh.get_aabb()
		var center_world: Vector3 = mi.to_global(aabb.get_center())
		var bottom_y: float = center_world.y - aabb.size.y * 0.5
		if bottom_y < min_y:
			min_y = bottom_y
		sum_x += center_world.x
		sum_z += center_world.z
		mesh_count += 1

		var has_col: bool = mi.get_parent() is CollisionObject3D
		if not has_col:
			for c in mi.get_children():
				if c is CollisionObject3D:
					has_col = true
					break
		if not has_col and added_trimeshes < 45 and (aabb.size.x > 1.5 or aabb.size.z > 1.5):
			mi.create_trimesh_collision()
			added_trimeshes += 1

	# Always add an invisible fail-safe bedrock floor under the map so players NEVER fall into the void!
	var safety_body := StaticBody3D.new()
	safety_body.name = "MapFailSafeFloor"
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1400.0, 4.0, 1400.0)
	col.shape = box
	safety_body.add_child(col)
	wrapper.add_child(safety_body)
	var floor_y: float = (min_y - 2.5) if min_y < INF else (wrapper.global_position.y - 3.0)
	var cx: float = (sum_x / float(mesh_count)) if mesh_count > 0 else wrapper.global_position.x
	var cz: float = (sum_z / float(mesh_count)) if mesh_count > 0 else wrapper.global_position.z
	safety_body.global_position = Vector3(cx, floor_y, cz)

# THE BOUNCER: Kills duplicate lights, cameras, and overlapping music
func _sanitize_map(node: Node):
	for child in node.get_children():
		if child is DirectionalLight3D or child is WorldEnvironment or child is Camera3D or child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.queue_free()
		elif "network" in child.name.to_lower():
			child.queue_free()
		else:
			_sanitize_map(child)
