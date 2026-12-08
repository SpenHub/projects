class_name Build
## Helpers for placeholder geometry.

static func mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.1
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

const BOWL_STEPS := 96

## Bowl outline: distance from the centre to the lip. Lobes make the hips.
static func bowl_radius(b: Dictionary, angle: float) -> float:
	return b.r * (1.0 + b.amp * cos(b.lobes * (angle - b.turn)))

## Height d metres in from the lip: a round wall that ends 70 degrees steep.
static func bowl_height(b: Dictionary, d: float) -> float:
	var steep := deg_to_rad(70)
	var curve: float = b.depth / (1.0 - cos(steep))
	var x := clampf(curve * sin(steep) - d, 0, curve * sin(steep))
	return -b.depth + curve - sqrt(curve * curve - x * x)

## Sunken bowl plus the square of deck around it (half-width b.half).
static func bowl(parent: Node3D, b: Dictionary, c: Color, deck: Color) -> void:
	var steep := deg_to_rad(70)
	var curve: float = b.depth / (1.0 - cos(steep))
	var body := StaticBody3D.new()
	body.position = b.pos
	parent.add_child(body)
	var rings: Array = []
	for k in 13: # deck square, lip, 10 steps of wall, centre
		var ring := PackedVector3Array()
		for i in BOWL_STEPS + 1:
			var a := TAU * i / BOWL_STEPS
			var dir := Vector3(cos(a), 0, sin(a))
			if k == 0:
				ring.append(dir * (b.half / maxf(absf(dir.x), absf(dir.z))))
			elif k == 12:
				ring.append(Vector3(0, -b.depth, 0))
			else:
				var slope := steep * (1.0 - (k - 1) / 10.0)
				var d := curve * (sin(steep) - sin(slope))
				ring.append(dir * (bowl_radius(b, a) - d) + Vector3(0, -b.depth + curve * (1.0 - cos(slope)), 0))
		rings.append(ring)
	var faces := PackedVector3Array()
	for part in [[0, 1, deck], [1, 12, c]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(part[0], part[1]):
			for i in BOWL_STEPS:
				var p: Array = [rings[k][i], rings[k][i + 1], rings[k + 1][i + 1], rings[k + 1][i]]
				for j in ([0, 1, 2] if k == 11 else [0, 1, 2, 0, 2, 3]):
					st.add_vertex(p[j])
					faces.append(p[j])
		st.generate_normals()
		var m := mesh(body, st.commit(), part[2])
		(m.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	# Painted depth rings make the curve readable at speed.
	for k in [4, 8]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_LINES)
		for i in BOWL_STEPS:
			st.add_vertex(rings[k][i] + Vector3.UP * 0.04)
			st.add_vertex(rings[k][i + 1] + Vector3.UP * 0.04)
		mesh(body, st.commit(), Color("e8f4ff"), Vector3.ZERO, 0.3)
	var shape := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.backface_collision = true
	tri.set_faces(faces)
	shape.shape = tri
	body.add_child(shape)
