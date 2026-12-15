class_name InteractiveCityMap
extends CanvasLayer

var player: CharacterBody3D = null
var is_open: bool = false
var map_open_btn: Button = null
var overlay: PanelContainer = null
var map_canvas: Control = null
var info_label: Label = null
var wp_btn: Button = null
var tp_btn: Button = null
var selected_poi: Dictionary = {}
var pois: Array[Dictionary] = []
var waypoint_beam: MeshInstance3D = null
var map_scale: float = 2.0 # pixels per meter

func _ready():
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as CharacterBody3D
	_build_ui()

func _build_ui():
	# Compact clickable button right at the top-right minimap corner!
	map_open_btn = Button.new()
	map_open_btn.text = "🗺️ MAP"
	map_open_btn.focus_mode = Control.FOCUS_NONE
	map_open_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_open_btn.offset_left = -96
	map_open_btn.offset_right = -12
	map_open_btn.offset_top = 12
	map_open_btn.offset_bottom = 48
	map_open_btn.add_theme_font_size_override("font_size", 15)
	map_open_btn.add_theme_color_override("font_color", Color.WHITE)
	var mb := StyleBoxFlat.new()
	mb.bg_color = Color(0.1, 0.45, 0.85, 0.9)
	mb.border_color = Color(1, 1, 1, 0.85)
	mb.set_border_width_all(2)
	mb.set_corner_radius_all(10)
	map_open_btn.add_theme_stylebox_override("normal", mb)
	map_open_btn.add_theme_stylebox_override("hover", mb)
	map_open_btn.add_theme_stylebox_override("pressed", mb)
	map_open_btn.button_down.connect(toggle_map)
	add_child(map_open_btn)

	# Full-screen interactive City Map modal
	overlay = PanelContainer.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.offset_left = 28
	overlay.offset_right = -28
	overlay.offset_top = 24
	overlay.offset_bottom = -24
	overlay.visible = false
	var obg := StyleBoxFlat.new()
	obg.bg_color = Color(0.06, 0.1, 0.16, 0.96)
	obg.border_color = Color(0.25, 0.85, 1.0)
	obg.set_border_width_all(3)
	obg.set_corner_radius_all(18)
	obg.content_margin_left = 14
	obg.content_margin_right = 14
	obg.content_margin_top = 12
	obg.content_margin_bottom = 12
	overlay.add_theme_stylebox_override("panel", obg)
	add_child(overlay)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	overlay.add_child(root_v)

	var top_h := HBoxContainer.new()
	root_v.add_child(top_h)

	var title := Label.new()
	title.text = "🗺️ DEVASTATION CITY MAP — TAP ANY ICON FOR WAYPOINT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25))
	top_h.add_child(title)

	var close_b := Button.new()
	close_b.text = "✕ CLOSE"
	close_b.custom_minimum_size = Vector2(100, 38)
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.button_down.connect(toggle_map)
	top_h.add_child(close_b)

	map_canvas = Control.new()
	map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_canvas.clip_contents = true
	map_canvas.draw.connect(_on_map_draw)
	map_canvas.gui_input.connect(_on_map_input)
	root_v.add_child(map_canvas)

	var foot_h := HBoxContainer.new()
	foot_h.add_theme_constant_override("separation", 10)
	root_v.add_child(foot_h)

	info_label = Label.new()
	info_label.text = "🍔 Food  🔫 Gun Store  🛒 Mart  ☕ Chai  🔊 DJ  💜 Shrine  🛸 UFO  📦 Crate"
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.85, 0.94, 1.0))
	foot_h.add_child(info_label)

	wp_btn = Button.new()
	wp_btn.text = "📍 SET WAYPOINT"
	wp_btn.custom_minimum_size = Vector2(145, 40)
	wp_btn.focus_mode = Control.FOCUS_NONE
	wp_btn.visible = false
	wp_btn.button_down.connect(_set_waypoint_to_selected)
	foot_h.add_child(wp_btn)

	tp_btn = Button.new()
	tp_btn.text = "🚀 FAST TRAVEL"
	tp_btn.custom_minimum_size = Vector2(140, 40)
	tp_btn.focus_mode = Control.FOCUS_NONE
	tp_btn.visible = false
	tp_btn.button_down.connect(_fast_travel_to_selected)
	foot_h.add_child(tp_btn)

