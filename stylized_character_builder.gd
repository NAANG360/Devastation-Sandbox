class_name StylizedCharacterBuilder
extends RefCounted

# Builds Dude Theft Wars-inspired blocky low-poly characters with articulated limbs,
# crisp flat-shaded colors, hats/sunglasses/desi accessories, and procedural animation helpers.

const SKIN_TONES := [
	Color(0.95, 0.78, 0.62),
	Color(0.86, 0.66, 0.48),
	Color(0.74, 0.52, 0.36),
	Color(0.58, 0.39, 0.25),
	Color(0.91, 0.72, 0.56)
]

const ARCHETYPES := [
	{
		"name": "DesiDude",
		"shirt": Color(0.95, 0.36, 0.14),
		"pants": Color(0.16, 0.24, 0.42),
		"shoes": Color(0.95, 0.95, 0.95),
		"hair": Color(0.08, 0.08, 0.1),
		"hat": "cap",
		"hat_col": Color(0.1, 0.48, 0.92),
		"shades": true,
		"mustache": false
	},
	{
		"name": "Chaiwala",
		"shirt": Color(0.96, 0.88, 0.65),
		"pants": Color(0.88, 0.85, 0.78),
		"shoes": Color(0.32, 0.22, 0.14),
		"hair": Color(0.12, 0.1, 0.1),
		"hat": "gamcha",
		"hat_col": Color(0.9, 0.15, 0.15),
		"shades": false,
		"mustache": true
	},
	{
		"name": "Tourist",
		"shirt": Color(0.14, 0.78, 0.82),
		"pants": Color(0.86, 0.74, 0.48),
		"shoes": Color(0.92, 0.32, 0.25),
		"hair": Color(0.45, 0.3, 0.14),
		"hat": "bucket",
		"hat_col": Color(0.96, 0.82, 0.18),
		"shades": true,
		"mustache": false
	},
	{
		"name": "Skater",
		"shirt": Color(0.56, 0.22, 0.92),
		"pants": Color(0.14, 0.14, 0.17),
		"shoes": Color(0.98, 0.2, 0.48),
		"hair": Color(0.12, 0.12, 0.16),
		"hat": "beanie",
		"hat_col": Color(0.98, 0.42, 0.12),
		"shades": false,
		"mustache": false
	},
	{
		"name": "Businessman",
		"shirt": Color(0.14, 0.18, 0.26),
		"pants": Color(0.12, 0.14, 0.2),
		"shoes": Color(0.08, 0.08, 0.09),
		"hair": Color(0.2, 0.16, 0.14),
		"hat": "none",
		"hat_col": Color.BLACK,
		"shades": true,
		"mustache": true
	},
	{
		"name": "Mechanic",
		"shirt": Color(0.18, 0.46, 0.76),
		"pants": Color(0.14, 0.32, 0.56),
		"shoes": Color(0.24, 0.18, 0.12),
		"hair": Color(0.1, 0.1, 0.1),
		"hat": "cap",
		"hat_col": Color(0.86, 0.16, 0.16),
		"shades": false,
		"mustache": true
	},
	{
		"name": "KurtaUncle",
		"shirt": Color(0.98, 0.72, 0.14),
		"pants": Color(0.96, 0.94, 0.88),
		"shoes": Color(0.38, 0.22, 0.12),
		"hair": Color(0.75, 0.75, 0.78),
		"hat": "none",
		"hat_col": Color.WHITE,
		"shades": false,
		"mustache": true
	},
	{
		"name": "VIP",
		"shirt": Color(0.94, 0.94, 0.96),
		"pants": Color(0.12, 0.12, 0.15),
		"shoes": Color(0.95, 0.76, 0.16),
		"hair": Color(0.08, 0.08, 0.1),
		"hat": "fedora",
		"hat_col": Color(0.12, 0.12, 0.15),
		"shades": true,
		"mustache": false
	}
]

static var _mat_cache: Dictionary = {}
static var _box_cache: Dictionary = {}

