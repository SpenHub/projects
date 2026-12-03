extends Node3D

enum { CHARACTER, BOARD, PLAY, LEVEL, PAUSE, OVER }
const MAX_ENEMIES := 150

var state := CHARACTER
var selected := 0
var options: Array = []
var picked_character := 0
var stick_held := false
var player: Player
var hud: Hud
var cam: Camera3D
var cam_yaw := 0.0
var cam_offset := 0.0
var rails: Array = []
var gaps: Array = []
var enemies: Array = []
var shots: Array = []
var gems: Array = []
var time := 0.0
var spawn_t := 1.0
var boss_at := 120.0
var score := 0
var kills := 0
var level := 1
var xp := 0.0
var xp_need := 8.0
var run: Node3D
var shared := {}
var shrines: Array = []
var chests: Array = []
var chests_opened := 0
var chest_t := 20.0
var cash := 0.0
var last_offer: Array = []
var solids: Array = []
var edges: Array = []
var heights := PackedFloat32Array()
var drop_need := 500.0
var shrine_t := 25.0

func _ready() -> void:
	build_world()
	cam = Camera3D.new()
	cam.fov = 75
	cam.position = Vector3(0, 14, 40)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.look_at(Vector3.ZERO)
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	open(CHARACTER, "CHOOSE A SKATER", Data.CHARACTERS)

func open(s: int, text: String, opts: Array) -> void:
	state = s
	options = opts
	selected = 0
	hud.show_menu(text, opts)

func resume() -> void:
	state = PLAY
	hud.menu.visible = false
	if player:
		player.charge = 0
		player.ollie_blocked = true # ignore the confirm press until it is let go

func choose(i: int) -> void:
	match state:
		CHARACTER:
			picked_character = i
			open(BOARD, "CHOOSE A BOARD", Data.BOARDS)
		BOARD:
			start_run(Data.CHARACTERS[picked_character], Data.BOARDS[i])
		LEVEL:
			upgrade(options[i].id, options[i].amt)
			resume()
			if xp >= xp_need:
				gain_xp(0)
		PAUSE:
			if i == 0:
				resume()
			else:
				to_menu()
		OVER:
			to_menu()

func to_menu() -> void:
	open(CHARACTER, "CHOOSE A SKATER", Data.CHARACTERS)

func game_over() -> void:
	if state == OVER:
		return
	open(OVER, "SLAMMED\n%d points   %d kills" % [score, kills], [{"name": "Again", "desc": "Back to skater select"}])

func start_run(c: Dictionary, b: Dictionary) -> void:
	if run:
		run.queue_free()
	run = Node3D.new()
	add_child(run)
	enemies.clear()
	shots.clear()
	gems.clear()
	shrines.clear()
	chests.clear()
	chests_opened = 0
	chest_t = 20
	cash = 0
	last_offer = []
	drop_need = 500
	shrine_t = 25
	time = 0
	spawn_t = 1
	boss_at = 120
	score = 0
	kills = 0
	level = 1
	xp = 0
	xp_need = 5
	cam_yaw = 0
	cam_offset = 0
	player = Player.new()
	player.main = self
	player.position = Vector3(0, 0.1, 60)
	run.add_child(player)
	player.setup(c, b)
	for p in [Vector3(0, 1.2, 48), Vector3(30, 1.2, 40), Vector3(-30, 1.2, -40)]:
		add_shrine(p)
	for i in 12:
		add_chest(i % 3 == 2)
	resume()

func upgrade(id: String, amt: float) -> void:
	var f := amt / 100.0
	match id:
		"damage": player.damage *= 1.0 + f
		"rate": player.rate *= 1.0 + f
		"multi": player.multi += int(amt)
		"top": player.top += player.base_top * f # adds up instead of compounding
		"jump": player.jump *= sqrt(1.0 + f) # height goes with the square of pop
		"tough": player.tough += amt
		"legs": player.legs *= 1.0 + f
		"spin": player.spin_power *= 1.0 + f
		"balance": player.wobble *= 1.0 - f
		"combo": player.combo_scale *= 1.0 + f
		"hp":
			player.max_hp += amt
			player.hp = minf(player.max_hp, player.hp + amt)
		_: player.bonus[id] = player.stat(id) + f

