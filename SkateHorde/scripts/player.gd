class_name Player
extends CharacterBody3D

const Gear := preload("res://scripts/gear.gd")

enum { GROUND, AIR, GRIND, BAIL, LIP, WALL }
const GRAVITY := 24.0

var main: Node
var state := GROUND
var heading := 0.0
var speed := 0.0
var accel := 18.0
var top := 22.0
var jump := 9.5
var turn := 1.0
var wobble := 1.0
var max_hp := 100.0
var hp := 100.0
var invuln := 0.0

var damage := 1.0
var rate := 1.0
var multi := 1
var combo_scale := 1.0
var fire_t := 0.0
var tough := 0.0
var legs := 1.0
var spin_power := 1.0
var items := {}
var bonus := {}
var base_top := 22.0
var spin_v := 0.0
var air_jumps := 0
var hype := 0.0
var hype_t := 0.0
var flick := 0
var flick_t := 0.0
var manual_buffer := 0.0
var manual_held := false
var burn_t := 0.0
var wall_heading := 0.0
var hit_wall := false
var flip_name := "Kickflip"
var grab_name := "Grab"

# combo
var points := 0
var mult := 0
var combo_grace := 0.0
var last_trick := ""
var repeats := {}
var buffs := {"damage": 0.0, "speed": 0.0}

# air / balance
var charge := 0.0
var ollie_blocked := false
var ollie_armed := false
var spin := 0.0
var trick_t := 0.0
var trick_len := 0.0
var trick_kind := ""
var grab_t := 0.0
var manual := false
var balance := 0.0
var balance_v := 0.0
var balance_t := 0.0 # time held; balancing gets harder
var lip_seen := -99.0 # last time on a bowl lip
var rail := {}
var rail_d := 0.0
var rail_dir := 1.0
var rail_cd := 0.0
var grind_buffer := 0.0
var tick := 0.0
var bail_t := 0.0
var gap_hit := {}
var air_time := 0.0
var peak := 0.0
var launch_x := 0.0
var skated := 0.0
var protein := 0.0
var char_id := ""
var skill := "dash"
var skill_t := 0.0
var revert_t := 0.0
var wall_n := Vector3.ZERO
var wall_t := 0.0
var wall_used := false
var board_id := ""

# bowls
const STEEP := 0.75 # floor normals flatter than this are bowl wall
var vert := false
var vert_n := Vector3.ZERO

var body: Node3D
var board: Node3D
var rider: Node3D
var hips: Node3D
var chest: Node3D
var arms: Array = []
var legs_n: Array = []
var trail: CPUParticles3D
var trail_mat: StandardMaterial3D
var push_t := 0.0
var gear := {}
var flame: CPUParticles3D

func setup(c: Dictionary, b: Dictionary) -> void:
	char_id = c.id
	skill = c.skill
	board_id = b.id
	accel = c.accel * b.speed
	top = c.top * b.speed
	base_top = top
	jump = c.jump * b.jump * 1.18 # about 40% more height
	turn = b.turn
	wobble = b.wobble
	max_hp = c.hp * b.hp
	hp = max_hp
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.5
	shape.shape = s
	shape.position.y = 0.5
	add_child(shape)
	floor_max_angle = deg_to_rad(78) # bowl walls reach 70
	floor_snap_length = 0.35
	floor_stop_on_slope = false
	body = Node3D.new()
	add_child(body)
	board = Node3D.new()
	board.position.y = 0.25
	body.add_child(board)
	var deck := BoxMesh.new()
	deck.size = Vector3(0.45, 0.08, 1.5)
	Build.mesh(board, deck, Color("3b2a5c"))
	for x in [-0.18, 0.18]:
		for z in [-0.5, 0.5]:
			var w := BoxMesh.new()
			w.size = Vector3(0.1, 0.14, 0.14)
			Build.mesh(board, w, Color.WHITE, Vector3(x, -0.12, z))
	rider = Node3D.new()
	rider.position.y = 0.3
	body.add_child(rider)
	build_rider(c)
	trail = CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.12
	trail_mat = Build.mat(Color.WHITE)
	bit.material = trail_mat
	trail.mesh = bit
	trail.amount = 40
	trail.lifetime = 0.5
	trail.local_coords = false
	trail.direction = Vector3.UP
	trail.initial_velocity_min = 0.5
	trail.initial_velocity_max = 2.0
	trail.gravity = Vector3(0, -4, 0)
	trail.emitting = false
	trail.position.y = 0.2
	add_child(trail)
	flame = trail.duplicate()
	var ember := bit.duplicate()
	ember.size = Vector3.ONE * 0.2
	ember.material = Build.mat(Color("ff7a1a"), 1.0)
	flame.mesh = ember
	flame.gravity = Vector3(0, 5, 0)
	add_child(flame)

