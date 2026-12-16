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

func _ready():
	call_deferred("_deferred_populate")

func _deferred_populate():
	if not is_inside_tree():
		return
	await get_tree().create_timer(2.2).timeout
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
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 20.0, pos.z), Vector3(pos.x, pos.y - 35.0, pos.z))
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
	mi.visibility_range_end = 95.0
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
	l.visibility_range_end = 50.0
	return l

func _populate_living_city():
	var p: CharacterBody3D = _find_local_player()
	var anchor: Vector3 = p.global_position if is_instance_valid(p) else Vector3.ZERO

	var chai_pos: Vector3 = anchor + Vector3(-12.0, 0.0, 14.0)
	chai_pos.y = _ground_y(chai_pos, anchor.y)
	_spawn_chai_stall(chai_pos)

	var pad_pos: Vector3 = anchor + Vector3(0.0, 0.0, -24.0)
	pad_pos.y = _ground_y(pad_pos, anchor.y)
	_spawn_bounce_pad(pad_pos)

	var shrine_pos: Vector3 = anchor + Vector3(42.0, 0.0, -34.0)
	shrine_pos.y = _ground_y(shrine_pos, anchor.y)
	_spawn_dev_shrine(shrine_pos)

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
	pad.visibility_range_end = 85.0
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
	if not neon_enabled:
		return
	tick_timer += delta
	if tick_timer < 0.08:
		return
	var dt: float = tick_timer
	tick_timer = 0.0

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
