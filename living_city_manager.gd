class_name LivingCityManager
extends Node3D

@export var city_map: Node3D

var populated: bool = false
var neon_enabled: bool = false
var neon_hue: float = 0.0
var active_neon_mesh: MeshInstance3D = null
var active_neon_mat: StandardMaterial3D = null
var active_neon_car: Node3D = null
var tick_timer: float = 0.0

# Street Checkpoint Time-Trial Race
var race_active: bool = false
var race_timer: float = 0.0
var race_best: float = 0.0
var race_cp_idx: int = 0
var race_points: Array[Vector3] = []
var active_cp_node: Area3D = null
var race_hud_layer: CanvasLayer = null
var race_hud_label: Label = null

# Dynamic map markers for InteractiveCityMap
var map_markers: Array[Dictionary] = []
var ferris_wheel_hub: Node3D = null
var payphone_mgr: PayphoneMissionManager = null
var world_boss_mgr: WorldBossManager = null

func _ready():
	_build_race_hud()
	call_deferred("_deferred_populate")

func _deferred_populate():
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree() or populated:
		return
	populated = true
	_populate_living_city()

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

func _get_fun_manager() -> Node:
	var p: CharacterBody3D = _find_local_player()
	if is_instance_valid(p):
		var f = p.get("fun_manager")
		if is_instance_valid(f):
			return f
	if get_tree() and get_tree().current_scene:
		return get_tree().current_scene.find_child("SandboxFunManager", true, false)
	return null

func _is_player_or_player_car(body: Node3D) -> bool:
	var p: CharacterBody3D = _find_local_player()
	if not is_instance_valid(p):
		return false
	if body == p:
		return true
	var cur_c = p.get("current_car")
	return is_instance_valid(cur_c) and body == cur_c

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
	mi.visibility_range_end = 105.0
	return mi

