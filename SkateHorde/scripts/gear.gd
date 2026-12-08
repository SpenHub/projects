extends RefCounted
## What each item looks like on the skater. Every item in items.gd has a row here.
## id: [where it sits, shape, colour, position, size]
## Where: "chest" (moves with the torso), "hips" or "board". Shapes: box, ball, tube, cone, ring.

const GOLD := Color("f2c14e")
const RED := Color("d9483b")
const GREEN := Color("6fbf5f")
const BLUE := Color("5aa9d6")
const WHITE := Color("f4f0e6")
const DARK := Color("3a3a42")
const PURPLE := Color("a06fd0")

const PARTS := {
	"crit": ["board", "ring", GOLD, Vector3(0, 0.08, -0.5), Vector3(0.3, 0.3, 0.3)],
	"rate": ["board", "ring", BLUE, Vector3(0, -0.1, 0.5), Vector3(0.4, 0.4, 0.4)],
	"bandaid": ["chest", "box", Color("e8b88a"), Vector3(-0.19, 0.4, 0), Vector3(0.06, 0.12, 0.3)],
	"block": ["chest", "box", WHITE, Vector3(0, 0.78, -0.17), Vector3(0.16, 0.06, 0.06)],
	"magnet": ["board", "box", RED, Vector3(0, -0.12, 0), Vector3(0.36, 0.1, 0.3)],
	"bomb": ["chest", "ball", DARK, Vector3(0.24, 0.1, 0.1), Vector3(0.22, 0.22, 0.22)],
	"penny": ["chest", "tube", Color("b87333"), Vector3(0, 0.45, -0.22), Vector3(0.16, 0.05, 0.16)],
	"piggy": ["hips", "ball", Color("f0a0b0"), Vector3(0.26, 0.05, 0), Vector3(0.26, 0.22, 0.32)],
	"coupon": ["hips", "box", Color("fff2a8"), Vector3(-0.24, 0.05, 0.1), Vector3(0.04, 0.22, 0.18)],
	"shades": ["chest", "box", Color("1a1a1a"), Vector3(0, 0.89, -0.16), Vector3(0.34, 0.09, 0.08)],
	"energy": ["chest", "tube", Color("4ee06a"), Vector3(0.22, 0.25, 0.16), Vector3(0.14, 0.26, 0.14)],
	"burrito": ["chest", "tube", Color("d8b070"), Vector3(-0.24, 0.15, 0.12), Vector3(0.16, 0.32, 0.16)],
	"bully": ["chest", "box", RED, Vector3(0.2, 0.4, 0), Vector3(0.05, 0.2, 0.2)],
	"key": ["hips", "tube", GOLD, Vector3(0.24, -0.08, -0.1), Vector3(0.06, 0.26, 0.06)],
	"laces": ["board", "box", GOLD, Vector3(0, 0.07, 0.2), Vector3(0.3, 0.06, 0.1)],
	"thorns": ["hips", "cone", Color("c0c0c8"), Vector3(0, 0.02, 0.26), Vector3(0.3, 0.3, 0.3)],
	"elbow": ["chest", "ball", DARK, Vector3(0, 0.4, 0.3), Vector3(0.22, 0.22, 0.22)],
	"nail": ["board", "cone", Color("8a4b2a"), Vector3(0, 0.1, -0.78), Vector3(0.14, 0.3, 0.14)],
	"slush": ["chest", "cone", BLUE, Vector3(-0.24, 0.3, -0.14), Vector3(0.2, 0.3, 0.2)],
	"wallet": ["hips", "ring", GOLD, Vector3(-0.2, -0.05, -0.1), Vector3(0.3, 0.3, 0.3)],
	"clover": ["chest", "ball", GREEN, Vector3(0, 1.1, 0), Vector3(0.24, 0.12, 0.24)],
	"streak": ["chest", "cone", Color("ff8a2a"), Vector3(0, 1.2, 0.1), Vector3(0.22, 0.4, 0.22)],
	"dice": ["hips", "box", WHITE, Vector3(0.26, 0.1, 0.18), Vector3(0.18, 0.18, 0.18)],
	"boom": ["chest", "tube", Color("e05a9a"), Vector3(-0.22, 0.3, 0.2), Vector3(0.14, 0.36, 0.14)],
	"chain": ["chest", "ring", Color("8fe8ff"), Vector3(0, 0.35, 0), Vector3(0.6, 0.6, 0.6)],
	"juice": ["chest", "box", Color("ff9a3c"), Vector3(0.22, 0.2, -0.18), Vector3(0.14, 0.24, 0.12)],
	"fire": ["board", "cone", Color("ff6a1a"), Vector3(0, 0.0, 0.82), Vector3(0.36, 0.4, 0.36)],
	"boombox": ["chest", "box", DARK, Vector3(0.3, 0.45, 0), Vector3(0.22, 0.36, 0.6)],
	"card": ["hips", "box", BLUE, Vector3(-0.24, 0.1, -0.12), Vector3(0.04, 0.16, 0.24)],
	"scarf": ["chest", "box", RED, Vector3(0, 0.62, 0.24), Vector3(0.18, 0.1, 0.6)],
	"turbo": ["board", "tube", Color("ff3c3c"), Vector3(0, -0.06, 0.72), Vector3(0.24, 0.24, 0.24)],
	"cracker": ["hips", "tube", RED, Vector3(0.22, 0.12, -0.2), Vector3(0.12, 0.36, 0.12)],
	"photo": ["chest", "box", WHITE, Vector3(-0.21, 0.25, 0), Vector3(0.04, 0.26, 0.22)],
	"zen": ["board", "ball", GREEN, Vector3(0, 0.1, 0.35), Vector3(0.24, 0.24, 0.24)],
	"goggles": ["chest", "box", Color("c94a4a"), Vector3(0, 0.95, -0.16), Vector3(0.38, 0.12, 0.08)],
	"protein": ["hips", "box", Color("7a4a2a"), Vector3(0.24, -0.02, 0.22), Vector3(0.1, 0.28, 0.12)],
	"foot": ["hips", "ball", WHITE, Vector3(-0.26, 0, 0.2), Vector3(0.16, 0.3, 0.16)],
	"airjump": ["chest", "cone", Color("cfd8e6"), Vector3(0, 0.4, 0.34), Vector3(0.2, 0.7, 0.2)],
	"rocket": ["chest", "tube", RED, Vector3(0.28, 0.5, 0.14), Vector3(0.18, 0.7, 0.18)],
	"spare": ["chest", "box", Color("c97a4a"), Vector3(0.28, 0.35, 0), Vector3(0.06, 1.1, 0.34)],
	"cherry": ["chest", "ball", Color("e0203c"), Vector3(-0.24, 0.55, 0.14), Vector3(0.28, 0.28, 0.28)],
	"bonk": ["chest", "tube", Color("a8743c"), Vector3(-0.3, 0.6, 0), Vector3(0.18, 0.95, 0.18)],
	"guillotine": ["hips", "box", Color("d8dde2"), Vector3(0.28, 0.1, 0), Vector3(0.04, 0.4, 0.3)],
	"amp": ["board", "box", PURPLE, Vector3(0, 0.22, 0.56), Vector3(0.34, 0.3, 0.26)],
	"vacuum": ["chest", "tube", BLUE, Vector3(0.28, 0.2, -0.1), Vector3(0.26, 0.5, 0.26)],
	"lamp": ["chest", "cone", Color("ff5ac8"), Vector3(0, 1.15, 0), Vector3(0.26, 0.5, 0.26)],
	"stomp": ["board", "box", Color("e6e6e6"), Vector3(0, 0.1, -0.2), Vector3(0.44, 0.16, 0.24)],
	"glass": ["board", "box", Color("bfefff"), Vector3(0, 0.06, 0), Vector3(0.52, 0.06, 1.6)],
	"truck": ["board", "tube", PURPLE, Vector3(0.1, -0.14, -0.5), Vector3(0.16, 0.5, 0.16)],
	"cinder": ["board", "box", Color("8a8a90"), Vector3(0, 0.2, 0.5), Vector3(0.4, 0.3, 0.3)],
	"cat": ["chest", "ball", Color("1c1a22"), Vector3(0, 1.14, 0.05), Vector3(0.3, 0.26, 0.4)],
	"knee": ["hips", "ball", PURPLE, Vector3(0, -0.35, -0.24), Vector3(0.22, 0.22, 0.22)],
}

