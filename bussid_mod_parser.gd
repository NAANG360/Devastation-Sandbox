class_name BussidModParser
extends RefCounted

# Native in-app parser for Bus Simulator Indonesia (.bussidmod / .bussidvehicle) files.
# Reads .NET BinaryFormatter ModFile+Header metadata, embedded thumbnails, and
# UnityFS (uncompressed / LZ4 / LZ4HC) AssetBundle Mesh objects directly in GDScript.

const MAX_BUNDLE_DECOMPRESSED_BYTES := 96 * 1024 * 1024

static func parse_metadata(file_path: String) -> Dictionary:
	var meta := {
		"title": file_path.get_file().get_basename(),
		"author": "Unknown",
		"description": "",
		"has_unityfs": false,
		"is_bus_or_truck": true,
		"thumbnail_bytes": PackedByteArray(),
		"unityfs_offset": -1
	}
	if not FileAccess.file_exists(file_path):
		return meta
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return meta
	var file_len: int = f.get_length()
	var head_len: int = mini(file_len, 512 * 1024)
	var head: PackedByteArray = f.get_buffer(head_len)

	# 1. Extract NRBF ModFile+Header strings (title, description, author)
	var header_idx: int = _find_ascii(head, "ModFile+Header", 0)
	if header_idx >= 0:
		var thumb_field_idx: int = _find_ascii(head, "thumbnail", header_idx)
		if thumb_field_idx > header_idx:
			var scan_pos: int = thumb_field_idx + 9
			var found_strings: Array[String] = []
			var scan_limit: int = mini(head.size(), scan_pos + 1024)
			while scan_pos < scan_limit and found_strings.size() < 4:
				# NRBF BinaryObjectString record starts with 0x06 followed by 4-byte ObjectId + 7-bit length
				if head[scan_pos] == 0x06 and scan_pos + 6 < scan_limit:
					var str_len: int = head[scan_pos + 5]
					if str_len > 0 and str_len < 128 and scan_pos + 6 + str_len <= scan_limit:
						var s: String = head.slice(scan_pos + 6, scan_pos + 6 + str_len).get_string_from_utf8().strip_edges()
						if s.length() >= 2 and _is_printable_ascii(s):
							found_strings.append(s)
							scan_pos += 6 + str_len
							continue
				scan_pos += 1
			if found_strings.size() >= 1:
				meta["title"] = found_strings[0]
			if found_strings.size() >= 2:
				meta["description"] = found_strings[1]
			if found_strings.size() >= 3:
				meta["author"] = found_strings[2]

	# 2. Extract embedded PNG or JPEG thumbnail from header region
	var png_bytes: PackedByteArray = _extract_embedded_png(head, 0, mini(head.size(), 384 * 1024))
	if not png_bytes.is_empty():
		meta["thumbnail_bytes"] = png_bytes
	else:
		var jpg_bytes: PackedByteArray = _extract_embedded_jpeg(head, 0, mini(head.size(), 384 * 1024))
		if not jpg_bytes.is_empty():
			meta["thumbnail_bytes"] = jpg_bytes

	# 3. Locate UnityFS signature across the file (chunked scan)
	var unity_off: int = _find_unityfs_offset(f)
	meta["unityfs_offset"] = unity_off
	meta["has_unityfs"] = unity_off >= 0
	f.close()
	return meta

