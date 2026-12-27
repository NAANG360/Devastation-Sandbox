class_name DesktopModeController
extends CanvasLayer

const WEAPON_LIST := ["Fists", "Pistol", "Shotgun", "Rifle", "SMG", "Magnum", "Sniper", "Minigun", "RPG"]

var player: Node3D = null
var active_desktop: bool = false
var weapon_idx: int = 0
var weapon_panel: PanelContainer = null
var icon_canvas: Control = null
var weapon_name_lbl: Label = null
var weapon_hint_lbl: Label = null
var current_weapon_name: String = "Fists"

func setup(owner_p: Node3D) -> void:
	player = owner_p
	active_desktop = (OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("linuxbsd")) and not OS.has_feature("mobile") and not OS.has_feature("android") and DisplayServer.get_name() != "headless"
	if not active_desktop:
		queue_free()
		return
	layer = 88
	_register_pc_keybinds()
	_build_top_right_weapon_hud()
	call_deferred("_hide_mobile_touch_controls")

func _register_pc_keybinds() -> void:
	var bindings := {
		"ui_up": KEY_W,
		"ui_down": KEY_S,
		"ui_left": KEY_A,
		"ui_right": KEY_D,
		"ui_accept": KEY_SPACE
	}
	for act in bindings.keys():
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		var ev := InputEventKey.new()
		ev.physical_keycode = bindings[act]
		if not InputMap.action_has_event(act, ev):
			InputMap.action_add_event(act, ev)

func _hide_mobile_touch_controls() -> void:
	if not is_instance_valid(player):
		return
	var touch_keywords := ["joystick", "virtual", "touch", "mobile", "shootbtn", "jumpbtn", "firebtn", "sprintbtn", "crouchbtn", "weaponbtn"]
	var roots: Array[Node] = [player]
	if get_tree() and get_tree().current_scene:
		roots.append(get_tree().current_scene)
	for r in roots:
		for c in r.find_children("*", "Control", true, false):
			if not is_instance_valid(c): continue
			var ln := c.name.to_lower()
			for kw in touch_keywords:
				if kw in ln:
					c.visible = false
					break

func _build_top_right_weapon_hud() -> void:
	weapon_panel = PanelContainer.new()
	weapon_panel.name = "DesktopWeaponHUD"
	weapon_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	weapon_panel.offset_left = -215.0
	weapon_panel.offset_right = -14.0
	weapon_panel.offset_top = 84.0
	weapon_panel.offset_bottom = 160.0
	weapon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.08, 0.13, 0.88)
	st.border_color = Color(0.52, 0.30, 0.96, 0.9)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	weapon_panel.add_theme_stylebox_override("panel", st)
	add_child(weapon_panel)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_panel.add_child(h)

	icon_canvas = Control.new()
	icon_canvas.custom_minimum_size = Vector2(56, 56)
	icon_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_canvas.draw.connect(_draw_weapon_icon)
	h.add_child(icon_canvas)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)

	weapon_name_lbl = Label.new()
	weapon_name_lbl.text = "Fists"
	weapon_name_lbl.add_theme_font_size_override("font_size", 16)
	weapon_name_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 1.0))
	v.add_child(weapon_name_lbl)

	weapon_hint_lbl = Label.new()
	weapon_hint_lbl.text = "Scroll / 1-9 | LMB Fire"
	weapon_hint_lbl.add_theme_font_size_override("font_size", 11)
	weapon_hint_lbl.add_theme_color_override("font_color", Color(0.70, 0.74, 0.88))
	v.add_child(weapon_hint_lbl)

func set_weapon_display(wname: String) -> void:
	current_weapon_name = wname
	var idx := WEAPON_LIST.find(wname)
	if idx >= 0:
		weapon_idx = idx
	if is_instance_valid(weapon_name_lbl):
		weapon_name_lbl.text = wname
	if is_instance_valid(icon_canvas):
		icon_canvas.queue_redraw()

