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
var portal_rings: Array[Node3D] = []
var teleport_cooldown: float = 0.0

func _ready():
	_build_shop_ui()
	call_deferred("_setup_buildings")

func _find_local_player() -> CharacterBody3D:
	if not get_tree() or not get_tree().current_scene:
		return null
	for node in get_tree().current_scene.get_children():
		if node is CharacterBody3D and node.has_method("rpc_add_star"):
			if node.is_multiplayer_authority():
				return node as CharacterBody3D
	for node in get_tree().current_scene.get_children():
		if node is CharacterBody3D and node.has_method("rpc_add_star"):
			return node as CharacterBody3D
	return null

func _ground_y(pos: Vector3, fallback_y: float) -> float:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space_state:
		return fallback_y
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 20.0, pos.z), Vector3(pos.x, pos.y - 35.0, pos.z))
	var hit: Dictionary = space_state.intersect_ray(q)
	if hit and hit.has("position"):
		return float((hit["position"] as Vector3).y)
	return fallback_y

func _setup_buildings():
	if not is_inside_tree():
		return
	await get_tree().create_timer(2.9).timeout
	if not is_inside_tree():
		return

	var p: CharacterBody3D = _find_local_player()
	var anchor: Vector3 = p.global_position if is_instance_valid(p) else Vector3.ZERO

	# Try to locate WacDonald's / Burger / FastFood building on the actual city map!
	var wac_pos: Vector3 = _find_named_building(["wac", "mcd", "burger", "fastfood", "restaurant", "cafe"])
	if wac_pos == Vector3.ZERO:
		wac_pos = anchor + Vector3(18.0, 0.0, -16.0)
	wac_pos.y = _ground_y(wac_pos, anchor.y)

	var gun_pos: Vector3 = _find_named_building(["gun", "ammo", "weapon", "shop", "store", "market"])
	if gun_pos == Vector3.ZERO or gun_pos.distance_to(wac_pos) < 16.0:
		gun_pos = anchor + Vector3(-20.0, 0.0, -18.0)
	gun_pos.y = _ground_y(gun_pos, anchor.y)

	var mart_pos: Vector3 = anchor + Vector3(24.0, 0.0, 22.0)
	mart_pos.y = _ground_y(mart_pos, anchor.y)

	# Build 3 vibrant custom 3D interiors safely offset in the sky/side at X=1800+
	var wac_int := Vector3(1800.0, 60.0, 0.0)
	var gun_int := Vector3(1860.0, 60.0, 0.0)
	var mart_int := Vector3(1920.0, 60.0, 0.0)

	_build_interior_room(wac_int, "wacdonalds", Color(0.95, 0.16, 0.14), Color(1.0, 0.85, 0.12), "🍔 WACDONALD'S", "Wac-Bro", "WELCOME TO WACDONALD'S!\nICE CREAM MACHINE IS BROKEN 😂")
	_build_interior_room(gun_int, "gunstore", Color(0.18, 0.22, 0.28), Color(0.12, 0.88, 1.0), "🔫 DUDE AMMO GUN STORE", "Sarge", "YO HOMIE! ALL 13 GUNS IN STOCK!\nTRY THE RPG & IMPULSE CANNON!")
	_build_interior_room(mart_int, "dudemart", Color(0.12, 0.65, 0.35), Color(1.0, 0.72, 0.12), "🛒 DUDE 24/7 MART", "Ramesh", "NAMASTE BRO! BODY ARMOR,\nENERGY DRINKS & PARTY PACKS!")

	# Place glowing animated entrance portals outside each building!
	_create_door_portal(wac_pos, wac_int, "wacdonalds", "🍔 WACDONALD'S\n[STEP IN TO ENTER]", Color(1.0, 0.82, 0.1))
	_create_door_portal(gun_pos, gun_int, "gunstore", "🔫 DUDE GUN STORE\n[STEP IN FOR 13 GUNS]", Color(0.12, 0.92, 1.0))
	_create_door_portal(mart_pos, mart_int, "dudemart", "🛒 DUDE 24/7 MART\n[STEP IN FOR BUFFS]", Color(0.25, 1.0, 0.45))

	map_markers = [
		{"name": "WacDonald's", "icon": "🍔", "pos": wac_pos, "col": Color(1.0, 0.82, 0.1)},
		{"name": "Dude Gun Store", "icon": "🔫", "pos": gun_pos, "col": Color(0.15, 0.9, 1.0)},
		{"name": "Dude 24/7 Mart", "icon": "🛒", "pos": mart_pos, "col": Color(0.25, 1.0, 0.45)}
	]
	print("EnterableBuildingsManager: Spawned WacDonald's, Gun Store & Dude Mart portals + interiors!")

