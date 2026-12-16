class_name EnterableBuildingsManager
extends Node3D

@export var city_map: Node3D

var map_markers: Array[Dictionary] = []
var active_return_pos: Vector3 = Vector3.ZERO
var current_shop_type: String = ""
var shop_layer: CanvasLayer = null
var shop_panel: PanelContainer = null
var shop_title: Label = null
var shop_dialogue: Label = null
var shop_items_box: VBoxContainer = null
var room_lights: Dictionary = {}
var teleport_cooldown: float = 0.0

func _ready():
	_build_shop_ui()
	call_deferred("_setup_buildings")

func _find_local_player() -> CharacterBody3D:
	if not get_tree() or not get_tree().current_scene:
		return null
	var nm: Node = get_tree().current_scene.get_node_or_null("NetworkManager")
	if is_instance_valid(nm):
		for node in nm.get_children():
			if node is CharacterBody3D and node.has_method("rpc_add_star"):
				if node.is_multiplayer_authority():
					return node as CharacterBody3D
	var fallback: CharacterBody3D = null
	for node in get_tree().current_scene.find_children("*", "CharacterBody3D", true, false):
		if node.has_method("rpc_add_star"):
			if node.is_multiplayer_authority():
				return node as CharacterBody3D
			if fallback == null:
				fallback = node as CharacterBody3D
	return fallback

func _get_spawn_anchor() -> Vector3:
	var p: CharacterBody3D = _find_local_player()
	if is_instance_valid(p):
		return p.global_position
	if get_tree() and get_tree().current_scene:
		var nm: Node = get_tree().current_scene.get_node_or_null("NetworkManager")
		if is_instance_valid(nm) and nm is Node3D:
			return (nm as Node3D).global_position
	return Vector3(-24.5, 0.5, 91.6)

func _ground_y(pos: Vector3, fallback_y: float) -> float:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space_state:
		return fallback_y
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 24.0, pos.z), Vector3(pos.x, pos.y - 35.0, pos.z))
	q.collide_with_areas = false
	var hit: Dictionary = space_state.intersect_ray(q)
	if hit and hit.has("position"):
		return float((hit["position"] as Vector3).y)
	return fallback_y

func _setup_buildings():
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree():
		return

	var anchor: Vector3 = _get_spawn_anchor()

	# Look for WacDonald's on the city map (within 140m so it's actually reachable)
	var wac_pos: Vector3 = _find_named_building(["wac", "mcd", "burger", "fastfood", "restaurant"], anchor, 140.0)
	if wac_pos == Vector3.ZERO:
		wac_pos = anchor + Vector3(16.0, 0.0, -14.0)
	wac_pos.y = _ground_y(wac_pos, anchor.y)

	var gun_pos: Vector3 = _find_named_building(["gun", "ammo", "weapon", "armory"], anchor, 140.0)
	if gun_pos == Vector3.ZERO or gun_pos.distance_to(wac_pos) < 14.0:
		gun_pos = anchor + Vector3(-16.0, 0.0, -14.0)
	gun_pos.y = _ground_y(gun_pos, anchor.y)

	var mart_pos: Vector3 = anchor + Vector3(18.0, 0.0, 16.0)
	mart_pos.y = _ground_y(mart_pos, anchor.y)

	var wac_int := Vector3(1800.0, 60.0, 0.0)
	var gun_int := Vector3(1860.0, 60.0, 0.0)
	var mart_int := Vector3(1920.0, 60.0, 0.0)

	_build_interior_room(wac_int, "wacdonalds", Color(0.76, 0.18, 0.16), Color(0.92, 0.72, 0.14), "WACDONALD'S", "Cashier", "Welcome to WacDonald's. Ice cream machine is broken.")
	_build_interior_room(gun_int, "gunstore", Color(0.24, 0.25, 0.27), Color(0.78, 0.56, 0.22), "GUN STORE", "Dealer", "All 13 weapons in stock. Step up to swap your loadout.")
	_build_interior_room(mart_int, "dudemart", Color(0.18, 0.48, 0.30), Color(0.88, 0.62, 0.16), "24/7 MART", "Clerk", "Armor, energy drinks, and disguises behind the counter.")

	_create_door_portal(wac_pos, wac_int, "wacdonalds", "WACDONALD'S\nEnter", Color(0.92, 0.72, 0.14))
	_create_door_portal(gun_pos, gun_int, "gunstore", "GUN STORE\nEnter", Color(0.82, 0.32, 0.22))
	_create_door_portal(mart_pos, mart_int, "dudemart", "24/7 MART\nEnter", Color(0.22, 0.72, 0.38))

	map_markers = [
		{"name": "WacDonald's", "code": "F", "pos": wac_pos, "col": Color(0.92, 0.72, 0.14)},
		{"name": "Gun Store", "code": "G", "pos": gun_pos, "col": Color(0.84, 0.28, 0.22)},
		{"name": "24/7 Mart", "code": "M", "pos": mart_pos, "col": Color(0.22, 0.72, 0.38)}
	]

