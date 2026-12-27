class_name WorldBossManager
extends Node3D

const BOSS_DEFS := {
	"hollow_sovereign": {
		"name": "THE HOLLOW SOVEREIGN",
		"hp": 8000.0,
		"speed": 9.2,
		"dmg": 55.0,
		"body_col": Color(0.03, 0.02, 0.05),
		"glow_col": Color(0.95, 0.08, 0.14),
		"height": 4.4
	},
	"crimson_butcher": {
		"name": "CRIMSON BUTCHER",
		"hp": 9500.0,
		"speed": 8.2,
		"dmg": 72.0,
		"body_col": Color(0.28, 0.04, 0.05),
		"glow_col": Color(1.0, 0.22, 0.10),
		"height": 4.8
	},
	"abyssal_seraph": {
		"name": "ABYSSAL SERAPH",
		"hp": 7500.0,
		"speed": 10.0,
		"dmg": 48.0,
		"body_col": Color(0.06, 0.05, 0.12),
		"glow_col": Color(0.62, 0.18, 1.0),
		"height": 5.2
	},
	"ashen_juggernaut": {
		"name": "ASHEN JUGGERNAUT",
		"hp": 11000.0,
		"speed": 6.8,
		"dmg": 85.0,
		"body_col": Color(0.14, 0.09, 0.07),
		"glow_col": Color(1.0, 0.44, 0.06),
		"height": 5.4
	}
}

var active_bosses: Array[WorldBossEntity] = []
var hud_layer: CanvasLayer = null
var boss_bar_box: VBoxContainer = null
var boss_name_lbl: Label = null
var boss_hp_bar: ProgressBar = null

func _ready() -> void:
	_build_hud()

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 68
	add_child(hud_layer)

	boss_bar_box = VBoxContainer.new()
	boss_bar_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	boss_bar_box.offset_left = 150.0
	boss_bar_box.offset_right = -150.0
	boss_bar_box.offset_top = -76.0
	boss_bar_box.offset_bottom = -22.0
	boss_bar_box.visible = false
	boss_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(boss_bar_box)

	boss_name_lbl = Label.new()
	boss_name_lbl.text = "WORLD BOSS"
	boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_lbl.add_theme_font_size_override("font_size", 16)
	boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.24))
	boss_name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.03))
	boss_name_lbl.add_theme_constant_override("outline_size", 5)
	boss_bar_box.add_child(boss_name_lbl)

	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.custom_minimum_size = Vector2(0, 16)
	boss_hp_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.02, 0.04, 0.88)
	bg.set_corner_radius_all(5)
	var fl := StyleBoxFlat.new()
	fl.bg_color = Color(0.86, 0.08, 0.12)
	fl.set_corner_radius_all(5)
	boss_hp_bar.add_theme_stylebox_override("background", bg)
	boss_hp_bar.add_theme_stylebox_override("fill", fl)
	boss_bar_box.add_child(boss_hp_bar)

func populate_boss_altars(anchor: Vector3, ground_fn: Callable) -> void:
	var offsets := {
		"hollow_sovereign": Vector3(-68.0, 0.0, 56.0),
		"crimson_butcher": Vector3(72.0, 0.0, 62.0),
		"abyssal_seraph": Vector3(-75.0, 0.0, -68.0),
		"ashen_juggernaut": Vector3(84.0, 0.0, -72.0)
	}
	for key in offsets.keys():
		var p: Vector3 = anchor + offsets[key]
		p.y = ground_fn.call(p, anchor.y)
		_spawn_altar(key, p)

