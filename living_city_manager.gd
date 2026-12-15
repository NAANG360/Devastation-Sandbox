class_name LivingCityManager
extends Node3D

@export var city_map: Node3D

var populated: bool = false
var anim_actors: Array[Dictionary] = []
var speech_timer: float = 0.0
var ufo_node: Node3D = null
var ufo_beam_area: Area3D = null
var ufo_riders: Array[Node3D] = []
var found_eggs: Dictionary = {}
const TOTAL_EGGS: int = 5

var neon_enabled: bool = false
var neon_hue: float = 0.0
var active_neon_mesh: MeshInstance3D = null
var active_neon_mat: StandardMaterial3D = null
var active_neon_car: Node3D = null

var bowling_pins: Array[RigidBody3D] = []
var bowling_strike_awarded: bool = false
var bowling_check_timer: float = 0.0

func _ready():
	call_deferred("_deferred_populate")

func _deferred_populate():
	if not is_inside_tree():
		return
	# Wait briefly so player + TrafficManager waypoints are ready
	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree() or populated:
		return
	populated = true
	_populate_living_city()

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

func _get_fun_manager() -> Node:
	var p: CharacterBody3D = _find_local_player()
	if is_instance_valid(p):
		var f = p.get("fun_manager")
		if is_instance_valid(f):
			return f
	if get_tree() and get_tree().current_scene:
		return get_tree().current_scene.find_child("SandboxFunManager", true, false)
	return null

func _ground_y(pos: Vector3, fallback_y: float) -> float:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space_state:
		return fallback_y
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 18.0, pos.z), Vector3(pos.x, pos.y - 35.0, pos.z))
	var hit: Dictionary = space_state.intersect_ray(q)
	if hit and hit.has("position"):
		return float((hit["position"] as Vector3).y)
	return fallback_y