func _find_named_building(keywords: Array[String]) -> Vector3:
	if not is_instance_valid(city_map):
		return Vector3.ZERO
	var stack: Array[Node] = [city_map]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if not is_instance_valid(n): continue
		var ln: String = str(n.name).to_lower()
		for kw in keywords:
			if kw in ln and n is Node3D:
				var n3: Node3D = n as Node3D
				if n3 is MeshInstance3D and (n3 as MeshInstance3D).mesh != null:
					var m: MeshInstance3D = n3 as MeshInstance3D
					var aabb: AABB = m.mesh.get_aabb()
					var front_pt: Vector3 = m.to_global(aabb.get_center() + Vector3(0.0, 0.0, aabb.size.z * 0.55 + 2.5))
					return front_pt
				return n3.global_position + Vector3(0.0, 0.0, 5.0)
		for c in n.get_children():
			stack.append(c)
	return Vector3.ZERO

func _make_box(size: Vector3, col: Color, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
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
	l.font_size = 40
	l.outline_size = 10
	l.modulate = col
	l.outline_modulate = Color.BLACK
	l.pixel_size = 0.009
	return l

func _create_door_portal(out_pos: Vector3, int_center: Vector3, shop_type: String, sign_txt: String, col: Color):
	var area := Area3D.new()
	area.name = "DoorPortal_" + shop_type
	area.global_position = out_pos

	# Glowing ground ring + vertical light cylinder (classic GTA / Dude Theft Wars marker!)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.55
	tm.rings = 18
	tm.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 4.5
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = rmat
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.25, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(ring)
	portal_rings.append(ring)

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.35
	cyl.height = 3.2
	cyl.radial_segments = 14
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.28)
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 2.5
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material = bmat
	beam.mesh = cyl
	beam.position = Vector3(0.0, 1.6, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(beam)

	area.add_child(_make_label(sign_txt, 3.6, col))

	var cs := CollisionShape3D.new()
	var sp := CylinderShape3D.new()
	sp.radius = 1.5
	sp.height = 2.8
	cs.shape = sp
	cs.position = Vector3(0.0, 1.4, 0.0)
	area.add_child(cs)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		if teleport_cooldown > 0.0:
			return
		var p: CharacterBody3D = _find_local_player()
		if body == p:
			teleport_cooldown = 1.6
			active_return_pos = out_pos + Vector3(0.0, 0.8, 3.8)
			p.global_position = int_center + Vector3(0.0, 1.0, 5.2)
			p.velocity = Vector3.ZERO
			var fun = p.get("fun_manager")
			if is_instance_valid(fun) and fun.has_method("show_popup"):
				fun.show_popup("✨ ENTERED " + shop_type.to_upper() + "!", col)
	)