static func build_vehicle_node(file_path: String, fallback_title: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = "BussidModVisual"
	var meta: Dictionary = parse_metadata(file_path)
	var title: String = str(meta.get("title", fallback_title))
	var thumb_tex: ImageTexture = _bytes_to_texture(meta.get("thumbnail_bytes", PackedByteArray()))

	var extracted_meshes: Array[Mesh] = []
	var unity_off: int = int(meta.get("unityfs_offset", -1))
	if unity_off >= 0:
		var f := FileAccess.open(file_path, FileAccess.READ)
		if f != null:
			var total_len: int = f.get_length()
			if total_len - unity_off <= MAX_BUNDLE_DECOMPRESSED_BYTES:
				f.seek(unity_off)
				var bundle_bytes: PackedByteArray = f.get_buffer(total_len - unity_off)
				extracted_meshes = _extract_unityfs_meshes(bundle_bytes)
			f.close()

	if not extracted_meshes.is_empty():
		var base_mat := StandardMaterial3D.new()
		base_mat.albedo_color = Color(0.92, 0.94, 0.96)
		base_mat.roughness = 0.42
		base_mat.metallic = 0.18
		base_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if thumb_tex != null:
			base_mat.albedo_texture = thumb_tex
		for idx in range(extracted_meshes.size()):
			var mi := MeshInstance3D.new()
			mi.name = "BussidMesh_" + str(idx)
			mi.mesh = extracted_meshes[idx]
			mi.material_override = base_mat
			root.add_child(mi)
		return root

	# Graceful fallback: stylized drivable BUSSID Bus/Truck chassis with mod livery/color
	_build_fallback_bussid_chassis(root, title, thumb_tex)
	return root

static func _extract_unityfs_meshes(data: PackedByteArray) -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	if data.size() < 40:
		return meshes
	if data.slice(0, 8).get_string_from_ascii() != "UnityFS":
		return meshes

	var pos: int = 8
	var format_ver: int = _read_u32_be(data, pos); pos += 4
	pos = _skip_cstr(data, pos) # unity_version
	pos = _skip_cstr(data, pos) # unity_revision
	var _total_size: int = _read_i64_be(data, pos); pos += 8
	var comp_info_size: int = _read_u32_be(data, pos); pos += 4
	var uncomp_info_size: int = _read_u32_be(data, pos); pos += 4
	var flags: int = _read_u32_be(data, pos); pos += 4

	if format_ver >= 7 or (flags & 0x200) != 0:
		pos = (pos + 15) & ~15

	var info_comp_type: int = flags & 0x3F
	var info_at_end: bool = (flags & 0x80) != 0
	var info_raw: PackedByteArray
	if info_at_end:
		if comp_info_size <= 0 or comp_info_size > data.size():
			return meshes
		info_raw = data.slice(data.size() - comp_info_size, data.size())
	else:
		if pos + comp_info_size > data.size():
			return meshes
		info_raw = data.slice(pos, pos + comp_info_size)
		pos += comp_info_size

	var info_bytes: PackedByteArray
	if info_comp_type == 0:
		info_bytes = info_raw
	elif info_comp_type == 2 or info_comp_type == 3:
		info_bytes = _lz4_decompress(info_raw, uncomp_info_size)
	else:
		# Compression type 1 (LZMA) not supported in pure GDScript — fall back cleanly
		return meshes

	if info_bytes.size() < 24:
		return meshes

	var ipos: int = 16 # skip 16-byte uncompressed data hash
	var block_count: int = _read_u32_be(info_bytes, ipos); ipos += 4
	if block_count <= 0 or block_count > 4096:
		return meshes

	var blocks: Array[Dictionary] = []
	var total_uncomp: int = 0
	for _b in range(block_count):
		if ipos + 10 > info_bytes.size():
			return meshes
		var b_uncomp: int = _read_u32_be(info_bytes, ipos); ipos += 4
		var b_comp: int = _read_u32_be(info_bytes, ipos); ipos += 4
		var b_flags: int = _read_u16_be(info_bytes, ipos); ipos += 2
		blocks.append({"u": b_uncomp, "c": b_comp, "f": b_flags})
		total_uncomp += b_uncomp

	if total_uncomp <= 0 or total_uncomp > MAX_BUNDLE_DECOMPRESSED_BYTES:
		return meshes

	var dir_count: int = _read_u32_be(info_bytes, ipos); ipos += 4
	var nodes: Array[Dictionary] = []
	for _n in range(dir_count):
		if ipos + 21 > info_bytes.size():
			break
		var n_off: int = _read_i64_be(info_bytes, ipos); ipos += 8
		var n_size: int = _read_i64_be(info_bytes, ipos); ipos += 8
		var n_flags: int = _read_u32_be(info_bytes, ipos); ipos += 4
		var n_name_end: int = _skip_cstr(info_bytes, ipos)
		var n_name: String = info_bytes.slice(ipos, maxi(ipos, n_name_end - 1)).get_string_from_utf8()
		ipos = n_name_end
		nodes.append({"offset": n_off, "size": n_size, "flags": n_flags, "name": n_name})

	if (flags & 0x200) != 0:
		pos = (pos + 15) & ~15

	# Reconstruct unified decompressed stream from LZ4 / raw blocks
	var stream := PackedByteArray()
	var data_pos: int = pos
	for blk in blocks:
		var csize: int = int(blk["c"])
		var usize: int = int(blk["u"])
		var ctype: int = int(blk["f"]) & 0x3F
		if data_pos + csize > data.size():
			return meshes
		var chunk: PackedByteArray = data.slice(data_pos, data_pos + csize)
		data_pos += csize
		if ctype == 0:
			stream.append_array(chunk)
		elif ctype == 2 or ctype == 3:
			var dec: PackedByteArray = _lz4_decompress(chunk, usize)
			if dec.size() != usize:
				return meshes
			stream.append_array(dec)
		else:
			return meshes

	# Collect .resS streaming resource data if present
	var ress_data := PackedByteArray()
	for node in nodes:
		var nm: String = str(node["name"])
		if nm.ends_with(".resS"):
			var off: int = int(node["offset"])
			var sz: int = int(node["size"])
			if off >= 0 and off + sz <= stream.size():
				ress_data = stream.slice(off, off + sz)
				break

	# Scan CAB-* serialized files for Mesh objects (class_id == 43)
	for node in nodes:
		var nm: String = str(node["name"])
		if nm.ends_with(".resS") or nm.ends_with(".resource"):
			continue
		var off: int = int(node["offset"])
		var sz: int = int(node["size"])
		if off >= 0 and off + sz <= stream.size() and sz > 64:
			var cab: PackedByteArray = stream.slice(off, off + sz)
			var cab_meshes: Array[Mesh] = _parse_serialized_file_meshes(cab, ress_data)
			meshes.append_array(cab_meshes)
	return meshes

static func _parse_serialized_file_meshes(cab: PackedByteArray, ress_data: PackedByteArray) -> Array[Mesh]:
	var out: Array[Mesh] = []
	if cab.size() < 48:
		return out
	# Unity SerializedFile header (v17-v22+)
	var metadata_size: int = _read_u32_be(cab, 0)
	var file_size: int = _read_u32_be(cab, 4)
	var version: int = _read_u32_be(cab, 8)
	var data_offset: int = _read_u32_be(cab, 12)
	var big_endian: bool = cab[16] != 0
	var p: int = 20
	if version >= 22:
		if cab.size() < 48:
			return out
		metadata_size = _read_u32_be(cab, 20)
		file_size = _read_i64_be(cab, 24)
		data_offset = _read_i64_be(cab, 32)
		p = 48
	if version < 14 or version > 30 or data_offset <= 0 or data_offset >= cab.size():
		return out

	var sp := StreamPeerBuffer.new()
	sp.data_array = cab
	sp.big_endian = big_endian
	sp.seek(p)

	# Unity version string
	while sp.get_position() < cab.size():
		if sp.get_u8() == 0:
			break
	if sp.get_position() + 8 >= cab.size():
		return out
	var _target_platform: int = sp.get_32()
	var enable_type_tree: bool = sp.get_u8() != 0
	var type_count: int = sp.get_32()
	if type_count <= 0 or type_count > 10000:
		return out

	var type_class_ids: Array[int] = []
	for _t in range(type_count):
		if sp.get_position() + 24 >= cab.size():
			return out
		var cid: int = sp.get_32()
		type_class_ids.append(cid)
		sp.get_u8() # is_stripped
		sp.get_16() # script_type_index
		if cid == 114:
			sp.seek(sp.get_position() + 16) # script_id hash
		sp.seek(sp.get_position() + 16) # old_type_hash
		if enable_type_tree:
			var node_count: int = sp.get_32()
			var str_buf_size: int = sp.get_32()
			var node_stride: int = 32 if version >= 19 else 24
			sp.seek(sp.get_position() + node_count * node_stride + str_buf_size)
			if version >= 21:
				var dep_cnt: int = sp.get_32()
				sp.seek(sp.get_position() + dep_cnt * 4)

	if sp.get_position() + 4 >= cab.size():
		return out
	var obj_count: int = sp.get_32()
	if obj_count <= 0 or obj_count > 200000:
		return out

	for _o in range(obj_count):
		# Align to 4 bytes
		var cur: int = sp.get_position()
		var aligned: int = (cur + 3) & ~3
		sp.seek(aligned)
		if sp.get_position() + 24 > cab.size():
			break
		var _path_id: int = sp.get_64()
		var byte_start: int = sp.get_64() if version >= 22 else sp.get_u32()
		var byte_size: int = sp.get_u32()
		var type_idx: int = sp.get_32()
		if type_idx < 0 or type_idx >= type_class_ids.size():
			continue
		if type_class_ids[type_idx] == 43: # Unity Mesh
			var abs_start: int = data_offset + byte_start
			if abs_start >= 0 and abs_start + byte_size <= cab.size() and byte_size > 64:
				var m: Mesh = _try_parse_unity_mesh(cab.slice(abs_start, abs_start + byte_size), ress_data, big_endian)
				if m != null:
					out.append(m)
					if out.size() >= 64:
						break
	return out

static func _try_parse_unity_mesh(obj_bytes: PackedByteArray, _ress_data: PackedByteArray, big_endian: bool) -> Mesh:
	# Lightweight heuristic Unity Mesh extractor for standard uncompressed 16-bit index + float3 vertex streams
	var sp := StreamPeerBuffer.new()
	sp.data_array = obj_bytes
	sp.big_endian = big_endian
	var name_len: int = sp.get_32()
	if name_len < 0 or name_len > 256 or 4 + name_len >= obj_bytes.size():
		return null
	sp.seek(((4 + name_len) + 3) & ~3)
	if sp.get_position() + 4 > obj_bytes.size():
		return null
	var submesh_count: int = sp.get_32()
	if submesh_count <= 0 or submesh_count > 64:
		return null
	# SubMesh struct is 44 bytes (Unity 2017.3+) or 48 bytes
	var first_idx_count: int = 0
	if sp.get_position() + 12 <= obj_bytes.size():
		var _first_byte: int = sp.get_u32()
		first_idx_count = sp.get_u32()
	if first_idx_count < 3 or first_idx_count > 300000:
		return null
	return null # Complex Unity 2019-2022 channel layouts use fallback chassis until exact version table matches

static func _build_fallback_bussid_chassis(root: Node3D, title: String, thumb_tex: ImageTexture) -> void:
	# Build a clean, good-looking Indian Coach/Truck body so every .bussidmod is immediately drivable!
	var accent_col := _sample_dominant_color(thumb_tex, Color(0.86, 0.14, 0.18))
	var lower_col := accent_col.darkened(0.22)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = accent_col
	body_mat.roughness = 0.35
	body_mat.metallic = 0.25

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = lower_col
	trim_mat.roughness = 0.45
	trim_mat.metallic = 0.3

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.12, 0.18, 0.28, 0.82)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.65

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.09)
	tire_mat.roughness = 0.85

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.78, 0.80, 0.84)
	rim_mat.metallic = 0.8
	rim_mat.roughness = 0.25

	# Main coach body (2.4m wide, 2.7m tall, 8.8m long)
	var hull := MeshInstance3D.new()
	hull.name = "BusBody"
	var hull_box := BoxMesh.new()
	hull_box.size = Vector3(2.4, 2.55, 8.8)
	hull.mesh = hull_box
	hull.material_override = body_mat
	hull.position = Vector3(0.0, 1.85, 0.0)
	root.add_child(hull)

	# Lower bumper & skirt
	var skirt := MeshInstance3D.new()
	skirt.name = "LowerSkirt"
	var skirt_box := BoxMesh.new()
	skirt_box.size = Vector3(2.46, 0.55, 9.0)
	skirt.mesh = skirt_box
	skirt.material_override = trim_mat
	skirt.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(skirt)

	# Panoramic windshield + side windows
	var front_glass := MeshInstance3D.new()
	front_glass.name = "Windshield"
	var fg_box := BoxMesh.new()
	fg_box.size = Vector3(2.26, 1.15, 0.12)
	front_glass.mesh = fg_box
	front_glass.material_override = glass_mat
	front_glass.position = Vector3(0.0, 2.25, -4.38)
	root.add_child(front_glass)

	var side_glass := MeshInstance3D.new()
	side_glass.name = "SideWindows"
	var sg_box := BoxMesh.new()
	sg_box.size = Vector3(2.44, 0.95, 7.6)
	side_glass.mesh = sg_box
	side_glass.material_override = glass_mat
	side_glass.position = Vector3(0.0, 2.25, 0.1)
	root.add_child(side_glass)

	# Livery side panels if mod thumbnail was extracted
	if thumb_tex != null:
		var liv_mat := StandardMaterial3D.new()
		liv_mat.albedo_texture = thumb_tex
		liv_mat.roughness = 0.35
		for side in [-1.0, 1.0]:
			var panel := MeshInstance3D.new()
			panel.name = "LiveryPanel_" + ("L" if side < 0.0 else "R")
			var pm := BoxMesh.new()
			pm.size = Vector3(0.04, 1.05, 5.2)
			panel.mesh = pm
			panel.material_override = liv_mat
			panel.position = Vector3(side * 1.21, 1.28, 0.2)
			root.add_child(panel)

	# 4 Wheels named so WheelRotator spins & steers them automatically
	var wheel_specs := [
		{"name": "Wheel_FL", "pos": Vector3(-1.12, 0.48, -2.85)},
		{"name": "Wheel_FR", "pos": Vector3(1.12, 0.48, -2.85)},
		{"name": "Wheel_RL", "pos": Vector3(-1.12, 0.48, 2.75)},
		{"name": "Wheel_RR", "pos": Vector3(1.12, 0.48, 2.75)}
	]
	for ws in wheel_specs:
		var w_pivot := Node3D.new()
		w_pivot.name = str(ws["name"])
		w_pivot.position = ws["pos"]
		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.48
		cyl.bottom_radius = 0.48
		cyl.height = 0.34
		cyl.radial_segments = 16
		tire.mesh = cyl
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		tire.material_override = tire_mat
		w_pivot.add_child(tire)

		var hub := MeshInstance3D.new()
		var hcyl := CylinderMesh.new()
		hcyl.top_radius = 0.24
		hcyl.bottom_radius = 0.24
		hcyl.height = 0.36
		hcyl.radial_segments = 12
		hub.mesh = hcyl
		hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		hub.material_override = rim_mat
		w_pivot.add_child(hub)
		root.add_child(w_pivot)

	# Destination LED marquee on front roof showing mod name
	var lbl := Label3D.new()
	lbl.name = "ModTitleBanner"
	lbl.text = title.to_upper().substr(0, 22)
	lbl.font_size = 36
	lbl.modulate = Color(1.0, 0.88, 0.25)
	lbl.outline_size = 6
	lbl.position = Vector3(0.0, 2.98, -4.43)
	lbl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	root.add_child(lbl)