func _pick_spots(anchor: Vector3, count: int, min_r: float, max_r: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var tm: Node = get_tree().current_scene.find_child("TrafficManager", true, false) if get_tree().current_scene else null
	var pool: Array = []
	if is_instance_valid(tm):
		if "footpath_waypoints" in tm:
			var fps: Array = tm.get("footpath_waypoints")
			for fp in fps:
				pool.append(fp)
		if pool.size() < count * 2 and "waypoints" in tm:
			var wps: Array = tm.get("waypoints")
			for wp in wps:
				pool.append(wp)

	# Filter by distance ring and spacing
	pool.shuffle()
	for p_var in pool:
		if spots.size() >= count:
			break
		var pt: Vector3 = p_var as Vector3
		var d: float = pt.distance_to(anchor)
		if d < min_r or d > max_r:
			continue
		var too_close: bool = false
		for ex in spots:
			if ex.distance_to(pt) < 14.0:
				too_close = true
				break
		if not too_close:
			pt.y = _ground_y(pt, anchor.y)
			spots.append(pt)

	# Fallback ring around anchor if waypoints were sparse
	var fallback_idx: int = 0
	while spots.size() < count and fallback_idx < count * 3:
		var ang: float = (TAU / float(maxi(count, 1))) * float(fallback_idx) + 0.35
		var rad: float = lerpf(min_r, max_r, 0.35 + 0.55 * float(fallback_idx % 3) / 2.0)
		var cand: Vector3 = anchor + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		cand.y = _ground_y(cand, anchor.y)
		spots.append(cand)
		fallback_idx += 1
	return spots

func _populate_living_city():
	var p: CharacterBody3D = _find_local_player()
	var anchor: Vector3 = p.global_position if is_instance_valid(p) else Vector3.ZERO

	# Close ring (14m - 58m): Pre-scripted NPC vignettes + immediate toys so spawn feels ALIVE!
	var near_spots: Array[Vector3] = _pick_spots(anchor, 10, 14.0, 58.0)
	if near_spots.size() >= 6:
		_spawn_chai_stall(near_spots[0])
		_spawn_dj_party(near_spots[1])
		_spawn_road_rage_uncle(near_spots[2])
		_spawn_bench_philosopher(near_spots[3])
		_spawn_gym_jogger(near_spots[4])
		_spawn_stunt_hype_zone(near_spots[5])

	# Interactive toys near the player
	if near_spots.size() >= 10:
		_spawn_bounce_pad(near_spots[6])
		_spawn_bowling_alley(near_spots[7])
		_spawn_beach_ball(near_spots[8] + Vector3(0.0, 1.5, 0.0))
		_spawn_beach_ball(near_spots[9] + Vector3(0.0, 1.5, 0.0))

	# Mid/Outer ring (35m - 125m): Extra bounce pads, colorful billboards & 5 hidden Easter Eggs!
	var far_spots: Array[Vector3] = _pick_spots(anchor, 12, 35.0, 125.0)
	var billboard_texts: Array[String] = [
		"🔥 DEVASTATION CITY\nDIAL 1111 = STUNT RAMP",
		"☕ SHARMA JI CHAI\n100% PURE MASALA",
		"😎 SPEED LIMIT: NONE\nHOLD 🔥 NITRO TO FLY!",
		"📱 SECRET CODES:\n1234 SKY • 3690 NEON",
		"🛸 UFO SIGHTINGS REPORTED\nLOOK UP IN THE SKY!"
	]
	for i in range(mini(5, far_spots.size())):
		_spawn_billboard(far_spots[i], billboard_texts[i], i)

	if far_spots.size() >= 7:
		_spawn_bounce_pad(far_spots[5])
		_spawn_bounce_pad(far_spots[6])

	# 5 Hidden Easter Eggs!
	if far_spots.size() >= 12:
		_spawn_egg_ufo(far_spots[7])
		_spawn_egg_red_button(far_spots[8])
		_spawn_egg_golden_duck(far_spots[9])
		_spawn_egg_dev_shrine(far_spots[10])
		_spawn_egg_golden_throne(far_spots[11])

	print("LivingCityManager: Populated city with 6 NPC vignettes, toys, billboards & 5 Easter eggs!")

# ==============================================================================
# COLORFUL LOW-POLY DUDE-THEFT-WARS STYLE SCRIPTED NPC BUILDER
# ==============================================================================
func _make_box_mesh(size: Vector3, col: Color, emit_strength: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if emit_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = emit_strength
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = 115.0
	return mi

func _make_speech_label(initial_text: String, height_y: float = 2.45, col: Color = Color(1.0, 0.96, 0.65)) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = initial_text
	lbl.position = Vector3(0.0, height_y, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 38
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.outline_modulate = Color(0.05, 0.05, 0.08)
	lbl.pixel_size = 0.009
	lbl.visibility_range_end = 65.0
	return lbl

func _create_scripted_dude(pos: Vector3, shirt_col: Color, pants_col: Color, hat_col: Color, npc_name: String, lines: Array[String], panic_line: String, behavior: String) -> StaticBody3D:
	var dude := StaticBody3D.new()
	dude.name = "ScriptedNPC_" + npc_name
	dude.global_position = pos

	var rig := Node3D.new()
	rig.name = "Rig"
	dude.add_child(rig)

	# Legs
	var leg_l := _make_box_mesh(Vector3(0.24, 0.72, 0.24), pants_col)
	leg_l.position = Vector3(-0.15, 0.36, 0.0)
	rig.add_child(leg_l)
	var leg_r := _make_box_mesh(Vector3(0.24, 0.72, 0.24), pants_col)
	leg_r.position = Vector3(0.15, 0.36, 0.0)
	rig.add_child(leg_r)

	# Torso
	var torso := _make_box_mesh(Vector3(0.58, 0.74, 0.32), shirt_col)
	torso.position = Vector3(0.0, 1.08, 0.0)
	rig.add_child(torso)

	# Arms
	var arm_l := _make_box_mesh(Vector3(0.18, 0.62, 0.18), shirt_col.lightened(0.1))
	arm_l.position = Vector3(-0.42, 1.08, 0.0)
	rig.add_child(arm_l)
	var arm_r := _make_box_mesh(Vector3(0.18, 0.62, 0.18), shirt_col.lightened(0.1))
	arm_r.position = Vector3(0.42, 1.08, 0.0)
	rig.add_child(arm_r)

	# Head + Sunglasses + Cap/Hat
	var head := _make_box_mesh(Vector3(0.42, 0.42, 0.42), Color(0.88, 0.67, 0.5))
	head.position = Vector3(0.0, 1.68, 0.0)
	rig.add_child(head)

	var shades := _make_box_mesh(Vector3(0.38, 0.1, 0.06), Color(0.05, 0.05, 0.08))
	shades.position = Vector3(0.0, 1.72, -0.22)
	rig.add_child(shades)

	var hat := _make_box_mesh(Vector3(0.46, 0.16, 0.48), hat_col, 0.25)
	hat.position = Vector3(0.0, 1.94, 0.0)
	rig.add_child(hat)

	# Speech Bubble
	var speech := _make_speech_label(lines[0] if not lines.is_empty() else npc_name)
	dude.add_child(speech)

	# Collision for punching/shooting/ramming!
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.9
	col.shape = cap
	col.position = Vector3(0.0, 0.95, 0.0)
	dude.add_child(col)

	# Reactive hit sensor (Area3D) so even brushing past with a car triggers hilarious panic!
	var hit_area := Area3D.new()
	var hcol := CollisionShape3D.new()
	var hsp := SphereShape3D.new()
	hsp.radius = 1.6
	hcol.shape = hsp
	hit_area.position = Vector3(0.0, 1.0, 0.0)
	hit_area.add_child(hcol)
	dude.add_child(hit_area)

	add_child(dude)

	var entry: Dictionary = {
		"node": dude,
		"rig": rig,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"speech": speech,
		"lines": lines,
		"panic_line": panic_line,
		"line_idx": 0,
		"behavior": behavior,
		"base_pos": pos,
		"phase": randf() * TAU,
		"knocked": false,
		"respawn_t": 0.0
	}
	anim_actors.append(entry)

	hit_area.body_entered.connect(func(body: Node3D):
		if entry["knocked"]:
			return
		if body is CharacterBody3D and body.velocity.length() > 8.5:
			_knock_scripted_dude(entry, body.global_position)
	)
	return dude

func _knock_scripted_dude(entry: Dictionary, from_pos: Vector3):
	var dude: Node3D = entry["node"] as Node3D
	if not is_instance_valid(dude):
		return
	entry["knocked"] = true
	entry["respawn_t"] = 9.0
	var speech: Label3D = entry["speech"] as Label3D
	if is_instance_valid(speech):
		speech.text = str(entry["panic_line"])
		speech.modulate = Color(1.0, 0.35, 0.25)

	var away: Vector3 = dude.global_position - from_pos
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)
	var rig: Node3D = entry["rig"] as Node3D
	if is_instance_valid(rig):
		var tw := dude.create_tween().set_parallel(true)
		tw.tween_property(rig, "position", away * 3.5 + Vector3(0.0, 1.8, 0.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rig, "rotation_degrees", Vector3(90.0, randf_range(-180.0, 180.0), 0.0), 0.35)

	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun) and fun.has_method("register_event"):
		fun.register_event("kill", 150, "😂 " + str(entry["panic_line"]))

# ==============================================================================
# 6 PRE-SCRIPTED LIVING CITY VIGNETTES
# ==============================================================================
func _spawn_chai_stall(pos: Vector3):
	var stall := Node3D.new()
	stall.name = "SharmaJiChaiStall"
	stall.global_position = pos
	add_child(stall)

	# Bright orange counter + poles + striped awning
	var counter := _make_box_mesh(Vector3(3.2, 1.1, 1.2), Color(0.95, 0.45, 0.1))
	counter.position = Vector3(0.0, 0.55, 0.0)
	stall.add_child(counter)

	for px in [-1.45, 1.45]:
		var pole := _make_box_mesh(Vector3(0.14, 2.7, 0.14), Color(0.95, 0.85, 0.2))
		pole.position = Vector3(px, 1.35, -0.45)
		stall.add_child(pole)

	var roof := _make_box_mesh(Vector3(3.6, 0.22, 2.1), Color(1.0, 0.22, 0.15), 0.2)
	roof.position = Vector3(0.0, 2.75, 0.0)
	roof.rotation_degrees = Vector3(8.0, 0.0, 0.0)
	stall.add_child(roof)

	var kettle := _make_box_mesh(Vector3(0.35, 0.35, 0.35), Color(0.85, 0.88, 0.92))
	kettle.position = Vector3(0.6, 1.28, 0.0)
	stall.add_child(kettle)

	var sign_lbl := _make_speech_label("☕ SHARMA JI CHAI & SAMOSA • ₹10", 3.35, Color(1.0, 0.88, 0.2))
	stall.add_child(sign_lbl)

	var lines: Array[String] = [
		"GARAM CHAI! ₹10 ONLY! ☕",
		"EK PLATE SAMOSA BRO?",
		"DON'T CRASH INTO MY STALL!",
		"DIAL 9999 FOR A CAR!"
	]
	_create_scripted_dude(pos + Vector3(0.0, 0.0, 1.15), Color(1.0, 0.55, 0.1), Color(0.2, 0.25, 0.4), Color(1.0, 0.9, 0.15), "SharmaJi", lines, "MERI CHAI GIR GAYI!! 😭", "wave")

func _spawn_dj_party(pos: Vector3):
	var party := Node3D.new()
	party.name = "GullyDJParty"
	party.global_position = pos
	add_child(party)

	# Glowing Neon Boombox + Colorful Dance Floor Disc
	var floor_disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.2
	cyl.bottom_radius = 3.2
	cyl.height = 0.08
	cyl.radial_segments = 16
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.75, 0.15, 1.0, 0.75)
	fmat.emission_enabled = true
	fmat.emission = Color(0.8, 0.2, 1.0)
	fmat.emission_energy_multiplier = 2.0
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = fmat
	floor_disc.mesh = cyl
	floor_disc.position = Vector3(0.0, 0.05, 0.0)
	floor_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	party.add_child(floor_disc)

	var boombox := _make_box_mesh(Vector3(1.5, 0.85, 0.65), Color(0.12, 0.12, 0.16), 0.0)
	boombox.position = Vector3(0.0, 0.45, 0.0)
	party.add_child(boombox)
	var spk_l := _make_box_mesh(Vector3(0.45, 0.45, 0.1), Color(0.1, 0.95, 1.0), 3.0)
	spk_l.position = Vector3(-0.42, 0.45, -0.34)
	party.add_child(spk_l)
	var spk_r := _make_box_mesh(Vector3(0.45, 0.45, 0.1), Color(1.0, 0.2, 0.75), 3.0)
	spk_r.position = Vector3(0.42, 0.45, -0.34)
	party.add_child(spk_r)

	var dj_sign := _make_speech_label("🔊 GULLY DJ PARTY ♪ ♫", 2.0, Color(0.35, 1.0, 1.0))
	party.add_child(dj_sign)

	var d1_lines: Array[String] = ["DJ WALE BABU! 🔊", "VIBE CHECK PASSED!", "DANCE WITH US BRO!"]
	var d2_lines: Array[String] = ["MY KNEES HURT! 😂", "BEST PARTY IN CITY!", "♪ ♫ BANGER TRACK ♪ ♫"]
	var d3_lines: Array[String] = ["WATCH MY MOVES! 🕺", "WHO INVITED THE COPS?", "DIAL 3690 FOR CAR NEON!"]
	_create_scripted_dude(pos + Vector3(-1.9, 0.0, 0.7), Color(0.15, 0.85, 1.0), Color(0.15, 0.15, 0.2), Color(1.0, 0.2, 0.6), "RajuDJ", d1_lines, "NOT THE BOOMBOX!! 🔊", "dance")
	_create_scripted_dude(pos + Vector3(1.9, 0.0, 0.7), Color(1.0, 0.2, 0.65), Color(0.1, 0.2, 0.35), Color(0.2, 1.0, 0.5), "Bunty", d2_lines, "PARTY RUINED!! 😭", "dance")
	_create_scripted_dude(pos + Vector3(0.0, 0.0, 2.0), Color(0.95, 0.85, 0.1), Color(0.25, 0.15, 0.35), Color(0.1, 0.9, 1.0), "Pinky", d3_lines, "AEYO CHILL BRO!!", "dance")

func _spawn_road_rage_uncle(pos: Vector3):
	var zone := Node3D.new()
	zone.name = "RoadRageZone"
	zone.global_position = pos
	add_child(zone)

	# Bright orange traffic cones
	for off in [Vector3(-1.4, 0, -1.2), Vector3(1.4, 0, -1.2), Vector3(0.0, 0, -2.0)]:
		var cone := _make_box_mesh(Vector3(0.4, 0.75, 0.4), Color(1.0, 0.4, 0.05), 0.35)
		cone.position = off + Vector3(0.0, 0.38, 0.0)
		zone.add_child(cone)

	var lines: Array[String] = [
		"WHO GAVE YOU A LICENSE?! 😤",
		"MY ENGINE IS COOKED! 💨",
		"TRAFFIC IN THIS CITY MAN!",
		"MOVE IT BRO!!"
	]
	_create_scripted_dude(pos, Color(0.85, 0.18, 0.18), Color(0.3, 0.3, 0.32), Color(0.95, 0.95, 0.95), "AngryUncle", lines, "CALL 100 RIGHT NOW!! 🚓", "pace")

func _spawn_bench_philosopher(pos: Vector3):
	var spot := Node3D.new()
	spot.name = "BenchPhilosopher"
	spot.global_position = pos
	add_child(spot)

	var bench := _make_box_mesh(Vector3(2.2, 0.5, 0.8), Color(0.55, 0.32, 0.14))
	bench.position = Vector3(0.0, 0.25, -0.7)
	spot.add_child(bench)
	var back := _make_box_mesh(Vector3(2.2, 0.6, 0.14), Color(0.45, 0.25, 0.1))
	back.position = Vector3(0.0, 0.75, -1.05)
	spot.add_child(back)

	var lines: Array[String] = [
		"ARE WE IN A SANDBOX? 🤔",
		"DON'T PRESS THE RED BUTTON...",
		"I SAW A UFO UP THERE! 🛸",
		"TRY DIALING 1234 FOR SUNSET!",
		"THERES A GOLDEN TOILET SOMEWHERE 🚽"
	]
	_create_scripted_dude(pos, Color(0.45, 0.25, 0.9), Color(0.18, 0.18, 0.25), Color(0.95, 0.75, 0.15), "Richie", lines, "BRO I WAS JUST THINKING!!", "wave")

func _spawn_gym_jogger(pos: Vector3):
	var lines: Array[String] = [
		"NO PAIN NO GAIN! 💪",
		"CARDIO TIME!! 🏃",
		"DON'T RUN ME OVER!",
		"PROTEIN SHAKE TIME!"
	]
	_create_scripted_dude(pos, Color(0.15, 0.9, 0.38), Color(0.1, 0.1, 0.14), Color(1.0, 0.85, 0.1), "VikramJogger", lines, "MY GAINS!! 😭💪", "jog")

func _spawn_stunt_hype_zone(pos: Vector3):
	_spawn_bounce_pad(pos + Vector3(3.2, 0.0, 0.0))
	var lines: Array[String] = [
		"DO A BACKFLIP!! 🤸",
		"HIT THAT GREEN BOUNCE PAD!",
		"SEND IT BRO!! 🚀",
		"TAP ☄️ SLAM MID-AIR!"
	]
	_create_scripted_dude(pos, Color(1.0, 0.78, 0.05), Color(0.15, 0.35, 0.85), Color(1.0, 0.2, 0.2), "StuntHype", lines, "WORTH IT!! 🚀", "dance")

# ==============================================================================
# INTERACTIVE MAP BITS & BOBS: BOUNCE PADS, BOWLING ALLEY, BEACH BALLS, BILLBOARDS
# ==============================================================================
func _spawn_bounce_pad(pos: Vector3):
	var area := Area3D.new()
	area.name = "MegaBouncePad"
	area.global_position = pos

	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.9
	cyl.height = 0.35
	cyl.radial_segments = 16
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.15, 1.0, 0.35)
	pmat.emission_enabled = true
	pmat.emission = Color(0.1, 0.95, 0.3)
	pmat.emission_energy_multiplier = 2.5
	cyl.material = pmat
	pad.mesh = cyl
	pad.position = Vector3(0.0, 0.18, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(pad)

	var lbl := _make_speech_label("⬆️ BOING PAD!", 1.5, Color(0.3, 1.0, 0.45))
	area.add_child(lbl)

	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 2.7
	cshape.height = 1.4
	col.shape = cshape
	col.position = Vector3(0.0, 0.7, 0.0)
	area.add_child(col)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		if body is CharacterBody3D:
			(body as CharacterBody3D).velocity.y = 24.0
			var fun: Node = _get_fun_manager()
			if is_instance_valid(fun):
				if fun.has_method("grant_fall_safety"):
					fun.grant_fall_safety(4.5)
				if fun.has_method("register_event"):
					fun.register_event("stunt", 150, "🟢 MEGA BOING!!")
				if fun.has_method("trigger_shake"):
					fun.trigger_shake(0.15, 0.14)
		elif body is RigidBody3D:
			var rb: RigidBody3D = body as RigidBody3D
			rb.apply_central_impulse(Vector3(0.0, 22.0, 0.0) * maxf(rb.mass, 1.0))
	)