func _make_sign(txt: String, y_off: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.position = Vector3(0.0, y_off, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 32
	l.outline_size = 8
	l.modulate = col
	l.outline_modulate = Color(0.08, 0.08, 0.1)
	l.pixel_size = 0.008
	l.visibility_range_end = 55.0
	return l

func _populate_living_city():
	WorldBossManager.clear_occupied_spots()
	var anchor: Vector3 = _get_spawn_anchor()
	WorldBossManager.claim_spot(anchor)

	# 1. Sharma Ji Chai Stall (right beside spawn plaza)
	var chai_pos: Vector3 = anchor + Vector3(-11.0, 0.0, 10.0)
	chai_pos.y = _ground_y(chai_pos, anchor.y)
	_spawn_chai_stall(chai_pos)

	# 2. Launch Pad (right ahead of spawn)
	var pad_pos: Vector3 = anchor + Vector3(0.0, 0.0, -18.0)
	pad_pos.y = _ground_y(pad_pos, anchor.y)
	_spawn_bounce_pad(pad_pos)

	# 3. NAANG360 Shrine (short walk from spawn)
	var shrine_pos: Vector3 = anchor + Vector3(34.0, 0.0, -28.0)
	shrine_pos.y = _ground_y(shrine_pos, anchor.y)
	_spawn_dev_shrine(shrine_pos)
	_populate_desi_landmarks_and_planes(anchor)

	# 4. Permanent Stunt Ramp Park & Speed Boost Strips (IBD3D style)
	var ramp1_pos: Vector3 = anchor + Vector3(14.0, 0.0, -24.0)
	ramp1_pos.y = _ground_y(ramp1_pos, anchor.y)
	_spawn_stunt_ramp(ramp1_pos, 0.0)

	var ramp2_pos: Vector3 = anchor + Vector3(-22.0, 0.0, -32.0)
	ramp2_pos.y = _ground_y(ramp2_pos, anchor.y)
	_spawn_stunt_ramp(ramp2_pos, 90.0)

	var boost1_pos: Vector3 = anchor + Vector3(14.0, 0.0, -14.0)
	boost1_pos.y = _ground_y(boost1_pos, anchor.y)
	_spawn_speed_boost_pad(boost1_pos, Vector3(0.0, 0.0, -1.0))

	var boost2_pos: Vector3 = anchor + Vector3(-12.0, 0.0, -32.0)
	boost2_pos.y = _ground_y(boost2_pos, anchor.y)
	_spawn_speed_boost_pad(boost2_pos, Vector3(-1.0, 0.0, 0.0))

	# 5. Interactive Smashable Street ATMs ($500 cash + 1 Wanted Star)
	var atm_offsets: Array[Vector3] = [
		Vector3(10.0, 0.0, 8.0),
		Vector3(-14.0, 0.0, -8.0),
		Vector3(24.0, 0.0, 16.0)
	]
	for i in range(atm_offsets.size()):
		var ap: Vector3 = anchor + atm_offsets[i]
		ap.y = _ground_y(ap, anchor.y)
		_spawn_atm(ap, i + 1)

	# 6. Street Checkpoint Time-Trial Race Gate
	var race_start: Vector3 = anchor + Vector3(-18.0, 0.0, 20.0)
	race_start.y = _ground_y(race_start, anchor.y)
	_spawn_race_gate(race_start, anchor)

	map_markers = [
		{"name": "Chai Stall", "code": "C", "pos": chai_pos, "col": Color(0.84, 0.52, 0.22)},
		{"name": "Launch Pad", "code": "L", "pos": pad_pos, "col": Color(0.28, 0.76, 0.38)},
		{"name": "NAANG360 Shrine", "code": "S", "pos": shrine_pos, "col": Color(0.56, 0.36, 0.88)},
		{"name": "Stunt Park", "code": "J", "pos": ramp1_pos, "col": Color(0.92, 0.62, 0.16)},
		{"name": "Street Race", "code": "R", "pos": race_start, "col": Color(0.86, 0.26, 0.22)},
		{"name": "Street ATM", "code": "$", "pos": anchor + atm_offsets[0], "col": Color(0.24, 0.68, 0.36)}
	]

func _spawn_chai_stall(pos: Vector3):
	var stall := Node3D.new()
	stall.name = "SharmaJiChaiStall"
	stall.global_position = pos
	add_child(stall)

	var counter := _make_box(Vector3(3.0, 1.05, 1.1), Color(0.72, 0.42, 0.18))
	counter.position = Vector3(0.0, 0.52, 0.0)
	stall.add_child(counter)
	for px in [-1.35, 1.35]:
		var pole := _make_box(Vector3(0.12, 2.6, 0.12), Color(0.32, 0.32, 0.34))
		pole.position = Vector3(px, 1.3, -0.45)
		stall.add_child(pole)
	var roof := _make_box(Vector3(3.4, 0.18, 1.9), Color(0.78, 0.24, 0.18))
	roof.position = Vector3(0.0, 2.65, 0.0)
	roof.rotation_degrees = Vector3(8.0, 0.0, 0.0)
	stall.add_child(roof)
	stall.add_child(_make_sign("SHARMA JI CHAI", 3.15, Color(0.98, 0.94, 0.82)))

func _spawn_bounce_pad(pos: Vector3):
	var area := Area3D.new()
	area.name = "MegaBouncePad"
	area.global_position = pos

	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.2
	cyl.bottom_radius = 2.4
	cyl.height = 0.28
	cyl.radial_segments = 14
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.22, 0.76, 0.34)
	cyl.material = pmat
	pad.mesh = cyl
	pad.position = Vector3(0.0, 0.14, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.visibility_range_end = 95.0
	area.add_child(pad)
	area.add_child(_make_sign("LAUNCH PAD", 1.35, Color(0.95, 0.98, 0.92)))

	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 2.3
	cshape.height = 1.2
	col.shape = cshape
	col.position = Vector3(0.0, 0.6, 0.0)
	area.add_child(col)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		if body is CharacterBody3D:
			(body as CharacterBody3D).velocity.y = 22.0
			var fun: Node = _get_fun_manager()
			if is_instance_valid(fun) and fun.has_method("grant_fall_safety"):
				fun.grant_fall_safety(4.5)
	)

func _spawn_dev_shrine(pos: Vector3):
	var shrine := Node3D.new()
	shrine.name = "EasterEgg_DevShrine"
	shrine.global_position = pos
	add_child(shrine)

	var base := _make_box(Vector3(2.4, 0.38, 2.4), Color(0.14, 0.14, 0.18))
	base.position = Vector3(0.0, 0.19, 0.0)
	shrine.add_child(base)
	var pillar := _make_box(Vector3(0.9, 2.6, 0.9), Color(0.36, 0.2, 0.64), 0.6)
	pillar.position = Vector3(0.0, 1.68, 0.0)
	shrine.add_child(pillar)
	var crest := _make_box(Vector3(0.65, 0.65, 0.65), Color(0.22, 0.56, 0.92), 1.2)
	crest.position = Vector3(0.0, 3.45, 0.0)
	crest.rotation_degrees = Vector3(45.0, 45.0, 0.0)
	shrine.add_child(crest)
	shrine.add_child(_make_sign("NAANG360 SHRINE", 4.3, Color(0.88, 0.84, 1.0)))

func _spawn_stunt_ramp(pos: Vector3, yaw_deg: float):
	var ramp := StaticBody3D.new()
	ramp.name = "PermanentStuntRamp"
	ramp.global_position = pos
	ramp.rotation_degrees.y = yaw_deg
	add_child(ramp)

	var deck_mesh := _make_box(Vector3(5.2, 0.45, 9.0), Color(0.46, 0.48, 0.50))
	deck_mesh.position = Vector3(0.0, 1.35, 0.0)
	deck_mesh.rotation_degrees.x = 20.0
	ramp.add_child(deck_mesh)

	var stripe := _make_box(Vector3(4.8, 0.06, 1.1), Color(0.92, 0.72, 0.16))
	stripe.position = Vector3(0.0, 2.78, -3.5)
	stripe.rotation_degrees.x = 20.0
	ramp.add_child(stripe)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5.2, 0.45, 9.0)
	col.shape = bs
	col.position = Vector3(0.0, 1.35, 0.0)
	col.rotation_degrees.x = 20.0
	ramp.add_child(col)

