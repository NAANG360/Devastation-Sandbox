class_name AdminModPanel
extends CanvasLayer

var owner_player: Node3D = null
var is_open: bool = false
var selected_peer_id: int = -1

var toggle_btn: Button = null
var panel_root: PanelContainer = null
var tab_players_btn: Button = null
var tab_self_btn: Button = null
var tab_world_btn: Button = null
var content_players: VBoxContainer = null
var content_self: VBoxContainer = null
var content_world: VBoxContainer = null
var players_list_box: VBoxContainer = null
var status_lbl: Label = null

static var banned_peer_ids: Dictionary = {}
static var banned_usernames: Dictionary = {}

func setup(p: Node3D) -> void:
	owner_player = p
	layer = 95
	_build_ui()
	_switch_tab("players")

func _make_box_style(bg: Color, radius: int = 8, border_col: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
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

func _make_btn(text: String, bg: Color = Color(0.16, 0.17, 0.24)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	b.add_theme_stylebox_override("normal", _make_box_style(bg, 8))
	b.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.14), 8))
	b.add_theme_stylebox_override("pressed", _make_box_style(bg.darkened(0.14), 8))
	return b

func _build_ui() -> void:
	toggle_btn = _make_btn("ADMIN MENU", Color(0.38, 0.18, 0.78))
	toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toggle_btn.offset_left = -130.0
	toggle_btn.offset_right = -14.0
	toggle_btn.offset_top = 44.0
	toggle_btn.offset_bottom = 78.0
	toggle_btn.pressed.connect(toggle_panel)
	add_child(toggle_btn)

	panel_root = PanelContainer.new()
	panel_root.set_anchors_preset(Control.PRESET_CENTER)
	panel_root.offset_left = -210.0
	panel_root.offset_right = 210.0
	panel_root.offset_top = -225.0
	panel_root.offset_bottom = 225.0
	panel_root.add_theme_stylebox_override("panel", _make_box_style(Color(0.07, 0.08, 0.12, 0.96), 14, Color(0.52, 0.30, 0.96, 0.9), 2))
	panel_root.visible = false
	add_child(panel_root)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 8)
	panel_root.add_child(main_v)

	# Header
	var hdr := HBoxContainer.new()
	main_v.add_child(hdr)
	var title := Label.new()
	title.text = "  Admin & Mod Panel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	hdr.add_child(title)
	var close_b := _make_btn("Close", Color(0.52, 0.16, 0.20))
	close_b.custom_minimum_size = Vector2(68, 28)
	close_b.pressed.connect(toggle_panel)
	hdr.add_child(close_b)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	main_v.add_child(tabs)
	tab_players_btn = _make_btn("Players")
	tab_players_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_players_btn.pressed.connect(_switch_tab.bind("players"))
	tabs.add_child(tab_players_btn)

	tab_self_btn = _make_btn("Self Mods")
	tab_self_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_self_btn.pressed.connect(_switch_tab.bind("self"))
	tabs.add_child(tab_self_btn)

	tab_world_btn = _make_btn("World")
	tab_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_world_btn.pressed.connect(_switch_tab.bind("world"))
	tabs.add_child(tab_world_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(scroll)

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)

	# --- TAB 1: PLAYERS ---
	content_players = VBoxContainer.new()
	content_players.add_theme_constant_override("separation", 6)
	stack.add_child(content_players)

	var ref_btn := _make_btn("Refresh Player List", Color(0.22, 0.24, 0.34))
	ref_btn.pressed.connect(_refresh_players)
	content_players.add_child(ref_btn)

	players_list_box = VBoxContainer.new()
	players_list_box.add_theme_constant_override("separation", 4)
	content_players.add_child(players_list_box)

	var act_grid := GridContainer.new()
	act_grid.columns = 2
	act_grid.add_theme_constant_override("h_separation", 6)
	act_grid.add_theme_constant_override("v_separation", 6)
	content_players.add_child(act_grid)

	_add_grid_action(act_grid, "Kick Player", Color(0.68, 0.34, 0.14), func(): _act_on_selected("kick"))
	_add_grid_action(act_grid, "Ban Player", Color(0.76, 0.14, 0.18), func(): _act_on_selected("ban"))
	_add_grid_action(act_grid, "Teleport To", Color(0.20, 0.42, 0.72), func(): _act_on_selected("tp_to"))
	_add_grid_action(act_grid, "Bring Here", Color(0.20, 0.42, 0.72), func(): _act_on_selected("bring"))
	_add_grid_action(act_grid, "Freeze / Unfreeze", Color(0.24, 0.36, 0.56), func(): _act_on_selected("freeze"))
	_add_grid_action(act_grid, "Launch Ragdoll", Color(0.52, 0.24, 0.74), func(): _act_on_selected("ragdoll"))
	_add_grid_action(act_grid, "Kill Player", Color(0.62, 0.16, 0.24), func(): _act_on_selected("kill"))
	_add_grid_action(act_grid, "Bestow Power", Color(0.56, 0.38, 0.10), func(): _act_on_selected("bestow_power"))
	_add_grid_action(act_grid, "Revoke Power", Color(0.36, 0.20, 0.24), func(): _act_on_selected("revoke_power"))
	_add_grid_action(act_grid, "Clear Ban List", Color(0.22, 0.24, 0.30), func():
		banned_peer_ids.clear()
		banned_usernames.clear()
		_set_status("Ban list cleared.")
	)

	# --- TAB 2: SELF MODS ---
	content_self = VBoxContainer.new()
	content_self.add_theme_constant_override("separation", 6)
	stack.add_child(content_self)

	var self_grid := GridContainer.new()
	self_grid.columns = 2
	self_grid.add_theme_constant_override("h_separation", 6)
	self_grid.add_theme_constant_override("v_separation", 6)
	content_self.add_child(self_grid)

	var no_eff_btn := _make_btn("No Effect: ON", Color(0.68, 0.48, 0.10))
	no_eff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no_eff_btn.pressed.connect(func():
		if is_instance_valid(owner_player) and owner_player.has_method("toggle_no_effect_boss_mode"):
			var boss_on: bool = owner_player.toggle_no_effect_boss_mode()
			no_eff_btn.text = "No Effect: OFF (Boss)" if boss_on else "No Effect: ON"
			_set_status("Boss Battle Mode: ON" if boss_on else "No Effect: ON (Normal)")
	)
	self_grid.add_child(no_eff_btn)

	_add_grid_action(self_grid, "Force Boss Phase 2", Color(0.50, 0.20, 0.86), func():
		if is_instance_valid(owner_player) and owner_player.has_method("force_boss_phase2"):
			owner_player.force_boss_phase2()
			_set_status("Boss Phase 2 triggered.")
	)
	_add_grid_action(self_grid, "Toggle God Mode", Color(0.32, 0.22, 0.66), func(): _toggle_player_flag("admin_god_mode", "God Mode"))
	_add_grid_action(self_grid, "Toggle Noclip Fly", Color(0.32, 0.22, 0.66), func(): _toggle_player_flag("is_flying", "Noclip Fly"))
	_add_grid_action(self_grid, "Speed Boost (3x)", Color(0.20, 0.44, 0.68), func(): _cycle_speed())
	_add_grid_action(self_grid, "Super Jump (2.5x)", Color(0.20, 0.44, 0.68), func(): _toggle_super_jump())
	_add_grid_action(self_grid, "Toggle Invisibility", Color(0.24, 0.26, 0.38), func(): _toggle_invis())
	_add_grid_action(self_grid, "Full Health", Color(0.16, 0.54, 0.32), func():
		if is_instance_valid(owner_player):
			owner_player.set("current_health", owner_player.get("max_health"))
			_set_status("Health restored to full.")
	)
	_add_grid_action(self_grid, "Give $50,000", Color(0.16, 0.54, 0.32), func():
		if is_instance_valid(owner_player):
			var fm: Node = owner_player.get("fun_manager")
			if is_instance_valid(fm) and fm.has_method("add_cash"):
				fm.add_cash(50000)
			_set_status("Added $50,000.")
	)
	var ad_test_btn := _make_btn("Test Ads (Owner): OFF", Color(0.28, 0.24, 0.38))
	ad_test_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_test_btn.pressed.connect(func():
		GlobalData.owner_test_ads_enabled = not GlobalData.owner_test_ads_enabled
		GlobalData.refresh_banner_visibility()
		ad_test_btn.text = "Test Ads (Owner): ON" if GlobalData.owner_test_ads_enabled else "Test Ads (Owner): OFF"
		_set_status("Owner test ads: " + ("ENABLED" if GlobalData.owner_test_ads_enabled else "DISABLED (Never shown)"))
	)
	self_grid.add_child(ad_test_btn)

	_add_grid_action(self_grid, "Clear Wanted Stars", Color(0.22, 0.38, 0.58), func():
		if is_instance_valid(owner_player) and owner_player.has_method("rpc_clear_stars"):
			owner_player.rpc("rpc_clear_stars")
			_set_status("Wanted level cleared.")
	)

	# --- TAB 3: WORLD ---
	content_world = VBoxContainer.new()
	content_world.add_theme_constant_override("separation", 6)
	stack.add_child(content_world)

	var world_grid := GridContainer.new()
	world_grid.columns = 2
	world_grid.add_theme_constant_override("h_separation", 6)
	world_grid.add_theme_constant_override("v_separation", 6)
	content_world.add_child(world_grid)

	_add_grid_action(world_grid, "Toggle Turbo FPS Mode", Color(0.14, 0.56, 0.36), func():
		var pm := get_tree().current_scene.find_child("MobilePerfManager", true, false) if get_tree().current_scene else null
		if is_instance_valid(pm) and pm.has_method("toggle_turbo_mode"):
			var on: bool = pm.toggle_turbo_mode()
			_set_status("Turbo FPS Mode: " + ("ON" if on else "OFF"))
	)
	_add_grid_action(world_grid, "Purge Debris / Ragdolls", Color(0.46, 0.24, 0.68), func():
		MobilePerfManager.purge_world_clutter(get_tree())
		_set_status("Cleared debris and ragdolls.")
	)
	_add_grid_action(world_grid, "Explode Nearby Cars", Color(0.74, 0.22, 0.16), func(): _explode_nearby_cars())
	_add_grid_action(world_grid, "Toggle Moon Gravity", Color(0.22, 0.38, 0.64), func():
		if is_instance_valid(owner_player):
			var fm: Node = owner_player.get("fun_manager")
			if is_instance_valid(fm) and fm.has_method("toggle_moon_gravity"):
				fm.toggle_moon_gravity()
				_set_status("Toggled moon gravity.")
	)
	_add_grid_action(world_grid, "Cycle Time of Day", Color(0.22, 0.38, 0.64), func():
		var sun := get_tree().current_scene.find_child("DirectionalLight3D", true, false) if get_tree().current_scene else null
		if is_instance_valid(sun) and sun.has_method("cycle_time_preset"):
			sun.cycle_time_preset()
			_set_status("Time of day switched.")
	)
	_add_grid_action(world_grid, "Spawn Eagle Plane", Color(0.18, 0.44, 0.72), func(): _spawn_aircraft("eagle"))
	_add_grid_action(world_grid, "Spawn Attack Chopper", Color(0.18, 0.44, 0.72), func(): _spawn_aircraft("heli2"))
	_add_grid_action(world_grid, "Spawn Range Rover", Color(0.26, 0.26, 0.38), func():
		if is_instance_valid(owner_player) and owner_player.has_method("spawn_specific_car"):
			owner_player.spawn_specific_car("res://Rangerover.tscn")
			_set_status("Spawned Range Rover.")
	)
	_add_grid_action(world_grid, "Boss: Hollow Sovereign", Color(0.56, 0.10, 0.14), func(): _spawn_world_boss("hollow_sovereign"))
	_add_grid_action(world_grid, "Boss: Crimson Butcher", Color(0.62, 0.14, 0.10), func(): _spawn_world_boss("crimson_butcher"))
	_add_grid_action(world_grid, "Boss: Abyssal Seraph", Color(0.38, 0.14, 0.66), func(): _spawn_world_boss("abyssal_seraph"))
	_add_grid_action(world_grid, "Boss: Ashen Juggernaut", Color(0.64, 0.28, 0.08), func(): _spawn_world_boss("ashen_juggernaut"))
	_add_grid_action(world_grid, "Spawn Police Car", Color(0.26, 0.26, 0.38), func():
		if is_instance_valid(owner_player) and owner_player.has_method("spawn_specific_car"):
			owner_player.spawn_specific_car("res://police_car.tscn")
			_set_status("Spawned Police Car.")
	)

	status_lbl = Label.new()
	status_lbl.text = "Ready."
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.94))
	main_v.add_child(status_lbl)