func _spawn_altar(boss_key: String, pos: Vector3) -> void:
	var cfg: Dictionary = BOSS_DEFS[boss_key]
	var altar := Area3D.new()
	altar.name = "BossAltar_" + boss_key
	altar.position = pos

	var obelisk := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 5.2, 1.6)
	obelisk.mesh = bm
	obelisk.position = Vector3(0.0, 2.6, 0.0)
	obelisk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cfg["body_col"]
	mat.emission_enabled = true
	mat.emission = cfg["glow_col"]
	mat.emission_energy_multiplier = 2.0
	obelisk.material_override = mat
	altar.add_child(obelisk)

	var lbl := Label3D.new()
	lbl.text = "BOSS ALTAR: " + str(cfg["name"]) + "\nStep close to awaken"
	lbl.position = Vector3(0.0, 6.2, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.modulate = cfg["glow_col"]
	altar.add_child(lbl)

	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 4.2
	cs.shape = ss
	altar.add_child(cs)
	altar.body_entered.connect(func(b):
		if b is CharacterBody3D and b.is_in_group("player") and b.is_multiplayer_authority():
			if not altar.get_meta("awoken", false):
				altar.set_meta("awoken", true)
				spawn_boss(boss_key, pos + Vector3(0.0, 1.5, -10.0))
				GlobalData.trigger_action_ad("boss_awaken")
	)
	add_child(altar)

func spawn_boss(boss_key: String, spawn_pos: Vector3) -> WorldBossEntity:
	if not BOSS_DEFS.has(boss_key):
		return null
	var cfg: Dictionary = BOSS_DEFS[boss_key]
	var boss := WorldBossEntity.new()
	boss.name = "WorldBoss_" + boss_key + "_" + str(Time.get_ticks_msec())
	boss.add_to_group("npcs")
	boss.add_to_group("world_bosses")
	boss.boss_key = boss_key
	boss.boss_title = str(cfg["name"])
	boss.max_hp = float(cfg["hp"])
	boss.hp = float(cfg["hp"])
	boss.move_speed = float(cfg["speed"])
	boss.base_dmg = float(cfg["dmg"])
	boss.glow_col = cfg["glow_col"]

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.25
	cap.height = float(cfg["height"])
	col.shape = cap
	col.position = Vector3(0.0, float(cfg["height"]) * 0.5, 0.0)
	boss.add_child(col)

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = cfg["body_col"]
	bmat.roughness = 0.55
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = cfg["glow_col"]
	gmat.emission_enabled = true
	gmat.emission = cfg["glow_col"]
	gmat.emission_energy_multiplier = 4.0
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var torso := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.9, 2.5, 1.1)
	torso.mesh = tm
	torso.material_override = bmat
	torso.position = Vector3(0.0, 2.4, 0.0)
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boss.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.15, 1.15, 1.15)
	head.mesh = hm
	head.material_override = bmat
	head.position = Vector3(0.0, 4.2, 0.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boss.add_child(head)

	for ex in [-0.28, 0.28]:
		var eye := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.24, 0.14, 0.12)
		eye.mesh = em
		eye.material_override = gmat
		eye.position = Vector3(ex, 4.28, -0.58)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boss.add_child(eye)

	var halo := MeshInstance3D.new()
	var htm := TorusMesh.new()
	htm.inner_radius = 1.65
	htm.outer_radius = 1.90
	htm.rings = 14
	htm.ring_segments = 6
	halo.mesh = htm
	halo.material_override = gmat
	halo.position = Vector3(0.0, 4.7, 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boss.add_child(halo)

	var world_root: Node = get_tree().current_scene if get_tree() else self
	world_root.add_child(boss)
	boss.global_position = spawn_pos
	active_bosses.append(boss)
	return boss

func _process(_delta: float) -> void:
	var best_boss: WorldBossEntity = null
	var cam := get_viewport().get_camera_3d()
	var best_d: float = 85.0
	for i in range(active_bosses.size() - 1, -1, -1):
		var b := active_bosses[i]
		if not is_instance_valid(b):
			active_bosses.remove_at(i)
			continue
		if is_instance_valid(cam):
			var d := b.global_position.distance_to(cam.global_position)
			if d < best_d:
				best_d = d
				best_boss = b
	if is_instance_valid(best_boss) and is_instance_valid(boss_bar_box):
		boss_bar_box.visible = true
		boss_name_lbl.text = best_boss.boss_title + (" [PHASE 2 - ENRAGED]" if best_boss.phase2 else "")
		boss_hp_bar.max_value = best_boss.max_hp
		boss_hp_bar.value = best_boss.hp
	elif is_instance_valid(boss_bar_box):
		boss_bar_box.visible = false