func _find_named_building(keywords: Array[String], anchor: Vector3, max_dist: float) -> Vector3:
	if not is_instance_valid(city_map):
		return Vector3.ZERO
	var stack: Array[Node] = [city_map]
	var best_pos: Vector3 = Vector3.ZERO
	var best_d: float = max_dist
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if not is_instance_valid(n):
			continue
		var ln: String = str(n.name).to_lower()
		for kw in keywords:
			if kw in ln and n is Node3D:
				var n3: Node3D = n as Node3D
				var cand: Vector3 = n3.global_position + Vector3(0.0, 0.0, 4.5)
				if n3 is MeshInstance3D and (n3 as MeshInstance3D).mesh != null:
					var m: MeshInstance3D = n3 as MeshInstance3D
					var aabb: AABB = m.mesh.get_aabb()
					cand = m.to_global(aabb.get_center() + Vector3(0.0, 0.0, aabb.size.z * 0.55 + 2.2))
				var d: float = Vector2(cand.x, cand.z).distance_to(Vector2(anchor.x, anchor.z))
				if d < best_d:
					best_d = d
					best_pos = cand
				break
		for c in n.get_children():
			stack.append(c)
	return best_pos

func _make_box(size: Vector3, col: Color, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = emit
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _make_label(txt: String, y_off: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.position = Vector3(0.0, y_off, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 34
	l.outline_size = 8
	l.modulate = col
	l.outline_modulate = Color(0.08, 0.08, 0.1)
	l.pixel_size = 0.008
	l.visibility_range_end = 55.0
	return l

func _create_door_portal(out_pos: Vector3, int_center: Vector3, shop_type: String, sign_txt: String, col: Color):
	var area := Area3D.new()
	area.name = "DoorPortal_" + shop_type
	area.global_position = out_pos

	# Clean flat doorway marker pad + subtle doorway frame
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 1.45
	cyl.height = 0.12
	cyl.radial_segments = 16
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = col
	pmat.emission_enabled = true
	pmat.emission = col
	pmat.emission_energy_multiplier = 1.6
	cyl.material = pmat
	pad.mesh = cyl
	pad.position = Vector3(0.0, 0.06, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.visibility_range_end = 90.0
	area.add_child(pad)

	area.add_child(_make_label(sign_txt, 2.3, Color(0.98, 0.96, 0.9)))

	var cs := CollisionShape3D.new()
	var sp := CylinderShape3D.new()
	sp.radius = 1.45
	sp.height = 2.4
	cs.shape = sp
	cs.position = Vector3(0.0, 1.2, 0.0)
	area.add_child(cs)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		if teleport_cooldown > 0.0:
			return
		var p: CharacterBody3D = _find_local_player()
		if body == p:
			teleport_cooldown = 1.4
			active_return_pos = out_pos + Vector3(0.0, 0.6, 3.4)
			_set_active_room_light(shop_type)
			p.global_position = int_center + Vector3(0.0, 1.0, 5.2)
			p.velocity = Vector3.ZERO
	)

func _set_active_room_light(active_key: String):
	for k in room_lights.keys():
		var l: Light3D = room_lights[k] as Light3D
		if is_instance_valid(l):
			l.visible = (str(k) == active_key)

func _build_interior_room(center: Vector3, shop_type: String, wall_col: Color, accent_col: Color, title_str: String, npc_name: String, greeting: String):
	var room := StaticBody3D.new()
	room.name = "Interior_" + shop_type
	room.global_position = center
	add_child(room)

	var parts: Array[Dictionary] = [
		{"pos": Vector3(0, -0.25, 0), "size": Vector3(16, 0.5, 16), "col": Color(0.86, 0.84, 0.80)},
		{"pos": Vector3(0, 6.25, 0),  "size": Vector3(16, 0.5, 16), "col": Color(0.94, 0.94, 0.92)},
		{"pos": Vector3(0, 3.0, -8),  "size": Vector3(16, 6.0, 0.5), "col": wall_col},
		{"pos": Vector3(0, 3.0, 8),   "size": Vector3(16, 6.0, 0.5), "col": wall_col},
		{"pos": Vector3(-8, 3.0, 0),  "size": Vector3(0.5, 6.0, 16), "col": wall_col},
		{"pos": Vector3(8, 3.0, 0),   "size": Vector3(0.5, 6.0, 16), "col": wall_col},
		{"pos": Vector3(0, 0.65, -3.6), "size": Vector3(9.5, 1.3, 1.4), "col": accent_col}
	]
	for pt in parts:
		var m := _make_box(pt["size"] as Vector3, pt["col"] as Color)
		m.position = pt["pos"] as Vector3
		room.add_child(m)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = pt["size"] as Vector3
		cs.shape = bs
		cs.position = pt["pos"] as Vector3
		room.add_child(cs)

	# Light stays OFF while player is outside in the city (saves mobile GPU!)
	var light := OmniLight3D.new()
	light.light_energy = 2.4
	light.omni_range = 22.0
	light.shadow_enabled = false
	light.visible = false
	light.position = Vector3(0.0, 5.2, 0.0)
	room.add_child(light)
	room_lights[shop_type] = light

	var board := _make_box(Vector3(8.5, 2.0, 0.2), Color(0.14, 0.14, 0.16))
	board.position = Vector3(0.0, 3.6, -7.6)
	room.add_child(board)
	var header_lbl := _make_label(title_str, 3.6, accent_col)
	header_lbl.position = Vector3(0.0, 3.6, -7.2)
	room.add_child(header_lbl)

	var npc := Node3D.new()
	npc.position = Vector3(0.0, 0.0, -5.2)
	room.add_child(npc)
	var torso := _make_box(Vector3(0.62, 0.84, 0.34), wall_col.lightened(0.15))
	torso.position = Vector3(0, 1.15, 0)
	npc.add_child(torso)
	var head := _make_box(Vector3(0.42, 0.42, 0.42), Color(0.88, 0.72, 0.56))
	head.position = Vector3(0, 1.82, 0)
	npc.add_child(head)
	var cap := _make_box(Vector3(0.46, 0.16, 0.48), accent_col)
	cap.position = Vector3(0, 2.08, 0)
	npc.add_child(cap)
	npc.add_child(_make_label(npc_name + ": " + greeting, 2.75, Color(0.98, 0.96, 0.9)))

	var counter_area := Area3D.new()
	counter_area.position = Vector3(0.0, 1.0, -1.6)
	var ca_col := CollisionShape3D.new()
	var ca_box := BoxShape3D.new()
	ca_box.size = Vector3(7.5, 2.5, 2.6)
	ca_col.shape = ca_box
	counter_area.add_child(ca_col)
	counter_area.add_child(_make_label("Counter — Step here to browse", 1.75, accent_col))
	room.add_child(counter_area)
	counter_area.body_entered.connect(func(body: Node3D):
		if body == _find_local_player():
			open_shop(shop_type)
	)

	var exit_area := Area3D.new()
	exit_area.position = Vector3(0.0, 0.0, 6.8)
	var exit_ring := _make_box(Vector3(2.8, 0.15, 1.4), Color(0.22, 0.72, 0.36), 1.2)
	exit_ring.position = Vector3(0.0, 0.08, 0.0)
	exit_area.add_child(exit_ring)
	exit_area.add_child(_make_label("EXIT TO STREET", 2.0, Color(0.95, 0.95, 0.95)))
	var ex_col := CollisionShape3D.new()
	var ex_box := BoxShape3D.new()
	ex_box.size = Vector3(3.0, 2.5, 1.8)
	ex_col.shape = ex_box
	ex_col.position = Vector3(0.0, 1.2, 0.0)
	exit_area.add_child(ex_col)
	room.add_child(exit_area)

	exit_area.body_entered.connect(func(body: Node3D):
		if teleport_cooldown > 0.0:
			return
		var p: CharacterBody3D = _find_local_player()
		if body == p:
			teleport_cooldown = 1.4
			close_shop()
			_set_active_room_light("")
			p.global_position = active_return_pos
			p.velocity = Vector3.ZERO
	)

func _process(delta: float):
	if teleport_cooldown > 0.0:
		teleport_cooldown -= delta

func _build_shop_ui():
	shop_layer = CanvasLayer.new()
	shop_layer.layer = 90
	shop_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shop_layer)

	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.offset_left = -220
	shop_panel.offset_right = 220
	shop_panel.offset_top = -170
	shop_panel.offset_bottom = 170
	shop_panel.visible = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.11, 0.11, 0.12, 0.97)
	bg.border_color = Color(0.32, 0.32, 0.36)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(6)
	bg.content_margin_left = 16
	bg.content_margin_right = 16
	bg.content_margin_top = 14
	bg.content_margin_bottom = 14
	shop_panel.add_theme_stylebox_override("panel", bg)
	shop_layer.add_child(shop_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	shop_panel.add_child(v)

	shop_title = Label.new()
	shop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	shop_title.add_theme_font_size_override("font_size", 20)
	shop_title.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	v.add_child(shop_title)

	shop_dialogue = Label.new()
	shop_dialogue.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	shop_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_dialogue.add_theme_font_size_override("font_size", 13)
	shop_dialogue.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78))
	v.add_child(shop_dialogue)

	shop_items_box = VBoxContainer.new()
	shop_items_box.add_theme_constant_override("separation", 6)
	shop_items_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(shop_items_box)

	var close_b := Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(0, 40)
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.button_down.connect(close_shop)
	v.add_child(close_b)