func _spawn_bowling_alley(pos: Vector3):
	bowling_pins.clear()
	bowling_strike_awarded = false
	var spacing: float = 1.05
	for row in range(4):
		for col_i in range(row + 1):
			var offset_x: float = (float(col_i) - float(row) * 0.5) * spacing
			var offset_z: float = float(row) * spacing
			var pin := RigidBody3D.new()
			pin.mass = 1.2
			var pm := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.16
			cyl.bottom_radius = 0.26
			cyl.height = 1.5
			cyl.radial_segments = 8
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.98, 0.98, 1.0)
			cyl.material = mat
			pm.mesh = cyl
			pm.position = Vector3(0.0, 0.75, 0.0)
			pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pin.add_child(pm)

			var stripe := _make_box_mesh(Vector3(0.42, 0.22, 0.42), Color(0.95, 0.12, 0.12), 0.4)
			stripe.position = Vector3(0.0, 1.05, 0.0)
			pin.add_child(stripe)

			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = 0.26
			shape.height = 1.5
			cs.shape = shape
			cs.position = Vector3(0.0, 0.75, 0.0)
			pin.add_child(cs)
			add_child(pin)
			pin.global_position = pos + Vector3(offset_x, 0.15, offset_z)
			bowling_pins.append(pin)

	var lbl := _make_speech_label("🎳 CAR BOWLING! SMASH EM!", 2.5, Color(1.0, 0.92, 0.3))
	var holder := Node3D.new()
	holder.global_position = pos
	holder.add_child(lbl)
	add_child(holder)