func gain_cash(n: float) -> void:
	cash += n * (1.0 + player.stat("cash") + 0.2 * player.item("piggy"))

func gain_xp(n: float) -> void:
	xp += n * (1.0 + (player.stat("xp") if player else 0.0))
	# Level-up menus wait until the player is rolling, so they never interrupt a trick.

func check_level() -> void:
	if xp < xp_need or player.state != Player.GROUND or player.combo_active():
		return
	xp -= xp_need
	xp_need *= 1.15
	level += 1
	open(LEVEL, "LEVEL %d" % level, offer())

func weighted(weights: Array, luck: float) -> int:
	var total := 0.0
	var w: Array = []
	for i in weights.size():
		w.append(weights[i] * pow(1.0 + luck, i))
		total += w[i]
	var roll := randf() * total
	for i in w.size():
		roll -= w[i]
		if roll < 0:
			return i
	return w.size() - 1

## Three upgrades, never repeating the previous three.
func offer() -> Array:
	var pool := Data.UPGRADES.filter(func(u): return u.id not in last_offer)
	pool.shuffle()
	last_offer = []
	var out: Array = []
	for u in pool.slice(0, 3):
		var r: Dictionary = Data.RARITY[weighted(Data.RARITY.map(func(x): return x.weight), player.luck())]
		var amt := int(u.amt * r.power)
		last_offer.append(u.id)
		out.append({"id": u.id, "amt": amt, "name": "%s\n%s" % [r.name, u.name], "desc": u.desc % amt, "color": r.color})
	return out

func _process(dt: float) -> void:
	if state != PLAY:
		menu_input()
	elif Input.is_action_just_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		open(PAUSE, "PAUSED", [{"name": "Resume", "desc": ""}, {"name": "Quit run", "desc": "Back to skater select"}])
	if player and state in [PLAY, LEVEL, PAUSE]:
		camera(dt)

func menu_input() -> void:
	var x := Input.get_axis("steer_left", "steer_right")
	var move := 0
	if Input.is_action_just_pressed("menu_left"): move = -1
	elif Input.is_action_just_pressed("menu_right"): move = 1
	elif absf(x) > 0.6 and not stick_held: move = int(signf(x))
	stick_held = absf(x) > 0.4
	selected = posmod(selected + move, options.size())
	if Input.is_action_just_pressed("menu_ok"):
		choose(selected)
	elif Input.is_action_just_pressed("menu_back") and state == BOARD:
		to_menu()
	elif Input.is_action_just_pressed("pause") and state == PAUSE:
		resume()

func camera(dt: float) -> void:
	# Right stick (or mouse) looks around, then eases back behind the skater.
	var look := Input.get_axis("cam_left", "cam_right")
	cam_offset = clampf(cam_offset - look * 3.0 * dt, -PI, PI)
	if absf(look) < 0.1:
		cam_offset = lerpf(cam_offset, 0, minf(1, dt * 1.5))
	cam_yaw = lerp_angle(cam_yaw, player.heading, minf(1, dt * 5))
	var yaw := cam_yaw + cam_offset
	var p := player.get_global_transform_interpolated().origin
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var want := p + back * 8.0 + Vector3.UP * 4.0
	want.y = maxf(want.y, ground_height(want) + 1.0)
	cam.position = cam.position.lerp(want, minf(1, dt * 14))
	cam.look_at(p + Vector3.UP * 1.5)
	cam.fov = lerpf(cam.fov, 72 + clampf(player.speed, 0, 40) * 0.6, minf(1, dt * 4))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and state == PLAY:
		cam_offset = clampf(cam_offset - e.relative.x * 0.003, -PI, PI)
	var mode := Input.MOUSE_MODE_CAPTURED if state == PLAY else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode

func _physics_process(dt: float) -> void:
	if state != PLAY:
		return
	time += dt
	spawn_t -= dt
	if spawn_t <= 0 and enemies.size() < MAX_ENEMIES:
		spawn_t = maxf(0.2, 1.4 - time * 0.006)
		for i in 1 + int(time / 60):
			spawn(1.0)
	if time >= boss_at:
		boss_at += 120
		spawn(5.0)
		hud.popup("BOSS DROPPING IN")
	move_enemies(dt)
	move_shots(dt)
	move_gems(dt)
	update_shrines(dt)
	update_chests(dt)
	if state == PLAY:
		check_level()