func _add_grid_action(grid: GridContainer, label: String, col: Color, cb: Callable) -> void:
	var b := _make_btn(label, col)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	grid.add_child(b)

func _set_status(msg: String) -> void:
	if is_instance_valid(status_lbl):
		status_lbl.text = msg

func toggle_panel() -> void:
	is_open = not is_open
	if is_instance_valid(panel_root):
		panel_root.visible = is_open
	if is_open:
		_refresh_players()

func _switch_tab(tab_name: String) -> void:
	if is_instance_valid(content_players): content_players.visible = (tab_name == "players")
	if is_instance_valid(content_self): content_self.visible = (tab_name == "self")
	if is_instance_valid(content_world): content_world.visible = (tab_name == "world")
	if tab_name == "players":
		_refresh_players()

func _refresh_players() -> void:
	if not is_instance_valid(players_list_box):
		return
	for c in players_list_box.get_children():
		c.queue_free()
	var list := get_tree().get_nodes_in_group("player")
	if list.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No players found."
		players_list_box.add_child(empty_l)
		return
	for p in list:
		if not is_instance_valid(p): continue
		var pid: int = p.get_multiplayer_authority()
		var pname: String = str(p.name)
		var is_sel: bool = (pid == selected_peer_id)
		var b := _make_btn(("[" + ("*" if is_sel else " ") + "] Peer " + str(pid) + " (" + pname + ")"), Color(0.38, 0.22, 0.72) if is_sel else Color(0.14, 0.15, 0.22))
		b.pressed.connect(func():
			selected_peer_id = pid
			_set_status("Selected peer " + str(pid))
			_refresh_players()
		)
		players_list_box.add_child(b)