func _spawn_beach_ball(pos: Vector3):
	var ball := RigidBody3D.new()
	ball.name = "GiantBeachBall"
	ball.mass = 0.8
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.82
	phys.friction = 0.25
	ball.physics_material_override = phys

	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.15
	sp.height = 2.3
	sp.radial_segments = 14
	sp.rings = 8
	var colors: Array[Color] = [Color(1.0, 0.2, 0.45), Color(0.1, 0.85, 1.0), Color(1.0, 0.82, 0.1)]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colors[randi() % colors.size()]
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 0.35
	sp.material = mat
	mi.mesh = sp
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(mi)

	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.15
	cs.shape = shape
	ball.add_child(cs)
	add_child(ball)
	ball.global_position = pos

func _spawn_billboard(pos: Vector3, text_str: String, idx: int):
	var bb := Node3D.new()
	bb.name = "CityBillboard_" + str(idx)
	bb.global_position = pos
	bb.rotation.y = float(idx) * 1.1
	add_child(bb)

	var post := _make_box_mesh(Vector3(0.45, 5.2, 0.45), Color(0.22, 0.24, 0.3))
	post.position = Vector3(0.0, 2.6, 0.0)
	bb.add_child(post)

	var palette: Array[Color] = [Color(1.0, 0.35, 0.1), Color(0.1, 0.7, 1.0), Color(0.95, 0.18, 0.6), Color(0.5, 0.2, 1.0), Color(0.1, 0.85, 0.45)]
	var frame_col: Color = palette[idx % palette.size()]
	var board := _make_box_mesh(Vector3(6.2, 2.8, 0.3), frame_col, 0.45)
	board.position = Vector3(0.0, 5.2, 0.0)
	bb.add_child(board)

	var lbl := _make_speech_label(text_str, 5.2, Color(1.0, 1.0, 1.0))
	lbl.font_size = 44
	lbl.visibility_range_end = 95.0
	bb.add_child(lbl)