func _build_interior_room(center: Vector3, shop_type: String, wall_col: Color, accent_col: Color, title_str: String, npc_name: String, greeting: String):
	var room := StaticBody3D.new()
	room.name = "Interior_" + shop_type
	room.global_position = center
	add_child(room)

	# Floor, Ceiling, and 4 Solid Walls (16x6x16 room)
	var parts: Array[Dictionary] = [
		{"pos": Vector3(0, -0.25, 0), "size": Vector3(16, 0.5, 16), "col": Color(0.88, 0.86, 0.82)},
		{"pos": Vector3(0, 6.25, 0),  "size": Vector3(16, 0.5, 16), "col": Color(0.95, 0.95, 0.95)},
		{"pos": Vector3(0, 3.0, -8),  "size": Vector3(16, 6.0, 0.5), "col": wall_col},
		{"pos": Vector3(0, 3.0, 8),   "size": Vector3(16, 6.0, 0.5), "col": wall_col},
		{"pos": Vector3(-8, 3.0, 0),  "size": Vector3(0.5, 6.0, 16), "col": wall_col},
		{"pos": Vector3(8, 3.0, 0),   "size": Vector3(0.5, 6.0, 16), "col": wall_col},
		# Shop Counter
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

	# Bright interior ceiling light
	var light := OmniLight3D.new()
	light.light_energy = 2.6
	light.omni_range = 24.0
	light.shadow_enabled = false
	light.position = Vector3(0.0, 5.2, 0.0)
	room.add_child(light)

	# Glowing Menu / Display Board on Back Wall
	var board := _make_box(Vector3(8.5, 2.2, 0.2), accent_col, 1.2)
	board.position = Vector3(0.0, 3.6, -7.6)
	room.add_child(board)
	var header_lbl := _make_label(title_str, 3.7, Color.WHITE)
	header_lbl.position = Vector3(0.0, 3.7, -7.2)
	room.add_child(header_lbl)

	# Shopkeeper NPC behind counter!
	var npc := Node3D.new()
	npc.position = Vector3(0.0, 0.0, -5.2)
	room.add_child(npc)
	var torso := _make_box(Vector3(0.65, 0.85, 0.35), wall_col.lightened(0.2))
	torso.position = Vector3(0, 1.15, 0)
	npc.add_child(torso)
	var head := _make_box(Vector3(0.45, 0.45, 0.45), Color(0.9, 0.72, 0.56))
	head.position = Vector3(0, 1.82, 0)
	npc.add_child(head)
	var cap := _make_box(Vector3(0.5, 0.18, 0.52), accent_col, 0.6)
	cap.position = Vector3(0, 2.1, 0)
	npc.add_child(cap)
	npc.add_child(_make_label(npc_name + ": " + greeting, 2.85, Color(1.0, 0.96, 0.55)))

	# Shop Counter Interaction Area (walk up to counter to open shop menu!)
	var counter_area := Area3D.new()
	counter_area.position = Vector3(0.0, 1.0, -1.6)
	var ca_col := CollisionShape3D.new()
	var ca_box := BoxShape3D.new()
	ca_box.size = Vector3(7.5, 2.5, 2.6)
	ca_col.shape = ca_box
	counter_area.add_child(ca_col)
	counter_area.add_child(_make_label("✨ STEP HERE TO SHOP", 1.8, accent_col))
	room.add_child(counter_area)
	counter_area.body_entered.connect(func(body: Node3D):
		if body == _find_local_player():
			open_shop(shop_type)
	)

	# Glowing Green EXIT Portal back to the street!
	var exit_area := Area3D.new()
	exit_area.position = Vector3(0.0, 0.0, 6.8)
	var exit_ring := _make_box(Vector3(2.8, 0.2, 1.6), Color(0.15, 1.0, 0.35), 3.5)
	exit_ring.position = Vector3(0.0, 0.12, 0.0)
	exit_area.add_child(exit_ring)
	exit_area.add_child(_make_label("🚪 EXIT TO CITY", 2.2, Color(0.3, 1.0, 0.45)))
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
			teleport_cooldown = 1.6
			close_shop()
			p.global_position = active_return_pos
			p.velocity = Vector3.ZERO
	)

func _process(delta: float):
	if teleport_cooldown > 0.0:
		teleport_cooldown -= delta
	for r in portal_rings:
		if is_instance_valid(r):
			r.rotate_y(delta * 1.8)

