extends CanvasLayer

@onready var phone_container = find_child("PhoneContainer", true, false)
@onready var home_screen = find_child("HomeScreen", true, false)
@onready var dialer_screen = find_child("DialerScreen", true, false)
@onready var color_screen = find_child("ColorScreen", true, false)
@onready var color_grid = find_child("ColorGrid", true, false)
@onready var keypad_grid = find_child("KeypadGrid", true, false)

var number_display: Label = null
var phone_frame: PanelContainer = null
var garage_screen: Control = null
var garage_vbox: VBoxContainer = null
var mods_screen: Control = null
var mods_list_vbox: VBoxContainer = null
var mods_status_label: Label = null
var powers_screen: Control = null
var on_screen_y: float = 0.0
var off_screen_y: float = 900.0
var is_open: bool = false
var phone_tween: Tween = null
var close_bg: Button = null

const PHONE_W: float = 276.0
const PHONE_H: float = 468.0

const AVAILABLE_CAR_COLORS := [
	Color(0.92, 0.16, 0.16), Color(0.14, 0.48, 0.96), Color(0.14, 0.78, 0.34),
	Color(0.10, 0.10, 0.12), Color(0.96, 0.96, 0.98), Color(0.98, 0.82, 0.12),
	Color(0.10, 0.86, 0.92), Color(0.72, 0.22, 0.96), Color(0.98, 0.48, 0.10)
]

const GARAGE_VEHICLES := [
	{"label": "Range Rover", "type": "car", "res": "res://Rangerover.tscn"},
	{"label": "Defender 110", "type": "car", "res": "res://defender.tscn"},
	{"label": "Land Rover", "type": "car", "res": "res://landrover.tscn"},
	{"label": "Cube Car", "type": "car", "res": "res://cube_car.tscn"},
	{"label": "Desi Bus", "type": "car", "res": "res://bus.tscn"},
	{"label": "Police Cruiser", "type": "car", "res": "res://police_car.tscn"},
	{"label": "Eagle Plane", "type": "plane", "res": "eagle"},
	{"label": "Light Plane", "type": "plane", "res": "light"},
	{"label": "Airliner Jet", "type": "plane", "res": "jet1"},
	{"label": "City Chopper", "type": "plane", "res": "heli1"},
	{"label": "Attack Helicopter", "type": "plane", "res": "heli2"}
]

func _ready() -> void:
	layer = 55
	close_bg = Button.new()
	close_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	close_bg.modulate.a = 0.0
	close_bg.focus_mode = Control.FOCUS_NONE
	close_bg.pressed.connect(toggle_phone)
	add_child(close_bg)
	move_child(close_bg, 0)
	close_bg.hide()

	# Hide legacy unevenly scaled nodes and build a razor-clean, uniform clipped smartphone frame!
	if is_instance_valid(phone_container):
		phone_container.hide()

	_build_uniform_phone()
	_go_to_home()

