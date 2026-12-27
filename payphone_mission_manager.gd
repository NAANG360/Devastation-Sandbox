class_name PayphoneMissionManager
extends Node3D

# Spawns classic Payphone Booths with tall floating spinning yellow markers around the city.
# Interacting with any payphone gives playable GTA/Dude-Theft-Wars style missions!

var missions := [
	{"id": "chai_delivery", "title": "Chai & WacDonald's Express", "desc": "Reach the glowing delivery point before time runs out!", "reward": 1200, "time": 45.0, "dist": 65.0},
	{"id": "stunt_air", "title": "Desi Stunt Jump", "desc": "Hit the stunt zone and get massive airtime!", "reward": 1500, "time": 50.0, "dist": 55.0},
	{"id": "police_escape", "title": "3-Star Police Escape", "desc": "Survive the 3-Star chase for 25 seconds!", "reward": 2200, "time": 25.0, "dist": 0.0},
	{"id": "demolition", "title": "Demolition Contract", "desc": "Reach the marked zone and blow up buildings/cars!", "reward": 2000, "time": 55.0, "dist": 70.0},
	{"id": "parkour_sprint", "title": "Alleyway Sprint", "desc": "Touch 3 glowing checkpoints across the neighborhood!", "reward": 1600, "time": 55.0, "dist": 45.0},
	{"id": "sky_pilot", "title": "Sky Pilot Run", "desc": "A plane spawned nearby! Hop in and reach the sky beacon!", "reward": 2800, "time": 65.0, "dist": 95.0}
]

var booths: Array[Node3D] = []
var active_mission: Dictionary = {}
var mission_timer: float = 0.0
var mission_beacon: Node3D = null
var mission_target_pos: Vector3 = Vector3.ZERO
var mission_stage: int = 0
var nearby_booth: Node3D = null
var next_mission_idx: int = 0

var hud_layer: CanvasLayer = null
var prompt_btn: Button = null
var mission_label: Label = null
var anim_t: float = 0.0

func _ready() -> void:
	_build_hud()

func populate_booths(anchor: Vector3, ground_fn: Callable) -> void:
	var offsets := [
		Vector3(14.0, 0.0, -12.0),
		Vector3(-28.0, 0.0, 20.0),
		Vector3(46.0, 0.0, 32.0),
		Vector3(-52.0, 0.0, -34.0),
		Vector3(68.0, 0.0, -48.0),
		Vector3(-12.0, 0.0, 62.0)
	]
	for i in range(offsets.size()):
		var p: Vector3 = anchor + offsets[i]
		p.y = float(ground_fn.call(p, anchor.y))
		_spawn_booth(p, i)

func _spawn_booth(pos: Vector3, idx: int) -> void:
	var booth := Node3D.new()
	booth.name = "PayphoneBooth_" + str(idx)
	booth.position = pos

	# Classic red/yellow street payphone booth
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.15, 2.35, 1.15)
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.92, 0.16, 0.14)
	bmat.roughness = 0.45
	base.material_override = bmat
	base.position = Vector3(0.0, 1.18, 0.0)
	booth.add_child(base)

	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.22, 1.35, 0.85)
	glass.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.75, 0.92, 1.0, 0.45)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.material_override = gmat
	glass.position = Vector3(0.0, 1.35, 0.0)
	booth.add_child(glass)

	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(1.35, 0.25, 1.35)
	roof.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.84, 0.10)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.8, 0.05)
	rmat.emission_energy_multiplier = 1.2
	roof.material_override = rmat
	roof.position = Vector3(0.0, 2.45, 0.0)
	booth.add_child(roof)

	# Tall floating spinning YELLOW MARKER above the booth!
	var marker := Node3D.new()
	marker.name = "YellowMarker"
	marker.position = Vector3(0.0, 3.7, 0.0)
	booth.add_child(marker)

	var diamond := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.65, 0.65, 0.65)
	diamond.mesh = dm
	diamond.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.92, 0.10)
	dmat.emission_enabled = true
	dmat.emission = Color(1.0, 0.86, 0.0)
	dmat.emission_energy_multiplier = 3.2
	diamond.material_override = dmat
	marker.add_child(diamond)

	var lbl := Label3D.new()
	lbl.text = "MISSION"
	lbl.position = Vector3(0.0, 0.95, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.modulate = Color(1.0, 0.95, 0.15)
	lbl.outline_size = 8
	marker.add_child(lbl)

	add_child(booth)
	booths.append(booth)

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 62
	add_child(hud_layer)

	prompt_btn = Button.new()
	prompt_btn.text = "Answer Payphone - Start Mission"
	prompt_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_btn.offset_left = -170.0
	prompt_btn.offset_right = 170.0
	prompt_btn.offset_top = -175.0
	prompt_btn.offset_bottom = -125.0
	prompt_btn.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.98, 0.80, 0.08, 0.95)
	st.corner_radius_top_left = 14
	st.corner_radius_top_right = 14
	st.corner_radius_bottom_left = 14
	st.corner_radius_bottom_right = 14
	prompt_btn.add_theme_stylebox_override("normal", st)
	prompt_btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	prompt_btn.add_theme_font_size_override("font_size", 16)
	prompt_btn.pressed.connect(start_next_mission)
	prompt_btn.visible = false
	hud_layer.add_child(prompt_btn)

	mission_label = Label.new()
	mission_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	mission_label.offset_top = 74.0
	mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_label.add_theme_font_size_override("font_size", 18)
	mission_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.2))
	mission_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	mission_label.add_theme_constant_override("outline_size", 5)
	mission_label.visible = false
	hud_layer.add_child(mission_label)