func _spawn_speed_boost_pad(pos: Vector3, push_dir: Vector3):
	var area := Area3D.new()
	area.name = "RoadSpeedBoost"
	area.global_position = pos
	add_child(area)

	var strip := _make_box(Vector3(3.6, 0.08, 5.2), Color(0.92, 0.68, 0.14), 0.7)
	strip.position = Vector3(0.0, 0.04, 0.0)
	area.add_child(strip)
	area.add_child(_make_sign("BOOST", 1.1, Color(0.96, 0.82, 0.3)))

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.8, 1.5, 5.2)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.75, 0.0)
	area.add_child(cs)

	var dir_n: Vector3 = push_dir.normalized()
	area.body_entered.connect(func(body: Node3D):
		if body is CharacterBody3D:
			var cb: CharacterBody3D = body as CharacterBody3D
			cb.velocity += dir_n * 24.0 + Vector3(0.0, 2.5, 0.0)
			if "current_forward_speed" in cb:
				cb.set("current_forward_speed", maxf(float(cb.get("current_forward_speed")), 34.0))
			var fun: Node = _get_fun_manager()
			if is_instance_valid(fun) and fun.has_method("grant_fall_safety"):
				fun.grant_fall_safety(4.0)
	)

func _spawn_atm(pos: Vector3, idx: int):
	var atm := Area3D.new()
	atm.name = "StreetATM_" + str(idx)
	atm.global_position = pos
	add_child(atm)

	var body_m := _make_box(Vector3(0.95, 1.9, 0.75), Color(0.22, 0.32, 0.44))
	body_m.position = Vector3(0.0, 0.95, 0.0)
	atm.add_child(body_m)
	var screen_m := _make_box(Vector3(0.62, 0.42, 0.06), Color(0.24, 0.72, 0.42), 0.9)
	screen_m.position = Vector3(0.0, 1.32, 0.39)
	atm.add_child(screen_m)
	var lbl: Label3D = _make_sign("ATM — $500", 2.35, Color(0.82, 0.96, 0.84))
	atm.add_child(lbl)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 2.0, 1.8)
	cs.shape = bs
	cs.position = Vector3(0.0, 1.0, 0.0)
	atm.add_child(cs)

	var state_dict: Dictionary = {"ready": true}
	atm.body_entered.connect(func(body: Node3D):
		if not bool(state_dict["ready"]):
			return
		if not _is_player_or_player_car(body):
			return
		state_dict["ready"] = false
		lbl.text = "ATM — Empty"
		var fun: Node = _get_fun_manager()
		if is_instance_valid(fun):
			if fun.has_method("add_cash"):
				fun.add_cash(500)
			if fun.has_method("register_event"):
				fun.register_event("heist", 220, "ATM CRACKED +$500")
		var p: CharacterBody3D = _find_local_player()
		if is_instance_valid(p) and p.has_method("rpc_add_star"):
			p.rpc("rpc_add_star")
		await get_tree().create_timer(45.0).timeout
		if is_instance_valid(atm):
			state_dict["ready"] = true
			lbl.text = "ATM — $500"
	)

