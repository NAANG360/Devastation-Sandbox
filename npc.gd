extends CharacterBody3D

@export var model_faces_backwards: bool = false

var health: float = 100.0
var walk_speed: float = 3.0
var run_speed: float = 8.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var state: String = "IDLE"
var target_pos: Vector3
var state_timer: float = 0.0

var traffic_manager: Node = null
var current_fp_idx: int = -1
var prev_fp_idx: int = -1

@onready var start_pos: Vector3 = global_position
var anim: AnimationPlayer

var idle_anim_name: String = "Animation"
var walk_anim_name: String = "walk"
var chat_label: Label3D = null
const PANIC_LINES := [
	"Hey, watch it!", "Whoa, chill out!", "Call the cops!", "Not again!",
	"Wrong guy, man!", "Hey, I just bought this jacket!", "Get out of here!",
	"Are you crazy?!", "Somebody stop him!", "My back!"
]
const IDLE_LINES := [
	"Nice day out.", "Thinking about WacDonald's.", "Need a chai break.",
	"Traffic is wild today.", "Rent keeps going up.", "Heading to the 24/7 Mart.",
	"Phone's at 2 percent.", "Heard there's a shrine nearby.", "Anyone seen a cab?"
]
const NEAR_PLAYER_LINES := [
	"What's up.", "Watch where you're going.", "Don't start anything.",
	"You look like trouble.", "Gun Store's down the block.", "Nice day for a walk."
]
const CAR_NEAR_LINES := [
	"Watch the road!", "I'm walking here!", "Slow down!", "Nice car, man.", "Easy on the gas!"
]
const OVERDRIVE_LINES := [
	"What is happening to him?!", "Stay back!", "He's moving too fast!"
]
const WANTED_LINES := [
	"Cops are right behind him!", "I didn't see anything.", "Get off the street!"
]

static var _alt_worker_scene: PackedScene = null
static var _alt_worker_checked: bool = false
static var _active_bubbles: int = 0

var dialogue_cooldown: float = 0.0
var bubble_hide_timer: float = 0.0
var react_timer: float = 0.0
var npc_archetype: String = ""
var bubble_sprite: Sprite3D = null
var bubble_vp: SubViewport = null
var bubble_label: Label = null
var bubble_showing: bool = false

func _ready():
	anim = find_child("AnimationPlayer", true, false)
	if get_tree().current_scene:
		traffic_manager = get_tree().current_scene.find_child("TrafficManager", true, false)
	_apply_random_npc_style()
	dialogue_cooldown = randf_range(1.5, 5.0)
	pick_new_wander_target()