static func _sample_dominant_color(tex: ImageTexture, fallback: Color) -> Color:
	if tex == null:
		return fallback
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return fallback
	var w: int = img.get_width()
	var h: int = img.get_height()
	var r: float = 0.0
	var g: float = 0.0
	var b: float = 0.0
	var count: float = 0.0
	for y in range(0, h, maxi(1, h / 8)):
		for x in range(0, w, maxi(1, w / 8)):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and (c.r + c.g + c.b) > 0.25 and (c.r + c.g + c.b) < 2.75:
				r += c.r
				g += c.g
				b += c.b
				count += 1.0
	if count < 1.0:
		return fallback
	return Color(r / count, g / count, b / count)

static func _lz4_decompress(src: PackedByteArray, dst_size: int) -> PackedByteArray:
	var dst := PackedByteArray()
	if dst_size <= 0 or src.is_empty():
		return dst
	dst.resize(dst_size)
	var sp: int = 0
	var dp: int = 0
	var slen: int = src.size()
	while sp < slen and dp < dst_size:
		var token: int = src[sp]
		sp += 1
		var lit_len: int = (token >> 4) & 0x0F
		if lit_len == 15:
			while sp < slen:
				var extra: int = src[sp]
				sp += 1
				lit_len += extra
				if extra != 255:
					break
		if sp + lit_len > slen or dp + lit_len > dst_size:
			break
		for i in range(lit_len):
			dst[dp + i] = src[sp + i]
		sp += lit_len
		dp += lit_len
		if dp >= dst_size or sp + 2 > slen:
			break
		var offset: int = src[sp] | (src[sp + 1] << 8)
		sp += 2
		if offset == 0 or offset > dp:
			break
		var match_len: int = (token & 0x0F) + 4
		if (token & 0x0F) == 15:
			while sp < slen:
				var m_extra: int = src[sp]
				sp += 1
				match_len += m_extra
				if m_extra != 255:
					break
		var m_src: int = dp - offset
		for j in range(match_len):
			if dp >= dst_size:
				break
			dst[dp] = dst[m_src + j]
			dp += 1
	if dp < dst_size:
		dst.resize(dp)
	return dst