# ==============================================================================
# STREET CHECKPOINT TIME-TRIAL RACE
# ==============================================================================
func _build_race_hud():
	race_hud_layer = CanvasLayer.new()
	race_hud_layer.layer = 65
	add_child(race_hud_layer)

	race_hud_label = Label.new()
	race_hud_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	race_hud_label.offset_left = -190
	race_hud_label.offset_right = 190
	race_hud_label.offset_top = 14
	race_hud_label.offset_bottom = 52
	race_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	race_hud_label.add_theme_font_size_override("font_size", 18)
	race_hud_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.42))
	race_hud_label.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.1))
	race_hud_label.add_theme_constant_override("outline_size", 5)
	race_hud_label.visible = false
	race_hud_layer.add_child(race_hud_label)

func _spawn_race_gate(pos: Vector3, anchor: Vector3):
	var gate := Area3D.new()
	gate.name = "StreetRaceStartGate"
	gate.global_position = pos
	add_child(gate)

	for px in [-2.6, 2.6]:
		var post := _make_box(Vector3(0.32, 4.2, 0.32), Color(0.84, 0.26, 0.22))
		post.position = Vector3(px, 2.1, 0.0)
		gate.add_child(post)
	var banner := _make_box(Vector3(5.6, 0.65, 0.28), Color(0.14, 0.14, 0.16))
	banner.position = Vector3(0.0, 4.0, 0.0)
	gate.add_child(banner)
	gate.add_child(_make_sign("STREET RACE\nPass through to start", 4.9, Color(0.96, 0.82, 0.28)))

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5.4, 3.6, 2.2)
	cs.shape = bs
	cs.position = Vector3(0.0, 1.8, 0.0)
	gate.add_child(cs)

	var offsets: Array[Vector3] = [
		Vector3(-18.0, 0.0, -16.0),
		Vector3(18.0, 0.0, -34.0),
		Vector3(46.0, 0.0, -8.0),
		Vector3(38.0, 0.0, 30.0),
		Vector3(4.0, 0.0, 34.0),
		Vector3(-18.0, 0.0, 20.0)
	]
	race_points.clear()
	for off in offsets:
		var wp: Vector3 = anchor + off
		wp.y = _ground_y(wp, anchor.y)
		race_points.append(wp)

	gate.body_entered.connect(func(body: Node3D):
		if race_active:
			return
		if _is_player_or_player_car(body):
			_start_street_race()
	)

