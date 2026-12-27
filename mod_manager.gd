extends Node

# Autoload: ModManager
# Manages in-app mod importing (.bussidmod, .bussidvehicle, .dmod, .zip, .glb, .gltf),
# assigns each mod a unique random 4-digit phone number (persisted in user://mods/registry.json),
# and spawns drivable TrafficCar instances directly from the Phone Dialer, Garage, or Mods app.

signal mods_changed

const MODS_ROOT := "user://mods"
const VEHICLES_DIR := "user://mods/vehicles"
const REGISTRY_PATH := "user://mods/registry.json"
const MAX_MOD_FILE_BYTES := 120 * 1024 * 1024

# Reserved built-in phone codes from phone_ui.gd (never assigned to mods)
const RESERVED_CODES := [
	"1111", "1234", "2222", "3333", "4444", "5555", "6666",
	"7771", "7772", "7773", "7774", "7775", "7776", "7777",
	"8080", "8888", "9999"
]

# Maps 4-digit phone code (String) -> mod info Dictionary
var mods_by_code: Dictionary = {}

func _ready() -> void:
	_ensure_dirs()
	_load_registry()

func _ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MODS_ROOT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VEHICLES_DIR))

func _load_registry() -> void:
	mods_by_code.clear()
	if not FileAccess.file_exists(REGISTRY_PATH):
		return
	var f := FileAccess.open(REGISTRY_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var raw_dict: Dictionary = parsed as Dictionary
	var changed := false
	for k in raw_dict.keys():
		var code: String = str(k)
		var entry: Variant = raw_dict[k]
		if typeof(entry) == TYPE_DICTIONARY:
			var d: Dictionary = entry as Dictionary
			var fpath: String = str(d.get("file_path", ""))
			if FileAccess.file_exists(fpath):
				mods_by_code[code] = d
			else:
				changed = true
	if changed:
		_save_registry()

func _save_registry() -> void:
	_ensure_dirs()
	var f := FileAccess.open(REGISTRY_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(mods_by_code, "\t"))
	f.close()

func _generate_unique_phone_code() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for _attempt in range(500):
		var candidate: String = str(rng.randi_range(1000, 9998))
		if candidate in RESERVED_CODES:
			continue
		if not mods_by_code.has(candidate):
			return candidate
	# Deterministic fallback scan if somehow crowded
	for n in range(1000, 9999):
		var c: String = str(n)
		if not (c in RESERVED_CODES) and not mods_by_code.has(c):
			return c
	return "9001"

func has_mod_code(code: String) -> bool:
	return mods_by_code.has(code.strip_edges())

func get_mod_by_code(code: String) -> Dictionary:
	var c: String = code.strip_edges()
	if mods_by_code.has(c):
		return mods_by_code[c] as Dictionary
	return {}

func list_vehicle_mods() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var codes: Array = mods_by_code.keys()
	codes.sort()
	for c in codes:
		var entry: Dictionary = (mods_by_code[c] as Dictionary).duplicate()
		entry["code"] = str(c)
		list.append(entry)
	return list

func remove_mod_by_code(code: String) -> bool:
	var c: String = code.strip_edges()
	if not mods_by_code.has(c):
		return false
	var entry: Dictionary = mods_by_code[c] as Dictionary
	var fpath: String = str(entry.get("file_path", ""))
	if FileAccess.file_exists(fpath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fpath))
	mods_by_code.erase(c)
	_save_registry()
	mods_changed.emit()
	return true

func import_mod_file(src_path: String) -> Dictionary:
	_ensure_dirs()
	if src_path.is_empty() or not FileAccess.file_exists(src_path):
		return {"ok": false, "error": "File not found"}

	var ext: String = src_path.get_extension().to_lower()
	if not (ext in ["bussidmod", "bussidvehicle", "dmod", "zip", "glb", "gltf"]):
		return {"ok": false, "error": "Unsupported format: ." + ext}

	var src_file := FileAccess.open(src_path, FileAccess.READ)
	if src_file == null:
		return {"ok": false, "error": "Cannot read file"}
	var flen: int = src_file.get_length()
	if flen <= 0 or flen > MAX_MOD_FILE_BYTES:
		src_file.close()
		return {"ok": false, "error": "Invalid file size"}
	var bytes: PackedByteArray = src_file.get_buffer(flen)
	src_file.close()

	var safe_base: String = _sanitize_filename(src_path.get_file().get_basename())
	var unique_tag: String = str(Time.get_unix_time_from_system())
	var dest_path: String = VEHICLES_DIR + "/" + safe_base + "_" + unique_tag + "." + ext
	var dst_file := FileAccess.open(dest_path, FileAccess.WRITE)
	if dst_file == null:
		return {"ok": false, "error": "Failed to save mod locally"}
	dst_file.store_buffer(bytes)
	dst_file.close()

	var mod_name: String = src_path.get_file().get_basename()
	var mod_author: String = "Community"
	var mod_stats: Dictionary = {}

	if ext == "bussidmod" or ext == "bussidvehicle":
		var meta: Dictionary = BussidModParser.parse_metadata(dest_path)
		mod_name = str(meta.get("title", mod_name))
		mod_author = str(meta.get("author", mod_author))
	elif ext == "dmod" or ext == "zip":
		var zr := ZIPReader.new()
		if zr.open(dest_path) == OK:
			if zr.file_exists("mod.json"):
				var j_raw: String = zr.read_file("mod.json").get_string_from_utf8()
				var j_val: Variant = JSON.parse_string(j_raw)
				if typeof(j_val) == TYPE_DICTIONARY:
					var jd: Dictionary = j_val as Dictionary
					mod_name = str(jd.get("name", mod_name))
					mod_author = str(jd.get("author", mod_author))
					if jd.has("stats") and typeof(jd["stats"]) == TYPE_DICTIONARY:
						mod_stats = jd["stats"] as Dictionary
			zr.close()

	var code: String = _generate_unique_phone_code()
	var record := {
		"id": safe_base + "_" + unique_tag,
		"name": mod_name,
		"author": mod_author,
		"format": ext,
		"file_path": dest_path,
		"type": "vehicle",
		"stats": mod_stats
	}
	mods_by_code[code] = record
	_save_registry()
	mods_changed.emit()
	return {"ok": true, "code": code, "mod": record}

