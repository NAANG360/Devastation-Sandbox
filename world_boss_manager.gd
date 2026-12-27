class_name WorldBossManager
extends Node3D

const BOSS_DEFS := {
	"hollow_sovereign": {
		"name": "THE HOLLOW SOVEREIGN",
		"hp": 14000.0,
		"speed": 9.0,
		"dmg": 65.0,
		"body_col": Color(0.05, 0.04, 0.07),
		"armor_col": Color(0.18, 0.16, 0.22),
		"glow_col": Color(0.96, 0.10, 0.16),
		"scale": 2.6
	},
	"crimson_butcher": {
		"name": "CRIMSON TITAN BUTCHER",
		"hp": 16500.0,
		"speed": 8.0,
		"dmg": 82.0,
		"body_col": Color(0.24, 0.05, 0.05),
		"armor_col": Color(0.12, 0.10, 0.10),
		"glow_col": Color(1.0, 0.28, 0.08),
		"scale": 2.85
	},
	"abyssal_seraph": {
		"name": "ABYSSAL SERAPH COLOSSUS",
		"hp": 13500.0,
		"speed": 10.2,
		"dmg": 58.0,
		"body_col": Color(0.07, 0.06, 0.14),
		"armor_col": Color(0.84, 0.76, 0.56),
		"glow_col": Color(0.68, 0.22, 1.0),
		"scale": 2.7
	},
	"ashen_juggernaut": {
		"name": "ASHEN JUGGERNAUT",
		"hp": 19000.0,
		"speed": 6.8,
		"dmg": 95.0,
		"body_col": Color(0.13, 0.10, 0.09),
		"armor_col": Color(0.26, 0.20, 0.16),
		"glow_col": Color(1.0, 0.48, 0.06),
		"scale": 3.0
	}
}

var active_bosses: Array[WorldBossEntity] = []
var hud_layer: CanvasLayer = null
var boss_bar_box: VBoxContainer = null
var boss_name_lbl: Label = null
var boss_hp_bar: ProgressBar = null
var boss_hp_fill: StyleBoxFlat = null
var custom_bar_timer: float = 0.0
var custom_bar_max: float = 1.0

static var occupied_spots: Array[Vector3] = []
static var instance_ref: WorldBossManager = null

func _ready() -> void:
	instance_ref = self
	_build_hud()

static func clear_occupied_spots() -> void:
	occupied_spots.clear()

static func is_spot_clear(pos: Vector3, min_radius: float = 28.0) -> bool:
	var r2: float = min_radius * min_radius
	for s in occupied_spots:
		var dx: float = pos.x - s.x
		var dz: float = pos.z - s.z
		if (dx * dx + dz * dz) < r2:
			return false
	return true

static func claim_spot(pos: Vector3) -> void:
	occupied_spots.append(pos)

static func show_attack_bar(title: String, duration: float, col: Color = Color(0.72, 0.18, 0.96)) -> void:
	if is_instance_valid(instance_ref):
		instance_ref._trigger_custom_bar(title, duration, col)

func _trigger_custom_bar(title: String, duration: float, col: Color) -> void:
	custom_bar_timer = maxf(duration, 0.6)
	custom_bar_max = custom_bar_timer
	if is_instance_valid(boss_bar_box):
		boss_bar_box.visible = true
		boss_name_lbl.text = title.to_upper()
		boss_name_lbl.add_theme_color_override("font_color", col.lightened(0.25))
		boss_hp_bar.max_value = custom_bar_max
		boss_hp_bar.value = custom_bar_timer
		if is_instance_valid(boss_hp_fill):
			boss_hp_fill.bg_color = col

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 68
	add_child(hud_layer)

	boss_bar_box = VBoxContainer.new()
	boss_bar_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_bar_box.offset_left = 140.0
	boss_bar_box.offset_right = -140.0
	boss_bar_box.offset_top = 18.0
	boss_bar_box.offset_bottom = 68.0
	boss_bar_box.visible = false
	boss_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(boss_bar_box)

	boss_name_lbl = Label.new()
	boss_name_lbl.text = "WORLD BOSS"
	boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_lbl.add_theme_font_size_override("font_size", 18)
	boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.30, 0.22))
	boss_name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.03))
	boss_name_lbl.add_theme_constant_override("outline_size", 6)
	boss_bar_box.add_child(boss_name_lbl)

	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.custom_minimum_size = Vector2(0, 18)
	boss_hp_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.04, 0.06, 0.90)
	bg.border_color = Color(0.32, 0.28, 0.30, 0.95)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	boss_hp_fill = StyleBoxFlat.new()
	boss_hp_fill.bg_color = Color(0.86, 0.10, 0.14)
	boss_hp_fill.set_corner_radius_all(3)
	boss_hp_bar.add_theme_stylebox_override("background", bg)
	boss_hp_bar.add_theme_stylebox_override("fill", boss_hp_fill)
	boss_bar_box.add_child(boss_hp_bar)