# ==============================================================================
# 5 HIDDEN EASTER EGGS (DUDE THEFT WARS × IBD3D ENERGY!)
# ==============================================================================
func _discover_egg(egg_id: String, title: String):
	if found_eggs.has(egg_id):
		return
	found_eggs[egg_id] = true
	var count: int = found_eggs.size()
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun):
		if fun.has_method("register_event"):
			fun.register_event("stunt", 500, "🥚 %s (%d/%d)" % [title, count, TOTAL_EGGS])
		if fun.has_method("trigger_shake"):
			fun.trigger_shake(0.25, 0.2)
		if count >= TOTAL_EGGS and fun.has_method("activate_overdrive"):
			fun.activate_overdrive()
			if fun.has_method("show_popup"):
				fun.show_popup("👑 ALL 5 EASTER EGGS FOUND! CITY LEGEND!", Color(1.0, 0.85, 0.1))

func _spawn_egg_ufo(pos: Vector3):
	ufo_node = Node3D.new()
	ufo_node.name = "EasterEgg_UFO"
	ufo_node.global_position = pos + Vector3(0.0, 22.0, 0.0)
	add_child(ufo_node)

	var saucer := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.2
	cyl.bottom_radius = 5.5
	cyl.height = 1.2
	cyl.radial_segments = 16
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.65, 0.7, 0.78)
	smat.metallic = 0.7
	smat.roughness = 0.2
	cyl.material = smat
	saucer.mesh = cyl
	saucer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ufo_node.add_child(saucer)

	var dome := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 2.4
	sp.height = 2.6
	sp.radial_segments = 12
	sp.rings = 6
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.2, 1.0, 0.45)
	dmat.emission_enabled = true
	dmat.emission = Color(0.15, 1.0, 0.4)
	dmat.emission_energy_multiplier = 3.5
	sp.material = dmat
	dome.mesh = sp
	dome.position = Vector3(0.0, 0.9, 0.0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ufo_node.add_child(dome)

	# Translucent green tractor beam down to the street!
	var beam := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 1.8
	bcyl.bottom_radius = 4.2
	bcyl.height = 22.0
	bcyl.radial_segments = 12
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.15, 1.0, 0.45, 0.24)
	bmat.emission_enabled = true
	bmat.emission = Color(0.1, 1.0, 0.4)
	bmat.emission_energy_multiplier = 2.5
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bcyl.material = bmat
	beam.mesh = bcyl
	beam.position = Vector3(0.0, -11.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ufo_node.add_child(beam)

	ufo_beam_area = Area3D.new()
	var bcol := CollisionShape3D.new()
	var bshape := CylinderShape3D.new()
	bshape.radius = 4.0
	bshape.height = 22.0
	bcol.shape = bshape
	ufo_beam_area.position = Vector3(0.0, -11.0, 0.0)
	ufo_beam_area.add_child(bcol)
	ufo_node.add_child(ufo_beam_area)

	ufo_beam_area.body_entered.connect(func(body: Node3D):
		if body is CharacterBody3D:
			if not ufo_riders.has(body):
				ufo_riders.append(body)
			_discover_egg("ufo", "🛸 UFO TRACTOR BEAM!")
			var fun: Node = _get_fun_manager()
			if is_instance_valid(fun) and fun.has_method("grant_fall_safety"):
				fun.grant_fall_safety(6.0)
	)
	ufo_beam_area.body_exited.connect(func(body: Node3D):
		ufo_riders.erase(body)
	)

func _spawn_egg_red_button(pos: Vector3):
	var area := Area3D.new()
	area.name = "EasterEgg_RedButton"
	area.global_position = pos

	var ped := _make_box_mesh(Vector3(1.1, 1.1, 1.1), Color(0.2, 0.22, 0.28))
	ped.position = Vector3(0.0, 0.55, 0.0)
	area.add_child(ped)
	var btn_m := _make_box_mesh(Vector3(0.75, 0.32, 0.75), Color(1.0, 0.08, 0.08), 3.0)
	btn_m.position = Vector3(0.0, 1.25, 0.0)
	area.add_child(btn_m)
	area.add_child(_make_speech_label("⚠️ DO NOT PRESS", 2.2, Color(1.0, 0.25, 0.2)))

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.0
	col.shape = sp
	area.add_child(col)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		var p: CharacterBody3D = _find_local_player()
		var cur_c = p.get("current_car") if is_instance_valid(p) else null
		if body == p or (is_instance_valid(cur_c) and body == cur_c):
			_discover_egg("red_button", "🔴 I SAID DO NOT PRESS IT!!")
			for _i in range(3):
				_spawn_beach_ball(pos + Vector3(randf_range(-2.0, 2.0), 4.0, randf_range(-2.0, 2.0)))
			var fun: Node = _get_fun_manager()
			if is_instance_valid(fun) and fun.has_method("show_popup"):
				fun.show_popup("😂 I LITERALLY SAID DO NOT PRESS IT!!", Color(1.0, 0.3, 0.2))
	)

