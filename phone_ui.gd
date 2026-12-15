extends CanvasLayer

@onready var phone_container = find_child("PhoneContainer", true, false)
@onready var home_screen = find_child("HomeScreen", true, false)
@onready var dialer_screen = find_child("DialerScreen", true, false)
@onready var color_screen = find_child("ColorScreen", true, false)
@onready var color_grid = find_child("ColorGrid", true, false)
@onready var keypad_grid = find_child("KeypadGrid", true, false)

var number_display: Node = null 
var on_screen_y: float
var off_screen_y: float
var is_open: bool = false
var phone_tween: Tween 
var close_bg: Button 

var available_car_colors = [Color.RED, Color.BLUE, Color.GREEN, Color.BLACK, Color.WHITE, Color.YELLOW, Color.CYAN, Color.MAGENTA, Color.ORANGE]

func _ready():
	close_bg = Button.new()
	close_bg.set_anchors_preset(Control.PRESET_FULL_RECT) 
	close_bg.modulate.a = 0.0 
	close_bg.focus_mode = Control.FOCUS_NONE
	close_bg.pressed.connect(toggle_phone)
	add_child(close_bg)
	move_child(close_bg, 0) 
	close_bg.hide()
	
	await get_tree().process_frame
	if not is_inside_tree(): return
	
	number_display = find_child("NumberDisplay", true, false)
	if not number_display and dialer_screen: number_display = _find_label_fallback(dialer_screen)
	
	if number_display:
		if number_display is Label or number_display is LineEdit: number_display.add_theme_color_override("font_color", Color.BLACK)
		elif number_display is RichTextLabel: number_display.add_theme_color_override("default_color", Color.BLACK)
	
	if phone_container:
		on_screen_y = phone_container.position.y
		off_screen_y = on_screen_y + 1500.0 
		phone_container.position.y = off_screen_y
		phone_container.hide()
	
	_go_to_home()
	
	var d_btn = find_child("DialerAppBtn", true, false)
	if d_btn: d_btn.pressed.connect(_open_dialer)
	var c_btn = find_child("ColorAppBtn", true, false)
	if c_btn: c_btn.pressed.connect(_open_color_app)
	if phone_container:
		for h_btn in phone_container.find_children("HomeBtn", "Button", true, false): h_btn.pressed.connect(_go_to_home)
	
	_setup_color_buttons()
	_setup_dialer_buttons()
	_add_fun_codes_hint()

func _find_label_fallback(node: Node) -> Node:
	if node == null: return null
	if node is Label or node is LineEdit or node is RichTextLabel or node is TextEdit: return node
	for child in node.get_children():
		if child.name == "KeypadGrid" or child is GridContainer or child is Button: continue
		var found = _find_label_fallback(child)
		if found: return found
	return null

func _input(event):
	if event.is_action_pressed("ui_up"):
		var focused = get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
		toggle_phone()

func _on_numpad_pressed(digit: String):
	if number_display:
		if "Ad" in number_display.text or "!" in number_display.text or "No" in number_display.text or "Maxed" in number_display.text or "Delivered" in number_display.text or "Err" in number_display.text:
			number_display.text = ""
		number_display.text += digit

func _on_clear_pressed():
	if number_display: number_display.text = ""

