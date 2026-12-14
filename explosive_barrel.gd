class_name ExplosiveBarrel
extends StaticBody3D

var health: float = 20.0
var is_exploded: bool = false

func _ready():
	# Build lightweight red hazard barrel mesh (zero shadows for mobile FPS)
	var body_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 1.25
	cyl.radial_segments = 10
	cyl.rings = 1
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.92, 0.14, 0.1)
	red_mat.emission_enabled = true
	red_mat.emission = Color(0.55, 0.05, 0.02)
	red_mat.emission_energy_multiplier = 0.45
	cyl.material = red_mat
	body_mesh.mesh = cyl
	body_mesh.position = Vector3(0.0, 0.625, 0.0)
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body_mesh.visibility_range_end = 110.0
	add_child(body_mesh)

	var stripe := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.435
	scyl.bottom_radius = 0.435
	scyl.height = 0.24
	scyl.radial_segments = 10
	scyl.rings = 1
	var yel_mat := StandardMaterial3D.new()
	yel_mat.albedo_color = Color(1.0, 0.85, 0.08)
	yel_mat.emission_enabled = true
	yel_mat.emission = Color(1.0, 0.78, 0.05)
	yel_mat.emission_energy_multiplier = 0.7
	scyl.material = yel_mat
	stripe.mesh = scyl
	stripe.position = Vector3(0.0, 0.625, 0.0)
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stripe.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	stripe.visibility_range_end = 110.0
	add_child(stripe)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.46
	shape.height = 1.25
	col.shape = shape
	col.position = Vector3(0.0, 0.625, 0.0)
	add_child(col)

func take_damage(amount: float):
	if is_exploded:
		return
	health -= amount
	if health <= 0.0:
		explode()

func explode():
	if is_exploded:
		return
	is_exploded = true

	var boom_pos: Vector3 = global_position + Vector3(0.0, 0.7, 0.0)
	var parent_node: Node = get_parent()

	# Lightweight expanding fireball (MeshInstance3D instead of CSG for zero lag)
	if is_instance_valid(parent_node):
		var fireball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 10
		sm.rings = 6
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.45, 0.08, 0.92)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.32, 0.04)
		fmat.emission_energy_multiplier = 6.0
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = fmat
		fireball.mesh = sm
		fireball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_node.add_child(fireball)
		fireball.global_position = boom_pos
		fireball.scale = Vector3(0.5, 0.5, 0.5)
		var tw := fireball.create_tween().set_parallel(true)
		tw.tween_property(fireball, "scale", Vector3(7.5, 7.5, 7.5), 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(fmat, "albedo_color:a", 0.0, 0.28)
		tw.chain().tween_callback(fireball.queue_free)

	# Radial shockwave damage + launch (with staggered chain reactions!)
	var blast_radius: float = 10.5
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state:
		var shape_q := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = blast_radius
		shape_q.shape = sphere
		shape_q.transform = Transform3D(Basis.IDENTITY, boom_pos)
		shape_q.exclude = [self.get_rid()]
		var hits: Array[Dictionary] = space_state.intersect_shape(shape_q, 24)
		for h in hits:
			var col_obj = h.get("collider")
			if not is_instance_valid(col_obj) or col_obj == self:
				continue
			if col_obj is ExplosiveBarrel:
				var other_b: ExplosiveBarrel = col_obj as ExplosiveBarrel
				if not other_b.is_exploded and is_inside_tree():
					get_tree().create_timer(0.12).timeout.connect(func():
						if is_instance_valid(other_b):
							other_b.explode()
					)
				continue
			if col_obj is Node3D:
				var target_node: Node3D = col_obj as Node3D
				var dir: Vector3 = (target_node.global_position - boom_pos)
				dir.y = 0.0
				dir = dir.normalized() if dir.length() > 0.05 else Vector3(1, 0, 0)
				var launch: Vector3 = dir * 18.0 + Vector3(0.0, 12.0, 0.0)
				if col_obj is CharacterBody3D:
					(col_obj as CharacterBody3D).velocity += launch
				elif col_obj is RigidBody3D:
					var rb: RigidBody3D = col_obj as RigidBody3D
					rb.apply_central_impulse(launch * maxf(rb.mass, 1.0) * 1.4)
				if col_obj.has_method("take_damage"):
					col_obj.take_damage(220.0)

	# Award Chaos Score + screen shake
	if get_tree() and get_tree().current_scene:
		var fun: Node = get_tree().current_scene.find_child("SandboxFunManager", true, false)
		if is_instance_valid(fun) and fun.has_method("register_event"):
			fun.register_event("explosion", 150, "💥 BARREL BOOM!")
			fun.trigger_shake(0.35, 0.25)

	queue_free()