func _make_style(bg: Color, radius: int = 16, border_col: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	if border_w > 0:
		s.border_width_left = border_w
		s.border_width_right = border_w
		s.border_width_top = border_w
		s.border_width_bottom = border_w
		s.border_color = border_col
	return s

func _build_uniform_phone() -> void:
	phone_frame = PanelContainer.new()
	phone_frame.name = "UniformPhoneFrame"
	phone_frame.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	phone_frame.custom_minimum_size = Vector2(PHONE_W, PHONE_H)
	phone_frame.size = Vector2(PHONE_W, PHONE_H)
	phone_frame.offset_left = -(PHONE_W + 24.0)
	phone_frame.offset_right = -24.0
	phone_frame.offset_top = -(PHONE_H + 22.0)
	phone_frame.offset_bottom = -22.0
	phone_frame.clip_contents = true
	phone_frame.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.10, 0.11, 0.97), 10, Color(0.24, 0.26, 0.29, 1.0), 2))
	add_child(phone_frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 6)
	phone_frame.add_child(root_vbox)

	# Status Bar
	var top_bar := Label.new()
	top_bar.text = "  9:41   NAAN-OS 5G   100%"
	top_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_theme_font_size_override("font_size", 12)
	top_bar.add_theme_color_override("font_color", Color(0.82, 0.85, 0.95))
	root_vbox.add_child(top_bar)

	# Fixed-size Screen Stack (every app shares exact same size!)
	var screen_stack := Control.new()
	screen_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_stack.clip_contents = true
	root_vbox.add_child(screen_stack)

	# --- 1. HOME SCREEN ---
	home_screen = VBoxContainer.new()
	home_screen.name = "UniformHome"
	home_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	home_screen.add_theme_constant_override("separation", 12)
	screen_stack.add_child(home_screen)

	var home_title := Label.new()
	home_title.text = "SANDBOX PHONE"
	home_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_title.add_theme_font_size_override("font_size", 16)
	home_title.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	home_screen.add_child(home_title)

	var app_grid := GridContainer.new()
	app_grid.columns = 2
	app_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	app_grid.add_theme_constant_override("h_separation", 14)
	app_grid.add_theme_constant_override("v_separation", 14)
	home_screen.add_child(app_grid)

	_add_app_tile(app_grid, "Dialer", Color(0.16, 0.19, 0.22), _open_dialer)
	_add_app_tile(app_grid, "Garage", Color(0.16, 0.19, 0.22), _open_garage)
	_add_app_tile(app_grid, "Paint", Color(0.16, 0.19, 0.22), _open_color_app)
	_add_app_tile(app_grid, "Missions", Color(0.16, 0.19, 0.22), _start_phone_mission)
	_add_app_tile(app_grid, "Mods", Color(0.22, 0.24, 0.27), _open_mods_app)
	_add_app_tile(app_grid, "Powers", Color(0.22, 0.24, 0.27), _open_powers_app)

	# --- 2. DIALER SCREEN ---
	dialer_screen = VBoxContainer.new()
	dialer_screen.name = "UniformDialer"
	dialer_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialer_screen.add_theme_constant_override("separation", 6)
	screen_stack.add_child(dialer_screen)

	var disp_panel := PanelContainer.new()
	disp_panel.add_theme_stylebox_override("panel", _make_style(Color(0.92, 0.95, 0.98), 10))
	dialer_screen.add_child(disp_panel)
	number_display = Label.new()
	number_display.text = ""
	number_display.custom_minimum_size = Vector2(0, 34)
	number_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_display.add_theme_font_size_override("font_size", 18)
	number_display.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12))
	disp_panel.add_child(number_display)

	keypad_grid = GridContainer.new()
	keypad_grid.columns = 3
	keypad_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keypad_grid.add_theme_constant_override("h_separation", 10)
	keypad_grid.add_theme_constant_override("v_separation", 8)
	dialer_screen.add_child(keypad_grid)

	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "CALL"]:
		var btn := Button.new()
		btn.text = key
		btn.custom_minimum_size = Vector2(68, 44)
		btn.focus_mode = Control.FOCUS_NONE
		var col := Color(0.18, 0.20, 0.28)
		if key == "CALL": col = Color(0.12, 0.68, 0.24)
		elif key == "CLR": col = Color(0.82, 0.18, 0.18)
		btn.add_theme_stylebox_override("normal", _make_style(col, 14))
		btn.add_theme_stylebox_override("hover", _make_style(col.lightened(0.15), 14))
		btn.add_theme_stylebox_override("pressed", _make_style(col.darkened(0.15), 14))
		if key == "CALL": btn.pressed.connect(_on_call_pressed)
		elif key == "CLR": btn.pressed.connect(_on_clear_pressed)
		else: btn.pressed.connect(_on_numpad_pressed.bind(key))
		keypad_grid.add_child(btn)

	var hint := Label.new()
	hint.text = "7771-7776 Cars | 9999 Random | 8080 Plane | Mod 4-Digit #\n1111 Ramp | 2222 Barrels | 3333 MoonG | 4444 Clear★"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.92))
	dialer_screen.add_child(hint)

	# --- 3. GARAGE SCREEN (ONE-TAP CARS & PLANES!) ---
	garage_screen = ScrollContainer.new()
	garage_screen.name = "UniformGarage"
	garage_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_stack.add_child(garage_screen)

	garage_vbox = VBoxContainer.new()
	garage_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_vbox.add_theme_constant_override("separation", 6)
	garage_screen.add_child(garage_vbox)
	_rebuild_garage_list()

	# --- 4. PAINT SHOP SCREEN ---
	color_screen = VBoxContainer.new()
	color_screen.name = "UniformColor"
	color_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	color_screen.add_theme_constant_override("separation", 12)
	screen_stack.add_child(color_screen)

	var c_lbl := Label.new()
	c_lbl.text = "Tap to paint your car"
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_lbl.add_theme_font_size_override("font_size", 14)
	color_screen.add_child(c_lbl)

	color_grid = GridContainer.new()
	color_grid.columns = 3
	color_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	color_grid.add_theme_constant_override("h_separation", 14)
	color_grid.add_theme_constant_override("v_separation", 14)
	color_screen.add_child(color_grid)

	for paint_col in AVAILABLE_CAR_COLORS:
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(58, 58)
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_stylebox_override("normal", _make_style(paint_col, 29, Color.WHITE, 2))
		cb.pressed.connect(_paint_car.bind(paint_col))
		color_grid.add_child(cb)

	# --- 5. MODS MANAGER SCREEN (IN-APP .bussidmod / .dmod / .glb) ---
	mods_screen = VBoxContainer.new()
	mods_screen.name = "UniformMods"
	mods_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	mods_screen.add_theme_constant_override("separation", 6)
	screen_stack.add_child(mods_screen)

	var import_btn := Button.new()
	import_btn.text = "+ Import Mod (.bussidmod / .glb)"
	import_btn.custom_minimum_size = Vector2(0, 38)
	import_btn.focus_mode = Control.FOCUS_NONE
	import_btn.add_theme_font_size_override("font_size", 12)
	import_btn.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.62, 0.32), 10))
	import_btn.add_theme_stylebox_override("hover", _make_style(Color(0.20, 0.74, 0.40), 10))
	import_btn.pressed.connect(_on_import_mod_pressed)
	mods_screen.add_child(import_btn)

	mods_status_label = Label.new()
	mods_status_label.text = "Each mod gets a unique 4-digit dial code"
	mods_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mods_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mods_status_label.add_theme_font_size_override("font_size", 10)
	mods_status_label.add_theme_color_override("font_color", Color(0.80, 0.86, 0.96))
	mods_screen.add_child(mods_status_label)

	var mods_scroll := ScrollContainer.new()
	mods_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mods_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mods_screen.add_child(mods_scroll)

	mods_list_vbox = VBoxContainer.new()
	mods_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mods_list_vbox.add_theme_constant_override("separation", 6)
	mods_scroll.add_child(mods_list_vbox)

	var mm_node: Node = get_node_or_null("/root/ModManager")
	if is_instance_valid(mm_node) and mm_node.has_signal("mods_changed"):
		mm_node.connect("mods_changed", _on_mods_registry_changed)
	_rebuild_mods_list()

	# --- 6. POWERS / SANDBOX TOOLS (Integrated inside Phone!) ---
	powers_screen = VBoxContainer.new()
	powers_screen.name = "UniformPowers"
	powers_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	powers_screen.add_theme_constant_override("separation", 8)
	screen_stack.add_child(powers_screen)

	var p_lbl := Label.new()
	p_lbl.text = "SANDBOX TOOLS"
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.add_theme_font_size_override("font_size", 14)
	powers_screen.add_child(p_lbl)

	for p_item in [
		{"txt": "Toggle Slow-Mo", "fn": "toggle_slowmo"},
		{"txt": "Toggle Moon Gravity", "fn": "toggle_moon_gravity"},
		{"txt": "Activate Overdrive", "fn": "activate_overdrive"},
		{"txt": "Open Inventory & Armor", "fn": "open_inv"}
	]:
		var pb := Button.new()
		pb.text = str(p_item["txt"])
		pb.custom_minimum_size = Vector2(0, 38)
		pb.focus_mode = Control.FOCUS_NONE
		pb.add_theme_stylebox_override("normal", _make_style(Color(0.16, 0.19, 0.22), 6, Color(0.28, 0.30, 0.34), 1))
		var fn_name: String = str(p_item["fn"])
		pb.pressed.connect(func():
			if fn_name == "open_inv":
				var inv: Node = get_node_or_null("/root/InventoryManager")
				if is_instance_valid(inv): inv.call("toggle_inventory")
			else:
				var lp := _get_local_player()
				var fm: Variant = lp.get("fun_manager") if is_instance_valid(lp) else null
				if is_instance_valid(fm) and (fm as Node).has_method(fn_name):
					(fm as Node).call(fn_name)
			toggle_phone()
		)
		powers_screen.add_child(pb)

	# Bottom Home Navigation Bar (identical on every screen!)
	var home_btn := Button.new()
	home_btn.text = "Home"
	home_btn.custom_minimum_size = Vector2(0, 38)
	home_btn.focus_mode = Control.FOCUS_NONE
	home_btn.add_theme_stylebox_override("normal", _make_style(Color(0.16, 0.17, 0.24), 12))
	home_btn.pressed.connect(_go_to_home)
	root_vbox.add_child(home_btn)

	await get_tree().process_frame
	if is_instance_valid(phone_frame):
		on_screen_y = phone_frame.position.y
		off_screen_y = on_screen_y + PHONE_H + 120.0
		phone_frame.position.y = off_screen_y
		phone_frame.hide()