func _physics_process(delta: float):
	if not is_on_floor():
		velocity.y -= gravity * delta

	if state == "DEAD":
		move_and_slide()
		return

	state_timer -= delta
	if dialogue_cooldown > 0.0:
		dialogue_cooldown -= delta
	if bubble_showing:
		bubble_hide_timer -= delta
		if bubble_hide_timer <= 0.0:
			_hide_bubble()
	react_timer -= delta
	if react_timer <= 0.0:
		react_timer = 2.0
		_check_world_reactions()

	if state == "IDLE":
		velocity.x = move_toward(velocity.x, 0.0, walk_speed)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed)
		if anim and anim.current_animation != idle_anim_name: anim.play(idle_anim_name)
		if state_timer <= 0.0: pick_new_wander_target()

	elif state == "WANDER":
		var dir: Vector3 = global_position.direction_to(target_pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()

		if is_on_wall():
			var wall_normal: Vector3 = get_wall_normal()
			dir = (dir + wall_normal).normalized()
			if state_timer < 6.0: pick_new_wander_target()

		velocity.x = dir.x * walk_speed
		velocity.z = dir.z * walk_speed
		if anim and anim.current_animation != walk_anim_name: anim.play(walk_anim_name)

		if Vector2(velocity.x, velocity.z).length() > 0.1:
			var look_dir: Vector3 = -velocity if model_faces_backwards else velocity
			var look_target: Vector3 = global_position + look_dir
			look_target.y = global_position.y
			if global_position.distance_to(look_target) > 0.05:
				look_at(look_target, Vector3.UP)

		var horiz_dist: float = Vector2(global_position.x - target_pos.x, global_position.z - target_pos.z).length()
		if horiz_dist < 1.6 or state_timer <= 0.0:
			# Brief pause occasionally on footpath, otherwise keep walking smoothly
			if randf() < 0.25:
				state = "IDLE"
				state_timer = randf_range(1.2, 3.0)
			else:
				pick_new_wander_target()

	elif state == "FLEE":
		var dir: Vector3 = global_position.direction_to(target_pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()

		if is_on_wall():
			var wall_normal: Vector3 = get_wall_normal()
			dir = (dir + wall_normal * 2.0).normalized()

		velocity.x = dir.x * run_speed
		velocity.z = dir.z * run_speed

		if anim:
			if anim.current_animation != walk_anim_name: anim.play(walk_anim_name)
			anim.speed_scale = 1.5

		if Vector2(velocity.x, velocity.z).length() > 0.1:
			var look_dir: Vector3 = -velocity if model_faces_backwards else velocity
			var look_target: Vector3 = global_position + look_dir
			look_target.y = global_position.y
			if global_position.distance_to(look_target) > 0.05:
				look_at(look_target, Vector3.UP)

		if state_timer <= 0.0:
			if anim: anim.speed_scale = 1.0
			state = "WANDER"
			pick_new_wander_target()

	move_and_slide()

func pick_new_wander_target():
	state = "WANDER"
	state_timer = randf_range(6.0, 12.0)

	if not is_instance_valid(traffic_manager) and get_tree().current_scene:
		traffic_manager = get_tree().current_scene.find_child("TrafficManager", true, false)

	# 92% of the time: stick strictly to the footpath graph! Very rarely (~8%) wander slightly off
	if is_instance_valid(traffic_manager) and traffic_manager.has_method("has_footpaths") and traffic_manager.has_footpaths():
		if randf() < 0.92:
			if current_fp_idx < 0:
				current_fp_idx = traffic_manager.get_nearest_footpath_waypoint(global_position)
			var next_idx: int = traffic_manager.get_next_footpath_waypoint(current_fp_idx, prev_fp_idx)
			if next_idx >= 0:
				prev_fp_idx = current_fp_idx
				current_fp_idx = next_idx
				target_pos = traffic_manager.get_footpath_pos(current_fp_idx) + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
				return
		else:
			# Rare slight wander off footpath, then snap back next cycle
			current_fp_idx = -1
			target_pos = global_position + Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(-6.0, 6.0))
			state_timer = randf_range(2.5, 4.5)
			return

	# Fallback if no footpath waypoints exist on this map
	var rand_x: float = randf_range(-10.0, 10.0)
	var rand_z: float = randf_range(-10.0, 10.0)
	target_pos = start_pos + Vector3(rand_x, 0.0, rand_z)

func _find_closest_player() -> Node3D:
	if not get_tree().current_scene:
		return null
	var closest_player: Node3D = null
	var min_dist: float = 999.0
	var all_nodes: Array[Node] = get_tree().current_scene.find_children("*", "CharacterBody3D", true, false)
	for node in all_nodes:
		if node is CharacterBody3D and node.name.is_valid_int() and node.has_method("rpc_add_star"):
			var ref_pos: Vector3 = (node as Node3D).global_position
			var car_obj = node.get("current_car")
			if is_instance_valid(car_obj) and car_obj is Node3D:
				ref_pos = (car_obj as Node3D).global_position
			var dist: float = global_position.distance_to(ref_pos)
			if dist < min_dist:
				min_dist = dist
				closest_player = node as Node3D
	return closest_player

func take_damage(amount: float):
	if state == "DEAD": return
	health -= amount
	if health <= 0.0:
		die()
		return

	state = "FLEE"
	state_timer = 4.0
	_say_quip(PANIC_LINES[randi() % PANIC_LINES.size()])

	var closest_player: Node3D = _find_closest_player()
	if closest_player:
		var ref_pos: Vector3 = closest_player.global_position
		var car_obj = closest_player.get("current_car")
		if is_instance_valid(car_obj) and car_obj is Node3D:
			ref_pos = (car_obj as Node3D).global_position
		var flee_dir: Vector3 = ref_pos.direction_to(global_position)
		flee_dir.y = 0.0
		target_pos = global_position + (flee_dir.normalized() * 20.0)
	else:
		pick_new_wander_target()

func die():
	if state == "DEAD": return
	state = "DEAD"
	velocity = Vector3.ZERO
	if anim: anim.stop()

	var col = get_node_or_null("CollisionShape3D")
	if col: col.set_deferred("disabled", true)

	# Arcade flyback launch!
	var fly_dir: Vector3 = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	var closest_p: Node3D = _find_closest_player()
	if is_instance_valid(closest_p):
		var away: Vector3 = global_position - closest_p.global_position
		away.y = 0.0
		if away.length() > 0.1:
			fly_dir = away.normalized()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", global_position + fly_dir * 4.5 + Vector3(0.0, 1.6, 0.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation_degrees:x", 90.0, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "rotation_degrees:y", rotation_degrees.y + randf_range(-180.0, 180.0), 0.35)

	if is_instance_valid(closest_p):
		var fun = closest_p.get("fun_manager")
		if is_instance_valid(fun) and fun.has_method("register_event"):
			fun.register_event("kill", 100, "👊 KNOCKOUT!")
			fun.flash_hitmarker(true)

	if is_multiplayer_authority():
		if is_instance_valid(closest_p):
			closest_p.rpc("rpc_add_star")

	if is_inside_tree():
		await get_tree().create_timer(4.0).timeout
	queue_free()

