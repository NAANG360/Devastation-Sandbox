class_name ModShowroomUI
extends CanvasLayer

# Peak 3D Mod Showroom launched from the bottom-left Mod icon on NetworkManager's menu.
# Features a live 3D rotating pedestal SubViewport, .bussidmod / .dmod / .glb import,
# custom .png/.jpg livery application, and unique 4-digit phone number display.

var panel: PanelContainer = null
var mod_list_vbox: VBoxContainer = null
var status_lbl: Label = null
var info_lbl: Label = null
var sub_vp: SubViewport = null
var pedestal_pivot: Node3D = null
var preview_holder: Node3D = null
var selected_code: String = ""
var is_open: bool = false

func _ready() -> void:
	layer = 92
	_build_ui()
	var mm: Node = get_node_or_null("/root/ModManager")
	if is_instance_valid(mm) and mm.has_signal("mods_changed"):
		mm.connect("mods_changed", _refresh_list)

func toggle_showroom() -> void:
	is_open = not is_open
	if is_instance_valid(panel):
		panel.visible = is_open
	if is_open:
		_refresh_list()

func _process(delta: float) -> void:
	if is_open and is_instance_valid(pedestal_pivot):
		pedestal_pivot.rotate_y(delta * 0.65)

func _build_ui() -> void:
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 36
	panel.offset_right = -36
	panel.offset_top = 28
	panel.offset_bottom = -28
	panel.visible = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.10, 0.97)
	bg.border_color = Color(0.28, 0.30, 0.34, 1.0)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	bg.content_margin_left = 16
	bg.content_margin_right = 16
	bg.content_margin_top = 14
	bg.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	# Top Header
	var top := HBoxContainer.new()
	root_v.add_child(top)
	var title := Label.new()
	title.text = "VEHICLE MOD GARAGE  —  BUSSID / .DMOD / .GLB"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.95, 0.95, 0.93))
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(78, 32)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(toggle_showroom)
	top.add_child(close_btn)

	# Main split: Left controls + list | Right 3D spinning pedestal
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root_v.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(270, 0)
	left.add_theme_constant_override("separation", 8)
	split.add_child(left)

	var imp_mod := Button.new()
	imp_mod.text = "+ Import Vehicle Mod (.bussidmod / .glb)"
	imp_mod.custom_minimum_size = Vector2(0, 38)
	imp_mod.focus_mode = Control.FOCUS_NONE
	imp_mod.pressed.connect(_on_import_mod)
	left.add_child(imp_mod)

	var imp_liv := Button.new()
	imp_liv.text = "+ Apply Livery Texture (.png / .jpg)"
	imp_liv.custom_minimum_size = Vector2(0, 34)
	imp_liv.focus_mode = Control.FOCUS_NONE
	imp_liv.pressed.connect(_on_import_livery)
	left.add_child(imp_liv)

	status_lbl = Label.new()
	status_lbl.text = "Select a mod to inspect on the turntable."
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.add_theme_font_size_override("font_size", 11)
	status_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84))
	left.add_child(status_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sc)

	mod_list_vbox = VBoxContainer.new()
	mod_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mod_list_vbox.add_theme_constant_override("separation", 6)
	sc.add_child(mod_list_vbox)

	# Right: 3D Spinning Pedestal Showcase
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	split.add_child(right)

	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vbg := StyleBoxFlat.new()
	vbg.bg_color = Color(0.05, 0.06, 0.07, 1.0)
	vbg.border_color = Color(0.24, 0.26, 0.30, 1.0)
	vbg.set_border_width_all(1)
	vbg.set_corner_radius_all(6)
	vp_frame.add_theme_stylebox_override("panel", vbg)
	right.add_child(vp_frame)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_child(vpc)

	sub_vp = SubViewport.new()
	sub_vp.own_world_3d = true
	sub_vp.transparent_bg = false
	sub_vp.msaa_3d = Viewport.MSAA_2X
	sub_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vpc.add_child(sub_vp)

	_build_3d_pedestal_stage()

	info_lbl = Label.new()
	info_lbl.text = "No vehicle selected"
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_lbl.add_theme_font_size_override("font_size", 13)
	info_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.62))
	right.add_child(info_lbl)

func _build_3d_pedestal_stage() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.72, 0.84)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	sub_vp.add_child(env_node)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	key_light.light_energy = 1.25
	sub_vp.add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(-5.0, 4.0, -5.0)
	rim_light.light_color = Color(0.55, 0.78, 1.0)
	rim_light.light_energy = 2.0
	rim_light.omni_range = 24.0
	sub_vp.add_child(rim_light)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 3.2, 8.8)
	cam.look_at(Vector3(0.0, 1.1, 0.0), Vector3.UP)
	cam.fov = 48.0
	cam.current = true
	sub_vp.add_child(cam)

	pedestal_pivot = Node3D.new()
	pedestal_pivot.name = "PedestalPivot"
	sub_vp.add_child(pedestal_pivot)

	# Sleek metallic turntable disc
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.4
	cyl.bottom_radius = 4.7
	cyl.height = 0.32
	cyl.radial_segments = 32
	base.mesh = cyl
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.14, 0.15, 0.17)
	bmat.metallic = 0.7
	bmat.roughness = 0.28
	base.material_override = bmat
	base.position = Vector3(0.0, -0.16, 0.0)
	pedestal_pivot.add_child(base)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.32
	tm.outer_radius = 4.48
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.92, 0.68, 0.22)
	rmat.emission_enabled = true
	rmat.emission = Color(0.92, 0.68, 0.22)
	rmat.emission_energy_multiplier = 1.6
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.01, 0.0)
	pedestal_pivot.add_child(ring)

	preview_holder = Node3D.new()
	preview_holder.name = "PreviewHolder"
	pedestal_pivot.add_child(preview_holder)