func _add_app_tile(grid: GridContainer, title: String, col: Color, cb: Callable) -> void:
	var btn := Button.new()
	btn.text = title
	btn.custom_minimum_size = Vector2(102, 92)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_stylebox_override("normal", _make_style(col, 6, Color(0.28, 0.30, 0.34), 1))
	btn.add_theme_stylebox_override("hover", _make_style(col.lightened(0.15), 18))
	btn.pressed.connect(cb)
	grid.add_child(btn)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		var focused = get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
		toggle_phone()

func _on_numpad_pressed(digit: String) -> void:
	if is_instance_valid(number_display):
		if number_display.text.length() > 8 or not number_display.text.is_valid_int():
			number_display.text = ""
		number_display.text += digit

func _on_clear_pressed() -> void:
	if is_instance_valid(number_display):
		number_display.text = ""

func _spawn_garage_item(item: Dictionary) -> void:
	GlobalData.trigger_action_ad("garage_spawn")
	var p := _get_local_player()
	if not is_instance_valid(p):
		return
	var typ: String = str(item["type"])
	var res: String = str(item["res"])
	if typ == "plane":
		var fwd: Vector3 = -p.global_transform.basis.z.normalized()
		fwd.y = 0.0
		var pos: Vector3 = p.global_position + fwd * 12.0 + Vector3(0.0, 2.0, 0.0)
		FlyableAircraft.spawn_aircraft(get_tree().current_scene, res, pos, p.rotation.y)
		var fun: Node = p.get("fun_manager")
		if is_instance_valid(fun) and fun.has_method("show_popup"):
			fun.show_popup("" + str(item["label"]) + " DELIVERED!", Color(0.35, 0.9, 1.0))
	else:
		if p.has_method("spawn_specific_car"):
			p.spawn_specific_car(res)
	toggle_phone()

