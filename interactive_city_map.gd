class_name InteractiveCityMap
extends CanvasLayer

var player: CharacterBody3D = null
var is_open: bool = false
var minimap_tap_btn: Button = null
var overlay: PanelContainer = null
var map_canvas: Control = null
var info_label: Label = null
var wp_btn: Button = null
var tp_btn: Button = null
var selected_poi: Dictionary = {}
var pois: Array[Dictionary] = []
var waypoint_beam: MeshInstance3D = null
var map_scale: float = 2.0

func _ready():
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as CharacterBody3D
	_build_ui()
	call_deferred("_attach_to_existing_minimap")

func _attach_to_existing_minimap():
	# Bind directly over the player's existing minimap so there is ONE map, not two!
	if not is_instance_valid(player):
		return
	var mm_vp = player.get("minimap_viewport")
	var mm_ctrl: Control = null
	if is_instance_valid(mm_vp):
		var p_node: Node = mm_vp.get_parent()
		if p_node is Control:
			mm_ctrl = p_node as Control
	if is_instance_valid(mm_ctrl):
		var tap := Button.new()
		tap.name = "MinimapExpandButton"
		tap.set_anchors_preset(Control.PRESET_FULL_RECT)
		tap.flat = true
		tap.focus_mode = Control.FOCUS_NONE
		tap.mouse_filter = Control.MOUSE_FILTER_STOP
		tap.button_down.connect(toggle_map)
		mm_ctrl.add_child(tap)
		if is_instance_valid(minimap_tap_btn):
			minimap_tap_btn.visible = false

