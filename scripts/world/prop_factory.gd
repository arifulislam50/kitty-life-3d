## Builds simple coloured 3D shapes (boxes, cylinders, spheres, roofs) and bigger props
## (houses, trees, fences). The whole world is made from these, so no 3D model files are needed.
## Every function returns the node it created, so callers can move or tweak it.
class_name PropFactory
extends RefCounted

static var _materials: Dictionary = {}


## One shared material per colour: fewer materials means faster drawing on phones.
static func mat(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX  # cheaper than per-pixel
		_materials[key] = m
	return _materials[key]


static func _add_mesh(parent: Node, mesh: Mesh, node_name: String, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_box_collider(mi: MeshInstance3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Collider"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	mi.add_child(body)


## A box. `pos` is the CENTRE of the box.
static func box(parent: Node, node_name: String, pos: Vector3, size: Vector3, color: Color, collide: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := _add_mesh(parent, mesh, node_name, pos, color)
	if collide:
		_add_box_collider(mi, size)
	return mi


## A cylinder standing upright. `pos` is the CENTRE.
static func cylinder(parent: Node, node_name: String, pos: Vector3, radius: float, height: float, color: Color, collide: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	var mi := _add_mesh(parent, mesh, node_name, pos, color)
	if collide:
		var body := StaticBody3D.new()
		body.name = "Collider"
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = height
		shape.shape = cyl
		body.add_child(shape)
		mi.add_child(body)
	return mi


static func sphere(parent: Node, node_name: String, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	return _add_mesh(parent, mesh, node_name, pos, color)


## A triangular prism, used for roofs. The ridge runs along the Z axis.
static func roof(parent: Node, node_name: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	return _add_mesh(parent, mesh, node_name, pos, color)


## A small house. `base` is the centre of the floor. The door faces +Z (rotate with `yaw_degrees`).
## Returns a Node3D holding everything, so the whole house can be moved or turned.
static func house(parent: Node, node_name: String, base: Vector3, size: Vector3, wall: Color, roof_color: Color, yaw_degrees: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = base
	root.rotation_degrees.y = yaw_degrees
	parent.add_child(root)

	box(root, "Walls", Vector3(0, size.y * 0.5, 0), size, wall, true)
	var roof_h: float = size.x * 0.32
	roof(root, "Roof", Vector3(0, size.y + roof_h * 0.5, 0), Vector3(size.x + 0.8, roof_h, size.z + 0.8), roof_color)
	# door and windows sit slightly in front of the wall (+Z side)
	var front: float = size.z * 0.5 + 0.03
	box(root, "Door", Vector3(0, 0.9, front), Vector3(1.1, 1.8, 0.1), GameConfig.WOOD_DARK)
	box(root, "WindowL", Vector3(-size.x * 0.3, size.y * 0.6, front), Vector3(1.0, 1.0, 0.1), Color(0.65, 0.88, 0.98))
	box(root, "WindowR", Vector3(size.x * 0.3, size.y * 0.6, front), Vector3(1.0, 1.0, 0.1), Color(0.65, 0.88, 0.98))
	return root


## A text sign floating above a building, e.g. "PET SHOP".
static func sign_label(parent: Node, text: String, pos: Vector3, color: Color = Color(1, 1, 1)) -> Label3D:
	var l := Label3D.new()
	l.name = "Sign_" + text.replace(" ", "")
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.012
	l.modulate = color
	l.outline_size = 24
	l.outline_modulate = Color(0.15, 0.1, 0.1)
	l.position = pos
	l.double_sided = true
	parent.add_child(l)
	return l


## A single tree (trunk + two stacked leaf blobs). Used near the house; the forest uses MultiMesh instead.
static func tree(parent: Node, node_name: String, pos: Vector3, height: float = 5.0) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	parent.add_child(root)
	cylinder(root, "Trunk", Vector3(0, height * 0.25, 0), 0.35, height * 0.5, GameConfig.WOOD, true)
	sphere(root, "LeavesLow", Vector3(0, height * 0.62, 0), height * 0.34, GameConfig.LEAF)
	sphere(root, "LeavesTop", Vector3(0, height * 0.85, 0), height * 0.24, GameConfig.LEAF_DARK)
	return root


## Many copies of one mesh drawn in a single draw call (very cheap on phones).
## `transforms` is an Array of Transform3D.
static func multi(parent: Node, node_name: String, mesh: Mesh, color: Color, transforms: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat(color)
	parent.add_child(mmi)
	return mmi