func _spawn_egg_golden_duck(pos: Vector3):
	var area := Area3D.new()
	area.name = "EasterEgg_GoldenDuck"
	area.global_position = pos

	var body_m := _make_box_mesh(Vector3(1.4, 0.9, 1.8), Color(1.0, 0.85, 0.05), 1.4)
	body_m.position = Vector3(0.0, 0.6, 0.0)
	area.add_child(body_m)
	var head_m := _make_box_mesh(Vector3(0.85, 0.85, 0.85), Color(1.0, 0.88, 0.1), 1.4)
	head_m.position = Vector3(0.0, 1.35, -0.65)
	area.add_child(head_m)
	var beak := _make_box_mesh(Vector3(0.55, 0.25, 0.55), Color(1.0, 0.42, 0.05), 1.0)
	beak.position = Vector3(0.0, 1.28, -1.2)
	area.add_child(beak)
	area.add_child(_make_speech_label("🦆 QUACK.", 2.4, Color(1.0, 0.92, 0.2)))

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.4
	col.shape = sp
	area.add_child(col)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		var p: CharacterBody3D = _find_local_player()
		var cur_c = p.get("current_car") if is_instance_valid(p) else null
		if body == p or (is_instance_valid(cur_c) and body == cur_c):
			_discover_egg("duck", "🦆 GOLDEN DUCK OF CHAOS!")
	)