func _start_street_race():
	race_active = true
	race_timer = 0.0
	race_cp_idx = 0
	race_hud_label.visible = true
	_spawn_next_checkpoint()
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("Street Race started — Hit all 6 checkpoints", Color(0.96, 0.84, 0.32))

func _spawn_next_checkpoint():
	if is_instance_valid(active_cp_node):
		active_cp_node.queue_free()
		active_cp_node = null
	if race_cp_idx >= race_points.size():
		_finish_street_race()
		return

	var cp_pos: Vector3 = race_points[race_cp_idx]
	var cp := Area3D.new()
	cp.name = "RaceCheckpoint"
	cp.global_position = cp_pos
	add_child(cp)
	active_cp_node = cp

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.4
	cyl.bottom_radius = 2.6
	cyl.height = 14.0
	cyl.radial_segments = 14
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.96, 0.72, 0.16, 0.34)
	bmat.emission_enabled = true
	bmat.emission = Color(0.96, 0.72, 0.16)
	bmat.emission_energy_multiplier = 2.0
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material = bmat
	beam.mesh = cyl
	beam.position = Vector3(0.0, 7.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cp.add_child(beam)

	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 3.6
	csh.height = 6.0
	cs.shape = csh
	cs.position = Vector3(0.0, 3.0, 0.0)
	cp.add_child(cs)

	cp.body_entered.connect(func(body: Node3D):
		if not race_active:
			return
		if _is_player_or_player_car(body):
			race_cp_idx += 1
			call_deferred("_spawn_next_checkpoint")
	)

func _finish_street_race():
	race_active = false
	race_hud_label.visible = false
	var is_pb: bool = (race_best <= 0.0 or race_timer < race_best)
	if is_pb:
		race_best = race_timer
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun):
		if fun.has_method("add_cash"):
			fun.add_cash(1000)
		if fun.has_method("register_event"):
			var tag: String = "RACE COMPLETE %.1fs (BEST!) +$1000" % race_timer if is_pb else "RACE COMPLETE %.1fs +$1000" % race_timer
			fun.register_event("race", 400, tag)

func spawn_bowling_and_ball_ahead():
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("Physics toys disabled for 60 FPS mode", Color(0.9, 0.9, 0.9))

func toggle_car_neon() -> bool:
	neon_enabled = not neon_enabled
	if not neon_enabled and is_instance_valid(active_neon_mesh):
		active_neon_mesh.queue_free()
		active_neon_mesh = null
		active_neon_mat = null
		active_neon_car = null
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("Car underglow ON" if neon_enabled else "Car underglow OFF", Color(0.9, 0.95, 1.0))
	return neon_enabled

func _process(delta: float):
	if is_instance_valid(ferris_wheel_hub):
		ferris_wheel_hub.rotation.z += delta * 0.55
	if race_active:
		race_timer += delta
		var dist_m: int = 0
		var p: CharacterBody3D = _find_local_player()
		if is_instance_valid(p) and is_instance_valid(active_cp_node):
			var ref_p: Vector3 = p.global_position
			var cc = p.get("current_car")
			if is_instance_valid(cc) and cc is Node3D:
				ref_p = (cc as Node3D).global_position
			dist_m = int(ref_p.distance_to(active_cp_node.global_position))
		race_hud_label.text = "RACE  %d/%d   |   %.1fs   |   %dm" % [race_cp_idx + 1, race_points.size(), race_timer, dist_m]

	if not neon_enabled:
		return
	tick_timer += delta
	if tick_timer < 0.08:
		return
	var dt: float = tick_timer
	tick_timer = 0.0

	var p2: CharacterBody3D = _find_local_player()
	var cur_c = p2.get("current_car") if is_instance_valid(p2) else null
	if is_instance_valid(cur_c) and cur_c is Node3D:
		var car_node: Node3D = cur_c as Node3D
		if car_node != active_neon_car:
			if is_instance_valid(active_neon_mesh):
				active_neon_mesh.queue_free()
			active_neon_car = car_node
			active_neon_mesh = MeshInstance3D.new()
			var qm := BoxMesh.new()
			qm.size = Vector3(2.3, 0.06, 4.4)
			active_neon_mat = StandardMaterial3D.new()
			active_neon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			active_neon_mat.emission_enabled = true
			active_neon_mat.emission_energy_multiplier = 2.4
			active_neon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			qm.material = active_neon_mat
			active_neon_mesh.mesh = qm
			active_neon_mesh.position = Vector3(0.0, 0.14, 0.0)
			active_neon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			car_node.add_child(active_neon_mesh)
		if is_instance_valid(active_neon_mat):
			neon_hue = fmod(neon_hue + dt * 0.45, 1.0)
			active_neon_mat.albedo_color = Color.from_hsv(neon_hue, 0.85, 0.95, 0.55)
			active_neon_mat.emission = Color.from_hsv(neon_hue, 0.85, 0.95)