func spawn_mod_vehicle_by_code(code: String, player_node: Node3D) -> Node:
	if not is_instance_valid(player_node):
		return null
	var entry: Dictionary = get_mod_by_code(code)
	if entry.is_empty():
		return null

	var fpath: String = str(entry.get("file_path", ""))
	var ext: String = str(entry.get("format", "")).to_lower()
	var mod_name: String = str(entry.get("name", "Mod Vehicle"))
	var stats: Dictionary = entry.get("stats", {}) as Dictionary if typeof(entry.get("stats", {})) == TYPE_DICTIONARY else {}

	var visual_root: Node3D = _load_visual_root(fpath, ext, mod_name)
	if visual_root != null:
		var custom_liv: String = str(entry.get("livery_path", ""))
		if not custom_liv.is_empty() and FileAccess.file_exists(custom_liv):
			var l_img := Image.new()
			if l_img.load(custom_liv) == OK:
				_apply_livery_texture(visual_root, ImageTexture.create_from_image(l_img))
	if visual_root == null:
		return null

	# Normalize bounding box and ground tires to y = 0
	var aabb: AABB = _compute_hierarchy_aabb(visual_root)
	var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if max_dim > 0.01:
		var target_scale: float = float(stats.get("scale", 1.0))
		if max_dim > 22.0:
			target_scale *= 9.0 / max_dim
		elif max_dim < 1.2:
			target_scale *= 4.2 / max_dim
		if not is_equal_approx(target_scale, 1.0):
			visual_root.scale = Vector3.ONE * target_scale
			aabb = AABB(aabb.position * target_scale, aabb.size * target_scale)

	# Ground visual root so bottom sits at y = 0
	visual_root.position.y -= aabb.position.y
	aabb.position.y = 0.0

	# Clean up previous parked spawned car if player isn't currently inside it
	var old_car: Variant = player_node.get("active_car_instance")
	var cur_car: Variant = player_node.get("current_car")
	if is_instance_valid(old_car) and old_car != cur_car:
		(old_car as Node).queue_free()

	var car := TrafficCar.new()
	car.name = "ModVehicle_" + code + "_" + str(Time.get_ticks_msec())
	if stats.has("top_speed"):
		car.top_speed = clampf(float(stats["top_speed"]), 12.0, 55.0)
	if stats.has("acceleration"):
		car.acceleration = clampf(float(stats["acceleration"]), 8.0, 35.0)
	if stats.has("braking"):
		car.braking = clampf(float(stats["braking"]), 10.0, 45.0)

	var faces_back: bool = bool(stats.get("model_faces_backwards", false))
	var parent_node: Node = player_node.get_parent() if player_node.get_parent() != null else get_tree().current_scene
	parent_node.add_child(car)

	var fwd: Vector3 = -player_node.global_transform.basis.z.normalized()
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var spawn_dist: float = maxf(6.5, aabb.size.z * 0.75 + 3.5)
	car.global_position = player_node.global_position + fwd * spawn_dist + Vector3(0.0, 1.0, 0.0)
	car.global_rotation = Vector3(0.0, player_node.global_rotation.y, 0.0)

	car.setup_vehicle(visual_root, aabb, null, -1, -1, faces_back)
	car.set_parked_for_player(player_node)

	if "active_car_instance" in player_node:
		player_node.set("active_car_instance", car)

	var fun: Variant = player_node.get("fun_manager")
	if is_instance_valid(fun) and (fun as Node).has_method("show_popup"):
		(fun as Node).call("show_popup", mod_name + " [#" + code + "] DELIVERED!", Color(0.25, 0.95, 0.65))
	return car