func _exit_tree():
	if bubble_showing:
		bubble_showing = false
		_active_bubbles = maxi(0, _active_bubbles - 1)

func _apply_random_npc_style():
	# Keep natural textures (no neon plastic overrides). Use alternate model for ~30% of NPCs
	# and subtle grounded matte accessories for the rest.
	var scale_var: float = randf_range(0.95, 1.07)
	scale = Vector3(scale_var, scale_var, scale_var)

	if not _alt_worker_checked:
		_alt_worker_checked = true
		if ResourceLoader.exists("res://SD Macross Factory Worker.glb"):
			_alt_worker_scene = load("res://SD Macross Factory Worker.glb") as PackedScene

	if _alt_worker_scene != null and randf() < 0.30:
		# Swap visual to the Factory Worker 3D model already in the project!
		for c in get_children():
			if c is Node3D and not (c is CollisionShape3D):
				c.visible = false
		var alt_node: Node3D = _alt_worker_scene.instantiate() as Node3D
		if is_instance_valid(alt_node):
			alt_node.name = "AltNPCModel"
			add_child(alt_node)
			var alt_anim = alt_node.find_child("AnimationPlayer", true, false)
			if alt_anim is AnimationPlayer:
				anim = alt_anim as AnimationPlayer
		npc_archetype = "Worker"
		return

	# Subtle, realistic matte accessories (charcoal, navy, olive, khaki, burgundy) — NEVER neon!
	var styles: Array[Dictionary] = [
		{"name": "Cap", "hat": "cap", "col": Color(0.16, 0.22, 0.34), "pack": false},
		{"name": "Beanie", "hat": "beanie", "col": Color(0.22, 0.22, 0.24), "pack": true},
		{"name": "Commuter", "hat": "none", "col": Color(0.28, 0.32, 0.24), "pack": true},
		{"name": "Street", "hat": "cap", "col": Color(0.42, 0.16, 0.16), "pack": false},
		{"name": "Casual", "hat": "none", "col": Color(0.52, 0.46, 0.36), "pack": false}
	]
	var st: Dictionary = styles[randi() % styles.size()]
	npc_archetype = str(st["name"])
	var col: Color = st["col"] as Color
	var hat_type: String = str(st["hat"])

	if hat_type == "cap" or hat_type == "beanie":
		var hat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.12, 0.36) if hat_type == "cap" else Vector3(0.32, 0.16, 0.32)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.88
		bm.material = mat
		hat.mesh = bm
		hat.position = Vector3(0.0, 1.82, 0.0)
		hat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hat.visibility_range_end = 75.0
		add_child(hat)

	if bool(st["pack"]):
		var pack := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.34, 0.42, 0.18)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = col.darkened(0.18)
		pmat.roughness = 0.9
		pm.material = pmat
		pack.mesh = pm
		pack.position = Vector3(0.0, 1.22, 0.24)
		pack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pack.visibility_range_end = 75.0
		add_child(pack)