func _create_round_style(bg_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.corner_radius_top_left = 100
	style.corner_radius_top_right = 100
	style.corner_radius_bottom_left = 100
	style.corner_radius_bottom_right = 100
	if bg_color == Color.BLACK:
		style.border_width_bottom = 2
		style.border_width_top = 2
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_color = Color.GRAY
	return style

func _setup_dialer_buttons():
	if not keypad_grid: return
	for child in keypad_grid.get_children():
		keypad_grid.remove_child(child)
		child.queue_free()
	var keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "CALL"]
	for key in keys:
		var btn = Button.new()
		btn.text = key
		btn.custom_minimum_size = Vector2(60, 60)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
		btn.focus_mode = Control.FOCUS_NONE 
		var base_col = Color(0.15, 0.15, 0.15) 
		if key == "CALL": base_col = Color(0.1, 0.6, 0.1)
		elif key == "CLR": base_col = Color(0.8, 0.1, 0.1)
		btn.add_theme_stylebox_override("normal", _create_round_style(base_col))
		btn.add_theme_stylebox_override("hover", _create_round_style(base_col.lightened(0.2))) 
		btn.add_theme_stylebox_override("pressed", _create_round_style(base_col.darkened(0.2)))
		btn.add_theme_stylebox_override("focus", _create_round_style(base_col)) 
		if key == "CALL": btn.pressed.connect(_on_call_pressed)
		elif key == "CLR": btn.pressed.connect(_on_clear_pressed)
		else: btn.pressed.connect(_on_numpad_pressed.bind(key))
		keypad_grid.add_child(btn)

func _setup_color_buttons():
	if not color_grid: return
	for child in color_grid.get_children():
		color_grid.remove_child(child)
		child.queue_free()
	color_grid.columns = 3 
	for paint_color in available_car_colors:
		var btn = Button.new()
		btn.custom_minimum_size = Vector2(50, 50) 
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_stylebox_override("normal", _create_round_style(paint_color))
		btn.add_theme_stylebox_override("hover", _create_round_style(paint_color.lightened(0.2)))
		btn.add_theme_stylebox_override("pressed", _create_round_style(paint_color.darkened(0.2)))
		btn.add_theme_stylebox_override("focus", _create_round_style(paint_color))
		btn.pressed.connect(_paint_car.bind(paint_color))
		color_grid.add_child(btn)

func _add_fun_codes_hint():
	if not is_instance_valid(dialer_screen):
		return
	var hint := Label.new()
	hint.name = "FunCodesHint"
	hint.text = "FREE: 1111 Ramp | 2222 Barrels | 3333 MoonG | 4444 Clear★ | 1234 Sky\n5555 Overdrive | 6666 3★ | 7777 Rain | 8888 Crate | 2468 Bowl | 3690 Neon | 0000 Fun"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.15, 0.15, 0.2))
	dialer_screen.add_child(hint)