func _start_phone_mission() -> void:
	if get_tree() and get_tree().current_scene:
		var pm := get_tree().current_scene.find_child("PayphoneMissionManager", true, false)
		if is_instance_valid(pm) and pm.has_method("start_next_mission"):
			pm.start_next_mission()
	toggle_phone()

func _on_call_pressed() -> void:
	GlobalData.trigger_action_ad("phone_call")
	if not is_instance_valid(number_display):
		return
	var code: String = number_display.text.strip_edges()
	var local_player: Node = _get_local_player()
	var fun: Node = local_player.get("fun_manager") if is_instance_valid(local_player) else null

	# Direct non-map car & plane spawning (no silent AdMob deadlock!)
	var direct_cars := {
		"7771": "res://cube_car.tscn",
		"7772": "res://Rangerover.tscn",
		"7773": "res://landrover.tscn",
		"7774": "res://defender.tscn",
		"7775": "res://bus.tscn",
		"7776": "res://police_car.tscn"
	}
	if direct_cars.has(code):
		if is_instance_valid(local_player) and local_player.has_method("spawn_specific_car"):
			local_player.spawn_specific_car(str(direct_cars[code]))
		number_display.text = "Car Delivered!"
		toggle_phone()
	elif code == "9999":
		var all_c := ["res://cube_car.tscn", "res://Rangerover.tscn", "res://landrover.tscn", "res://defender.tscn", "res://bus.tscn"]
		if is_instance_valid(local_player) and local_player.has_method("spawn_specific_car"):
			local_player.spawn_specific_car(all_c[randi() % all_c.size()])
		number_display.text = "Car Delivered!"
		toggle_phone()
	elif code == "8080":
		_spawn_garage_item({"label": "Eagle Plane", "type": "plane", "res": "eagle"})
	elif code == "1111":
		if is_instance_valid(fun) and fun.has_method("spawn_stunt_ramp_ahead"): fun.spawn_stunt_ramp_ahead()
		number_display.text = "Ramp Delivered!"
		toggle_phone()
	elif code == "2222":
		if is_instance_valid(fun) and fun.has_method("spawn_barrel_cluster_ahead"): fun.spawn_barrel_cluster_ahead()
		number_display.text = "Barrels Dropped!"
		toggle_phone()
	elif code == "3333":
		if is_instance_valid(fun) and fun.has_method("toggle_moon_gravity"): fun.toggle_moon_gravity()
		number_display.text = "Gravity Toggled!"
		toggle_phone()
	elif code == "4444":
		if is_instance_valid(local_player) and local_player.has_method("rpc_clear_stars"): local_player.rpc("rpc_clear_stars")
		number_display.text = "Stars Cleared!"
		toggle_phone()
	elif code == "5555":
		if is_instance_valid(fun) and fun.has_method("activate_overdrive"): fun.activate_overdrive()
		number_display.text = "Overdrive Active!"
		toggle_phone()
	elif code == "6666":
		if is_instance_valid(local_player) and local_player.has_method("rpc_add_star"):
			for _s in range(3): local_player.rpc("rpc_add_star")
		number_display.text = "3-Star Chase!"
		toggle_phone()
	elif code == "7777":
		if is_instance_valid(fun) and fun.has_method("spawn_barrel_rain"): fun.spawn_barrel_rain()
		number_display.text = "Barrel Rain!"
		toggle_phone()
	elif code == "8888":
		if is_instance_valid(fun) and fun.has_method("spawn_chaos_crate_ahead"): fun.spawn_chaos_crate_ahead()
		number_display.text = "Crate Dropped!"
		toggle_phone()
	elif code == "1234":
		var sun := get_tree().current_scene.find_child("DirectionalLight3D", true, false) if get_tree().current_scene else null
		if is_instance_valid(sun) and sun.has_method("cycle_time_preset"):
			sun.cycle_time_preset()
		number_display.text = "Sky Switched!"
		toggle_phone()
	else:
		var mm: Node = get_node_or_null("/root/ModManager")
		if is_instance_valid(mm) and mm.has_method("has_mod_code") and bool(mm.call("has_mod_code", code)):
			var spawned: Variant = mm.call("spawn_mod_vehicle_by_code", code, local_player)
			if spawned != null:
				number_display.text = "Mod Delivered!"
				toggle_phone()
			else:
				number_display.text = "Mod Load Err!"
		else:
			number_display.text = "Invalid Code!"