func _load_visual_root(fpath: String, ext: String, mod_name: String) -> Node3D:
	if ext == "bussidmod" or ext == "bussidvehicle":
		return BussidModParser.build_vehicle_node(fpath, mod_name)
	elif ext == "glb" or ext == "gltf":
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		if gltf.append_from_file(fpath, state) == OK:
			var sc: Node = gltf.generate_scene(state)
			if sc is Node3D:
				return sc as Node3D
	elif ext == "dmod" or ext == "zip":
		var zr := ZIPReader.new()
		if zr.open(fpath) != OK:
			return null
		var model_entry: String = "model.glb"
		var livery_entry: String = "livery.png"
		if zr.file_exists("mod.json"):
			var j_val: Variant = JSON.parse_string(zr.read_file("mod.json").get_string_from_utf8())
			if typeof(j_val) == TYPE_DICTIONARY:
				var jd: Dictionary = j_val as Dictionary
				model_entry = str(jd.get("model", model_entry))
				livery_entry = str(jd.get("livery", livery_entry))
		if not zr.file_exists(model_entry):
			for zf in zr.get_files():
				if zf.to_lower().ends_with(".glb") or zf.to_lower().ends_with(".gltf"):
					model_entry = zf
					break
		var visual: Node3D = null
		if zr.file_exists(model_entry):
			var glb_bytes: PackedByteArray = zr.read_file(model_entry)
			var gltf := GLTFDocument.new()
			var state := GLTFState.new()
			if gltf.append_from_buffer(glb_bytes, "", state) == OK:
				var sc: Node = gltf.generate_scene(state)
				if sc is Node3D:
					visual = sc as Node3D
		if visual != null and zr.file_exists(livery_entry):
			var liv_bytes: PackedByteArray = zr.read_file(livery_entry)
			var img := Image.new()
			if img.load_png_from_buffer(liv_bytes) == OK or img.load_jpg_from_buffer(liv_bytes) == OK:
				var tex := ImageTexture.create_from_image(img)
				_apply_livery_texture(visual, tex)
		zr.close()
		return visual
	return null

func _apply_livery_texture(node: Node, tex: ImageTexture) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = 0.4
		mi.material_override = mat
	for c in node.get_children():
		_apply_livery_texture(c, tex)

func _compute_hierarchy_aabb(root: Node3D) -> AABB:
	var has_box := false
	var total := AABB()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var local_box: AABB = mi.mesh.get_aabb()
			var rel_xform: Transform3D = _relative_transform(mi, root)
			var box: AABB = rel_xform * local_box
			if not has_box:
				total = box
				has_box = true
			else:
				total = total.merge(box)
	if not has_box:
		return AABB(Vector3(-1.2, 0.0, -3.5), Vector3(2.4, 2.5, 7.0))
	return total

func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _sanitize_filename(raw: String) -> String:
	var out := ""
	for i in range(raw.length()):
		var ch: String = raw.substr(i, 1)
		var code: int = ch.unicode_at(0)
		if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	return out.substr(0, 40) if not out.is_empty() else "mod"

func apply_livery_to_mod(code: String, img_src_path: String) -> bool:
	var c: String = code.strip_edges()
	if not mods_by_code.has(c) or not FileAccess.file_exists(img_src_path):
		return false
	var f := FileAccess.open(img_src_path, FileAccess.READ)
	if f == null:
		return false
	var bytes: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var ext: String = img_src_path.get_extension().to_lower()
	var dest: String = VEHICLES_DIR + "/livery_" + c + "." + ext
	var out_f := FileAccess.open(dest, FileAccess.WRITE)
	if out_f == null:
		return false
	out_f.store_buffer(bytes)
	out_f.close()
	var entry: Dictionary = mods_by_code[c] as Dictionary
	entry["livery_path"] = dest
	mods_by_code[c] = entry
	_save_registry()
	mods_changed.emit()
	return true

func build_preview_node(code: String) -> Node3D:
	var entry: Dictionary = get_mod_by_code(code)
	if entry.is_empty():
		return null
	var fpath: String = str(entry.get("file_path", ""))
	var ext: String = str(entry.get("format", "")).to_lower()
	var mod_name: String = str(entry.get("name", "Mod"))
	var visual: Node3D = _load_visual_root(fpath, ext, mod_name)
	if visual == null:
		return null
	var liv_path: String = str(entry.get("livery_path", ""))
	if not liv_path.is_empty() and FileAccess.file_exists(liv_path):
		var img := Image.new()
		if img.load(liv_path) == OK:
			_apply_livery_texture(visual, ImageTexture.create_from_image(img))
	var aabb: AABB = _compute_hierarchy_aabb(visual)
	var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if max_dim > 0.01:
		var fit_scale: float = 6.2 / max_dim
		visual.scale = Vector3.ONE * fit_scale
		aabb = AABB(aabb.position * fit_scale, aabb.size * fit_scale)
	visual.position = Vector3(-aabb.get_center().x, -aabb.position.y, -aabb.get_center().z)
	return visual
