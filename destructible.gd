extends StaticBody3D

var health: float = 1200.0
var max_health: float = 1200.0
var is_broken: bool = false
@onready var my_mesh: MeshInstance3D = get_parent() as MeshInstance3D

func take_damage_at(amount: float, _hit_pos: Vector3) -> void:
	take_damage(amount)

func take_damage(amount: float) -> void:
	if is_broken:
		return
	health -= amount
	# Quick hit shake / flash feedback
	if is_instance_valid(my_mesh) and health > 0.0:
		var orig := my_mesh.position
		var tw := create_tween()
		tw.tween_property(my_mesh, "position", orig + Vector3(randf_range(-0.08, 0.08), 0.0, randf_range(-0.08, 0.08)), 0.04)
		tw.tween_property(my_mesh, "position", orig, 0.05)
	if health <= 0.0:
		is_broken = true
		_shatter()

func TakeDamage(amount: float) -> void:
	take_damage(amount)

func _shatter() -> void:
	if not is_instance_valid(my_mesh) or not my_mesh.mesh:
		return
	if not get_tree() or not get_tree().current_scene:
		return

	var mat: Material = null
	if my_mesh.mesh and my_mesh.mesh.get_surface_count() > 0:
		mat = my_mesh.mesh.surface_get_material(0)
	if not mat and my_mesh.get_active_material(0):
		mat = my_mesh.get_active_material(0)

	var aabb: AABB = my_mesh.mesh.get_aabb()
	var global_center: Vector3 = my_mesh.to_global(aabb.get_center())
	var world: Node = get_tree().current_scene

	# Dust cloud puff
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = clampf(aabb.size.length() * 0.25, 1.2, 6.0)
	sm.height = sm.radius * 2.0
	puff.mesh = sm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.82, 0.78, 0.72, 0.72)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material_override = pmat
	world.add_child(puff)
	puff.global_position = global_center
	var ptw := world.create_tween().set_parallel(true)
	ptw.tween_property(puff, "scale", Vector3(2.4, 2.4, 2.4), 0.55)
	ptw.tween_property(pmat, "albedo_color:a", 0.0, 0.55)
	ptw.chain().tween_callback(puff.queue_free)

	# Spawn 5 tumbling rubble chunks
	var chunk_size: Vector3 = (aabb.size * 0.35).clamp(Vector3(0.35, 0.35, 0.35), Vector3(3.2, 3.2, 3.2))
	for _i in range(3):
		var chunk := RigidBody3D.new()
		chunk.mass = 18.0
		chunk.add_to_group("temp_debris")
		var chunk_mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = chunk_size
		chunk_mesh.mesh = bm
		chunk_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mat:
			chunk_mesh.material_override = mat
		var coll := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = chunk_size
		coll.shape = shape
		chunk.add_child(chunk_mesh)
		chunk.add_child(coll)
		world.add_child(chunk)
		chunk.global_position = global_center + Vector3(randf_range(-1.5, 1.5), randf_range(0.0, 2.5), randf_range(-1.5, 1.5))
		chunk.apply_central_impulse(Vector3(randf_range(-12.0, 12.0), randf_range(10.0, 26.0), randf_range(-12.0, 12.0)) * chunk.mass)
		chunk.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
		get_tree().create_timer(4.5).timeout.connect(func():
			if is_instance_valid(chunk):
				chunk.queue_free()
		)

	# Notify local player fun_manager for chaos points
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			var fm: Node = p.get("fun_manager")
			if is_instance_valid(fm) and fm.has_method("register_event"):
				fm.register_event("demolition", 250, "Building destroyed")
			break

	var inv: Node = get_node_or_null("/root/InventoryManager")
	if is_instance_valid(inv) and inv.has_method("add_item"):
		var nm: String = str(my_mesh.name).to_lower()
		var drop_id: String = "stone"
		var drop_cnt: int = randi_range(1, 3)
		if "tree" in nm or "trunk" in nm or "wood" in nm or "log" in nm or "bench" in nm:
			drop_id = "wood"
		elif "pole" in nm or "lamp" in nm or "sign" in nm or "car" in nm or "metal" in nm or "fence" in nm:
			drop_id = "iron"
		elif randi() % 8 == 0:
			drop_id = "crystal"
			drop_cnt = 1
		inv.call("add_item", drop_id, drop_cnt)
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and p.is_multiplayer_authority():
				var fm: Variant = p.get("fun_manager")
				if is_instance_valid(fm) and (fm as Node).has_method("show_popup"):
					(fm as Node).call("show_popup", "+%d %s" % [drop_cnt, drop_id.to_upper()], Color(0.75, 0.92, 0.65))
				break

	my_mesh.queue_free()