func toggle_map():
	is_open = not is_open
	overlay.visible = is_open
	if is_open:
		_collect_pois()
		map_canvas.queue_redraw()

func _collect_pois():
	pois.clear()
	var scene: Node = get_tree().current_scene
	if not scene:
		return

	# 1. Enterable Buildings (WacDonald's, Gun Store, Dude Mart)
	var ebm: Node = scene.find_child("EnterableBuildingsManager", true, false)
	if is_instance_valid(ebm) and "map_markers" in ebm:
		for mk in (ebm.get("map_markers") as Array):
			pois.append(mk as Dictionary)

	# 2. Living City Landmarks & Easter Eggs (including NAANG360 Shrine!)
	var lcm: Node = scene.find_child("LivingCityManager", true, false)
	if is_instance_valid(lcm):
		var named_checks: Array[Dictionary] = [
			{"node": "SharmaJiChaiStall", "name": "Sharma Ji Chai", "icon": "☕", "col": Color(1.0, 0.58, 0.15)},
			{"node": "GullyDJParty", "name": "Gully DJ Party", "icon": "🔊", "col": Color(0.85, 0.25, 1.0)},
			{"node": "EasterEgg_DevShrine", "name": "NAANG360 Shrine", "icon": "💜", "col": Color(0.7, 0.35, 1.0)},
			{"node": "EasterEgg_UFO", "name": "Alien UFO", "icon": "🛸", "col": Color(0.2, 1.0, 0.45)},
			{"node": "EasterEgg_RedButton", "name": "Red Button", "icon": "🔴", "col": Color(1.0, 0.2, 0.2)},
			{"node": "EasterEgg_GoldenDuck", "name": "Golden Duck", "icon": "🦆", "col": Color(1.0, 0.9, 0.1)},
			{"node": "EasterEgg_GoldenToilet", "name": "Royal Throne", "icon": "🚽", "col": Color(1.0, 0.85, 0.25)},
			{"node": "MegaBouncePad", "name": "Bounce Pad", "icon": "🟢", "col": Color(0.2, 1.0, 0.35)}
		]
		for nc in named_checks:
			var found: Node = lcm.find_child(str(nc["node"]), true, false)
			if is_instance_valid(found) and found is Node3D:
				pois.append({"name": nc["name"], "icon": nc["icon"], "pos": (found as Node3D).global_position, "col": nc["col"]})

	# 3. Live Chaos Crate & Stunt Ring
	var crate: Node = scene.find_child("GoldenChaosCrate", true, false)
	if is_instance_valid(crate) and crate is Node3D:
		pois.append({"name": "Golden Chaos Crate", "icon": "📦", "pos": (crate as Node3D).global_position, "col": Color(1.0, 0.85, 0.1)})
	var ring: Node = scene.find_child("NeonStuntRing", true, false)
	if is_instance_valid(ring) and ring is Node3D:
		pois.append({"name": "Neon Stunt Ring", "icon": "💎", "pos": (ring as Node3D).global_position, "col": Color(0.15, 0.95, 1.0)})

func _get_player_pos() -> Vector3:
	if not is_instance_valid(player):
		return Vector3.ZERO
	var cur_c = player.get("current_car")
	if is_instance_valid(cur_c) and cur_c is Node3D:
		return (cur_c as Node3D).global_position
	return player.global_position

func _world_to_map(wpos: Vector3) -> Vector2:
	var center: Vector2 = map_canvas.size * 0.5
	var ppos: Vector3 = _get_player_pos()
	return center + Vector2((wpos.x - ppos.x) * map_scale, (wpos.z - ppos.z) * map_scale)

