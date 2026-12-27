class_name WorldBossEntity
extends CharacterBody3D

var boss_key: String = ""
var boss_title: String = "WORLD BOSS"
var max_hp: float = 8000.0
var hp: float = 8000.0
var move_speed: float = 8.5
var base_dmg: float = 55.0
var glow_col: Color = Color(1.0, 0.1, 0.1)
var phase2: bool = false
var attack_cd: float = 2.0
var special_cd: float = 4.5
var gravity: float = 20.0
var visual_rig: Node3D = null
var anim_t: float = 0.0

func take_damage(amount: float) -> void:
	take_damage_at(amount, global_position)

func take_damage_at(amount: float, _hit_pos: Vector3) -> void:
	var mult: float = 0.72 if phase2 else 1.0
	hp = maxf(0.0, hp - amount * mult)
	if not phase2 and hp <= max_hp * 0.5 and hp > 0.0:
		phase2 = true
		move_speed *= 1.38
		base_dmg *= 1.35
		_shockwave(14.0, 45.0)
	if hp <= 0.0:
		_shockwave(22.0, 0.0)
		var inv: Node = get_node_or_null("/root/InventoryManager")
		if is_instance_valid(inv) and inv.has_method("grant_boss_loot"):
			var loot_txt: String = str(inv.call("grant_boss_loot", boss_key))
			for p in get_tree().get_nodes_in_group("player"):
				if is_instance_valid(p) and p.is_multiplayer_authority():
					var fm: Variant = p.get("fun_manager")
					if is_instance_valid(fm) and (fm as Node).has_method("show_popup"):
						(fm as Node).call("show_popup", "BOSS SLAIN! LOOT: " + loot_txt, Color(1.0, 0.85, 0.22))
					break
		queue_free()

func _physics_process(delta: float) -> void:
	if not is_on_floor() and boss_key != "abyssal_seraph":
		velocity.y -= gravity * delta
	var target := _find_nearest_player()
	if not is_instance_valid(target):
		anim_t += delta * (4.8 if phase2 else 3.2)
	if is_instance_valid(visual_rig):
		var ll := visual_rig.get_node_or_null("LegL") as Node3D
		var lr := visual_rig.get_node_or_null("LegR") as Node3D
		var torso := visual_rig.get_node_or_null("Torso") as Node3D
		var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.5
		var sw: float = sin(anim_t) * (0.55 if moving else 0.08)
		if ll: ll.rotation.x = sw
		if lr: lr.rotation.x = -sw
		if torso:
			var al := torso.get_node_or_null("ArmL") as Node3D
			var ar := torso.get_node_or_null("ArmR") as Node3D
			if al: al.rotation.x = -sw * 0.7
			if ar: ar.rotation.x = sw * 0.7 - (0.35 if phase2 else 0.0)
	move_and_slide()
		return
	var to_p := target.global_position - global_position
	var horiz := Vector3(to_p.x, 0.0, to_p.z)
	var dist := horiz.length()
	if dist > 0.25:
		var dir := horiz / dist
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		var look_t := Vector3(target.global_position.x, global_position.y, target.global_position.z)
		if global_position.distance_to(look_t) > 0.1:
			look_at(look_t, Vector3.UP)
	if boss_key == "abyssal_seraph":
		var hover_y: float = target.global_position.y + 4.5 + sin(float(Time.get_ticks_msec()) * 0.003) * 1.2
		velocity.y = (hover_y - global_position.y) * 3.0

	attack_cd -= delta
	special_cd -= delta
	if dist < 4.2 and attack_cd <= 0.0:
		attack_cd = 1.15 if phase2 else 1.7
		var knock := (to_p.normalized() * 18.0) + Vector3(0.0, 9.0, 0.0)
		if target.has_method("take_damage"):
			target.take_damage(base_dmg)
		if target.has_method("rpc_trigger_ragdoll"):
			target.rpc("rpc_trigger_ragdoll", knock)

	if special_cd <= 0.0:
		special_cd = 3.2 if phase2 else 5.2
		if boss_key == "hollow_sovereign" and dist < 48.0:
			var behind := target.global_position + target.global_transform.basis.z * 3.2
			global_position = Vector3(behind.x, target.global_position.y + 0.5, behind.z)
			_shockwave(9.5, base_dmg * 0.85)
		elif boss_key == "crimson_butcher" and dist > 0.2:
			velocity += horiz.normalized() * 26.0
			_shockwave(11.0, base_dmg)
		elif boss_key == "abyssal_seraph":
			_fire_void_orb(target.global_position)
		elif boss_key == "ashen_juggernaut":
			_drop_meteor(target.global_position)
	move_and_slide()

func _find_nearest_player() -> Node3D:
	var best: Node3D = null
	var best_d: float = 95.0
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p is Node3D:
			var d := global_position.distance_to((p as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = p as Node3D
	return best

func _shockwave(rad: float, dmg: float) -> void:
	var world := get_tree().current_scene
	if not is_instance_valid(world):
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 1.2
	tm.rings = 12
	tm.ring_segments = 6
	ring.mesh = tm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.85)
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = 3.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	world.add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.5, 0.0)
	var tw := world.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(rad, 1.2, rad), 0.38)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tw.chain().tween_callback(ring.queue_free)
	if dmg > 0.0:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and p is Node3D and (p as Node3D).global_position.distance_to(global_position) <= rad:
				var push := ((p as Node3D).global_position - global_position).normalized() * 20.0 + Vector3(0.0, 11.0, 0.0)
				if p.has_method("take_damage"):
					p.take_damage(dmg)
				if p.has_method("rpc_trigger_ragdoll"):
					p.rpc("rpc_trigger_ragdoll", push)

func _fire_void_orb(target_pos: Vector3) -> void:
	var world := get_tree().current_scene
	if not is_instance_valid(world):
		return
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.85
	sm.height = 1.7
	sm.radial_segments = 8
	sm.rings = 6
	orb.mesh = sm
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glow_col
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb.material_override = mat
	world.add_child(orb)
	orb.global_position = global_position + Vector3(0.0, 3.2, 0.0)
	var tw := world.create_tween()
	tw.tween_property(orb, "global_position", target_pos, 0.65)
	tw.tween_callback(func():
		if is_instance_valid(orb):
			orb.queue_free()
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and p is Node3D and (p as Node3D).global_position.distance_to(target_pos) <= 7.5:
				if p.has_method("take_damage"):
					p.take_damage(base_dmg)
				if p.has_method("rpc_trigger_ragdoll"):
					p.rpc("rpc_trigger_ragdoll", Vector3(0.0, 14.0, 0.0))
	)

func _drop_meteor(target_pos: Vector3) -> void:
	var world := get_tree().current_scene
	if not is_instance_valid(world):
		return
	var met := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.8
	sm.height = 3.6
	sm.radial_segments = 8
	sm.rings = 6
	met.mesh = sm
	met.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.34, 0.06)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.08)
	mat.emission_energy_multiplier = 4.2
	met.material_override = mat
	world.add_child(met)
	met.global_position = target_pos + Vector3(0.0, 34.0, 0.0)
	var tw := world.create_tween()
	tw.tween_property(met, "global_position", target_pos, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(met):
			met.queue_free()
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and p is Node3D and (p as Node3D).global_position.distance_to(target_pos) <= 10.5:
				if p.has_method("take_damage"):
					p.take_damage(base_dmg * 1.1)
				if p.has_method("rpc_trigger_ragdoll"):
					p.rpc("rpc_trigger_ragdoll", Vector3(randf_range(-10.0, 10.0), 15.0, randf_range(-10.0, 10.0)))
	)