func _get_local_player() -> Node:
	var uid := str(multiplayer.get_unique_id())
	var p := get_tree().root.find_child(uid, true, false)
	if p: return p
	var players := get_tree().get_nodes_in_group("player")
	for pl in players:
		if pl.is_multiplayer_authority(): return pl
	return players[0] if not players.is_empty() else get_tree().root.find_child("Player", true, false)

func _paint_car(new_color: Color) -> void:
	GlobalData.trigger_action_ad("paint_car")
	var local_player := _get_local_player()
	if not is_instance_valid(local_player): return
	var car = local_player.get("current_car")
	if not is_instance_valid(car): car = local_player.get("active_car_instance")
	if is_instance_valid(car) and car.has_method("set_car_color"):
		car.rpc("set_car_color", new_color)

func toggle_phone() -> void:
	if not is_instance_valid(phone_frame): return
	is_open = !is_open
	if phone_tween and phone_tween.is_valid(): phone_tween.kill()
	phone_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_open:
		close_bg.show()
		phone_frame.show()
		phone_tween.tween_property(phone_frame, "position:y", on_screen_y, 0.32)
	else:
		close_bg.hide()
		phone_tween.tween_property(phone_frame, "position:y", off_screen_y, 0.28)
		phone_tween.tween_callback(phone_frame.hide)
		_go_to_home()

