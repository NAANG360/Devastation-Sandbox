extends Node3D

var check_timer: float = 0.0

func _ready():
	visible = false
	call_deferred("build_collision")

func build_collision():
	var all_meshes = find_children("*", "MeshInstance3D", true, false)
	var count := 0
	for mesh in all_meshes:
		if not is_instance_valid(mesh) or not mesh.mesh:
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.create_trimesh_collision()
		count += 1
		if count % 12 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return
	print("Kamui floor is solid! Physics applied to ", count, " meshes.")

func _process(delta: float):
	check_timer -= delta
	if check_timer > 0.0: return
	check_timer = 0.5
	var cam := get_viewport().get_camera_3d()
	if cam:
		visible = (cam.global_position.y < -2000.0)