func populate_boss_altars(anchor: Vector3, ground_fn: Callable) -> void:
	# Rare spawning: pick ONLY 1-2 random rare ancient shrines far apart with 35m exclusion
	var keys: Array = BOSS_DEFS.keys()
	keys.shuffle()
	var spawn_count: int = 1 if (randi() % 100 < 65) else 2
	var spawned: int = 0
	for key in keys:
		if spawned >= spawn_count:
			break
		for _try in range(18):
			var ang: float = randf() * TAU
			var dist: float = randf_range(75.0, 165.0)
			var p: Vector3 = anchor + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			if not is_spot_clear(p, 35.0):
				continue
			p.y = ground_fn.call(p, anchor.y)
			claim_spot(p)
			_spawn_ancient_altar(str(key), p)
			spawned += 1
			break

func _spawn_ancient_altar(boss_key: String, pos: Vector3) -> void:
	var cfg: Dictionary = BOSS_DEFS[boss_key]
	var glow_col: Color = cfg["glow_col"]
	var altar := Area3D.new()
	altar.name = "AncientBossAltar_" + boss_key
	altar.position = pos

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.18, 0.18, 0.20)
	stone_mat.roughness = 0.88

	var obsidian_mat := StandardMaterial3D.new()
	obsidian_mat.albedo_color = Color(0.06, 0.06, 0.08)
	obsidian_mat.roughness = 0.35
	obsidian_mat.metallic = 0.45

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = glow_col
	rune_mat.emission_enabled = true
	rune_mat.emission = glow_col
	rune_mat.emission_energy_multiplier = 2.6

	# 3-tier octagonal ancient stone dais
	for tier in range(3):
		var step := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 4.6 - float(tier) * 1.15
		scyl.bottom_radius = 4.9 - float(tier) * 1.15
		scyl.height = 0.42
		scyl.radial_segments = 8
		step.mesh = scyl
		step.material_override = stone_mat
		step.position = Vector3(0.0, 0.21 + float(tier) * 0.40, 0.0)
		altar.add_child(step)

	# Carved obsidian sacrificial table in center
	var table := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(1.9, 1.05, 1.35)
	table.mesh = tbox
	table.material_override = obsidian_mat
	table.position = Vector3(0.0, 1.72, 0.0)
	altar.add_child(table)

	# Inscribed glowing rune ring around the dais
	var ring := MeshInstance3D.new()
	var rtor := TorusMesh.new()
	rtor.inner_radius = 2.55
	rtor.outer_radius = 2.75
	ring.mesh = rtor
	ring.material_override = rune_mat
	ring.position = Vector3(0.0, 1.24, 0.0)
	altar.add_child(ring)

	# 4 Ancient ruined stone pillars with flaming braziers
	for i in range(4):
		var ang: float = PI * 0.25 + float(i) * (PI * 0.5)
		var px: float = cos(ang) * 3.6
		var pz: float = sin(ang) * 3.6
		var pil := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.34
		pcyl.bottom_radius = 0.44
		pcyl.height = 3.4
		pcyl.radial_segments = 6
		pil.mesh = pcyl
		pil.material_override = stone_mat
		pil.position = Vector3(px, 1.7, pz)
		altar.add_child(pil)

		var flame := MeshInstance3D.new()
		var fmesh := PrismMesh.new()
		fmesh.size = Vector3(0.55, 0.85, 0.55)
		flame.mesh = fmesh
		flame.material_override = rune_mat
		flame.position = Vector3(px, 3.85, pz)
		altar.add_child(flame)

	var lbl := Label3D.new()
	lbl.text = "ANCIENT ALTAR: " + str(cfg["name"]) + "\n[SACRIFICE UNCLAIMED BEAST FRAGMENT]"
	lbl.position = Vector3(0.0, 4.9, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.outline_size = 8
	lbl.modulate = glow_col.lightened(0.25)
	lbl.pixel_size = 0.0085
	lbl.visibility_range_end = 70.0
	altar.add_child(lbl)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 4.2
	col.shape = sph
	altar.add_child(col)
	add_child(altar)

	altar.body_entered.connect(func(body: Node):
		if body is CharacterBody3D and body.has_method("rpc_add_star") and body.is_multiplayer_authority():
			var inv: Node = get_node_or_null("/root/InventoryManager")
			var fm: Variant = body.get("fun_manager")
			if is_instance_valid(inv) and inv.has_method("has_unclaimed_fragment"):
				if not bool(inv.call("has_unclaimed_fragment")):
					if is_instance_valid(fm) and (fm as Node).has_method("show_popup"):
						(fm as Node).call("show_popup", "REQUIRES AN UNCLAIMED TAILED BEAST FRAGMENT TO SUMMON!", Color(0.95, 0.65, 0.25))
					return
				inv.call("consume_unclaimed_fragment")
			if is_instance_valid(fm) and (fm as Node).has_method("show_popup"):
				(fm as Node).call("show_popup", "FRAGMENT SACRIFICED! " + str(cfg["name"]) + " AWAKENS!", glow_col)
			_spawn_boss(boss_key, pos + Vector3(0.0, 0.8, 0.0))
			if is_instance_valid(altar):
				altar.queue_free()
	)

func _spawn_boss(boss_key: String, pos: Vector3) -> void:
	for b in active_bosses:
		if is_instance_valid(b) and b.boss_key == boss_key:
			return
	var cfg: Dictionary = BOSS_DEFS[boss_key]
	var boss := WorldBossEntity.new()
	boss.name = "Boss_" + boss_key
	boss.boss_key = boss_key
	boss.boss_title = str(cfg["name"])
	boss.max_hp = float(cfg["hp"])
	boss.hp = boss.max_hp
	boss.move_speed = float(cfg["speed"])
	boss.base_dmg = float(cfg["dmg"])
	boss.glow_col = cfg["glow_col"]

	var sc: float = float(cfg.get("scale", 2.7))
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.15 * sc
	cap.height = 3.8 * sc
	col.shape = cap
	col.position = Vector3(0.0, 2.2 * sc, 0.0)
	boss.add_child(col)

	var rig := _build_sculpted_boss_model(boss_key, cfg)
	rig.scale = Vector3.ONE * sc
	boss.add_child(rig)
	boss.visual_rig = rig

	add_child(boss)
	boss.global_position = pos
	active_bosses.append(boss)

func _build_sculpted_boss_model(boss_key: String, cfg: Dictionary) -> Node3D:
	# Multi-part sculpted colossus anatomy (armored chest, rib plates, shoulder pauldrons,
	# horned/crowned skull, glowing visor eyes, articulated arms, blade/wings/halo)
	var root := Node3D.new()
	root.name = "BossRig"

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = cfg["body_col"]
	body_mat.roughness = 0.52
	body_mat.metallic = 0.35

	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = cfg["armor_col"]
	armor_mat.roughness = 0.28
	armor_mat.metallic = 0.78

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = cfg["glow_col"]
	glow_mat.emission_enabled = true
	glow_mat.emission = cfg["glow_col"]
	glow_mat.emission_energy_multiplier = 3.4

	# Armored Legs (thighs + shin greaves)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0.0 else "LegR"
		leg.position = Vector3(side * 0.52, 1.65, 0.0)
		var thigh := _part_cyl(0.28, 0.22, 1.0, body_mat, Vector3(0.0, -0.45, 0.0))
		var shin := _part_cyl(0.24, 0.32, 1.05, armor_mat, Vector3(0.0, -1.25, 0.04))
		var knee := _part_box(Vector3(0.32, 0.26, 0.34), glow_mat, Vector3(0.0, -0.88, -0.18))
		leg.add_child(thigh); leg.add_child(shin); leg.add_child(knee)
		root.add_child(leg)

	# Pelvis & Tapered Armored Torso + Rib Plates
	root.add_child(_part_box(Vector3(1.15, 0.45, 0.72), armor_mat, Vector3(0.0, 1.72, 0.0)))
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 2.55, 0.0)
	root.add_child(torso)

	torso.add_child(_part_cyl(0.76, 0.54, 1.45, body_mat, Vector3(0.0, 0.0, 0.0)))
	# Layered chestplate + glowing energy core
	torso.add_child(_part_box(Vector3(1.48, 0.82, 0.88), armor_mat, Vector3(0.0, 0.24, -0.05)))
	var core := MeshInstance3D.new()
	var csm := SphereMesh.new()
	csm.radius = 0.28
	csm.height = 0.56
	core.mesh = csm
	core.material_override = glow_mat
	core.position = Vector3(0.0, 0.26, -0.46)
	torso.add_child(core)

	# Dorsal spine spikes
	for sp in range(4):
		var spike := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.22, 0.62 - float(sp) * 0.08, 0.34)
		spike.mesh = pm
		spike.material_override = armor_mat
		spike.position = Vector3(0.0, 0.62 - float(sp) * 0.34, 0.52)
		spike.rotation_degrees = Vector3(58.0, 0.0, 0.0)
		torso.add_child(spike)

	# Sculpted Horned / Crowned Head
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 1.08, -0.06)
	torso.add_child(head)
	head.add_child(_part_cyl(0.36, 0.28, 0.62, armor_mat, Vector3.ZERO))
	# Glowing eyes
	head.add_child(_part_box(Vector3(0.14, 0.07, 0.12), glow_mat, Vector3(-0.14, 0.06, -0.32)))
	head.add_child(_part_box(Vector3(0.14, 0.07, 0.12), glow_mat, Vector3(0.14, 0.06, -0.32)))
	# Swept curved horns
	for side in [-1.0, 1.0]:
		var horn := _part_cyl(0.03, 0.12, 0.92, armor_mat, Vector3(side * 0.36, 0.42, 0.05))
		horn.rotation_degrees = Vector3(-18.0, 0.0, -side * 32.0)
		head.add_child(horn)

	# Massive Pauldrons + Articulated Arms + Weapon
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0.0 else "ArmR"
		arm.position = Vector3(side * 1.05, 0.52, 0.0)
		# Layered spiked shoulder pauldron
		var pauldron := _part_box(Vector3(0.72, 0.52, 0.82), armor_mat, Vector3(side * 0.12, 0.16, 0.0))
		pauldron.rotation_degrees = Vector3(0.0, 0.0, -side * 16.0)
		arm.add_child(pauldron)
		arm.add_child(_part_cyl(0.22, 0.18, 0.95, body_mat, Vector3(side * 0.08, -0.45, 0.0)))
		arm.add_child(_part_cyl(0.20, 0.26, 0.95, armor_mat, Vector3(side * 0.10, -1.25, -0.10)))
		# Glowing claw/blade on right arm
		if side > 0.0:
			var blade := _part_box(Vector3(0.14, 2.25, 0.34), glow_mat, Vector3(0.10, -2.15, -0.45))
			blade.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
			arm.add_child(blade)
		torso.add_child(arm)

	# Boss-specific silhouette centerpiece (Seraph Wings / Hollow Halo / Juggernaut Furnace)
	if boss_key == "abyssal_seraph":
		var halo := MeshInstance3D.new()
		var ht := TorusMesh.new()
		ht.inner_radius = 1.15
		ht.outer_radius = 1.32
		halo.mesh = ht
		halo.material_override = glow_mat
		halo.position = Vector3(0.0, 1.35, 0.45)
		halo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		torso.add_child(halo)
		for side in [-1.0, 1.0]:
			for feather in range(3):
				var wing := _part_box(Vector3(2.4 - float(feather) * 0.35, 0.18, 0.42), glow_mat, Vector3(side * (1.55 + float(feather) * 0.12), 0.72 - float(feather) * 0.38, 0.48))
				wing.rotation_degrees = Vector3(12.0, -side * 18.0, side * (22.0 - float(feather) * 14.0))
				torso.add_child(wing)
	elif boss_key == "hollow_sovereign":
		var crown_ring := MeshInstance3D.new()
		var ct := TorusMesh.new()
		ct.inner_radius = 0.85
		ct.outer_radius = 0.98
		crown_ring.mesh = ct
		crown_ring.material_override = glow_mat
		crown_ring.position = Vector3(0.0, 1.55, 0.32)
		crown_ring.rotation_degrees = Vector3(78.0, 0.0, 0.0)
		torso.add_child(crown_ring)

	return root