func _check_world_reactions():
	if state == "DEAD" or dialogue_cooldown > 0.0:
		return
	var p: Node3D = _find_closest_player()
	if not is_instance_valid(p):
		return
	var ref_pos: Vector3 = p.global_position
	var cur_car = p.get("current_car")
	var in_car: bool = is_instance_valid(cur_car) and cur_car is Node3D
	if in_car:
		ref_pos = (cur_car as Node3D).global_position
	var dist: float = global_position.distance_to(ref_pos)
	if dist > 18.0:
		if bubble_showing:
			_hide_bubble()
		return

	var fun = p.get("fun_manager")
	var is_od: bool = is_instance_valid(fun) and bool(fun.get("is_overdrive"))
	var stars: int = int(p.get("wanted_level")) if "wanted_level" in p else 0

	if is_od and dist < 16.0:
		_say_quip(OVERDRIVE_LINES[randi() % OVERDRIVE_LINES.size()])
		dialogue_cooldown = 8.0
	elif stars >= 2 and dist < 16.0:
		_say_quip(WANTED_LINES[randi() % WANTED_LINES.size()])
		dialogue_cooldown = 8.0
	elif in_car and dist < 11.0:
		_say_quip(CAR_NEAR_LINES[randi() % CAR_NEAR_LINES.size()])
		dialogue_cooldown = 7.5
	elif dist < 6.5:
		_say_quip(NEAR_PLAYER_LINES[randi() % NEAR_PLAYER_LINES.size()])
		dialogue_cooldown = 9.0
	elif dist < 15.0 and randf() < 0.22:
		_say_quip(IDLE_LINES[randi() % IDLE_LINES.size()])
		dialogue_cooldown = 11.0

func _ensure_speech_bubble():
	if is_instance_valid(bubble_sprite):
		return
	bubble_vp = SubViewport.new()
	bubble_vp.transparent_bg = true
	bubble_vp.size = Vector2i(360, 110)
	bubble_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(bubble_vp)

	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_theme_constant_override("separation", 0)
	bubble_vp.add_child(holder)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.97, 0.94, 0.97)
	sb.border_color = Color(0.12, 0.12, 0.14, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	holder.add_child(card)

	bubble_label = Label.new()
	bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_label.add_theme_font_size_override("font_size", 22)
	bubble_label.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	card.add_child(bubble_label)

	# Small speech bubble tail pointer
	var tail := Label.new()
	tail.text = "v"
	tail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tail.add_theme_font_size_override("font_size", 16)
	tail.add_theme_color_override("font_color", Color(0.12, 0.12, 0.14))
	holder.add_child(tail)

	bubble_sprite = Sprite3D.new()
	bubble_sprite.position = Vector3(0.0, 2.35, 0.0)
	bubble_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble_sprite.pixel_size = 0.0055
	bubble_sprite.no_depth_test = false
	bubble_sprite.texture = bubble_vp.get_texture()
	bubble_sprite.visible = false
	add_child(bubble_sprite)

func _hide_bubble():
	if bubble_showing:
		bubble_showing = false
		_active_bubbles = maxi(0, _active_bubbles - 1)
	if is_instance_valid(bubble_sprite):
		bubble_sprite.visible = false

func _say_quip(msg: String):
	if not bubble_showing and _active_bubbles >= 3:
		return
	_ensure_speech_bubble()
	if not is_instance_valid(bubble_label) or not is_instance_valid(bubble_sprite):
		return
	bubble_label.text = msg
	bubble_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	bubble_sprite.visible = true
	if not bubble_showing:
		bubble_showing = true
		_active_bubbles += 1
	bubble_hide_timer = 3.2

@rpc("any_peer", "call_local")
func rpc_force_teleport(dest: Vector3):
	global_position = dest
	velocity = Vector3.ZERO