func limb(parent: Node3D, at: Vector3, length: float, width: float, c: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	var m := CapsuleMesh.new()
	m.radius = width
	m.height = length
	m.radial_segments = 8
	m.rings = 2
	Build.mesh(pivot, m, c, Vector3(0, -length / 2 + width * 0.5, 0))
	return pivot

## Stands sideways on the board, like a real skater. Joints are posed in visuals().
func build_rider(c: Dictionary) -> void:
	var skin := Color("d9a878")
	var pants := Color("3f4a52")
	hips = Node3D.new()
	hips.position.y = 0.8
	rider.add_child(hips)
	chest = Node3D.new()
	hips.add_child(chest)
	var torso := CapsuleMesh.new()
	torso.radius = 0.2
	torso.height = 0.72
	torso.radial_segments = 8
	Build.mesh(chest, torso, c.color, Vector3(0, 0.32, 0))
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.36
	head.radial_segments = 10
	head.rings = 6
	Build.mesh(chest, head, skin, Vector3(0, 0.85, 0))
	var cap := BoxMesh.new()
	cap.size = Vector3(0.32, 0.12, 0.44)
	Build.mesh(chest, cap, (c.color as Color).darkened(0.45), Vector3(0, 0.98, -0.08))
	arms = [limb(chest, Vector3(0, 0.56, -0.24), 0.6, 0.07, skin), limb(chest, Vector3(0, 0.56, 0.24), 0.6, 0.07, skin)]
	legs_n = [limb(hips, Vector3(0, 0.02, -0.14), 0.85, 0.1, pants), limb(hips, Vector3(0, 0.02, 0.14), 0.85, 0.1, pants)]

func pose(dt: float, steer: float) -> void:
	var crouch := charge * 0.28
	var spread := 0.35 # legs
	var lift := 0.5 # arms
	var lean := steer * 0.15
	var kick := 0.0
	if state == AIR:
		crouch = 0.12 if trick_kind != "grab" else 0.36
		lift = 1.5
		if trick_kind == "flip":
			crouch = 0.2
	elif state == GRIND or state == LIP or state == WALL:
		crouch = 0.16
		lift = 1.4
		lean = balance * 0.5
	elif state == BAIL:
		lift = 2.6
		spread = 0.8
	elif manual:
		crouch = 0.1
		lift = 1.1
	elif speed < top * 0.85:
		push_t += dt * 7
		kick = maxf(0, sin(push_t)) * 0.7
	var k := minf(1, dt * 12)
	hips.position.y = lerpf(hips.position.y, 0.8 - crouch, k)
	chest.rotation.x = lerp_angle(chest.rotation.x, -0.2 - crouch, k)
	chest.rotation.z = lerp_angle(chest.rotation.z, lean, k)
	arms[0].rotation.x = lerp_angle(arms[0].rotation.x, lift, k)
	arms[1].rotation.x = lerp_angle(arms[1].rotation.x, -0.3 if trick_kind == "grab" else -lift, k)
	legs_n[0].rotation.x = lerp_angle(legs_n[0].rotation.x, spread + crouch, k)
	legs_n[1].rotation.x = lerp_angle(legs_n[1].rotation.x, -spread - crouch - kick, k)
	for l in legs_n:
		l.scale.y = lerpf(l.scale.y, 1.0 - crouch * 1.2, k)
	# Combo trail: cool to hot as the combo grows.
	trail.emitting = combo_active() and state != BAIL
	flame.emitting = item("fire") > 0 and (manual or state == GRIND)
	if manual and item("zen") > 0:
		main.flair("zen", position + Vector3.UP, Color("6fbf5f"), 5)
	if state == GROUND and item("turbo") + item("energy") > 0 and speed > top * 0.8:
		main.flair("speed", position, Color("5aa9d6"), 4)
	if state == AIR and item("scarf") > 0:
		main.flair("scarf", position + Vector3.UP, Color("d9483b"), 3)
	trail_mat.albedo_color = Color("f3e3c4").lerp(Color("d9483b"), clampf(mult / 15.0, 0, 1))
	var rolling := state == GROUND and is_on_floor()
	main.sound.wheels(clampf(speed / 30.0, 0, 1) if rolling else 0.0, 1.0 if state == GRIND else 0.0)

func forward() -> Vector3:
	return Vector3(-sin(heading), 0, -cos(heading))

func combo_active() -> bool:
	return mult > 0

func item(id: String) -> int:
	return items.get(id, 0)

func stat(id: String) -> float:
	return bonus.get(id, 0.0)

## 0.5 means 50% luck.
func luck() -> float:
	return stat("luck") + 0.1 * item("penny") + 0.25 * item("clover") + 0.6 * item("foot") + 0.04 * item("streak") * mult + 1.0 * item("cat") + (0.3 if char_id == "gambler" else 0.0)

## Luck also nudges every random effect.
func chance(p: float) -> bool:
	return randf() < p * (1.0 + 0.5 * luck())

## Combo power: the live combo, or the fading hype left after banking one.
func power() -> float:
	return maxf(float(mult), hype)

func damage_mult() -> float:
	return damage * (1.0 + power() * 0.25 * combo_scale) * (1.5 if buffs.damage > 0 else 1.0) * stance_mult() * item_damage() * (3.0 if main.mod("fragile") else 1.0)

func item_damage() -> float:
	var m := pow(2.0, item("glass")) * (1.0 + 0.6 * item("truck"))
	if char_id == "bomber":
		m *= 1.0 + 0.4 * clampf(speed / 30.0, 0, 1)
	elif char_id == "vic":
		m *= 1.6 if state == AIR else 0.85
	if board_id == "cracked":
		m *= 1.5
	m *= 1.0 + 0.025 * item("card") * main.chests_opened
	m *= 1.0 + minf(0.002 * main.kills, 0.6) * item("photo")
	return m * (1.0 + 0.6 * item("goggles") * (1.0 - clampf(hp / max_hp, 0, 1)))

func refresh_gear() -> void:
	Gear.wear(self)

func stance_mult() -> float:
	if state == AIR: return 1.0 + stat("airdmg") + 0.4 * item("scarf")
	if state == GRIND: return 1.0 + stat("grinddmg")
	return 1.0 + (stat("manualdmg") if manual else 0.0)

func rate_mult() -> float:
	return rate * (1.0 + 0.15 * item("rate")) * (1.0 + 0.3 * item("turbo") * clampf(speed / 30.0, 0, 1)) * (1.0 + minf(power() * 0.08, 1.5))

func combo_value() -> int:
	return points * mult

func add_trick(trick: String, base: int) -> void:
	var n: int = repeats.get(trick, 0)
	repeats[trick] = n + 1
	points += int(base * (1.0 + stat("points")) / float(n + 1)) # repeats are worth less
	if n < 4: # the same trick only builds the multiplier four times
		mult += 1
	last_trick = trick
	combo_grace = 1.2 * grace()
	main.hud.popup(trick)
	main.sound.play("trick", minf(1.0 + mult * 0.06, 2.2))
	# Every trick fires an extra volley.
	volley(1 + mini(mult / 2, 5), 1.0)
	fire_t = minf(fire_t, 0.1)

func bank() -> void:
	if mult == 0:
		return
	var total := points * mult
	hype = mult * 0.5
	hype_t = 6.0 * (1.0 + stat("hype"))
	var bass := 1.0 + 0.5 * item("boombox") + stat("blast")
	if mult >= 2:
		main.blast(position, minf(4.0 + mult * 0.9, 16.0) * bass, 12.0 * mult * damage * bass, Color("ffd23f"))
	main.combo_banked(total)
	main.score += total
	main.gain_xp(total / 150.0)
	main.gain_cash(total / 150.0)
	buffs.speed = maxf(buffs.speed, minf(2.0 + mult * 0.5, 10.0))
	if char_id == "doctor":
		hp = minf(max_hp, hp + 2 + mult)
	if mult >= 5:
		hp = minf(max_hp, hp + mult)
	main.hud.popup("BANKED  %d" % total)
	main.sound.play("bank")
	clear_combo()

func clear_combo() -> void:
	points = 0
	mult = 0
	repeats.clear()
	combo_grace = 0.0

func hurt(amount: float) -> void:
	if invuln > 0:
		return
	if randf() < 1.0 - pow(0.85, item("block")):
		invuln = 0.6
		main.hud.popup("BLOCKED")
		main.ring(position, 3.0, Color("f4f0e6"))
		main.sound.play("land", 1.6)
		return
	if item("wallet") > 0:
		main.gain_cash(5.0 * item("wallet"))
		main.flair("wallet", position + Vector3.UP, Color("f2c14e"), 10)
	hp -= amount * (3.0 if main.mod("fragile") else 1.0) * 100.0 / (100.0 + stat("armor") * 100.0)
	invuln = 0.6
	Pad.rumble(0.4, 0.7, 0.2)
	main.sound.play("hurt")
	main.shake = maxf(main.shake, 0.5)
	main.hud.flash()
	if item("thorns") > 0:
		main.blast(position, 6.0, 15.0 * item("thorns") * damage_mult(), Color("c0c0c0"))
	if hp <= 0 and item("spare") > 0:
		items["spare"] -= 1
		hp = max_hp
		invuln = 3.0
		main.hud.popup("SPARE BOARD!")
		main.ring(position, 10.0, Color("f2c14e"))
		main.burst(position + Vector3.UP, Color("c97a4a"), 30)
		refresh_gear()
	elif hp <= 0:
		main.game_over()

func bail() -> void:
	clear_combo()
	manual = false
	state = BAIL
	bail_t = 1.1 * pow(0.8, tough)
	speed *= 0.3
	trick_kind = ""
	spin = 0
	gap_hit.clear()
	main.hud.popup("BAIL!")
	main.sound.play("bail")
	main.shake = 0.7
	main.burst(position, Color("b5a588"), 12)
	hurt(8 * pow(0.7, tough) * (3.0 if board_id == "cracked" else 1.0) * (1.0 + 2.0 * item("knee")))
	invuln = 1.8
	Pad.rumble(1, 1, 0.4)

func start_balance() -> void:
	balance = randf_range(-0.12, 0.12)
	balance_v = 0
	balance_t = 0

## Returns false when balance is lost.
func do_balance(dt: float, control: float, difficulty: float) -> bool:
	balance_t += dt
	difficulty *= 1.0 + 0.12 * balance_t
	balance_v += (balance * 5.0 * difficulty * main.Save.setting("balance") * (1.0 + item("truck")) + control * 5.5) * dt
	balance_v *= pow(0.25, dt)
	balance += balance_v * dt
	return absf(balance) < 1.0

func step_balance_points(dt: float, trick: String) -> void:
	tick += dt
	points += int(tick >= 0.1) * 12
	if tick >= 0.1:
		tick = 0
	last_trick = trick
	combo_grace = 1.2 * grace()

func grace() -> float:
	# Long combos leave less and less time, so none can last forever.
	return (1.0 + stat("grace") + (0.6 if char_id == "grom" else 0.0)) * maxf(0.2, 1.0 - 0.02 * mult)

func _physics_process(dt: float) -> void:
	if main.state != main.PLAY:
		return
	invuln = maxf(0, invuln - dt)
	rail_cd = maxf(0, rail_cd - dt)
	grind_buffer = maxf(0, grind_buffer - dt)
	for k in buffs:
		buffs[k] = maxf(0, buffs[k] - dt)
	hp = minf(max_hp, hp + stat("regen") * 10.0 * dt)
	if manual:
		hp = minf(max_hp, hp + 3.0 * item("zen") * dt)
	if state != BAIL:
		skated += speed * dt
	if skated >= 40:
		skated -= 40
		if item("laces") > 0:
			main.gain_cash(1.0 * item("laces"))
			main.flair("laces", position, Color("f2c14e"), 6)
	hype_t = maxf(0, hype_t - dt)
	if hype_t <= 0:
		hype = maxf(0, hype - dt * 3)
	read_flick(dt)
	burn(dt)
	if Input.is_action_just_pressed("grind"):
		grind_buffer = 0.25
	if ollie_blocked:
		ollie_armed = false
		ollie_blocked = Input.is_action_pressed("ollie")
	elif Input.is_action_just_pressed("ollie"):
		ollie_armed = true
	var steer := Input.get_axis("steer_left", "steer_right")
	match state:
		GROUND: ground(dt, steer)
		AIR: air(dt, steer)
		GRIND: grind(dt, steer)
		BAIL: do_bail(dt)
		LIP: lip(dt, steer)
		WALL: wall_ride(dt)
	skill_t = maxf(0, skill_t - dt)
	revert_t -= dt
	if skill_t <= 0 and state != BAIL and Input.is_action_just_pressed("skill"):
		use_skill(skill)
	if position.y < -10:
		position = Vector3(0, main.ground_height(Vector3.ZERO) + 1, 0)
		velocity = Vector3.ZERO
	shoot(dt)
	visuals(dt, steer)
	if not Input.is_action_pressed("ollie"):
		ollie_armed = false
		charge = 0

## THPS manual: flick up then down, or down then up.
func read_flick(dt: float) -> void:
	flick_t -= dt
	manual_buffer -= dt
	var y := Input.get_axis("lean_fwd", "lean_back")
	var now := 0 if absf(y) < 0.6 else int(signf(y))
	if now != 0 and now != flick:
		if flick == -now and flick_t > 0:
			manual_buffer = 0.3
			manual_held = false
			flick = 0
			flick_t = 0
			return
		flick = now
	if now != 0:
		flick_t = 0.25
	elif flick_t <= 0:
		flick = 0
	if Input.is_action_just_pressed("manual"):
		manual_buffer = 0.5
		manual_held = true

func burn(dt: float) -> void:
	burn_t -= dt
	if item("fire") > 0 and (manual or state == GRIND) and burn_t <= 0:
		burn_t = 0.3
		main.blast(position, 4.0 + item("fire"), 4.0 * item("fire") * damage_mult(), Color("ff7a1a"))

func direction() -> String:
	var d := Input.get_vector("steer_left", "steer_right", "lean_fwd", "lean_back")
	if d.length() < 0.4:
		return "none"
	if absf(d.x) > 0.4 and absf(d.y) > 0.4:
		return ("up" if d.y < 0 else "down") + ("left" if d.x < 0 else "right")
	if absf(d.x) > absf(d.y):
		return "left" if d.x < 0 else "right"
	return "up" if d.y < 0 else "down"

func ground(dt: float, steer: float) -> void:
	var cap := top * (1.0 + 0.07 * item("energy")) * pow(0.85, item("cinder")) * (1.12 if buffs.speed > 0 else 1.0)
	# THPS: you push automatically, crouching goes faster, pulling back brakes.
	var brake := maxf(0, Input.get_axis("lean_fwd", "lean_back") - 0.4) / 0.6
	var crouched := ollie_armed and Input.is_action_pressed("ollie")
	var push := 0.0 if brake > 0 else 1.0
	if crouched:
		cap *= 1.06
	# THPS3 revert: tap spin just after coming back into a bowl.
	if revert_t > 0 and (Input.is_action_just_pressed("spin_left") or Input.is_action_just_pressed("spin_right")):
		revert_t = 0
		add_trick("Revert", 100)
		combo_grace = 2.0 * grace()
	var was_manual := manual
	if manual:
		manual = speed > 3 and not Input.is_action_just_pressed("grind")
		if manual_held and not Input.is_action_pressed("manual"):
			manual = false
	elif manual_buffer > 0 and speed > 3 and (not manual_held or Input.is_action_pressed("manual")):
		manual = true
		manual_buffer = 0
	if manual:
		if not was_manual:
			start_balance()
			add_trick("Manual", 100)
		push = 0 # no pushing in a manual
		brake = 0
		var control := Input.get_axis("lean_fwd", "lean_back")
		step_balance_points(dt, "Manual")
		speed -= 0.8 * dt
		if not do_balance(dt, control, wobble * (1.5 if char_id == "ghost" else 1.0)):
			bail()
			return
	if push > 0 and speed < cap and (not is_on_floor() or get_floor_normal().y > 0.9):
		speed = minf(cap, speed + accel * push * maxf(0.08, 0.6 * (1.0 - speed / cap)) * dt)
	speed -= brake * 30 * dt
	speed -= (1.2 + maxf(0, speed - cap) * 0.6) * dt
	speed = maxf(speed, 0)
	heading -= steer * turn * (1.0 + stat("turn")) * lerpf(3.2, 2.0, clampf(speed / 25.0, 0, 1)) * dt
	if ollie_armed and Input.is_action_pressed("ollie"):
		charge = minf(1, charge + dt * 7.0) # full crouch in 0.14 s
	var normal := get_floor_normal() if is_on_floor() else Vector3.UP
	var flat_n := Vector3(normal.x, 0, normal.z).normalized()
	if normal.y < 0.9:
		# Bowl walls: lose speed going up, gain it coming down.
		speed = maxf(0, speed - GRAVITY * 0.5 * forward().slide(normal).normalized().y * dt)
		if speed < 2.5 and forward().dot(flat_n) < 0: # stalled: turn back down
			heading = atan2(-flat_n.x, -flat_n.z)
			speed = 3
	velocity = forward().slide(normal).normalized() * speed
	velocity.y -= 1.0 * float(normal.y > 0.99)
	# Up a bowl wall: pop off it, or run out of wall at the lip.
	if normal.y < STEEP and velocity.y > 1.0:
		var popped: bool = ollie_armed and not Input.is_action_pressed("ollie")
		if popped or (position.y > -0.5 and position.y < 0.5):
			lip_launch(flat_n, jump * lerpf(0.4, 0.7, charge) if popped else 0.0)
			move_and_slide()
			return
	if ollie_armed and not Input.is_action_pressed("ollie"):
		ollie_armed = false
		main.sound.play("ollie")
		velocity.y = maxf(velocity.y, 0) + jump * lerpf(0.88, 1.0, charge)
		charge = 0
		launch()
		move_and_slide()
		return
	var wanted := speed
	move_and_slide()
	if is_on_wall():
		var rise: float = main.ground_height(position + forward() * 1.2) - position.y
		if rise > 0.1 and rise < 1.0:
			velocity = forward() * wanted
			velocity.y = 6.5
			launch()
			return
		var flat := Vector2(velocity.x, velocity.z).length()
		speed = minf(speed, flat + 1)
		if flat < wanted * 0.35:
			var away := get_wall_normal()
			wall_heading = atan2(-away.x, -away.z)
		if wanted > 16 and flat < wanted * 0.35:
			hit_wall = true
			bail()
			return
		if wanted > 0.5 and flat < wanted * 0.35:
			heading = wall_heading # slow bump: turn around
			speed = 3
		elif flat > 1:
			heading = atan2(-velocity.x, -velocity.z)
	if not is_on_floor():
		launch()
	if not manual and combo_active():
		combo_grace -= dt
		if combo_grace <= 0:
			bank()

func use_skill(id: String) -> void:
	if id == "gamble":
		skill_t = Data.SKILLS.gamble.cooldown
		id = ["dash", "heal", "bomb", "rocket", "phase"].pick_random()
	else:
		skill_t = Data.SKILLS[id].cooldown
	main.hud.popup(Data.SKILLS[id].name)
	main.sound.play("skill")
	match id:
		"dash":
			invuln = maxf(invuln, 0.8)
			speed = maxf(speed + 12, 30)
			if state != GRIND:
				velocity = Vector3(0, velocity.y, 0) + forward() * speed
			main.blast(position, 4.0, 15.0 * damage_mult(), Color("f3e3c4"))
		"heal":
			hp = minf(max_hp, hp + max_hp * 0.2)
			for e in main.nearest_enemies(position, 14.0, 40):
				e.freeze = maxf(e.freeze, 2.0 if e.size == 1 else 0.5)
		"bomb":
			main.blast(position, 13.0, 45.0 * damage_mult(), Color("c95d5a"))
		"rocket":
			manual = false
			launch()
			velocity.y = 19
		"phase":
			invuln = maxf(invuln, 3.0)

## Lip stall: balance on the edge, let go of grind to drop back in.
func lip(dt: float, steer: float) -> void:
	velocity = Vector3.ZERO
	step_balance_points(dt, "Lip stall")
	if not do_balance(dt, steer, wobble * 1.2):
		bail()
		velocity = vert_n * 3
		return
	if not Input.is_action_pressed("grind"):
		launch()
		vert = true
		velocity = vert_n * 1.5
		velocity.y = 3

func wall_ride(dt: float) -> void:
	wall_t -= dt
	velocity.y = move_toward(velocity.y, 0, 30 * dt)
	step_balance_points(dt, "Wall ride")
	move_and_slide()
	var away := wall_n * 5.0
	if ollie_armed and not Input.is_action_pressed("ollie"):
		away.y = jump * 0.9
		ollie_armed = false
	elif wall_t > 0 and Input.is_action_pressed("grind") and test_move(global_transform, -wall_n * 0.4):
		return
	var along := Vector3(velocity.x, 0, velocity.z)
	launch(false)
	velocity = along + away

## Holding forward rides out onto the deck. Otherwise go straight up and come back in.
func lip_launch(n: Vector3, extra: float) -> void:
	var rise := velocity.length()
	var along := velocity - n * velocity.dot(n)
	along.y = 0
	ollie_armed = false
	charge = 0
	launch()
	if extra == 0.0 and Input.is_action_pressed("grind"):
		state = LIP
		vert_n = n
		position.y = maxf(position.y, 0.05)
		start_balance()
		add_trick("Lip stall", 400)
		return
	if Input.is_action_pressed("lean_fwd"):
		velocity = along - n * maxf(4.0, rise * 0.45)
		velocity.y = maxf(7.0, rise * 0.4) + extra
		return
	vert = true
	main.tally("airs", 1)
	vert_n = n
	velocity = along * 0.7 + n * 0.8
	velocity.y = maxf(5.0, sqrt(maxf(0, rise * rise - along.length_squared()))) + extra

## Channels only count when you come down on the other side.
func score_gaps() -> void:
	for n in gap_hit:
		var g: Dictionary = gap_hit[n]
		if g.has("cross") and (launch_x - g.cross) * (position.x - g.cross) >= 0:
			continue
		add_trick(n + " GAP!", 1000)
		main.tally("gaps", 1)
		buffs.damage = 10.0
	gap_hit.clear()

func launch(fresh := true) -> void:
	state = AIR
	if fresh:
		wall_used = false
	vert = false
	peak = position.y
	launch_x = position.x
	manual = false
	spin = 0
	spin_v = 0
	air_jumps = item("airjump")
	trick_kind = ""
	grab_t = 0
	air_time = 0
	gap_hit.clear()

func air(dt: float, steer: float) -> void:
	air_time += dt
	peak = maxf(peak, position.y)
	velocity.y -= GRAVITY * maxf(0.5, 1.0 - stat("float")) * (0.55 if main.mod("moon") else 1.0) * dt
	# Spin starts slow and ramps up the longer it is held.
	var turn_in := clampf(steer + Input.get_axis("spin_left", "spin_right"), -1, 1)
	if absf(turn_in) < 0.2:
		spin_v = move_toward(spin_v, 0, 40 * dt)
	else:
		if spin_v * turn_in < 0:
			spin_v = 0
		if absf(spin_v) < 2.0:
			spin_v = 2.0 * signf(turn_in)
		spin_v = move_toward(spin_v, 13.0 * turn_in * spin_power, 16.0 * spin_power * dt)
	spin -= spin_v * dt
	if air_jumps > 0 and Input.is_action_just_pressed("ollie") and not ollie_blocked:
		air_jumps -= 1
		ollie_armed = false
		velocity.y = jump * 0.9
		main.sound.play("ollie", 1.4)
		main.ring(position, 2.5, Color("cfd8e6"))
		main.burst(position, Color("f4f0e6"), 12)
	if trick_kind == "flip":
		trick_t += dt
		if trick_t >= trick_len:
			trick_kind = ""
			add_trick(flip_name, 250)
	elif trick_kind == "grab":
		grab_t += dt
		if not Input.is_action_pressed("grab"):
			trick_kind = ""
			if grab_t > 0.15:
				add_trick(grab_name, 150 + int(grab_t * 400))
	elif Input.is_action_just_pressed("flip"):
		trick_kind = "flip"
		main.sound.play("flip")
		trick_t = 0
		trick_len = 0.4 / legs
		flip_name = {"none": "Kickflip", "left": "Kickflip", "right": "Heelflip", "up": "Impossible", "down": "Pop Shove-it", "upleft": "Hardflip", "upright": "Inward Heelflip", "downleft": "Varial Kickflip", "downright": "Varial Heelflip"}[direction()]
	elif Input.is_action_just_pressed("grab"):
		trick_kind = "grab"
		grab_t = 0
		grab_name = {"none": "Indy", "left": "Melon", "right": "Indy", "up": "Nosegrab", "down": "Tailgrab", "upleft": "Japan Air", "upright": "Rocket Air", "downleft": "Method", "downright": "Stalefish"}[direction()]
	for g in main.gaps:
		if g.box.has_point(position):
			gap_hit[g.name] = g
	if rail_cd <= 0 and (grind_buffer > 0 or Input.is_action_pressed("grind")) and try_rail():
		return
	var before := velocity
	move_and_slide()
	if is_on_wall() and not wall_used and not vert and Input.is_action_pressed("grind"):
		var n := get_wall_normal()
		var along := Vector3(before.x, 0, before.z).slide(n)
		if along.length() > 5 and absf(n.y) < 0.3 and trick_kind == "":
			state = WALL
			wall_used = true # one per air
			wall_n = Vector3(n.x, 0, n.z).normalized()
			wall_t = 1.2
			heading = atan2(-along.x, -along.z)
			velocity = along.normalized() * maxf(along.length(), 12.0) + Vector3.UP * clampf(before.y, 0, 5)
			spin = 0
			add_trick("Wall ride", 300)
			return
	if is_on_floor():
		land(before)

func land(before := Vector3.ZERO) -> void:
	var back_in := vert and get_floor_normal().y < 0.95
	vert = false
	var unfinished := trick_kind == "flip" and trick_t < trick_len * 0.8
	var held_grab := trick_kind == "grab" and grab_t < 0.12
	var halves := roundi(spin / PI)
	var off := absf(spin - halves * PI)
	if unfinished or held_grab or off > deg_to_rad(minf(60 + tough * 6, 85)):
		bail()
		return
	if trick_kind == "flip":
		add_trick(flip_name, 250)
	elif trick_kind == "grab":
		add_trick(grab_name, 150 + int(grab_t * 400))
	trick_kind = ""
	if halves != 0:
		add_trick("%d" % (absi(halves) * 180), 200 * absi(halves))
	score_gaps()
	speed = Vector2(velocity.x, velocity.z).length()
	if back_in:
		# Coming back into the bowl keeps the speed of the fall.
		var away := Vector3(before.x, 0, before.z) + vert_n * absf(before.y)
		heading = atan2(-away.x, -away.z)
		speed = minf(before.length(), top * 1.3)
		revert_t = 0.35
	if item("stomp") > 0 and peak - position.y > 3.0:
		main.ring(position, minf(4.0 + peak - position.y, 12.0), Color("f4f0e6"))
		main.burst(position, Color("b5a588"), 24)
		main.blast(position, minf(4.0 + peak - position.y, 12.0), 12.0 * item("stomp") * (peak - position.y) * damage_mult(), Color("ffffff"))
	state = GROUND
	spin = 0
	combo_grace = 0.8 * grace() if combo_active() else 0.0
	Pad.rumble(0.3, 0.2, 0.1)
	main.sound.play("land")
	if air_time > 0.5:
		main.burst(position, Color("b5a588"), 8)

func try_rail() -> bool:
	# Use the closest edge, preferring one that runs the way we are going.
	var best := {}
	var best_cost := 1e9
	var reach := 1.8 * (1.0 + 0.5 * item("magnet"))
	for r in main.rails:
		var ab: Vector3 = r.b - r.a
		var length := ab.length()
		var dir := ab / length
		var d := clampf((position - r.a).dot(dir), 0, length)
		var diff: Vector3 = position - (r.a + dir * d)
		var side := Vector2(diff.x, diff.z).length()
		if side > reach or diff.y < -0.8 or diff.y > 1.2:
			continue
		var along := forward().dot(dir)
		# Skip an end we would fall straight off.
		if not r.has("next") and ((along >= 0 and length - d < 0.5) or (along < 0 and d < 0.5)):
			continue
		var cost := side + absf(diff.y) * 0.5 + (1.0 - absf(along)) * 1.5
		if cost < best_cost:
			best_cost = cost
			best = {"r": r, "d": d, "dir": dir, "sign": 1.0 if along >= 0 else -1.0}
	if not best.is_empty():
		rail = best.r
		rail_d = best.d
		rail_dir = best.sign
		var dir: Vector3 = best.dir
		if trick_kind == "flip":
			trick_kind = ""
		elif trick_kind == "grab":
			add_trick(grab_name, 150 + int(grab_t * 400))
		trick_kind = ""
		spin = 0
		score_gaps()
		# Hopping straight back onto a lip keeps its lost speed and its wobble,
		# so lip hops can't keep a combo going forever.
		var back_on_lip: bool = best.r.has("next") and main.time - lip_seen < 2.0
		speed = maxf(speed, 6.5 if back_on_lip else 12.0)
		state = GRIND
		grind_buffer = 0
		var held := balance_t
		start_balance()
		if back_on_lip:
			balance_t = held
		add_trick("Boardslide" if absf(forward().dot(dir)) <= 0.6 else {"up": "Nosegrind", "down": "5-0", "upleft": "Crooked", "upright": "Crooked", "downleft": "Smith", "downright": "Feeble"}.get(direction(), "50-50"), 200)
		Pad.rumble(0.5, 0.2, 0.15)
		return true
	return false

func grind(dt: float, steer: float) -> void:
	var ab: Vector3 = rail.b - rail.a
	rail_d += rail_dir * speed * dt
	# Coping: carry on to the next piece of the lip.
	if rail.has("next") and (rail_d > ab.length() or rail_d < 0):
		var over := rail_d - ab.length() if rail_d > 0 else -rail_d
		rail = main.rails[rail.next if rail_d > 0 else rail.prev]
		ab = rail.b - rail.a
		rail_d = over if rail_dir > 0 else ab.length() - over
	var dir := ab.normalized()
	speed = clampf(speed - dir.y * rail_dir * 10.0 * dt, 6.0, 40.0)
	if rail.has("next"): # a bowl lip has no end, so it wears your speed away
		speed -= 3.0 * dt
		lip_seen = main.time
	step_balance_points(dt, "Grind")
	main.tally("grind", dt)
	if not do_balance(dt, steer, wobble * (0.35 if char_id == "ghost" else 0.9)):
		rail_cd = 0.6
		velocity = dir * rail_dir * speed * 0.3
		bail()
		return
	var travel := dir * rail_dir
	heading = lerp_angle(heading, atan2(-travel.x, -travel.z), minf(1, dt * 14))
	position = rail.a + dir * clampf(rail_d, 0, ab.length())
	velocity = travel * speed
	if ollie_armed and Input.is_action_pressed("ollie"):
		charge = minf(1, charge + dt * 7.0) # full crouch in 0.14 s
	var hop := ollie_armed and not Input.is_action_pressed("ollie")
	if hop or (rail.has("next") and speed < 6.0) or not rail.has("next") and (rail_d <= 0 or rail_d >= ab.length()):
		heading = atan2(-travel.x, -travel.z)
		velocity.y = maxf(velocity.y, 0.0) + jump * 0.85 if hop else maxf(velocity.y, 2.0)
		charge = 0
		rail_cd = 0.35
		launch()

func do_bail(dt: float) -> void:
	bail_t -= dt
	velocity.x = move_toward(velocity.x, 0, 18 * dt)
	velocity.z = move_toward(velocity.z, 0, 18 * dt)
	velocity.y -= GRAVITY * dt
	move_and_slide()
	if bail_t <= 0:
		speed = 4
		if hit_wall:
			heading = wall_heading
		hit_wall = false
		charge = 0
		state = GROUND

func shoot(dt: float) -> void:
	fire_t -= dt * rate_mult()
	if fire_t > 0 or state == BAIL:
		return
	if volley(multi, 1.0):
		fire_t = 0.5

func volley(count: int, scale_by: float) -> bool:
	var targets: Array = main.nearest_enemies(position, 28.0 * (1.0 + stat("range")), count)
	for i in (count if not targets.is_empty() else 0):
		var t: Dictionary = targets[i % targets.size()]
		# Manual guarantees crits; otherwise 5%.
		var crit := manual or randf() < (0.05 + 0.1 * item("crit") + stat("crit")) * (1.0 + 0.5 * luck())
		main.fire(position + Vector3.UP, t, 10.0 * scale_by * damage_mult() * (2.5 + stat("critdmg") if crit else 1.0), crit)
	return not targets.is_empty()

func visuals(dt: float, steer: float) -> void:
	var up := get_floor_normal() if state == GROUND and is_on_floor() else Vector3.UP
	var f := forward().slide(up).normalized()
	if vert and state == AIR:
		up = vert_n
		f = Vector3.UP if velocity.y > 0 else Vector3.DOWN
	var target := Basis.looking_at(f, up) * Basis(Vector3.UP, spin)
	if state == GROUND:
		target = target * Basis(Vector3.BACK, -steer * 0.22)
	if manual:
		target = target * Basis(Vector3.RIGHT, 0.3 - balance * 0.3)
	elif state == WALL:
		target = target * Basis(Vector3.BACK, 0.9 * signf(wall_n.dot(f.cross(Vector3.UP))) * -1.0)
	elif state == GRIND or state == LIP:
		target = target * Basis(Vector3.BACK, -balance * 0.7)
	elif state == BAIL:
		target = target * Basis(Vector3.RIGHT, -1.4)
	body.basis = body.basis.orthonormalized().slerp(target.orthonormalized(), minf(1, dt * 16))
	board.rotation = Vector3.ZERO
	if trick_kind == "flip":
		var a := trick_t / trick_len * TAU
		if flip_name.contains("ickflip") or flip_name == "Hardflip": board.rotation.z = a
		elif flip_name.contains("eelflip"): board.rotation.z = -a
		elif flip_name == "Impossible": board.rotation.x = a
		if flip_name.contains("Varial") or flip_name.contains("Shove") or flip_name in ["Hardflip", "Inward Heelflip"]: board.rotation.y = a * 0.5
	pose(dt, steer)
	body.visible = invuln <= 0 or state == BAIL or fmod(invuln, 0.16) < 0.1