static func _make_mat(col: Color, rough: float = 0.78, emit: float = 0.0) -> StandardMaterial3D:
	var key := str(col.to_rgba32()) + "_" + str(int(rough * 100.0)) + "_" + str(int(emit * 10.0))
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	_mat_cache[key] = m
	return m

static func _legacy_make_mat_unused(col: Color, rough: float = 0.78, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m

static func _add_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, col: Color, rough: float = 0.78, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bkey := str(int(size.x * 100.0)) + "_" + str(int(size.y * 100.0)) + "_" + str(int(size.z * 100.0))
	var bm: BoxMesh = _box_cache.get(bkey, null) as BoxMesh
	if bm == null:
		bm = BoxMesh.new()
		bm.size = size
		_box_cache[bkey] = bm
	mi.mesh = bm
	mi.material_override = _make_mat(col, rough, emit)
	mi.position = pos
	parent.add_child(mi)
	return mi

static func build_npc_rig(seed_idx: int = -1) -> Node3D:
	var idx: int = seed_idx if seed_idx >= 0 else randi()
	var arch: Dictionary = ARCHETYPES[idx % ARCHETYPES.size()]
	var skin: Color = SKIN_TONES[(idx / 2) % SKIN_TONES.size()]
	return _build_rig_from_config(arch, skin, false)

static func build_player_rig(accent_col: Color = Color(0.38, 0.18, 0.88)) -> Node3D:
	var cfg := {
		"name": "BlockyPlayer",
		"shirt": accent_col,
		"pants": Color(0.13, 0.15, 0.22),
		"shoes": Color(0.95, 0.96, 1.0),
		"hair": Color(0.08, 0.08, 0.12),
		"hat": "cap",
		"hat_col": Color(0.12, 0.12, 0.16),
		"shades": true,
		"mustache": false
	}
	return _build_rig_from_config(cfg, Color(0.88, 0.68, 0.50), true)

static func _build_rig_from_config(cfg: Dictionary, skin: Color, is_player: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "StylizedCharacterRig"
	root.set_meta("stylized_rig", true)
	root.set_meta("archetype", str(cfg.get("name", "Dude")))

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var shirt_col: Color = cfg.get("shirt", Color(0.2, 0.5, 0.9))
	var pants_col: Color = cfg.get("pants", Color(0.16, 0.18, 0.26))
	var shoe_col: Color = cfg.get("shoes", Color(0.92, 0.92, 0.95))
	var hair_col: Color = cfg.get("hair", Color(0.09, 0.09, 0.11))

	# Torso & Jacket/Hoodie detail
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 1.05, 0.0)
	body_pivot.add_child(torso)

	_add_box(torso, "Chest", Vector3(0.56, 0.66, 0.30), Vector3.ZERO, shirt_col)
	_add_box(torso, "Belt", Vector3(0.58, 0.09, 0.32), Vector3(0.0, -0.31, 0.0), Color(0.12, 0.12, 0.14), 0.5)
	if is_player:
		# Hoodie pocket + white trim stripe + small backpack
		_add_box(torso, "HoodieTrim", Vector3(0.16, 0.62, 0.315), Vector3(0.0, 0.0, 0.0), Color(0.95, 0.96, 1.0), 0.6)
		_add_box(torso, "Backpack", Vector3(0.42, 0.48, 0.18), Vector3(0.0, 0.04, 0.22), Color(0.14, 0.16, 0.24), 0.7)
		_add_box(torso, "BackpackGlow", Vector3(0.28, 0.06, 0.04), Vector3(0.0, 0.14, 0.31), Color(0.55, 0.32, 1.0), 0.3, 1.8)

	# Head pivot
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.42, 0.0)
	torso.add_child(head)

	_add_box(head, "Neck", Vector3(0.18, 0.12, 0.18), Vector3(0.0, -0.02, 0.0), skin)
	_add_box(head, "Skull", Vector3(0.44, 0.44, 0.42), Vector3(0.0, 0.22, 0.0), skin)
	# Eyes (facing -Z)
	_add_box(head, "EyeL", Vector3(0.08, 0.08, 0.04), Vector3(-0.10, 0.25, -0.21), Color(0.05, 0.05, 0.06), 0.2)
	_add_box(head, "EyeR", Vector3(0.08, 0.08, 0.04), Vector3(0.10, 0.25, -0.21), Color(0.05, 0.05, 0.06), 0.2)
	_add_box(head, "Nose", Vector3(0.07, 0.09, 0.08), Vector3(0.0, 0.18, -0.23), skin.darkened(0.08))
	_add_box(head, "Mouth", Vector3(0.16, 0.04, 0.03), Vector3(0.0, 0.09, -0.21), Color(0.45, 0.18, 0.16))

	if bool(cfg.get("mustache", false)):
		_add_box(head, "Mustache", Vector3(0.24, 0.06, 0.06), Vector3(0.0, 0.13, -0.225), hair_col)

	if bool(cfg.get("shades", false)):
		_add_box(head, "ShadesL", Vector3(0.15, 0.10, 0.06), Vector3(-0.11, 0.25, -0.225), Color(0.04, 0.05, 0.08), 0.15)
		_add_box(head, "ShadesR", Vector3(0.15, 0.10, 0.06), Vector3(0.11, 0.25, -0.225), Color(0.04, 0.05, 0.08), 0.15)
		_add_box(head, "ShadesBridge", Vector3(0.10, 0.03, 0.05), Vector3(0.0, 0.27, -0.225), Color(0.12, 0.12, 0.16), 0.2)

	# Hair block
	_add_box(head, "HairTop", Vector3(0.47, 0.12, 0.45), Vector3(0.0, 0.44, 0.01), hair_col)
	_add_box(head, "HairBack", Vector3(0.46, 0.30, 0.10), Vector3(0.0, 0.28, 0.20), hair_col)

	# Hat / Headgear
	var hat_type: String = str(cfg.get("hat", "none"))
	var hat_col: Color = cfg.get("hat_col", Color(0.1, 0.45, 0.9))
	if hat_type == "cap":
		_add_box(head, "CapCrown", Vector3(0.48, 0.16, 0.46), Vector3(0.0, 0.48, 0.0), hat_col)
		_add_box(head, "CapBrim", Vector3(0.46, 0.05, 0.24), Vector3(0.0, 0.42, -0.28), hat_col.darkened(0.12))
	elif hat_type == "gamcha":
		_add_box(head, "GamchaWrap", Vector3(0.50, 0.18, 0.48), Vector3(0.0, 0.46, 0.0), hat_col)
		_add_box(head, "GamchaStripe", Vector3(0.51, 0.05, 0.49), Vector3(0.0, 0.47, 0.0), Color(0.98, 0.96, 0.92))
	elif hat_type == "bucket":
		_add_box(head, "BucketTop", Vector3(0.48, 0.18, 0.48), Vector3(0.0, 0.49, 0.0), hat_col)
		_add_box(head, "BucketBrim", Vector3(0.68, 0.05, 0.68), Vector3(0.0, 0.40, 0.0), hat_col.darkened(0.08))
	elif hat_type == "beanie":
		_add_box(head, "Beanie", Vector3(0.49, 0.22, 0.47), Vector3(0.0, 0.49, 0.02), hat_col)
	elif hat_type == "fedora":
		_add_box(head, "FedoraCrown", Vector3(0.44, 0.20, 0.44), Vector3(0.0, 0.51, 0.0), hat_col)
		_add_box(head, "FedoraBrim", Vector3(0.68, 0.04, 0.64), Vector3(0.0, 0.42, 0.0), hat_col)
		_add_box(head, "FedoraBand", Vector3(0.45, 0.05, 0.45), Vector3(0.0, 0.45, 0.0), Color(0.92, 0.72, 0.16))

	# Arms (pivoting at shoulder)
	for side_name in ["ArmL", "ArmR"]:
		var x_sign: float = -1.0 if side_name == "ArmL" else 1.0
		var arm := Node3D.new()
		arm.name = side_name
		arm.position = Vector3(x_sign * 0.39, 0.26, 0.0)
		torso.add_child(arm)
		_add_box(arm, "Sleeve", Vector3(0.20, 0.30, 0.20), Vector3(0.0, -0.14, 0.0), shirt_col.darkened(0.06))
		_add_box(arm, "Forearm", Vector3(0.18, 0.34, 0.18), Vector3(0.0, -0.44, 0.0), skin)

	# Legs (pivoting at hip)
	for side_name in ["LegL", "LegR"]:
		var x_sign: float = -1.0 if side_name == "LegL" else 1.0
		var leg := Node3D.new()
		leg.name = side_name
		leg.position = Vector3(x_sign * 0.15, 0.70, 0.0)
		body_pivot.add_child(leg)
		_add_box(leg, "ThighShin", Vector3(0.23, 0.58, 0.24), Vector3(0.0, -0.29, 0.0), pants_col)
		_add_box(leg, "Shoe", Vector3(0.24, 0.14, 0.32), Vector3(0.0, -0.63, -0.04), shoe_col, 0.5)

	return root