func _refresh_list() -> void:
	if not is_instance_valid(mod_list_vbox):
		return
	for c in mod_list_vbox.get_children():
		c.queue_free()
	var mm: Node = get_node_or_null("/root/ModManager")
	if not is_instance_valid(mm) or not mm.has_method("list_vehicle_mods"):
		return
	var mods: Array = mm.call("list_vehicle_mods")
	if mods.is_empty():
		var empty := Label.new()
		empty.text = "No mods imported yet.\nTap '+ Import Vehicle Mod' to load a .bussidmod, .dmod, or .glb file."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
		mod_list_vbox.add_child(empty)
		_clear_preview()
		return
	for m in mods:
		var md: Dictionary = m as Dictionary
		var code: String = str(md.get("code", ""))
		var nm: String = str(md.get("name", "Mod"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		mod_list_vbox.add_child(row)

		var btn := Button.new()
		btn.text = "#" + code + "  " + nm.substr(0, 18)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_select_mod.bind(code))
		row.add_child(btn)

		var del := Button.new()
		del.text = "X"
		del.custom_minimum_size = Vector2(30, 34)
		del.focus_mode = Control.FOCUS_NONE
		del.pressed.connect(func():
			mm.call("remove_mod_by_code", code)
			if selected_code == code:
				selected_code = ""
				_clear_preview()
		)
		row.add_child(del)

	if selected_code.is_empty() and not mods.is_empty():
		_select_mod(str((mods[0] as Dictionary).get("code", "")))

func _clear_preview() -> void:
	if is_instance_valid(preview_holder):
		for c in preview_holder.get_children():
			c.queue_free()
	if is_instance_valid(info_lbl):
		info_lbl.text = "No vehicle selected"

func _select_mod(code: String) -> void:
	selected_code = code
	_clear_preview()
	var mm: Node = get_node_or_null("/root/ModManager")
	if not is_instance_valid(mm) or not mm.has_method("build_preview_node"):
		return
	var entry: Dictionary = mm.call("get_mod_by_code", code) as Dictionary
	var visual: Node3D = mm.call("build_preview_node", code) as Node3D
	if is_instance_valid(visual):
		preview_holder.add_child(visual)
	var nm: String = str(entry.get("name", "Mod"))
	var auth: String = str(entry.get("author", "Community"))
	var liv: String = " | Custom Livery" if not str(entry.get("livery_path", "")).is_empty() else ""
	info_lbl.text = "%s  by %s  —  Phone Dial: #%s%s" % [nm, auth, code, liv]

func _on_import_mod() -> void:
	var filters := PackedStringArray(["*.bussidmod,*.bussidvehicle,*.dmod,*.glb,*.gltf,*.zip ; Vehicle Mods"])
	DisplayServer.file_dialog_show("Import Vehicle Mod", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, func(ok: bool, paths: PackedStringArray, _idx: int):
		if not ok or paths.is_empty():
			return
		var mm: Node = get_node_or_null("/root/ModManager")
		if is_instance_valid(mm):
			var res: Dictionary = mm.call("import_mod_file", paths[0]) as Dictionary
			if bool(res.get("ok", false)):
				var c: String = str(res.get("code", ""))
				status_lbl.text = "Imported! Assigned Phone Dial #" + c
				_select_mod(c)
			else:
				status_lbl.text = "Error: " + str(res.get("error", "Failed"))
	)

func _on_import_livery() -> void:
	if selected_code.is_empty():
		status_lbl.text = "Select a vehicle mod first before applying a livery!"
		return
	var filters := PackedStringArray(["*.png,*.jpg,*.jpeg ; Livery Images"])
	DisplayServer.file_dialog_show("Select Livery Image", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, func(ok: bool, paths: PackedStringArray, _idx: int):
		if not ok or paths.is_empty():
			return
		var mm: Node = get_node_or_null("/root/ModManager")
		if is_instance_valid(mm) and mm.has_method("apply_livery_to_mod"):
			var ok_l: bool = bool(mm.call("apply_livery_to_mod", selected_code, paths[0]))
			status_lbl.text = "Livery applied to #" + selected_code + "!" if ok_l else "Failed to load livery image."
			if ok_l:
				_select_mod(selected_code)
	)