# ==============================================================================
# SHOP UI (WACDONALD'S FOOD / GUN STORE LOCKER / DUDE MART)
# ==============================================================================
func _build_shop_ui():
	shop_layer = CanvasLayer.new()
	shop_layer.layer = 90
	shop_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shop_layer)

	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.offset_left = -220
	shop_panel.offset_right = 220
	shop_panel.offset_top = -175
	shop_panel.offset_bottom = 175
	shop_panel.visible = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.16, 0.96)
	bg.border_color = Color(1.0, 0.82, 0.15)
	bg.set_border_width_all(3)
	bg.set_corner_radius_all(16)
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
	shop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_title.add_theme_font_size_override("font_size", 22)
	shop_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.2))
	v.add_child(shop_title)

	shop_dialogue = Label.new()
	shop_dialogue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_dialogue.add_theme_font_size_override("font_size", 13)
	shop_dialogue.add_theme_color_override("font_color", Color(0.85, 0.94, 1.0))
	v.add_child(shop_dialogue)

	shop_items_box = VBoxContainer.new()
	shop_items_box.add_theme_constant_override("separation", 7)
	shop_items_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(shop_items_box)

	var close_b := Button.new()
	close_b.text = "✕ LEAVE COUNTER"
	close_b.custom_minimum_size = Vector2(0, 42)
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
		shop_title.text = "🍔 WACDONALD'S MENU"
		shop_dialogue.text = "Wac-Bro: 'Welcome homie! Everything is fresh off the grill (ignore the broken ice cream machine).'"
		_add_shop_btn("🍔 Double WacBurger — Full HP + 25% Overdrive", Color(0.95, 0.45, 0.1), func():
			if is_instance_valid(p) and "current_health" in p: p.current_health = p.max_health
			if is_instance_valid(fun):
				fun.overdrive_charge = minf(fun.overdrive_charge + 25.0, 100.0)
				fun.show_popup("🍔 YUM! FULL HEALTH!", Color(0.3, 1.0, 0.45))
		)
		_add_shop_btn("🍟 Mega Masala Fries — 20s Super Jump!", Color(0.95, 0.72, 0.1), func():
			if is_instance_valid(fun):
				fun.super_jump_timer = 20.0
				fun.show_popup("🍟 SPICY FRIES! SUPER JUMP 20s!", Color(1.0, 0.85, 0.2))
		)
		_add_shop_btn("🍗 Golden WacNuggets — INSTANT OVERDRIVE!", Color(0.95, 0.22, 0.2), func():
			if is_instance_valid(fun): fun.activate_overdrive()
		)
	elif shop_type == "gunstore":
		shop_title.text = "🔫 DUDE AMMO — GUN STORE"
		shop_dialogue.text = "Sarge: 'Pick any of our 13 everyday guns and customize your Circular Weapon Wheel!'"
		_add_shop_btn("🔄 OPEN FULL 13-GUN LOADOUT SWAPPER", Color(0.15, 0.65, 0.95), func():
			close_shop()
			if is_instance_valid(p):
				var cw = p.get("circular_wheel")
				if is_instance_valid(cw) and cw.has_method("open_wheel"):
					cw.open_wheel(true)
		)
		_add_shop_btn("🚀 EQUIP RPG ROCKET LAUNCHER NOW", Color(0.95, 0.28, 0.12), func():
			if is_instance_valid(p): p.rpc("rpc_equip_weapon", "RPG")
			if is_instance_valid(fun): fun.show_popup("🚀 RPG EQUIPPED!", Color(1.0, 0.45, 0.15))
		)
		_add_shop_btn("🌀 EQUIP IMPULSE YEET CANNON NOW", Color(0.58, 0.25, 0.95), func():
			if is_instance_valid(p): p.rpc("rpc_equip_weapon", "Impulse")
			if is_instance_valid(fun): fun.show_popup("🌀 IMPULSE CANNON EQUIPPED!", Color(0.75, 0.45, 1.0))
		)
		_add_shop_btn("🔥 EQUIP MINIGUN NOW", Color(0.95, 0.6, 0.1), func():
			if is_instance_valid(p): p.rpc("rpc_equip_weapon", "Minigun")
			if is_instance_valid(fun): fun.show_popup("🔥 MINIGUN EQUIPPED!", Color(1.0, 0.78, 0.2))
		)
	else:
		shop_title.text = "🛒 DUDE 24/7 MART"
		shop_dialogue.text = "Ramesh: 'Namaste homie! Grab armor or chaos snacks!'"
		_add_shop_btn("🛡️ Heavy Body Armor — 20s Invincibility!", Color(0.18, 0.75, 0.95), func():
			if is_instance_valid(fun):
				fun.invincible_timer = 20.0
				fun.show_popup("🛡️ INVINCIBLE ARMOR (20s)!", Color(0.3, 0.9, 1.0))
		)
		_add_shop_btn("⚡ Chaos Energy Drink — Full Nitro + Overdrive!", Color(0.2, 0.85, 0.4), func():
			if is_instance_valid(fun):
				fun.nitro_fuel = 1.0
				fun.activate_overdrive()
		)
		_add_shop_btn("🕶️ Fake Mustache — Clear All Wanted Stars!", Color(0.55, 0.35, 0.9), func():
			if is_instance_valid(p): p.rpc("rpc_clear_stars")
			if is_instance_valid(fun): fun.show_popup("🕶️ DISGUISE ON! STARS CLEARED!", Color(0.4, 1.0, 0.6))
		)

	shop_panel.visible = true

func _add_shop_btn(label_text: String, col: Color, cb: Callable):
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.button_down.connect(cb)
	shop_items_box.add_child(b)

func close_shop():
	shop_panel.visible = false