static func animate_rig(rig: Node3D, mode: String, t: float, delta: float) -> void:
	if not is_instance_valid(rig):
		return
	var body_pivot: Node3D = rig.get_node_or_null("BodyPivot")
	if not is_instance_valid(body_pivot):
		return
	var torso: Node3D = body_pivot.get_node_or_null("Torso")
	var head: Node3D = torso.get_node_or_null("Head") if is_instance_valid(torso) else null
	var arm_l: Node3D = torso.get_node_or_null("ArmL") if is_instance_valid(torso) else null
	var arm_r: Node3D = torso.get_node_or_null("ArmR") if is_instance_valid(torso) else null
	var leg_l: Node3D = body_pivot.get_node_or_null("LegL")
	var leg_r: Node3D = body_pivot.get_node_or_null("LegR")
	var k: float = clampf(delta * 14.0, 0.0, 1.0)

	if mode == "ROLL_FLEE":
		# Sick dive-roll / tumble panic animation!
		body_pivot.rotation.x = wrapf(body_pivot.rotation.x - delta * 14.5, -TAU, TAU)
		body_pivot.position.y = lerpf(body_pivot.position.y, 0.45 + absf(sin(t * 14.0)) * 0.35, k)
		if arm_l: arm_l.rotation.x = lerpf(arm_l.rotation.x, -2.5, k)
		if arm_r: arm_r.rotation.x = lerpf(arm_r.rotation.x, -2.5, k)
		if leg_l: leg_l.rotation.x = lerpf(leg_l.rotation.x, 1.2, k)
		if leg_r: leg_r.rotation.x = lerpf(leg_r.rotation.x, 1.2, k)
		return

	# Reset tumble rotation smoothly for non-roll modes
	body_pivot.rotation.x = lerp_angle(body_pivot.rotation.x, 0.0, k)
	body_pivot.rotation.z = lerp_angle(body_pivot.rotation.z, 0.0, k)

	if mode == "PANIC_SPRINT":
		var s: float = sin(t * 16.0)
		body_pivot.position.y = lerpf(body_pivot.position.y, absf(s) * 0.16, k)
		if torso: torso.rotation.x = lerpf(torso.rotation.x, -0.24, k)
		if head: head.rotation.y = sin(t * 10.0) * 0.35
		# Arms flailing up in panic!
		if arm_l:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -2.4 + s * 0.55, k)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -0.45, k)
		if arm_r:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -2.4 - s * 0.55, k)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.45, k)
		if leg_l: leg_l.rotation.x = lerpf(leg_l.rotation.x, s * 1.15, k)
		if leg_r: leg_r.rotation.x = lerpf(leg_r.rotation.x, -s * 1.15, k)
	elif mode == "WALK" or mode == "RUN":
		var freq: float = 12.5 if mode == "RUN" else 7.5
		var amp: float = 0.95 if mode == "RUN" else 0.55
		var s: float = sin(t * freq)
		body_pivot.position.y = lerpf(body_pivot.position.y, absf(s) * (0.10 if mode == "RUN" else 0.05), k)
		if torso:
			torso.rotation.x = lerpf(torso.rotation.x, -0.14 if mode == "RUN" else -0.04, k)
			torso.rotation.y = lerpf(torso.rotation.y, s * 0.12, k)
		if head: head.rotation.y = lerpf(head.rotation.y, 0.0, k)
		if arm_l:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -s * amp, k)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.0, k)
		if arm_r:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, s * amp, k)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.0, k)
		if leg_l: leg_l.rotation.x = lerpf(leg_l.rotation.x, s * amp, k)
		if leg_r: leg_r.rotation.x = lerpf(leg_r.rotation.x, -s * amp, k)
	elif mode == "DANCE":
		var s: float = sin(t * 9.0)
		body_pivot.position.y = lerpf(body_pivot.position.y, absf(s) * 0.22, k)
		if torso: torso.rotation.z = s * 0.22
		if arm_l:
			arm_l.rotation.x = -2.2 + s * 0.6
			arm_l.rotation.z = -0.5
		if arm_r:
			arm_r.rotation.x = -2.2 - s * 0.6
			arm_r.rotation.z = 0.5
		if leg_l: leg_l.rotation.x = s * 0.45
		if leg_r: leg_r.rotation.x = -s * 0.45
	elif mode == "CLIMB":
		var s: float = sin(t * 10.5)
		var c: float = cos(t * 10.5)
		body_pivot.position.y = lerpf(body_pivot.position.y, absf(s) * 0.08, k)
		if torso:
			torso.rotation.x = lerpf(torso.rotation.x, 0.16, k)
			torso.rotation.y = lerpf(torso.rotation.y, s * 0.18, k)
			torso.rotation.z = lerpf(torso.rotation.z, c * 0.08, k)
		if head:
			head.rotation.x = lerpf(head.rotation.x, 0.35, k)
		if arm_l:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -2.15 + s * 0.65, k)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -0.18, k)
		if arm_r:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -2.15 - s * 0.65, k)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.18, k)
		if leg_l:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, -0.45 - s * 0.62, k)
		if leg_r:
			leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.45 + s * 0.62, k)
	elif mode == "VAULT":
		body_pivot.position.y = lerpf(body_pivot.position.y, 0.25, k)
		if torso: torso.rotation.x = lerpf(torso.rotation.x, -0.45, k)
		if arm_l: arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.6, k)
		if arm_r: arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.6, k)
		if leg_l: leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.9, k)
		if leg_r: leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.9, k)
	elif mode == "CHARGE":
		body_pivot.position.y = lerpf(body_pivot.position.y, 0.0, k)
		if torso: torso.rotation.x = lerpf(torso.rotation.x, 0.08, k)
		if arm_r: arm_r.rotation.x = lerpf(arm_r.rotation.x, -2.8, k)
		if arm_l: arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.2, k)
		if leg_l: leg_l.rotation.x = lerpf(leg_l.rotation.x, -0.25, k)
		if leg_r: leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.25, k)
	else:
		# IDLE breathing
		body_pivot.position.y = lerpf(body_pivot.position.y, sin(t * 2.6) * 0.025, k)
		if torso:
			torso.rotation.x = lerpf(torso.rotation.x, 0.0, k)
			torso.rotation.y = lerpf(torso.rotation.y, 0.0, k)
			torso.rotation.z = lerpf(torso.rotation.z, 0.0, k)
		if head: head.rotation.y = sin(t * 1.1) * 0.16
		if arm_l:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, sin(t * 2.2) * 0.05, k)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -0.06, k)
		if arm_r:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -sin(t * 2.2) * 0.05, k)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.06, k)
		if leg_l: leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, k)
		if leg_r: leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, k)
