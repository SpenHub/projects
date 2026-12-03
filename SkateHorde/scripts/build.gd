class_name Build
## Helpers for placeholder geometry.

static func mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if glow > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

static func mesh(parent: Node3D, m: Mesh, c: Color, pos := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat(c, glow)
	i.position = pos
	parent.add_child(i)
	return i

static func box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	parent.add_child(b)
	var m := BoxMesh.new()
	m.size = size
	mesh(b, m, c)
	var s := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	s.shape = bs
	b.add_child(s)

## Wedge climbing toward local -Z, with its base centred on pos.
static func ramp(parent: Node3D, size: Vector3, pos: Vector3, yaw: float, c: Color) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = yaw
	parent.add_child(b)
	var x := size.x / 2
	var z := size.z / 2
	var p := PackedVector3Array([
		Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(-x, 0, -z),
		Vector3(x, 0, -z), Vector3(-x, size.y, -z), Vector3(x, size.y, -z)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 4, 5, 0, 5, 1, 2, 3, 5, 2, 5, 4, 0, 2, 4, 1, 5, 3]:
		st.add_vertex(p[i])
	st.generate_normals()
	var mi := mesh(b, st.commit(), c)
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var s := CollisionShape3D.new()
	var cs := ConvexPolygonShape3D.new()
	cs.points = p
	s.shape = cs
	b.add_child(s)
