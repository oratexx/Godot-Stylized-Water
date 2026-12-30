@tool
extends Node3D

@export var material: Material:
	set(v):
		material = v
		build()

func _ready():
	build()

func build():
	if not is_inside_tree():
		return
	for c in get_children(true):
		if c is MeshInstance3D:
			c.free()

	add_part(Vector2(300, 300), 0, 0, 200)
	add_part(Vector2(1000, 350), 0, -325, 0)
	add_part(Vector2(1000, 350), 0, 325, 0)
	add_part(Vector2(350, 300), -325, 0, 0)
	add_part(Vector2(350, 300), 325, 0, 0)

func add_part(size: Vector2, x: float, z: float, sub: int):
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = sub
	plane.subdivide_depth = sub
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(x, 0, z)
	mi.material_override = material
	mi.extra_cull_margin = 2.0
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