# ==============================================================================
# DESI VILLAGE / STREET KID HEAVEN + PAYPHONE MISSIONS + FLYABLE AIRPORT PLANES
# ==============================================================================
func _populate_desi_landmarks_and_planes(anchor: Vector3) -> void:
	# 1. Payphone Mission Booths with Floating Yellow Markers
	if not is_instance_valid(payphone_mgr):
		payphone_mgr = PayphoneMissionManager.new()
		payphone_mgr.name = "PayphoneMissionManager"
		add_child(payphone_mgr)
		payphone_mgr.populate_booths(anchor, Callable(self, "_ground_y"))
	if not is_instance_valid(world_boss_mgr):
		world_boss_mgr = WorldBossManager.new()
		world_boss_mgr.name = "WorldBossManager"
		add_child(world_boss_mgr)
		world_boss_mgr.populate_boss_altars(anchor, Callable(self, "_ground_y"))

	# 2. Street Cricket Pitch with Wickets & Playable Bouncy Cricket Ball!
	var pitch_pos := anchor + Vector3(26.0, 0.0, 18.0)
	pitch_pos.y = _ground_y(pitch_pos, anchor.y)
	_spawn_street_cricket_pitch(pitch_pos)

	# 3. Desi Handpump (Interact/Touch to Splash Water & Full Heal!)
	var pump_pos := anchor + Vector3(-16.0, 0.0, 14.0)
	pump_pos.y = _ground_y(pump_pos, anchor.y)
	_spawn_desi_handpump(pump_pos)

	# 4. Mela Giant Spinning Ferris Wheel!
	var mela_pos := anchor + Vector3(-42.0, 0.0, -28.0)
	mela_pos.y = _ground_y(mela_pos, anchor.y)
	_spawn_mela_ferris_wheel(mela_pos)

	# 5. Temple / Shrine Bell (Touch to Ring for Golden Speed & Jump Blessing!)
	var bell_pos := anchor + Vector3(18.0, 0.0, -24.0)
	bell_pos.y = _ground_y(bell_pos, anchor.y)
	_spawn_temple_bell(bell_pos)

	# 6. Smashable Water Hydrants (Erupt into Water Geysers!)
	for h_off in [Vector3(10, 0, 8), Vector3(-12, 0, -10), Vector3(34, 0, -8)]:
		var hp: Vector3 = anchor + h_off
		hp.y = _ground_y(hp, anchor.y)
		_spawn_fire_hydrant(hp)

	# 7. Flyable Planes & Helicopters parked at the Runway / Open Lot!
	var runway_base := anchor + Vector3(58.0, 0.0, -44.0)
	var ry: float = _ground_y(runway_base, anchor.y)
	var world_root: Node = get_tree().current_scene if get_tree() else self
	FlyableAircraft.spawn_aircraft(world_root, "eagle", Vector3(runway_base.x, ry + 1.5, runway_base.z), 0.0)
	FlyableAircraft.spawn_aircraft(world_root, "light", Vector3(runway_base.x + 12.0, ry + 1.5, runway_base.z), 0.0)
	FlyableAircraft.spawn_aircraft(world_root, "heli1", Vector3(runway_base.x - 12.0, ry + 1.5, runway_base.z + 8.0), 0.0)
	FlyableAircraft.spawn_aircraft(world_root, "jet1", Vector3(runway_base.x + 26.0, ry + 2.0, runway_base.z - 8.0), 0.0)