func _part_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi

func _part_cyl(top_r: float, bot_r: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi

func _process(delta: float) -> void:
	if not is_instance_valid(boss_bar_box):
		return
	if custom_bar_timer > 0.0:
		custom_bar_timer = maxf(0.0, custom_bar_timer - delta)
		boss_hp_bar.value = custom_bar_timer
		if custom_bar_timer <= 0.0 and active_bosses.is_empty():
			boss_bar_box.visible = false
		return

	var valid: Array[WorldBossEntity] = []
	var best: WorldBossEntity = null
	var cam := get_viewport().get_camera_3d()
	var best_d: float = 160.0
	for b in active_bosses:
		if is_instance_valid(b) and b.hp > 0.0:
			valid.append(b)
			if is_instance_valid(cam):
				var d := b.global_position.distance_to(cam.global_position)
				if d < best_d:
					best_d = d
					best = b
	active_bosses = valid
	if best != null:
		boss_bar_box.visible = true
		boss_name_lbl.text = best.boss_title + ("  [ENRAGED]" if best.phase2 else "")
		boss_name_lbl.add_theme_color_override("font_color", best.glow_col.lightened(0.22))
		boss_hp_bar.max_value = best.max_hp
		boss_hp_bar.value = best.hp
		if is_instance_valid(boss_hp_fill):
			boss_hp_fill.bg_color = best.glow_col
	else:
		boss_bar_box.visible = false