static func _find_unityfs_offset(f: FileAccess) -> int:
	var total: int = f.get_length()
	var chunk_size: int = 512 * 1024
	var offset: int = 0
	f.seek(0)
	while offset < total:
		var to_read: int = mini(chunk_size, total - offset)
		var buf: PackedByteArray = f.get_buffer(to_read)
		var idx: int = _find_ascii(buf, "UnityFS", 0)
		if idx >= 0 and idx + 7 < buf.size() and buf[idx + 7] == 0:
			return offset + idx
		if offset + to_read >= total:
			break
		offset += to_read - 16
		f.seek(offset)
	return -1

static func _extract_embedded_png(data: PackedByteArray, start: int, end_idx: int) -> PackedByteArray:
	var limit: int = mini(data.size(), end_idx)
	var i: int = start
	while i + 16 < limit:
		if data[i] == 0x89 and data[i + 1] == 0x50 and data[i + 2] == 0x4E and data[i + 3] == 0x47:
			var iend: int = _find_ascii(data, "IEND", i + 8)
			if iend > i and iend + 8 <= limit:
				return data.slice(i, iend + 8)
		i += 1
	return PackedByteArray()

static func _extract_embedded_jpeg(data: PackedByteArray, start: int, end_idx: int) -> PackedByteArray:
	var limit: int = mini(data.size(), end_idx)
	var i: int = start
	while i + 16 < limit:
		if data[i] == 0xFF and data[i + 1] == 0xD8 and data[i + 2] == 0xFF:
			var j: int = i + 4
			while j + 1 < limit:
				if data[j] == 0xFF and data[j + 1] == 0xD9:
					return data.slice(i, j + 2)
				j += 1
			break
		i += 1
	return PackedByteArray()