func open_shop(shop_type: String):
	current_shop_type = shop_type
	for c in shop_items_box.get_children():
		c.queue_free()

	var p: CharacterBody3D = _find_local_player()
	var fun = p.get("fun_manager") if is_instance_valid(p) else null

	if shop_type == "wacdonalds":
		shop_title.text = "WACDONALD'S"
		shop_dialogue.text = "Cashier: 'Everything's fresh off the grill. Ice cream machine is still down.'"
		_add_shop_btn("Double WacBurger  —  Full Health + 25% Overdrive", Color(0.72, 0.28, 0.16), func():
			if is_instance_valid(p) and "current_health" in p:
				p.current_health = p.max_health
			if is_instance_valid(fun):
				fun.overdrive_charge = minf(fun.overdrive_charge + 25.0, 100.0)
				fun.show_popup("Full Health restored", Color(0.88, 0.92, 0.85))
		)
		_add_shop_btn("Masala Fries  —  20s Super Jump", Color(0.74, 0.54, 0.14), func():
			if is_instance_valid(fun):
				fun.super_jump_timer = 20.0
				fun.show_popup("Super Jump active (20s)", Color(0.95, 0.82, 0.35))
		)
		_add_shop_btn("Golden Nuggets  —  Trigger Overdrive", Color(0.68, 0.22, 0.2), func():
			if is_instance_valid(fun):
				fun.activate_overdrive()
		)
	elif shop_type == "gunstore":
		shop_title.text = "GUN STORE"
		shop_dialogue.text = "Dealer: 'Customize your 8-slot weapon wheel or equip heavy hardware right here.'"
		_add_shop_btn("Open 13-Weapon Loadout Swapper", Color(0.24, 0.44, 0.66), func():
			close_shop()
			if is_instance_valid(p):
				var cw = p.get("circular_wheel")
				if is_instance_valid(cw) and cw.has_method("open_wheel"):
					cw.open_wheel(true)
		)
		_add_shop_btn("Equip RPG Launcher", Color(0.68, 0.26, 0.18), func():
			if is_instance_valid(p):
				p.rpc("rpc_equip_weapon", "RPG")
		)
		_add_shop_btn("Equip Impulse Cannon", Color(0.42, 0.28, 0.64), func():
			if is_instance_valid(p):
				p.rpc("rpc_equip_weapon", "Impulse")
		)
		_add_shop_btn("Equip Minigun", Color(0.68, 0.48, 0.16), func():
			if is_instance_valid(p):
				p.rpc("rpc_equip_weapon", "Minigun")
		)
	else:
		shop_title.text = "24/7 MART"
		shop_dialogue.text = "Clerk: 'Grab armor, nitro drinks, or a disguise to drop heat.'"
		_add_shop_btn("Body Armor  —  20s Invincibility", Color(0.22, 0.48, 0.62), func():
			if is_instance_valid(fun):
				fun.invincible_timer = 20.0
				fun.show_popup("Body Armor active (20s)", Color(0.85, 0.92, 0.96))
		)
		_add_shop_btn("Energy Drink  —  Full Nitro + Overdrive", Color(0.22, 0.56, 0.34), func():
			if is_instance_valid(fun):
				fun.nitro_fuel = 1.0
				fun.activate_overdrive()
		)
		_add_shop_btn("Disguise Kit  —  Clear Wanted Level", Color(0.36, 0.34, 0.44), func():
			if is_instance_valid(p):
				p.rpc("rpc_clear_stars")
			if is_instance_valid(fun):
				fun.show_popup("Wanted level cleared", Color(0.88, 0.92, 0.85))
		)

	shop_panel.visible = true

func _add_shop_btn(label_text: String, col: Color, cb: Callable):
	var b := Button.new()
	b.text = label_text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(0.97, 0.97, 0.95))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 12
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.button_down.connect(cb)
	shop_items_box.add_child(b)

func close_shop():
	shop_panel.visible = false