## Mostly ahead of the skater, inside the walls, never right on top of them.
func spawn_spot() -> Vector3:
	var pos := Vector3.ZERO
	for i in 12:
		var dir := player.forward().rotated(Vector3.UP, randfn(0.0, 1.1))
		if i > 5:
			dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		pos = player.position + dir * randf_range(28, 40)
		pos.x = clampf(pos.x, -95, 95)
		pos.z = clampf(pos.z, -95, 95)
		pos.y = 0
		pos.y = ground_height(pos)
		if pos.distance_to(player.position) > 22:
			break
	return pos

func spawn(size: float) -> void:
	var pos := spawn_spot()
	var n := Node3D.new()
	n.position = pos
	if shared.is_empty():
		var alien := CapsuleMesh.new()
		alien.radius = 0.4
		alien.height = 1.5
		alien.material = Build.mat(Color("7bd650"), 0.3)
		var deck := BoxMesh.new()
		deck.size = Vector3(0.5, 0.1, 1.5)
		deck.material = Build.mat(Color("c0392b"))
		var ball := SphereMesh.new()
		ball.radius = 0.2
		ball.height = 0.4
		ball.material = Build.mat(Color("ffe14d"), 2)
		var crit := ball.duplicate()
		crit.material = Build.mat(Color("ff3df2"), 3)
		var gem := PrismMesh.new()
		gem.size = Vector3(0.4, 0.5, 0.4)
		gem.material = Build.mat(Color("4dd2ff"), 1.5)
		shared = {"alien": alien, "deck": deck, "ball": ball, "crit": crit, "gem": gem}
	for part in [["alien", 1.0], ["deck", 0.2]]:
		var m := MeshInstance3D.new()
		m.mesh = shared[part[0]]
		m.position.y = part[1]
		n.add_child(m)
	n.scale = Vector3.ONE * (1.0 if size == 1 else 3.0)
	run.add_child(n)
	n.reset_physics_interpolation()
	enemies.append({"node": n, "hp": (14 + time * 0.25) * (30.0 if size > 1 else 1.0), "speed": randf_range(6, 11), "size": 1.0 if size == 1 else 3.0, "vel": Vector3.ZERO, "dead": false})

func move_enemies(dt: float) -> void:
	for e in enemies:
		var n: Node3D = e.node
		var to := player.position - n.position
		var height := to.y
		to.y = 0
		var dist := to.length()
		if dist > 55:
			n.position = spawn_spot() # left behind: cut the skater off
			n.reset_physics_interpolation()
			e.vel = Vector3.ZERO
			continue
		# Skateboards drift: velocity eases toward the player.
		e.vel = e.vel.lerp(to.normalized() * e.speed, minf(1, dt * 2))
		n.position += e.vel * dt
		# Enemies ride up and down the level, popping early for tall ledges.
		var ground := ground_height(n.position)
		var ahead := ground_height(n.position + e.vel.normalized() * 2.0)
		n.position.y = move_toward(n.position.y, maxf(ground, ahead), 14.0 * dt)
		if e.vel.length() > 0.5:
			n.rotation.y = atan2(-e.vel.x, -e.vel.z)
		if dist < 0.9 * e.size and absf(height) < 1.6 * e.size and player.state != Player.BAIL:
			player.hurt(8 * e.size)
			e.vel = -to.normalized() * 9
			if state != PLAY:
				return
	# Cheap separation: compare each enemy with a few random others.
	for i in enemies.size():
		for k in 4:
			var o: Dictionary = enemies.pick_random()
			if o == enemies[i]:
				continue
			var d: Vector3 = enemies[i].node.position - o.node.position
			if d.length_squared() < 2.0 and d.length_squared() > 0.001:
				enemies[i].node.position += d.normalized() * 0.05

func nearest_enemies(from: Vector3, reach: float, count: int) -> Array:
	var near := enemies.filter(func(e): return e.node.position.distance_squared_to(from) < reach * reach)
	near.sort_custom(func(a, b): return a.node.position.distance_squared_to(from) < b.node.position.distance_squared_to(from))
	return near.slice(0, count)