static func shape(kind: String) -> Mesh:
	match kind:
		"ball":
			var m := SphereMesh.new()
			m.radius = 0.5
			m.height = 1.0
			m.radial_segments = 10
			m.rings = 6
			return m
		"tube", "cone":
			var m := CylinderMesh.new()
			m.top_radius = 0.0 if kind == "cone" else 0.5
			m.bottom_radius = 0.5
			m.height = 1.0
			m.radial_segments = 8
			return m
		"ring":
			var m := TorusMesh.new()
			m.inner_radius = 0.36
			m.outer_radius = 0.5
			m.rings = 16
			m.ring_segments = 6
			return m
	return BoxMesh.new()

## Adds, resizes or removes gear so the skater matches their items. Copies make it bigger.
static func wear(p) -> void:
	for id in PARTS:
		var count: int = p.item(id)
		var row: Array = PARTS[id]
		var have: Node3D = p.gear.get(id)
		if count < 1:
			if have:
				have.queue_free()
				p.gear.erase(id)
			continue
		if have == null:
			have = Build.mesh({"chest": p.chest, "hips": p.hips, "board": p.board}[row[0]], shape(row[1]), row[2], row[3], 0.15)
			p.gear[id] = have
		have.scale = row[4] * minf(1.0 + 0.12 * (count - 1), 1.7)