func _go_to_home() -> void:
	if is_instance_valid(home_screen): home_screen.show()
	if is_instance_valid(dialer_screen): dialer_screen.hide()
	if is_instance_valid(color_screen): color_screen.hide()
	if is_instance_valid(garage_screen): garage_screen.hide()
	if is_instance_valid(mods_screen): mods_screen.hide()
	if is_instance_valid(powers_screen): powers_screen.hide()
	if is_instance_valid(number_display): number_display.text = ""

func _open_dialer() -> void:
	if is_instance_valid(home_screen): home_screen.hide()
	if is_instance_valid(dialer_screen): dialer_screen.show()

func _open_garage() -> void:
	_rebuild_garage_list()
	if is_instance_valid(home_screen): home_screen.hide()
	if is_instance_valid(garage_screen): garage_screen.show()

func _open_color_app() -> void:
	if is_instance_valid(home_screen): home_screen.hide()
	if is_instance_valid(color_screen): color_screen.show()

func _open_mods_app() -> void:
	_rebuild_mods_list()
	if is_instance_valid(home_screen): home_screen.hide()
	if is_instance_valid(mods_screen): mods_screen.show()

func _on_mods_registry_changed() -> void:
	_rebuild_garage_list()
	_rebuild_mods_list()

func _rebuild_garage_list() -> void:
	if not is_instance_valid(garage_vbox):
		return
	for c in garage_vbox.get_children():
		c.queue_free()
	for item in GARAGE_VEHICLES:
		var vb := Button.new()
		vb.text = str(item["label"])
		vb.custom_minimum_size = Vector2(228, 36)
		vb.focus_mode = Control.FOCUS_NONE
		var is_plane: bool = str(item["type"]) == "plane"
		var bcol := Color(0.16, 0.34, 0.72) if is_plane else Color(0.24, 0.18, 0.56)
		vb.add_theme_stylebox_override("normal", _make_style(bcol, 10))
		vb.add_theme_stylebox_override("hover", _make_style(bcol.lightened(0.16), 10))
		vb.pressed.connect(_spawn_garage_item.bind(item))
		garage_vbox.add_child(vb)

	var mm: Node = get_node_or_null("/root/ModManager")
	if is_instance_valid(mm) and mm.has_method("list_vehicle_mods"):
		var mod_list: Array = mm.call("list_vehicle_mods")
		for m in mod_list:
			var md: Dictionary = m as Dictionary
			var mcode: String = str(md.get("code", ""))
			var mname: String = str(md.get("name", "Mod"))
			var mb := Button.new()
			mb.text = mname.substr(0, 16) + " [#" + mcode + "]"
			mb.custom_minimum_size = Vector2(228, 36)
			mb.focus_mode = Control.FOCUS_NONE
			var mcol := Color(0.84, 0.32, 0.12)
			mb.add_theme_stylebox_override("normal", _make_style(mcol, 10))
			mb.add_theme_stylebox_override("hover", _make_style(mcol.lightened(0.16), 10))
			mb.pressed.connect(_spawn_mod_by_code.bind(mcode))
			garage_vbox.add_child(mb)