func _find_selected_player() -> Node3D:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p is Node3D and p.get_multiplayer_authority() == selected_peer_id:
			return p as Node3D
	return null

func _act_on_selected(action: String) -> void:
	var target := _find_selected_player()
	if not is_instance_valid(target):
		_set_status("Select a player first.")
		return
	if action == "kick":
		if target == owner_player:
			_set_status("Cannot kick yourself.")
			return
		if target.has_method("rpc_admin_kick"):
			target.rpc("rpc_admin_kick", "Kicked by an administrator.")
		_set_status("Kicked peer " + str(selected_peer_id))
	elif action == "ban":
		if target == owner_player:
			_set_status("Cannot ban yourself.")
			return
		banned_peer_ids[selected_peer_id] = true
		banned_usernames[str(target.name)] = true
		if target.has_method("rpc_admin_ban"):
			target.rpc("rpc_admin_ban", "Banned by an administrator.")
		_set_status("Banned peer " + str(selected_peer_id))
	elif action == "tp_to":
		if is_instance_valid(owner_player):
			owner_player.global_position = target.global_position + Vector3(2.0, 1.0, 2.0)
			_set_status("Teleported to peer " + str(selected_peer_id))
	elif action == "bring":
		if is_instance_valid(owner_player) and target.has_method("rpc_admin_teleport"):
			target.rpc("rpc_admin_teleport", owner_player.global_position + Vector3(2.0, 1.0, 2.0))
			_set_status("Brought peer " + str(selected_peer_id))
	elif action == "freeze":
		if target.has_method("rpc_admin_toggle_freeze"):
			target.rpc("rpc_admin_toggle_freeze")
			_set_status("Toggled freeze on peer " + str(selected_peer_id))
	elif action == "ragdoll":
		if target.has_method("rpc_trigger_ragdoll"):
			target.rpc("rpc_trigger_ragdoll", Vector3(randf_range(-12.0, 12.0), 18.0, randf_range(-12.0, 12.0)))
			_set_status("Launched peer " + str(selected_peer_id))
	elif action == "bestow_power":
		if not GlobalData.is_owner_account():
			_set_status("Only the owner can bestow power.")
			return
		var nm := get_tree().current_scene.find_child("NetworkManager", true, false)
		if is_instance_valid(nm) and nm.has_method("rpc_owner_set_player_power"):
			nm.rpc("rpc_owner_set_player_power", selected_peer_id, str(target.name), true, 50)
		_set_status("Bestowed power to peer " + str(selected_peer_id))
	elif action == "revoke_power":
		if not GlobalData.is_owner_account():
			_set_status("Only the owner can revoke power.")
			return
		var nm := get_tree().current_scene.find_child("NetworkManager", true, false)
		if is_instance_valid(nm) and nm.has_method("rpc_owner_set_player_power"):
			nm.rpc("rpc_owner_set_player_power", selected_peer_id, str(target.name), false, 0)
		_set_status("Revoked power from peer " + str(selected_peer_id))
	elif action == "kill":
		if target.has_method("take_damage"):
			target.take_damage(9999.0)
			_set_status("Eliminated peer " + str(selected_peer_id))