func _build_ui():
	# Fallback compact button ONLY if the scene's minimap control isn't found
	minimap_tap_btn = Button.new()
	minimap_tap_btn.text = "MAP"
	minimap_tap_btn.focus_mode = Control.FOCUS_NONE
	minimap_tap_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap_tap_btn.offset_left = -76
	minimap_tap_btn.offset_right = -12
	minimap_tap_btn.offset_top = 12
	minimap_tap_btn.offset_bottom = 44
	minimap_tap_btn.add_theme_font_size_override("font_size", 13)
	minimap_tap_btn.add_theme_color_override("font_color", Color(0.95, 0.95, 0.93))
	var mb := StyleBoxFlat.new()
	mb.bg_color = Color(0.12, 0.12, 0.14, 0.92)
	mb.border_color = Color(0.36, 0.36, 0.40)
	mb.set_border_width_all(1)
	mb.set_corner_radius_all(4)
	minimap_tap_btn.add_theme_stylebox_override("normal", mb)
	minimap_tap_btn.add_theme_stylebox_override("hover", mb)
	minimap_tap_btn.add_theme_stylebox_override("pressed", mb)
	minimap_tap_btn.button_down.connect(toggle_map)
	add_child(minimap_tap_btn)

	overlay = PanelContainer.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.offset_left = 26
	overlay.offset_right = -26
	overlay.offset_top = 22
	overlay.offset_bottom = -22
	overlay.visible = false
	var obg := StyleBoxFlat.new()
	obg.bg_color = Color(0.11, 0.11, 0.12, 0.97)
	obg.border_color = Color(0.32, 0.32, 0.36)
	obg.set_border_width_all(2)
	obg.set_corner_radius_all(6)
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
	title.text = "CITY MAP"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	top_h.add_child(title)

	var close_b := Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(90, 36)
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
	info_label.text = "Tap any marker to set a waypoint or fast travel."
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.76, 0.76, 0.78))
	foot_h.add_child(info_label)

	wp_btn = Button.new()
	wp_btn.text = "Set Waypoint"
	wp_btn.custom_minimum_size = Vector2(130, 38)
	wp_btn.focus_mode = Control.FOCUS_NONE
	wp_btn.visible = false
	wp_btn.button_down.connect(_set_waypoint_to_selected)
	foot_h.add_child(wp_btn)

	tp_btn = Button.new()
	tp_btn.text = "Fast Travel"
	tp_btn.custom_minimum_size = Vector2(120, 38)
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

	var ebm: Node = scene.find_child("EnterableBuildingsManager", true, false)
	if is_instance_valid(ebm) and "map_markers" in ebm:
		for mk in (ebm.get("map_markers") as Array):
			pois.append(mk as Dictionary)

	var lcm: Node = scene.find_child("LivingCityManager", true, false)
	if is_instance_valid(lcm):
		var named_checks: Array[Dictionary] = [
			{"node": "SharmaJiChaiStall", "name": "Chai Stall", "code": "C", "col": Color(0.84, 0.52, 0.22)},
			{"node": "EasterEgg_DevShrine", "name": "NAANG360 Shrine", "code": "S", "col": Color(0.56, 0.36, 0.88)},
			{"node": "MegaBouncePad", "name": "Launch Pad", "code": "L", "col": Color(0.28, 0.76, 0.38)}
		]
		for nc in named_checks:
			var found: Node = lcm.find_child(str(nc["node"]), true, false)
			if is_instance_valid(found) and found is Node3D:
				pois.append({"name": nc["name"], "code": nc["code"], "pos": (found as Node3D).global_position, "col": nc["col"]})

	var crate: Node = scene.find_child("GoldenChaosCrate", true, false)
	if is_instance_valid(crate) and crate is Node3D:
		pois.append({"name": "Supply Crate", "code": "B", "pos": (crate as Node3D).global_position, "col": Color(0.92, 0.74, 0.2)})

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
	map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.14, 0.15, 0.16))
	var step: float = 40.0
	var x: float = fmod(center.x, step)
	while x < sz.x:
		map_canvas.draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.22, 0.23, 0.25, 0.6), 1.0)
		x += step
	var y: float = fmod(center.y, step)
	while y < sz.y:
		map_canvas.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.22, 0.23, 0.25, 0.6), 1.0)
		y += step

	map_canvas.draw_arc(center, 50.0 * map_scale, 0.0, TAU, 48, Color(0.32, 0.34, 0.38, 0.5), 1.0)
	map_canvas.draw_arc(center, 100.0 * map_scale, 0.0, TAU, 48, Color(0.32, 0.34, 0.38, 0.35), 1.0)

	var font: Font = ThemeDB.fallback_font
	for poi in pois:
		var mp: Vector2 = _world_to_map(poi["pos"] as Vector3)
		mp.x = clampf(mp.x, 22.0, sz.x - 22.0)
		mp.y = clampf(mp.y, 22.0, sz.y - 22.0)
		var col: Color = poi["col"] as Color
		var is_sel: bool = (selected_poi.has("name") and str(selected_poi["name"]) == str(poi["name"]))
		map_canvas.draw_circle(mp, 14.0 if is_sel else 11.0, col)
		if is_sel:
			map_canvas.draw_arc(mp, 18.0, 0.0, TAU, 24, Color(0.96, 0.96, 0.94), 2.0)
		map_canvas.draw_string(font, mp + Vector2(-4, 5), str(poi.get("code", "P")), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.08, 0.08, 0.1))
		map_canvas.draw_string(font, mp + Vector2(-28, 25), str(poi["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.92, 0.90))

	map_canvas.draw_circle(center, 8.0, Color(0.95, 0.95, 0.92))
	map_canvas.draw_arc(center, 10.0, 0.0, TAU, 20, Color(0.1, 0.1, 0.12), 2.0)
	map_canvas.draw_string(font, center + Vector2(-12, -14), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.95, 0.92))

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
			info_label.text = "%s — %dm away" % [str(best["name"]), dist_m]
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
	cyl.top_radius = 0.45
	cyl.bottom_radius = 0.75
	cyl.height = 80.0
	cyl.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.32)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material = mat
	waypoint_beam.mesh = cyl
	waypoint_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(waypoint_beam)
	waypoint_beam.global_position = pos + Vector3(0.0, 40.0, 0.0)
	toggle_map()

func _fast_travel_to_selected():
	if selected_poi.is_empty() or not is_instance_valid(player):
		return
	var pos: Vector3 = selected_poi["pos"] as Vector3
	var cur_c = player.get("current_car")
	if is_instance_valid(cur_c) and cur_c is Node3D:
		(cur_c as Node3D).global_position = pos + Vector3(0.0, 1.8, 4.0)
	else:
		player.global_position = pos + Vector3(0.0, 1.2, 3.2)
		player.velocity = Vector3.ZERO
	toggle_map()