func _rebuild_mods_list() -> void:
	if not is_instance_valid(mods_list_vbox):
		return
	for c in mods_list_vbox.get_children():
		c.queue_free()
	var mm: Node = get_node_or_null("/root/ModManager")
	if not is_instance_valid(mm) or not mm.has_method("list_vehicle_mods"):
		return
	var mod_list: Array = mm.call("list_vehicle_mods")
	if mod_list.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No mods yet.\nTap + Import Mod to load:\n.bussidmod, .bussidvehicle, .dmod, .glb"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 11)
		empty_lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.86))
		mods_list_vbox.add_child(empty_lbl)
		return

	for m in mod_list:
		var md: Dictionary = m as Dictionary
		var mcode: String = str(md.get("code", ""))
		var mname: String = str(md.get("name", "Mod"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		mods_list_vbox.add_child(row)

		var spawn_btn := Button.new()
		spawn_btn.text = "#" + mcode + " " + mname.substr(0, 14)
		spawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spawn_btn.custom_minimum_size = Vector2(0, 34)
		spawn_btn.focus_mode = Control.FOCUS_NONE
		spawn_btn.add_theme_font_size_override("font_size", 11)
		spawn_btn.add_theme_stylebox_override("normal", _make_style(Color(0.20, 0.28, 0.56), 8))
		spawn_btn.pressed.connect(_spawn_mod_by_code.bind(mcode))
		row.add_child(spawn_btn)

		var del_btn := Button.new()
		del_btn.text = "X"
		del_btn.custom_minimum_size = Vector2(32, 34)
		del_btn.focus_mode = Control.FOCUS_NONE
		del_btn.add_theme_stylebox_override("normal", _make_style(Color(0.76, 0.16, 0.16), 8))
		del_btn.pressed.connect(_delete_mod_by_code.bind(mcode))
		row.add_child(del_btn)

func _on_import_mod_pressed() -> void:
	var filters := PackedStringArray([
		"*.bussidmod,*.bussidvehicle,*.dmod,*.glb,*.gltf,*.zip ; Vehicle Mods"
	])
	var err: int = DisplayServer.file_dialog_show(
		"Select Vehicle Mod (.bussidmod / .dmod / .glb)",
		"",
		"",
		false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		filters,
		_on_mod_file_selected
	)
	if err != OK and is_instance_valid(mods_status_label):
		mods_status_label.text = "File picker unavailable on this platform"

func _on_mod_file_selected(status: bool, selected_paths: PackedStringArray, _filter_idx: int) -> void:
	if not status or selected_paths.is_empty():
		return
	var mm: Node = get_node_or_null("/root/ModManager")
	if not is_instance_valid(mm) or not mm.has_method("import_mod_file"):
		return
	var res: Dictionary = mm.call("import_mod_file", selected_paths[0]) as Dictionary
	if is_instance_valid(mods_status_label):
		if bool(res.get("ok", false)):
			var mod_dict: Dictionary = res.get("mod", {}) as Dictionary
			mods_status_label.text = "Imported " + str(mod_dict.get("name", "Mod")) + "! Dial #" + str(res.get("code", ""))
		else:
			mods_status_label.text = "Import failed: " + str(res.get("error", "Unknown"))

func _spawn_mod_by_code(code: String) -> void:
	var p := _get_local_player()
	if not is_instance_valid(p):
		return
	var mm: Node = get_node_or_null("/root/ModManager")
	if is_instance_valid(mm) and mm.has_method("spawn_mod_vehicle_by_code"):
		mm.call("spawn_mod_vehicle_by_code", code, p)
		toggle_phone()

func _delete_mod_by_code(code: String) -> void:
	var mm: Node = get_node_or_null("/root/ModManager")
	if is_instance_valid(mm) and mm.has_method("remove_mod_by_code"):
		mm.call("remove_mod_by_code", code)

func _open_powers_app() -> void:
	if is_instance_valid(home_screen): home_screen.hide()
	if is_instance_valid(powers_screen): powers_screen.show()