func _toggle_player_flag(prop: String, label: String) -> void:
	if not is_instance_valid(owner_player): return
	var cur := bool(owner_player.get(prop))
	owner_player.set(prop, not cur)
	_set_status(label + ": " + ("ON" if not cur else "OFF"))

func _cycle_speed() -> void:
	if not is_instance_valid(owner_player): return
	var cur := float(owner_player.get("admin_speed_mult"))
	var nxt: float = 3.0 if cur < 2.0 else (5.0 if cur < 4.0 else 1.0)
	owner_player.set("admin_speed_mult", nxt)
	_set_status("Speed multiplier: " + str(nxt) + "x")

func _toggle_super_jump() -> void:
	if not is_instance_valid(owner_player): return
	var cur := float(owner_player.get("admin_jump_mult"))
	var nxt: float = 2.5 if cur < 1.5 else 1.0
	owner_player.set("admin_jump_mult", nxt)
	_set_status("Super Jump: " + ("ON (2.5x)" if nxt > 1.5 else "OFF"))

func _toggle_invis() -> void:
	if not is_instance_valid(owner_player): return
	var pm: Node3D = owner_player.get("player_model") as Node3D
	if is_instance_valid(pm):
		pm.visible = not pm.visible
		_set_status("Invisibility: " + ("ON" if not pm.visible else "OFF"))