func _on_map_draw():
	var sz: Vector2 = map_canvas.size
	var center: Vector2 = sz * 0.5
	# Clean city radar grid
	map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.14, 0.22))
	var step: float = 40.0
	var x: float = fmod(center.x, step)
	while x < sz.x:
		map_canvas.draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.16, 0.26, 0.38, 0.55), 1.0)
		x += step
	var y: float = fmod(center.y, step)
	while y < sz.y:
		map_canvas.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.16, 0.26, 0.38, 0.55), 1.0)
		y += step

	# Range rings (50m, 100m)
	map_canvas.draw_arc(center, 50.0 * map_scale, 0.0, TAU, 48, Color(0.25, 0.6, 0.85, 0.35), 1.5)
	map_canvas.draw_arc(center, 100.0 * map_scale, 0.0, TAU, 48, Color(0.25, 0.6, 0.85, 0.25), 1.5)

	var font: Font = ThemeDB.fallback_font
	# Draw POIs
	for poi in pois:
		var mp: Vector2 = _world_to_map(poi["pos"] as Vector3)
		mp.x = clampf(mp.x, 22.0, sz.x - 22.0)
		mp.y = clampf(mp.y, 22.0, sz.y - 22.0)
		var col: Color = poi["col"] as Color
		var is_sel: bool = (selected_poi.has("name") and str(selected_poi["name"]) == str(poi["name"]))
		map_canvas.draw_circle(mp, 16.0 if is_sel else 12.0, col)
		if is_sel:
			map_canvas.draw_arc(mp, 20.0, 0.0, TAU, 24, Color.WHITE, 2.5)
		map_canvas.draw_string(font, mp + Vector2(-9, 6), str(poi["icon"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		map_canvas.draw_string(font, mp + Vector2(-28, 28), str(poi["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.98, 1.0))

	# Draw Player Arrow in Center
	map_canvas.draw_circle(center, 9.0, Color(0.2, 1.0, 0.4))
	map_canvas.draw_arc(center, 11.0, 0.0, TAU, 20, Color.WHITE, 2.0)
	map_canvas.draw_string(font, center + Vector2(-14, -14), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.3, 1.0, 0.45))

func _on_map_input(event: InputEvent):
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var click_pos: Vector2 = (event as InputEventMouseButton).position
		var sz: Vector2 = map_canvas.size
		var best: Dictionary = {}
		var best_d: float = 34.0
		for poi in pois:
			var mp: Vector2 = _world_to_map(poi["pos"] as Vector3)
			mp.x = clampf(mp.x, 22.0, sz.x - 22.0)
			mp.y = clampf(mp.y, 22.0, sz.y - 22.0)
			var d: float = click_pos.distance_to(mp)
			if d < best_d:
				best_d = d
				best = poi
		if not best.is_empty():
			selected_poi = best
			var dist_m: int = int(_get_player_pos().distance_to(best["pos"] as Vector3))
			info_label.text = "%s %s — %dm away" % [str(best["icon"]), str(best["name"]), dist_m]
			wp_btn.visible = true
			tp_btn.visible = true
			map_canvas.queue_redraw()

func _set_waypoint_to_selected():
	if selected_poi.is_empty() or not get_tree().current_scene:
		return
	if is_instance_valid(waypoint_beam):
		waypoint_beam.queue_free()
	var pos: Vector3 = selected_poi["pos"] as Vector3
	var col: Color = selected_poi["col"] as Color
	waypoint_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.9
	cyl.height = 85.0
	cyl.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.35)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material = mat
	waypoint_beam.mesh = cyl
	waypoint_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(waypoint_beam)
	waypoint_beam.global_position = pos + Vector3(0.0, 42.5, 0.0)
	var fun = player.get("fun_manager") if is_instance_valid(player) else null
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("📍 WAYPOINT SET: " + str(selected_poi["name"]), col)
	toggle_map()

func _fast_travel_to_selected():
	if selected_poi.is_empty() or not is_instance_valid(player):
		return
	var pos: Vector3 = selected_poi["pos"] as Vector3
	var cur_c = player.get("current_car")
	if is_instance_valid(cur_c) and cur_c is Node3D:
		(cur_c as Node3D).global_position = pos + Vector3(0.0, 2.0, 4.5)
	else:
		player.global_position = pos + Vector3(0.0, 1.5, 3.5)
		player.velocity = Vector3.ZERO
	var fun = player.get("fun_manager")
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("🚀 ARRIVED AT " + str(selected_poi["name"]), selected_poi["col"] as Color)
	toggle_map()