func fire(from: Vector3, target: Dictionary, dmg: float, crit: bool) -> void:
	var m := MeshInstance3D.new()
	m.mesh = shared.crit if crit else shared.ball
	m.position = from
	m.scale = Vector3.ONE * minf(1.0 + player.power() * 0.08, 2.5)
	run.add_child(m)
	m.reset_physics_interpolation()
	shots.append({"node": m, "target": target, "damage": dmg, "life": 1.5, "crit": crit})

func move_shots(dt: float) -> void:
	for s in shots.duplicate():
		s.life -= dt
		var done: bool = s.life <= 0 or s.target.dead
		if not done:
			var aim: Vector3 = s.target.node.position + Vector3.UP * s.target.size
			s.node.position = s.node.position.move_toward(aim, 55 * dt)
			if s.node.position.distance_to(aim) < 0.6:
				done = true
				on_hit(s)
		if done:
			s.node.queue_free()
			shots.erase(s)

func hit(e: Dictionary, dmg: float) -> void:
	if e.dead:
		return
	if e.size > 1:
		dmg *= 1.0 + player.stat("boss")
	e.hp -= dmg
	number(e.node.position + Vector3.UP * 2.2 * e.size, dmg)
	if e.hp > 0:
		return
	e.dead = true
	kills += 1
	gain_cash(40 if e.size > 1 else 2)
	for i in (12 if e.size > 1 else 1):
		var g := MeshInstance3D.new()
		g.mesh = shared.gem
		g.position = e.node.position + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)) * (e.size if i else 1.0)
		g.position.y = ground_height(g.position) + 0.5
		run.add_child(g)
		g.reset_physics_interpolation()
		gems.append(g)
	e.node.queue_free()
	enemies.erase(e)
	player.hp = minf(player.max_hp, player.hp + 2 * player.item("bandaid"))
	if player.item("boom") > 0 and blast_depth < 3:
		blast(e.node.position, 4.0, 8.0 * player.item("boom") * player.damage_mult(), Color("58d68d"))

func move_gems(dt: float) -> void:
	for g in gems.duplicate():
		var d: float = g.position.distance_to(player.position)
		if d < 7 * (1.0 + 0.5 * player.item("magnet") + player.stat("pickup")):
			g.position = g.position.move_toward(player.position, 35 * dt)
		if d < 1.2:
			gain_xp(1)
			g.queue_free()
			gems.erase(g)

func add_rail(a: Vector3, b: Vector3) -> void:
	rails.append({"a": a, "b": b})
	var c := CylinderMesh.new()
	c.top_radius = 0.08
	c.bottom_radius = 0.08
	c.height = a.distance_to(b)
	var m := Build.mesh(self, c, Color("ffd23f"), (a + b) / 2, 0.6)
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	for p in [a.lerp(b, 0.05), a.lerp(b, 0.5), a.lerp(b, 0.95)]:
		var post := CylinderMesh.new()
		post.top_radius = 0.06
		post.bottom_radius = 0.06
		post.height = p.y
		Build.mesh(self, post, Color("888888"), Vector3(p.x, p.y / 2, p.z))