func _spawn_street_cricket_pitch(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "DesiCricketPitch"
	root.position = pos
	add_child(root)

	var mat_strip := _make_box(Vector3(3.2, 0.08, 16.0), Color(0.76, 0.62, 0.38))
	mat_strip.position = Vector3(0.0, 0.04, 0.0)
	root.add_child(mat_strip)

	# 3 Stumps on each end
	for z_end in [-7.2, 7.2]:
		for x_s in [-0.28, 0.0, 0.28]:
			var stump := _make_box(Vector3(0.08, 0.95, 0.08), Color(0.95, 0.85, 0.35))
			stump.position = Vector3(x_s, 0.48, z_end)
			root.add_child(stump)
	root.add_child(_make_sign("Gully Cricket Pitch\nKick or shoot the ball", 2.8, Color(1.0, 0.92, 0.25)))

	# Playable bouncy red leather cricket ball
	var ball := RigidBody3D.new()
	ball.name = "CricketBall"
	ball.mass = 1.2
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.82
	ball.physics_material_override = pm
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.76
	mi.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.92, 0.12, 0.12)
	bm.roughness = 0.35
	mi.material_override = bm
	ball.add_child(mi)
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.38
	cs.shape = ss
	ball.add_child(cs)
	add_child(ball)
	ball.global_position = pos + Vector3(0.0, 1.2, 0.0)

func _spawn_desi_handpump(pos: Vector3) -> void:
	var pump := Area3D.new()
	pump.name = "DesiHandpump"
	pump.position = pos
	var body_m := _make_box(Vector3(0.42, 1.65, 0.42), Color(0.18, 0.62, 0.28))
	body_m.position = Vector3(0.0, 0.82, 0.0)
	pump.add_child(body_m)
	var handle := _make_box(Vector3(0.12, 0.12, 0.95), Color(0.88, 0.16, 0.16))
	handle.position = Vector3(0.0, 1.45, 0.42)
	pump.add_child(handle)
	pump.add_child(_make_sign("Desi Handpump\nTouch to heal", 2.5, Color(0.35, 0.92, 1.0)))
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 2.4
	cs.shape = ss
	pump.add_child(cs)
	pump.body_entered.connect(func(b):
		if b is CharacterBody3D and b.is_multiplayer_authority():
			if "current_health" in b and "max_health" in b:
				b.set("current_health", b.get("max_health"))
			var fm: Node = b.get("fun_manager")
			if is_instance_valid(fm) and fm.has_method("show_popup"):
				fm.show_popup("Cold water - full HP restored.", Color(0.3, 0.92, 1.0))
	)
	add_child(pump)