func _on_call_pressed():
	if not number_display: return
	var code = number_display.text.strip_edges()
	var local_player: Node = _get_local_player()
	var fun: Node = local_player.get("fun_manager") if is_instance_valid(local_player) else null

	if code == "1111":
		if is_instance_valid(fun) and fun.has_method("spawn_stunt_ramp_ahead"):
			fun.spawn_stunt_ramp_ahead()
		number_display.text = "Ramp Delivered!"
		toggle_phone()
	elif code == "2222":
		if is_instance_valid(fun) and fun.has_method("spawn_barrel_cluster_ahead"):
			fun.spawn_barrel_cluster_ahead()
		number_display.text = "Barrels Delivered!"
		toggle_phone()
	elif code == "3333":
		if is_instance_valid(fun) and fun.has_method("toggle_moon_gravity"):
			fun.toggle_moon_gravity()
		number_display.text = "Gravity Toggled!"
		toggle_phone()
	elif code == "4444":
		if is_instance_valid(local_player) and local_player.has_method("rpc_clear_stars"):
			local_player.rpc("rpc_clear_stars")
		if is_instance_valid(fun) and fun.has_method("show_popup"):
			fun.show_popup("🕶️ WANTED CLEARED!", Color(0.4, 1.0, 0.6))
		number_display.text = "Stars Cleared!"
		toggle_phone()
	elif code == "5555":
		if is_instance_valid(fun) and fun.has_method("activate_overdrive"):
			fun.activate_overdrive()
		number_display.text = "Overdrive Active!"
		toggle_phone()
	elif code == "6666":
		if is_instance_valid(local_player) and local_player.has_method("rpc_add_star"):
			for _s in range(3):
				local_player.rpc("rpc_add_star")
		if is_instance_valid(fun) and fun.has_method("show_popup"):
			fun.show_popup("🚨 3-STAR CHASE ACTIVATED!", Color(1.0, 0.25, 0.2))
		number_display.text = "3-Star Chase!"
		toggle_phone()
	elif code == "7777":
		if is_instance_valid(fun) and fun.has_method("spawn_barrel_rain"):
			fun.spawn_barrel_rain()
		number_display.text = "Barrel Rain!"
		toggle_phone()
	elif code == "8888":
		if is_instance_valid(fun) and fun.has_method("spawn_chaos_crate_ahead"):
			fun.spawn_chaos_crate_ahead()
		number_display.text = "Crate Dropped!"
		toggle_phone()
	elif code == "1234":
		var sun: Node = get_tree().current_scene.find_child("DirectionalLight3D", true, false) if get_tree().current_scene else null
		if is_instance_valid(sun) and sun.has_method("cycle_time_preset"):
			var mode_name: String = str(sun.cycle_time_preset())
			if is_instance_valid(fun) and fun.has_method("show_popup"):
				fun.show_popup(mode_name, Color(1.0, 0.88, 0.35))
		number_display.text = "Sky Switched!"
		toggle_phone()
	elif code == "2468":
		var lcm: Node = get_tree().current_scene.find_child("LivingCityManager", true, false) if get_tree().current_scene else null
		if is_instance_valid(lcm) and lcm.has_method("spawn_bowling_and_ball_ahead"):
			lcm.spawn_bowling_and_ball_ahead()
		number_display.text = "Toys Dropped!"
		toggle_phone()
	elif code == "3690":
		var lcm2: Node = get_tree().current_scene.find_child("LivingCityManager", true, false) if get_tree().current_scene else null
		if is_instance_valid(lcm2) and lcm2.has_method("toggle_car_neon"):
			lcm2.toggle_car_neon()
		number_display.text = "Car Neon!"
		toggle_phone()
	elif code == "0000":
		if is_instance_valid(fun) and fun.has_method("toggle_playground_mode"):
			fun.toggle_playground_mode()
		number_display.text = "Playground Toggled!"
		toggle_phone()
	elif code in ["9999", "7771", "7772", "7773", "7774"]:
		number_display.text = "Loading Ad..."
		toggle_phone() 
		
		if get_node_or_null("/root/GlobalData"):
			GlobalData.play_ad_for_code(code)
	else:
		number_display.text = "Invalid Code!"

func _get_local_player() -> Node:
	var uid = str(multiplayer.get_unique_id())
	var p = get_tree().root.find_child(uid, true, false)
	if p: return p
	
	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty(): players = get_tree().get_nodes_in_group("players")
		
	for pl in players:
		if pl.is_multiplayer_authority(): return pl
	if not players.is_empty(): return players[0]
		
	p = get_tree().root.find_child("Player", true, false)
	return p

func _paint_car(new_color: Color):
	var local_player = _get_local_player()
	if not is_instance_valid(local_player): return
	var car = local_player.get("current_car")
	if not is_instance_valid(car):
		car = local_player.get("active_car_instance")
	if is_instance_valid(car) and car.has_method("set_car_color"):
		car.rpc("set_car_color", new_color)

func toggle_phone():
	if not phone_container: return
	is_open = !is_open
	if phone_tween and phone_tween.is_valid(): phone_tween.kill()
	phone_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_open:
		close_bg.show() 
		phone_container.show() 
		phone_tween.tween_property(phone_container, "position:y", on_screen_y, 0.4)
	else:
		close_bg.hide() 
		phone_tween.tween_property(phone_container, "position:y", off_screen_y, 0.4)
		phone_tween.tween_callback(phone_container.hide) 
		_go_to_home()

func _go_to_home():
	if home_screen: home_screen.show()
	if dialer_screen: dialer_screen.hide()
	if color_screen: color_screen.hide()
	if number_display: number_display.text = ""

func _open_dialer():
	if home_screen: home_screen.hide()
	if dialer_screen: dialer_screen.show()

func _open_color_app():
	if home_screen: home_screen.hide()
	if color_screen: color_screen.show()
