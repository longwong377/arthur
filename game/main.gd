extends Node3D
func _ready():
	var p = ClassDB.instantiate("LampProbe")
	print("PROBE ", p.probe(), " renderer=", RenderingServer.get_current_rendering_method(), " dev=", RenderingServer.get_video_adapter_name())
	var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); add_child(m)
	var c := Camera3D.new(); add_child(c); c.look_at_from_position(Vector3(2,2,3), Vector3.ZERO)
	var l := DirectionalLight3D.new(); add_child(l); l.rotation = Vector3(-1,0.5,0)
	for i in 5: await get_tree().process_frame
	if OS.has_environment("SHOT"): get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
	if not OS.has_feature("web"): get_tree().quit()
