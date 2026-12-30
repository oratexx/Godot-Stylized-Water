@tool
extends DirectionalLight3D

func _process(_delta):
	RenderingServer.global_shader_parameter_set("sundir", global_basis.z.normalized())