func _spawn_mela_ferris_wheel(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "MelaFerrisWheel"
	root.position = pos
	add_child(root)

	# A-frame support legs
	var leg_l := _make_box(Vector3(0.6, 15.0, 0.6), Color(0.95, 0.82, 0.14))
	leg_l.position = Vector3(-3.2, 7.2, 0.0)
	leg_l.rotation_degrees.z = -14.0
	root.add_child(leg_l)
	var leg_r := _make_box(Vector3(0.6, 15.0, 0.6), Color(0.95, 0.82, 0.14))
	leg_r.position = Vector3(3.2, 7.2, 0.0)
	leg_r.rotation_degrees.z = 14.0
	root.add_child(leg_r)

	ferris_wheel_hub = Node3D.new()
	ferris_wheel_hub.position = Vector3(0.0, 14.5, 0.0)
	root.add_child(ferris_wheel_hub)

	var gondola_colors := [Color(1.0, 0.2, 0.3), Color(0.15, 0.85, 0.95), Color(1.0, 0.85, 0.1), Color(0.55, 0.25, 1.0), Color(0.2, 0.92, 0.35), Color(1.0, 0.45, 0.1)]
	for i in range(8):
		var ang: float = float(i) * (TAU / 8.0)
		var spoke := _make_box(Vector3(0.22, 10.5, 0.22), Color(0.95, 0.95, 0.98))
		spoke.rotation.z = ang
		ferris_wheel_hub.add_child(spoke)
		var cab := _make_box(Vector3(1.8, 1.8, 1.8), gondola_colors[i % gondola_colors.size()], 0.8)
		cab.position = Vector3(cos(ang) * 10.2, sin(ang) * 10.2, 0.0)
		ferris_wheel_hub.add_child(cab)
	root.add_child(_make_sign("Mela Giant Wheel", 26.5, Color(1.0, 0.82, 0.18)))

func _spawn_temple_bell(pos: Vector3) -> void:
	var area := Area3D.new()
	area.name = "TempleBell"
	area.position = pos
	var arch_l := _make_box(Vector3(0.45, 4.2, 0.45), Color(0.95, 0.42, 0.10))
	arch_l.position = Vector3(-1.4, 2.1, 0.0)
	area.add_child(arch_l)
	var arch_r := _make_box(Vector3(0.45, 4.2, 0.45), Color(0.95, 0.42, 0.10))
	arch_r.position = Vector3(1.4, 2.1, 0.0)
	area.add_child(arch_r)
	var top_bar := _make_box(Vector3(3.4, 0.45, 0.6), Color(0.95, 0.42, 0.10))
	top_bar.position = Vector3(0.0, 4.2, 0.0)
	area.add_child(top_bar)
	var bell := _make_box(Vector3(0.75, 0.95, 0.75), Color(1.0, 0.84, 0.12), 1.0)
	bell.position = Vector3(0.0, 3.2, 0.0)
	area.add_child(bell)
	area.add_child(_make_sign("Temple Bell\nTouch for Super Jump", 5.2, Color(1.0, 0.88, 0.25)))
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 2.8
	cs.shape = ss
	area.add_child(cs)
	area.body_entered.connect(func(b):
		if b is CharacterBody3D and b.is_multiplayer_authority():
			var tw := create_tween()
			tw.tween_property(bell, "rotation_degrees:z", 28.0, 0.12)
			tw.tween_property(bell, "rotation_degrees:z", -24.0, 0.16)
			tw.tween_property(bell, "rotation_degrees:z", 0.0, 0.16)
			var fm: Node = b.get("fun_manager")
			if is_instance_valid(fm):
				fm.set("super_jump_timer", 20.0)
				if fm.has_method("show_popup"):
					fm.show_popup("Super Jump active for 20s.", Color(1.0, 0.9, 0.2))
	)
	add_child(area)

func _spawn_fire_hydrant(pos: Vector3) -> void:
	var h := Area3D.new()
	h.name = "FireHydrant"
	h.position = pos
	var m := _make_box(Vector3(0.45, 1.05, 0.45), Color(0.95, 0.14, 0.14))
	m.position = Vector3(0.0, 0.52, 0.0)
	h.add_child(m)
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 1.6
	cs.shape = ss
	h.add_child(cs)
	h.body_entered.connect(func(b):
		if b is CharacterBody3D and not h.get_meta("burst", false):
			h.set_meta("burst", true)
			m.visible = false
			var jet := CPUParticles3D.new()
			jet.amount = 22
			jet.lifetime = 0.85
			jet.direction = Vector3(0.0, 1.0, 0.0)
			jet.spread = 14.0
			jet.initial_velocity_min = 9.0
			jet.initial_velocity_max = 14.0
			var sm := SphereMesh.new()
			sm.radius = 0.2
			sm.height = 0.4
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.35, 0.82, 1.0, 0.82)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.material = mat
			jet.mesh = sm
			h.add_child(jet)
			(b as CharacterBody3D).velocity.y = 14.0
	)
	add_child(h)