func _explode_nearby_cars() -> void:
	if not is_instance_valid(owner_player): return
	var count: int = 0
	for v in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(v) and v is Node3D and (v as Node3D).global_position.distance_to(owner_player.global_position) < 65.0:
			if v.has_method("take_damage"):
				v.take_damage(1000.0)
				count += 1
	_set_status("Detonated " + str(count) + " nearby vehicles.")

func _spawn_aircraft(key: String) -> void:
	if not is_instance_valid(owner_player): return
	var fwd := -owner_player.global_transform.basis.z.normalized()
	fwd.y = 0.0
	FlyableAircraft.spawn_aircraft(get_tree().current_scene, key, owner_player.global_position + fwd * 12.0 + Vector3(0.0, 2.0, 0.0), owner_player.rotation.y)
	_set_status("Spawned aircraft: " + key)

func _spawn_world_boss(boss_key: String) -> void:
	if not is_instance_valid(owner_player) or not get_tree().current_scene: return
	var wbm := get_tree().current_scene.find_child("WorldBossManager", true, false) as WorldBossManager
	if not is_instance_valid(wbm):
		wbm = WorldBossManager.new()
		wbm.name = "WorldBossManager"
		get_tree().current_scene.add_child(wbm)
	var fwd := -owner_player.global_transform.basis.z.normalized()
	fwd.y = 0.0
	wbm.spawn_boss(boss_key, owner_player.global_position + fwd * 18.0 + Vector3(0.0, 1.5, 0.0))
	_set_status("Awakened boss: " + boss_key)