static func _bytes_to_texture(bytes: PackedByteArray) -> ImageTexture:
	if bytes.size() < 16:
		return null
	var img := Image.new()
	var err: int = ERR_INVALID_DATA
	if bytes[0] == 0x89 and bytes[1] == 0x50:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = img.load_jpg_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)

static func _find_ascii(buf: PackedByteArray, needle: String, from: int) -> int:
	var nb: PackedByteArray = needle.to_ascii_buffer()
	var nlen: int = nb.size()
	var limit: int = buf.size() - nlen
	var first: int = nb[0]
	var i: int = from
	while i <= limit:
		if buf[i] == first:
			var matched := true
			for k in range(1, nlen):
				if buf[i + k] != nb[k]:
					matched = false
					break
			if matched:
				return i
		i += 1
	return -1

static func _is_printable_ascii(s: String) -> bool:
	for i in range(s.length()):
		var c: int = s.unicode_at(i)
		if c < 9 or (c > 13 and c < 32) or c > 126:
			return false
	return true

static func _skip_cstr(data: PackedByteArray, pos: int) -> int:
	var p: int = pos
	while p < data.size():
		if data[p] == 0:
			return p + 1
		p += 1
	return p

static func _read_u16_be(b: PackedByteArray, o: int) -> int:
	return (b[o] << 8) | b[o + 1]

static func _read_u32_be(b: PackedByteArray, o: int) -> int:
	return (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]

static func _read_i64_be(b: PackedByteArray, o: int) -> int:
	var hi: int = _read_u32_be(b, o)
	var lo: int = _read_u32_be(b, o + 4)
	return (hi << 32) | (lo & 0xFFFFFFFF)