func _spawn_egg_dev_shrine(pos: Vector3):
	var area := Area3D.new()
	area.name = "EasterEgg_DevShrine"
	area.global_position = pos

	var base := _make_box_mesh(Vector3(2.4, 0.4, 2.4), Color(0.1, 0.1, 0.16))
	base.position = Vector3(0.0, 0.2, 0.0)
	area.add_child(base)
	var pillar := _make_box_mesh(Vector3(1.0, 2.8, 1.0), Color(0.55, 0.2, 1.0), 2.5)
	pillar.position = Vector3(0.0, 1.8, 0.0)
	area.add_child(pillar)
	var orb := _make_box_mesh(Vector3(0.85, 0.85, 0.85), Color(0.15, 0.75, 1.0), 4.0)
	orb.position = Vector3(0.0, 3.8, 0.0)
	orb.rotation_degrees = Vector3(45.0, 45.0, 0.0)
	area.add_child(orb)
	area.add_child(_make_speech_label("💜 NAANG360 SECRET SHRINE", 4.8, Color(0.75, 0.55, 1.0)))

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.6
	col.shape = sp
	area.add_child(col)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		var p: CharacterBody3D = _find_local_player()
		var cur_c = p.get("current_car") if is_instance_valid(p) else null
		if body == p or (is_instance_valid(cur_c) and body == cur_c):
			_discover_egg("dev_shrine", "💜 NAANG360 DEV SHRINE!")
	)

func _spawn_egg_golden_throne(pos: Vector3):
	var area := Area3D.new()
	area.name = "EasterEgg_GoldenToilet"
	area.global_position = pos

	var bowl := _make_box_mesh(Vector3(0.95, 0.75, 1.05), Color(1.0, 0.84, 0.15), 1.6)
	bowl.position = Vector3(0.0, 0.38, 0.0)
	area.add_child(bowl)
	var tank := _make_box_mesh(Vector3(0.95, 1.25, 0.38), Color(1.0, 0.88, 0.25), 1.6)
	tank.position = Vector3(0.0, 0.95, 0.45)
	area.add_child(tank)
	area.add_child(_make_speech_label("🚽 THE ROYAL THRONE", 2.2, Color(1.0, 0.9, 0.3)))

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.2
	col.shape = sp
	area.add_child(col)
	add_child(area)

	area.body_entered.connect(func(body: Node3D):
		var p: CharacterBody3D = _find_local_player()
		var cur_c = p.get("current_car") if is_instance_valid(p) else null
		if body == p or (is_instance_valid(cur_c) and body == cur_c):
			_discover_egg("throne", "🚽 ROYAL THRONE FOUND!")
	)

# ==============================================================================
# PUBLIC PHONE TOY HELPERS (2468 Bowling/Ball, 3690 Car RGB Neon)
# ==============================================================================
func spawn_bowling_and_ball_ahead():
	var p: CharacterBody3D = _find_local_player()
	if not is_instance_valid(p):
		return
	var ref_node: Node3D = p
	var cur_c = p.get("current_car")
	if is_instance_valid(cur_c) and cur_c is Node3D:
		ref_node = cur_c as Node3D
	var cam: Camera3D = get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_transform.basis.z if is_instance_valid(cam) else -ref_node.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	var pos: Vector3 = ref_node.global_position + fwd * 11.0
	pos.y = _ground_y(pos, ref_node.global_position.y)
	_spawn_bowling_alley(pos)
	_spawn_beach_ball(pos + Vector3(2.8, 1.5, 0.0))
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("🎳 BOWLING PINS & BEACH BALL DEPLOYED!", Color(1.0, 0.88, 0.2))

func toggle_car_neon() -> bool:
	neon_enabled = not neon_enabled
	if not neon_enabled and is_instance_valid(active_neon_mesh):
		active_neon_mesh.queue_free()
		active_neon_mesh = null
		active_neon_mat = null
		active_neon_car = null
	var fun: Node = _get_fun_manager()
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("🌈 CAR RGB NEON ON!" if neon_enabled else "🌈 CAR RGB NEON OFF", Color(0.3, 1.0, 0.95))
	return neon_enabled