func _find_local_player() -> Node3D:
	if not get_tree() or not get_tree().current_scene:
		return null
	var uid := str(multiplayer.get_unique_id())
	var p := get_tree().current_scene.find_child(uid, true, false)
	if is_instance_valid(p) and p is Node3D:
		return p as Node3D
	return null

func _process(delta: float) -> void:
	anim_t += delta
	for b in booths:
		if is_instance_valid(b):
			var mk: Node3D = b.get_node_or_null("YellowMarker")
			if is_instance_valid(mk):
				mk.rotation.y += delta * 2.4
				mk.position.y = 3.7 + sin(anim_t * 3.5) * 0.28

	var p := _find_local_player()
	if not is_instance_valid(p):
		return

	if active_mission.is_empty():
		nearby_booth = null
		for b in booths:
			if is_instance_valid(b) and b.global_position.distance_to(p.global_position) < 5.5:
				nearby_booth = b
				break
		if is_instance_valid(prompt_btn):
			prompt_btn.visible = is_instance_valid(nearby_booth)
	else:
		if is_instance_valid(prompt_btn):
			prompt_btn.visible = false
		_update_active_mission(p, delta)

func start_next_mission() -> void:
	GlobalData.trigger_action_ad("mission_start")
	var p := _find_local_player()
	if not is_instance_valid(p):
		return
	var m: Dictionary = missions[next_mission_idx % missions.size()]
	next_mission_idx += 1
	active_mission = m
	mission_timer = float(m["time"])
	mission_stage = 0

	var fun: Node = p.get("fun_manager")
	if is_instance_valid(fun) and fun.has_method("show_popup"):
		fun.show_popup("MISSION: " + str(m["title"]) + "\n" + str(m["desc"]), Color(1.0, 0.90, 0.15))

	var mid: String = str(m["id"])
	if mid == "police_escape":
		if p.has_method("rpc_add_star"):
			for _i in range(3):
				p.rpc("rpc_add_star")
	elif mid == "sky_pilot":
		var plane_pos: Vector3 = p.global_position + Vector3(8.0, 1.5, -10.0)
		FlyableAircraft.spawn_aircraft(get_tree().current_scene, "eagle", plane_pos, 0.0)
		_spawn_mission_beacon(p.global_position + Vector3(randf_range(-85.0, 85.0), 35.0, randf_range(-85.0, 85.0)))
	else:
		var ang: float = randf() * TAU
		var d: float = float(m["dist"])
		var target := p.global_position + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
		_spawn_mission_beacon(target)

	if is_instance_valid(mission_label):
		mission_label.visible = true

func _spawn_mission_beacon(pos: Vector3) -> void:
	if is_instance_valid(mission_beacon):
		mission_beacon.queue_free()
	mission_target_pos = pos
	mission_beacon = Node3D.new()
	mission_beacon.position = pos
	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.6
	cm.bottom_radius = 2.6
	cm.height = 42.0
	cyl.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.9, 0.1, 0.36)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.85, 0.05)
	cmat.emission_energy_multiplier = 2.6
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material_override = cmat
	cyl.position = Vector3(0.0, 21.0, 0.0)
	mission_beacon.add_child(cyl)
	add_child(mission_beacon)

func _update_active_mission(p: Node3D, delta: float) -> void:
	mission_timer -= delta
	var mid: String = str(active_mission["id"])
	var ref_pos: Vector3 = p.global_position
	var cur_car: Node = p.get("current_car")
	if is_instance_valid(cur_car) and cur_car is Node3D:
		ref_pos = (cur_car as Node3D).global_position

	var dist_txt: String = ""
	if is_instance_valid(mission_beacon):
		var d: float = ref_pos.distance_to(mission_target_pos)
		dist_txt = " | " + str(int(d)) + "m"
		if d < 9.0:
			if mid == "parkour_sprint" and mission_stage < 2:
				mission_stage += 1
				var ang: float = randf() * TAU
				_spawn_mission_beacon(ref_pos + Vector3(cos(ang) * 42.0, 0.0, sin(ang) * 42.0))
			else:
				_complete_mission(p, true)
				return

	if is_instance_valid(mission_label):
		mission_label.text = "" + str(active_mission["title"]) + " | " + str(int(maxf(mission_timer, 0.0))) + "s" + dist_txt

	if mission_timer <= 0.0:
		if mid == "police_escape":
			_complete_mission(p, true)
		else:
			_complete_mission(p, false)

func _complete_mission(p: Node3D, success: bool) -> void:
	var reward: int = int(active_mission.get("reward", 1000))
	var title: String = str(active_mission.get("title", "Mission"))
	active_mission = {}
	if is_instance_valid(mission_beacon):
		mission_beacon.queue_free()
		mission_beacon = null
	if is_instance_valid(mission_label):
		mission_label.visible = false
	var fun: Node = p.get("fun_manager")
	if is_instance_valid(fun):
		if success:
			if fun.has_method("add_cash"):
				fun.add_cash(reward)
			if fun.has_method("register_event"):
				fun.register_event("mission", reward, "Passed: " + title + " PASSED! +$" + str(reward))
			if p.has_method("rpc_clear_stars"):
				p.rpc("rpc_clear_stars")
		else:
			if fun.has_method("show_popup"):
				fun.show_popup("Mission Failed: " + title, Color(1.0, 0.28, 0.25))