## Two facing ramps with a gap between them, running along local Z.
func add_gap(gap_name: String, pos: Vector3, yaw: float, width: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	ramp(Vector3(9, 3, 8), pos + b * Vector3(0, 0, width / 2 + 4), yaw, Color("5b6ee1"))
	ramp(Vector3(9, 3, 8), pos + b * Vector3(0, 0, -width / 2 - 4), yaw + PI, Color("5b6ee1"))
	# Yaw is a multiple of 90 degrees, so an axis-aligned box fits.
	var s := (b * Vector3(9, 0, 1.5)).abs() + Vector3.UP * 14
	gaps.append({"name": gap_name, "box": AABB(pos - Vector3(s.x / 2, -1.5, s.z / 2), s)})
	var strip := BoxMesh.new()
	strip.size = (b * Vector3(9, 0, width)).abs() + Vector3.UP * 0.05
	Build.mesh(self, strip, Color("ff3df2"), pos + Vector3.UP * 0.03, 0.6)

func build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("3b1c6b")
	sm.sky_horizon_color = Color("ff8f6b")
	sm.ground_horizon_color = Color("ff8f6b")
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.glow_enabled = true
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	add_child(sun)
	Build.box(self, Vector3(204, 1, 204), Vector3(0, -0.5, 0), Color("4a4458"))
	for i in range(-9, 10):
		for horizontal in [true, false]:
			var line := BoxMesh.new()
			line.size = Vector3(200, 0.02, 0.12) if horizontal else Vector3(0.12, 0.02, 200)
			Build.mesh(self, line, Color("6a6280"), Vector3(0, 0.01, i * 10) if horizontal else Vector3(i * 10, 0.01, 0))
	for s in [-1, 1]:
		Build.box(self, Vector3(204, 5, 2), Vector3(0, 2.5, s * 101), Color("2c2440"))
		Build.box(self, Vector3(2, 5, 204), Vector3(s * 101, 2.5, 0), Color("2c2440"))
	# Main line: gap, then rail, then gap, so a manual can link them.
	add_gap("Main Street", Vector3(0, 0, 28), 0, 8)
	add_rail(Vector3(0, 1.0, 2), Vector3(0, 1.0, -18))
	add_gap("Back Alley", Vector3(0, 0, -46), 0, 10)
	add_gap("Crosstown", Vector3(-45, 0, 0), PI / 2, 9)
	add_gap("Big One", Vector3(48, 0, 0), PI / 2, 12)
	for x in [-30, 30]:
		add_rail(Vector3(x, 1.0, 50), Vector3(x, 1.0, 28))
		add_rail(Vector3(x, 1.0, 20), Vector3(x, 1.6, -2) if x > 0 else Vector3(x, 1.0, 12))
		add_rail(Vector3(x, 1.0, -28), Vector3(x, 1.0, -55))
	add_rail(Vector3(-65, 1.0, -70), Vector3(65, 1.0, -70))
	add_rail(Vector3(-65, 1.0, 80), Vector3(65, 1.0, 80))
	for c in [Vector3(-70, 0, 45), Vector3(70, 0, 45), Vector3(-70, 0, -45), Vector3(70, 0, -45)]:
		ramp(Vector3(12, 4, 10), c, 0 if c.z > 0 else PI, Color("e17055"))
	build_heights()

var blast_depth := 0
var numbers := 0

func on_hit(s: Dictionary) -> void:
	var e: Dictionary = s.target
	var at: Vector3 = e.node.position
	var dmg: float = s.damage
	e.vel += (at - player.position).normalized() * minf(2.0 + player.power(), 12.0) * (1.0 + player.stat("knock")) / e.size
	hit(e, dmg)
	if s.crit:
		player.hp = minf(player.max_hp, player.hp + player.item("juice"))
	if player.chance(0.08 * player.item("bomb")):
		blast(at, 4.0, dmg * 1.8, Color("ffb347"))
	if player.item("chain") > 0 and player.chance(0.25):
		for o in nearest_enemies(at, 12.0, 2 + player.item("chain")):
			beam(at + Vector3.UP, o.node.position + Vector3.UP)
			hit(o, dmg * 0.8)
	if player.chance(0.1 * player.item("rocket")) and not s.get("proc", false):
		var t := nearest_enemies(player.position, 40.0, 1)
		if not t.is_empty():
			fire(player.position + Vector3.UP * 2, t[0], dmg * 3.0, false)
			shots[-1]["proc"] = true # rockets cannot launch rockets

func fade(m: MeshInstance3D, grow: Vector3, time_len: float) -> void:
	run.add_child(m)
	m.reset_physics_interpolation()
	var tw := m.create_tween()
	tw.set_parallel()
	tw.tween_property(m, "scale", grow, time_len)
	tw.tween_property(m.material_override, "albedo_color:a", 0.0, time_len)
	tw.chain().tween_callback(m.queue_free)

func see_through(c: Color, a: float) -> StandardMaterial3D:
	var m := Build.mat(c, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = a
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func blast(at: Vector3, radius: float, dmg: float, c: Color) -> void:
	var m := MeshInstance3D.new()
	m.mesh = SphereMesh.new() # radius 0.5
	m.material_override = see_through(c, 0.35)
	m.position = at
	m.scale = Vector3.ONE
	fade(m, Vector3.ONE * radius * 2, 0.3)
	blast_depth += 1
	for e in enemies.duplicate():
		if not e.dead and e.node.position.distance_to(at) < radius + e.size * 0.4:
			e.vel += (e.node.position - at).normalized() * 10 / e.size
			hit(e, dmg)
	blast_depth -= 1

func beam(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.1:
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.1, a.distance_to(b), 0.1)
	m.mesh = box
	m.material_override = see_through(Color("8fe8ff"), 0.9)
	m.position = (a + b) / 2
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	fade(m, m.scale, 0.2)

func number(at: Vector3, dmg: float) -> void:
	if numbers >= 40:
		return
	numbers += 1
	var l := Label3D.new()
	l.text = str(roundi(dmg))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = int(clampf(48 + dmg * 0.4, 48, 130))
	l.modulate = Color.WHITE.lerp(Color("ff3d6e"), clampf(dmg / 100.0, 0, 1))
	l.position = at
	run.add_child(l)
	l.reset_physics_interpolation()
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", at.y + 1.5, 0.5)
	tw.tween_callback(l.queue_free)
	l.tree_exited.connect(func(): numbers -= 1)

# --- items ---

func combo_banked(total: int) -> void:
	if total >= drop_need and shrines.size() < 6:
		drop_need *= 1.25
		add_shrine(shrine_spot())
		hud.popup.call_deferred("ITEM DROPPED!")

## Beside a rail when possible, so there is always something to trick on.
func shrine_spot() -> Vector3:
	var best := Vector3(0, 1.2, 0)
	var score_best := 1e9
	for r in rails:
		var mid: Vector3 = r.a.lerp(r.b, randf_range(0.2, 0.8))
		var p := Vector3(clampf(mid.x + 3.0, -94, 94), 0, clampf(mid.z, -94, 94))
		p.y = ground_height(p) + 1.2
		var d := absf(p.distance_to(player.position) - 30.0) + randf() * 15
		for s in shrines:
			if s.node.position.distance_to(p) < 12:
				d += 1000
		if d < score_best:
			score_best = d
			best = p
	return best

func add_shrine(at: Vector3) -> void:
	var tier := weighted([65, 28, 7], player.luck())
	var pool := Items.LIST.filter(func(i): return i.tier == tier)
	var owned := 0
	for n in player.items.values():
		owned += n
	var need: int = roundi([400, 1500, 5000][tier] * (1.0 + 0.1 * owned) / 50.0) * 50
	var n := Node3D.new()
	n.position = at
	var core := PrismMesh.new()
	core.size = Vector3.ONE * 0.8
	var gem := Build.mesh(n, core, Items.COLORS[tier], Vector3.ZERO, 0.8)
	var ball := SphereMesh.new()
	ball.radius = 1.3
	ball.height = 2.6
	var shroud := Build.mesh(n, ball, Color.WHITE)
	shroud.material_override = see_through(Color("2b1745").lerp(Items.COLORS[tier], 0.25), 0.7)
	var ring := TorusMesh.new()
	ring.inner_radius = 11.8
	ring.outer_radius = 12.0
	Build.mesh(n, ring, Items.COLORS[tier], Vector3(0, 0.1 - at.y, 0), 0.8)
	var text := TextMesh.new()
	text.text = str(need)
	text.font_size = 64
	text.pixel_size = 0.018
	text.depth = 0.25
	var num := Build.mesh(n, text, Items.COLORS[tier], Vector3(0, 2.3, 0), 0.8)
	run.add_child(n)
	n.reset_physics_interpolation()
	shrines.append({"node": n, "gem": gem, "num": num, "need": need, "item": pool.pick_random()})

func update_shrines(dt: float) -> void:
	# Never leave the map empty for long.
	shrine_t -= dt
	if shrine_t <= 0:
		shrine_t = 25
		if shrines.size() < 3:
			add_shrine(shrine_spot())
	for s in shrines.duplicate():
		s.gem.rotation.y += dt * 2
		(s.num.mesh as TextMesh).text = str(ceili(s.need * maxf(0.4, 1.0 - player.stat("discount"))))
		s.gem.position.y = sin(time * 2) * 0.2
		var to: Vector3 = cam.global_position - s.node.position
		s.num.rotation.y = atan2(to.x, to.z) # the number faces the camera
		var flat: Vector3 = s.node.position - player.position
		flat.y = 0
		if flat.length() < 12 and player.combo_active() and player.state != Player.BAIL and player.combo_value() >= s.need * maxf(0.4, 1.0 - player.stat("discount")):
			give_item(s.item)
			blast(s.node.position, 6, 10 * player.damage_mult(), Items.COLORS[s.item.tier])
			s.node.queue_free()
			shrines.erase(s)

func give_item(i: Dictionary) -> void:
	player.items[i.id] = player.item(i.id) + 1
	hud.popup("%s\n%s" % [i.name, i.desc], 2.5)
	Pad.rumble(0.6, 0.6, 0.3)

# --- chests ---

func chest_cost(uncommon: bool) -> int:
	return ceili((60.0 if uncommon else 25.0) * pow(1.12, chests_opened) * pow(0.92, player.item("coupon")))

func chest_spot() -> Vector3:
	var p := Vector3.ZERO
	for i in 30:
		p = Vector3(randf_range(-92, 92), 0, randf_range(-92, 92))
		p.y = ground_height(p)
		var ok := p.distance_to(player.position) > 15
		# Flat ground only, and spread out.
		for o in [Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]:
			ok = ok and absf(ground_height(p + o) - p.y) < 0.05
		for c in chests:
			ok = ok and c.node.position.distance_to(p) > 18
		if ok:
			break
	return p

func add_chest(uncommon: bool) -> void:
	var n := Node3D.new()
	n.position = chest_spot()
	var c: Color = Items.COLORS[1] if uncommon else Color("c9a26b")
	var box := BoxMesh.new()
	box.size = Vector3(1.6, 1.0, 1.1)
	Build.mesh(n, box, c, Vector3(0, 0.5, 0), 0.25)
	var lid := BoxMesh.new()
	lid.size = Vector3(1.7, 0.25, 1.2)
	Build.mesh(n, lid, c.darkened(0.35), Vector3(0, 1.1, 0))
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 110
	l.outline_size = 24
	l.position.y = 2.2
	n.add_child(l)
	run.add_child(n)
	n.reset_physics_interpolation()
	chests.append({"node": n, "label": l, "uncommon": uncommon})

func update_chests(dt: float) -> void:
	chest_t -= dt
	if chest_t <= 0:
		chest_t = 20
		if chests.size() < 12:
			add_chest(randf() < 0.33)
	for c in chests.duplicate():
		var cost := chest_cost(c.uncommon)
		c.label.text = "$%d" % cost
		c.label.modulate = Color("8dff9a") if cash >= cost else Color("ff8080")
		if cash >= cost and c.node.position.distance_to(player.position) < 2.6:
			open_chest(c, cost)

func open_chest(c: Dictionary, cost: int) -> void:
	cash -= cost
	chests_opened += 1
	var count := 2 if player.item("dice") > 0 and player.chance(0.15 * player.item("dice")) else 1
	for i in count:
		var tier := weighted([25, 65, 10] if c.uncommon else [79, 19, 2], player.luck())
		give_item(Items.LIST.filter(func(x): return x.tier == tier).pick_random())
	blast(c.node.position, 4, 0, Items.COLORS[1] if c.uncommon else Color("c9a26b"))
	c.node.queue_free()
	chests.erase(c)

# --- level geometry: every solid also records its height and its edges ---

func platform(size: Vector3, pos: Vector3, c: Color) -> void:
	Build.box(self, size, pos + Vector3.UP * size.y / 2, c)
	solids.append({"size": size, "pos": pos, "yaw": 0.0, "ramp": false})
	var x := size.x / 2
	var z := size.z / 2
	var y := size.y
	var k := [Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(-x, y, z)]
	for i in 4:
		edges.append([pos + k[i], pos + k[(i + 1) % 4]])

func ramp(size: Vector3, pos: Vector3, yaw: float, c: Color) -> void:
	Build.ramp(self, size, pos, yaw, c)
	solids.append({"size": size, "pos": pos, "yaw": yaw, "ramp": true})
	var b := Basis(Vector3.UP, yaw)
	var x := size.x / 2
	var z := size.z / 2
	for e in [[Vector3(-x, size.y, -z), Vector3(x, size.y, -z)], [Vector3(-x, 0, z), Vector3(-x, size.y, -z)], [Vector3(x, 0, z), Vector3(x, size.y, -z)]]:
		edges.append([pos + b * e[0], pos + b * e[1]])

## One height per square metre, so lookups stay cheap for 150 enemies.
func bake_heights() -> void:
	heights.resize(204 * 204)
	for s in solids:
		var inv := Basis(Vector3.UP, -s.yaw)
		var r := maxf(s.size.x, s.size.z) / 2
		for gx in range(maxi(0, int(s.pos.x - r) + 100), mini(204, int(s.pos.x + r) + 104)):
			for gz in range(maxi(0, int(s.pos.z - r) + 100), mini(204, int(s.pos.z + r) + 104)):
				var l: Vector3 = inv * (Vector3(gx - 101.5, 0, gz - 101.5) - Vector3(s.pos.x, 0, s.pos.z))
				if absf(l.x) > s.size.x / 2 or absf(l.z) > s.size.z / 2:
					continue
				var h: float = s.pos.y + s.size.y * ((s.size.z / 2 - l.z) / s.size.z if s.ramp else 1.0)
				heights[gx * 204 + gz] = maxf(heights[gx * 204 + gz], h)

func ground_height(p: Vector3) -> float:
	var x := int(p.x + 102)
	var z := int(p.z + 102)
	return heights[x * 204 + z] if x >= 0 and x < 204 and z >= 0 and z < 204 else 0.0

## Real edges have a drop on at least one side; flush joins do not.
func add_edges() -> void:
	for e in edges:
		var mid: Vector3 = (e[0] + e[1]) / 2
		var side: Vector3 = (e[1] - e[0]).cross(Vector3.UP).normalized() * 1.2
		if minf(ground_height(mid + side), ground_height(mid - side)) > mid.y - 0.5:
			continue
		rails.append({"a": e[0], "b": e[1]})
		var m := BoxMesh.new()
		m.size = Vector3(0.12, e[0].distance_to(e[1]), 0.12)
		var i := Build.mesh(self, m, Color("ffd23f"), mid, 0.4)
		i.quaternion = Quaternion(Vector3.UP, (e[1] - e[0]).normalized())

func build_heights() -> void:
	var low := Color("4f7cac")
	var high := Color("7a5fb5")
	for x in [-1, 1]:
		# Side lines: ramp, plateau, ramp, skyway, and back down.
		for z in [-1, 1]:
			platform(Vector3(20, 4, 20), Vector3(x * 70, 0, z * 30), low)
			ramp(Vector3(10, 4, 10), Vector3(x * 73, 4, z * 25), 0.0 if z > 0 else PI, Color("e17055"))
		platform(Vector3(14, 8, 40), Vector3(x * 73, 0, 0), high)
		add_rail(Vector3(x * 66, 8.4, 10), Vector3(x * 34, 1.0, 10))
		add_rail(Vector3(x * 66, 8.4, -10), Vector3(x * 34, 1.0, -10))
		# North decks.
		ramp(Vector3(20, 6, 12), Vector3(x * 40, 0, -79), 0.0, Color("e17055"))
		platform(Vector3(40, 6, 14), Vector3(x * 40, 0, -92), low)
		# South corner decks.
		ramp(Vector3(14, 6, 12), Vector3(x * 82, 0, 64), PI, Color("e17055"))
		platform(Vector3(25, 6, 25), Vector3(x * 82.5, 0, 82.5), low)
		# Low ledges and stacked blocks.
		platform(Vector3(4, 0.8, 16), Vector3(x * 20, 0, 66), high)
		platform(Vector3(6, 0.8, 14), Vector3(x * 22, 0, -20), high)
		platform(Vector3(14, 1.6, 8), Vector3(x * 48, 0, 36), low)
		platform(Vector3(6, 1.5, 4), Vector3(x * 48, 1.6, 36), high)
	add_rail(Vector3(-70, 6.6, 90), Vector3(70, 6.6, 90))
	add_rail(Vector3(-20, 6.6, -92), Vector3(20, 6.6, -92))
	for s in [-1, 1]:
		rails.append({"a": Vector3(-100, 5, s * 100), "b": Vector3(100, 5, s * 100)})
		rails.append({"a": Vector3(s * 100, 5, -100), "b": Vector3(s * 100, 5, 100)})
	bake_heights()
	add_edges()