# ==============================================================================
# PER-FRAME LIGHTWEIGHT ANIMATIONS (NPCs, UFO Tractor Beam, Bowling Strike, RGB Neon)
# ==============================================================================
func _process(delta: float):
	var t: float = float(Time.get_ticks_msec()) * 0.001

	# 1. Animate scripted NPC vignettes & rotate speech bubbles
	speech_timer += delta
	var rotate_lines: bool = speech_timer >= 4.2
	if rotate_lines:
		speech_timer = 0.0

	for entry in anim_actors:
		var dude: Node3D = entry["node"] as Node3D
		var rig: Node3D = entry["rig"] as Node3D
		if not is_instance_valid(dude) or not is_instance_valid(rig):
			continue
		if entry["knocked"]:
			entry["respawn_t"] = float(entry["respawn_t"]) - delta
			if float(entry["respawn_t"]) <= 0.0:
				entry["knocked"] = false
				rig.position = Vector3.ZERO
				rig.rotation_degrees = Vector3.ZERO
				var sp: Label3D = entry["speech"] as Label3D
				if is_instance_valid(sp):
					sp.modulate = Color(1.0, 0.96, 0.65)
			continue

		var ph: float = float(entry["phase"])
		var beh: String = str(entry["behavior"])
		var arm_l: Node3D = entry["arm_l"] as Node3D
		var arm_r: Node3D = entry["arm_r"] as Node3D

		if beh == "dance":
			rig.position.y = absf(sin(t * 6.5 + ph)) * 0.35
			rig.rotation.y = sin(t * 2.5 + ph) * 0.8
			if is_instance_valid(arm_l): arm_l.rotation_degrees.z = -125.0 + sin(t * 9.0 + ph) * 35.0
			if is_instance_valid(arm_r): arm_r.rotation_degrees.z = 125.0 - sin(t * 9.0 + ph) * 35.0
		elif beh == "wave":
			rig.position.y = absf(sin(t * 2.4 + ph)) * 0.08
			if is_instance_valid(arm_r): arm_r.rotation_degrees.z = 140.0 + sin(t * 7.0 + ph) * 28.0
		elif beh == "pace":
			var base_p: Vector3 = entry["base_pos"] as Vector3
			dude.global_position.x = base_p.x + sin(t * 1.8 + ph) * 2.0
			rig.rotation.y = (PI * 0.5) if cos(t * 1.8 + ph) > 0.0 else (-PI * 0.5)
			if is_instance_valid(arm_l): arm_l.rotation_degrees.x = sin(t * 8.0) * 45.0
			if is_instance_valid(arm_r): arm_r.rotation_degrees.x = -sin(t * 8.0) * 45.0
		elif beh == "jog":
			var base_p2: Vector3 = entry["base_pos"] as Vector3
			var ang: float = t * 0.9 + ph
			dude.global_position.x = base_p2.x + cos(ang) * 4.5
			dude.global_position.z = base_p2.z + sin(ang) * 4.5
			rig.rotation.y = -ang
			rig.position.y = absf(sin(t * 10.0)) * 0.18
			if is_instance_valid(arm_l): arm_l.rotation_degrees.x = sin(t * 10.0) * 50.0
			if is_instance_valid(arm_r): arm_r.rotation_degrees.x = -sin(t * 10.0) * 50.0

		if rotate_lines:
			var lines: Array = entry["lines"] as Array
			if not lines.is_empty():
				var idx: int = (int(entry["line_idx"]) + 1) % lines.size()
				entry["line_idx"] = idx
				var sp2: Label3D = entry["speech"] as Label3D
				if is_instance_valid(sp2):
					sp2.text = str(lines[idx])

	# 2. Spin UFO & lift anyone inside tractor beam!
	if is_instance_valid(ufo_node):
		ufo_node.rotate_y(delta * 0.9)
		for i in range(ufo_riders.size() - 1, -1, -1):
			var rider: Node3D = ufo_riders[i]
			if not is_instance_valid(rider):
				ufo_riders.remove_at(i)
				continue
			if rider is CharacterBody3D:
				(rider as CharacterBody3D).velocity.y = 11.5

	# 3. Check Car Bowling Strike!
	if not bowling_strike_awarded and not bowling_pins.is_empty():
		bowling_check_timer += delta
		if bowling_check_timer >= 0.4:
			bowling_check_timer = 0.0
			var knocked: int = 0
			for pin in bowling_pins:
				if is_instance_valid(pin) and pin.global_transform.basis.y.y < 0.72:
					knocked += 1
			if knocked >= 6:
				bowling_strike_awarded = true
				var fun: Node = _get_fun_manager()
				if is_instance_valid(fun) and fun.has_method("register_event"):
					fun.register_event("stunt", 500, "🎳 BOWLING STRIKE! (%d/10)" % knocked)

	# 4. RGB Neon Underglow on current player car
	if neon_enabled:
		var p: CharacterBody3D = _find_local_player()
		var cur_c = p.get("current_car") if is_instance_valid(p) else null
		if is_instance_valid(cur_c) and cur_c is Node3D:
			var car_node: Node3D = cur_c as Node3D
			if car_node != active_neon_car:
				if is_instance_valid(active_neon_mesh):
					active_neon_mesh.queue_free()
				active_neon_car = car_node
				active_neon_mesh = MeshInstance3D.new()
				var qm := BoxMesh.new()
				qm.size = Vector3(2.4, 0.08, 4.6)
				active_neon_mat = StandardMaterial3D.new()
				active_neon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				active_neon_mat.emission_enabled = true
				active_neon_mat.emission_energy_multiplier = 4.0
				active_neon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				qm.material = active_neon_mat
				active_neon_mesh.mesh = qm
				active_neon_mesh.position = Vector3(0.0, 0.14, 0.0)
				active_neon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				car_node.add_child(active_neon_mesh)
			if is_instance_valid(active_neon_mat):
				neon_hue = fmod(neon_hue + delta * 0.45, 1.0)
				var nc: Color = Color.from_hsv(neon_hue, 0.95, 1.0, 0.65)
				active_neon_mat.albedo_color = nc
				active_neon_mat.emission = Color.from_hsv(neon_hue, 0.95, 1.0)