func _draw_weapon_icon() -> void:
	var c := icon_canvas
	var accent := Color(0.62, 0.42, 1.0)
	var metal := Color(0.86, 0.90, 0.96)
	var dark := Color(0.20, 0.22, 0.30)
	c.draw_rect(Rect2(0, 0, 56, 56), Color(0.11, 0.12, 0.18), true)

	match current_weapon_name:
		"Fists":
			c.draw_rect(Rect2(14, 18, 28, 22), Color(0.90, 0.72, 0.56), true)
			c.draw_rect(Rect2(14, 14, 6, 8), Color(0.82, 0.64, 0.48), true)
			c.draw_rect(Rect2(21, 13, 6, 9), Color(0.82, 0.64, 0.48), true)
			c.draw_rect(Rect2(28, 13, 6, 9), Color(0.82, 0.64, 0.48), true)
			c.draw_rect(Rect2(35, 14, 6, 8), Color(0.82, 0.64, 0.48), true)
		"Pistol", "Magnum":
			c.draw_rect(Rect2(12, 18, 32, 9), metal, true)
			c.draw_rect(Rect2(14, 27, 9, 16), dark, true)
			c.draw_rect(Rect2(23, 27, 6, 4), accent, true)
		"Shotgun":
			c.draw_rect(Rect2(6, 22, 44, 7), metal, true)
			c.draw_rect(Rect2(20, 29, 16, 5), Color(0.55, 0.34, 0.18), true)
			c.draw_rect(Rect2(6, 29, 12, 8), Color(0.55, 0.34, 0.18), true)
		"Rifle", "SMG":
			c.draw_rect(Rect2(6, 21, 42, 8), dark, true)
			c.draw_rect(Rect2(14, 17, 16, 4), accent, true)
			c.draw_rect(Rect2(28, 29, 6, 13), metal, true)
			c.draw_rect(Rect2(10, 29, 7, 10), dark, true)
		"Sniper":
			c.draw_rect(Rect2(4, 24, 48, 5), metal, true)
			c.draw_rect(Rect2(16, 15, 20, 6), accent, true)
			c.draw_rect(Rect2(10, 29, 9, 9), dark, true)
		"Minigun":
			for by in [18, 24, 30]:
				c.draw_rect(Rect2(18, by, 32, 4), metal, true)
			c.draw_rect(Rect2(6, 17, 14, 18), dark, true)
			c.draw_rect(Rect2(12, 35, 12, 8), accent, true)
		"RPG":
			c.draw_rect(Rect2(6, 22, 34, 10), Color(0.28, 0.42, 0.24), true)
			c.draw_colored_polygon(PackedVector2Array([Vector2(40, 20), Vector2(52, 27), Vector2(40, 34)]), Color(0.92, 0.32, 0.12))
		_:
			c.draw_rect(Rect2(12, 22, 32, 10), accent, true)

func _cycle_weapon(delta_step: int) -> void:
	if not is_instance_valid(player): return
	weapon_idx = (weapon_idx + delta_step + WEAPON_LIST.size()) % WEAPON_LIST.size()
	var wname := WEAPON_LIST[weapon_idx]
	set_weapon_display(wname)
	if player.has_method("rpc_equip_weapon"):
		player.rpc("rpc_equip_weapon", wname)

func _unhandled_input(event: InputEvent) -> void:
	if not active_desktop or not is_instance_valid(player):
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon(1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif player.has_method("_on_shoot_pressed"):
				player._on_shoot_pressed()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var k := event.physical_keycode
		if k == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		elif k >= KEY_1 and k <= KEY_9:
			var idx := k - KEY_1
			if idx < WEAPON_LIST.size():
				weapon_idx = idx
				_cycle_weapon(0)
		elif k == KEY_F:
			var fm: Node = player.get("fun_manager")
			if is_instance_valid(fm) and fm.has_method("_on_grapple_pressed"):
				fm._on_grapple_pressed()
		elif k == KEY_G:
			if player.has_method("trigger_super_slap"):
				player.trigger_super_slap()
		elif k == KEY_P or k == KEY_TAB:
			var phone := get_tree().current_scene.find_child("PhoneUI", true, false) if get_tree().current_scene else null
			if is_instance_valid(phone) and phone.has_method("toggle_phone"):
				phone.toggle_phone()
		elif k == KEY_B:
			var ap: Node = player.get("admin_panel")
			if is_instance_valid(ap) and ap.has_method("toggle_panel"):
				ap.toggle_panel()
		elif k == KEY_T:
			if player.has_method("_btn_telekinesis"):
				player._btn_telekinesis()
		elif k == KEY_O:
			if player.has_method("_btn_launch_orb"):
				player._btn_launch_orb()
		elif k == KEY_X:
			if player.has_method("_btn_rasenshuriken"):
				player._btn_rasenshuriken()
		elif k == KEY_V:
			if player.has_method("_btn_all_fiction"):
				player._btn_all_fiction()
