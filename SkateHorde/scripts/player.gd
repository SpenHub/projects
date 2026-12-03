class_name Player
extends CharacterBody3D

enum { GROUND, AIR, GRIND, BAIL }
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
var rail := {}
var rail_d := 0.0
var rail_dir := 1.0
var rail_cd := 0.0
var grind_buffer := 0.0
var tick := 0.0
var bail_t := 0.0
var gap_hit := {}
var air_time := 0.0

var body: Node3D
var board: Node3D
var rider: Node3D

func setup(c: Dictionary, b: Dictionary) -> void:
	accel = c.accel * b.speed
	top = c.top * b.speed
	base_top = top
	jump = c.jump * b.jump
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
	floor_max_angle = deg_to_rad(50)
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
	var torso := CapsuleMesh.new()
	torso.radius = 0.28
	torso.height = 1.2
	Build.mesh(rider, torso, c.color, Vector3(0, 0.75, 0))
	var head := SphereMesh.new()
	head.radius = 0.24
	head.height = 0.48
	Build.mesh(rider, head, Color("f0c8a0"), Vector3(0, 1.55, 0))
	var cap := BoxMesh.new()
	cap.size = Vector3(0.3, 0.1, 0.5)
	Build.mesh(rider, cap, c.color.darkened(0.4), Vector3(0, 1.72, -0.12))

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
	return stat("luck") + 0.1 * item("penny") + 0.25 * item("clover") + 0.6 * item("foot") + 0.04 * item("streak") * mult

## Luck also nudges every random effect.
func chance(p: float) -> bool:
	return randf() < p * (1.0 + 0.5 * luck())

## Combo power: the live combo, or the fading hype left after banking one.
func power() -> float:
	return maxf(float(mult), hype)

func damage_mult() -> float:
	return damage * (1.0 + power() * 0.25 * combo_scale) * (1.5 if buffs.damage > 0 else 1.0) * stance_mult()

func stance_mult() -> float:
	if state == AIR: return 1.0 + stat("airdmg")
	if state == GRIND: return 1.0 + stat("grinddmg")
	return 1.0 + (stat("manualdmg") if manual else 0.0)

func rate_mult() -> float:
	return rate * (1.0 + 0.15 * item("rate")) * (1.0 + minf(power() * 0.08, 1.5))

func combo_value() -> int:
	return points * mult

func add_trick(trick: String, base: int) -> void:
	var n: int = repeats.get(trick, 0)
	repeats[trick] = n + 1
	points += int(base * (1.0 + stat("points")) / float(n + 1)) # repeats are worth less
	mult += 1
	last_trick = trick
	combo_grace = 1.2 * (1.0 + stat("grace"))
	main.hud.popup(trick)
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
	if mult >= 5:
		hp = minf(max_hp, hp + mult)
	main.hud.popup("BANKED  %d" % total)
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
		return
	hp -= amount * 100.0 / (100.0 + stat("armor") * 100.0)
	invuln = 0.6
	Pad.rumble(0.4, 0.7, 0.2)
	if hp <= 0 and item("spare") > 0:
		items["spare"] -= 1
		hp = max_hp
		invuln = 3.0
		main.hud.popup("SPARE BOARD!")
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
	hurt(8 * pow(0.7, tough))
	invuln = 1.8
	Pad.rumble(1, 1, 0.4)

func start_balance() -> void:
	balance = randf_range(-0.12, 0.12)
	balance_v = 0

## Returns false when balance is lost.
func do_balance(dt: float, control: float, difficulty: float) -> bool:
	balance_v += (balance * 5.0 * difficulty + control * 5.5) * dt
	balance_v *= pow(0.25, dt)
	balance += balance_v * dt
	return absf(balance) < 1.0

func step_balance_points(dt: float, trick: String) -> void:
	tick += dt
	points += int(tick >= 0.1) * 12
	if tick >= 0.1:
		tick = 0
	last_trick = trick
	combo_grace = 1.2 * (1.0 + stat("grace"))

func _physics_process(dt: float) -> void:
	if main.state != main.PLAY:
		return
	invuln = maxf(0, invuln - dt)
	rail_cd = maxf(0, rail_cd - dt)
	grind_buffer = maxf(0, grind_buffer - dt)
	for k in buffs:
		buffs[k] = maxf(0, buffs[k] - dt)
	hp = minf(max_hp, hp + stat("regen") * 10.0 * dt)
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
	if position.y < -10:
		position = Vector3(0, 1, 0)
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
	var cap := top * (1.12 if buffs.speed > 0 else 1.0)
	# THPS: you push automatically, crouching goes faster, pulling back brakes.
	var brake := maxf(0, Input.get_axis("lean_fwd", "lean_back") - 0.4) / 0.6
	var crouched := ollie_armed and Input.is_action_pressed("ollie")
	var push := 0.0 if brake > 0 else 1.0
	if crouched:
		cap *= 1.06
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
		if not do_balance(dt, control, wobble):
			bail()
			return
	if push > 0 and speed < cap:
		speed = minf(cap, speed + accel * push * maxf(0.08, 0.6 * (1.0 - speed / cap)) * dt)
	speed -= brake * 30 * dt
	speed -= (1.2 + maxf(0, speed - cap) * 0.6) * dt
	speed = maxf(speed, 0)
	heading -= steer * turn * (1.0 + stat("turn")) * lerpf(3.2, 2.0, clampf(speed / 25.0, 0, 1)) * dt
	if ollie_armed and Input.is_action_pressed("ollie"):
		charge = minf(1, charge + dt * 2.5)
	var normal := get_floor_normal() if is_on_floor() else Vector3.UP
	velocity = forward().slide(normal).normalized() * speed
	velocity.y -= 1.0 * float(normal.y > 0.99)
	if ollie_armed and not Input.is_action_pressed("ollie"):
		ollie_armed = false
		velocity.y = maxf(velocity.y, 0) + jump * lerpf(0.65, 1.0, charge)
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

func launch() -> void:
	state = AIR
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
	velocity.y -= GRAVITY * maxf(0.5, 1.0 - stat("float")) * dt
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
	move_and_slide()
	if is_on_floor():
		land()

func land() -> void:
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
	for n in gap_hit:
		add_trick(n + " GAP!", 1000)
		buffs.damage = 10.0
	gap_hit.clear()
	speed = Vector2(velocity.x, velocity.z).length()
	state = GROUND
	spin = 0
	combo_grace = 0.8 * (1.0 + stat("grace")) if combo_active() else 0.0
	Pad.rumble(0.3, 0.2, 0.1)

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
		if (along >= 0 and length - d < 0.5) or (along < 0 and d < 0.5):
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
		for n in gap_hit:
			add_trick(n + " GAP!", 1000)
			buffs.damage = 10.0
		gap_hit.clear()
		speed = maxf(speed, 12.0)
		state = GRIND
		grind_buffer = 0
		start_balance()
		add_trick("Boardslide" if absf(forward().dot(dir)) <= 0.6 else {"up": "Nosegrind", "down": "5-0", "upleft": "Crooked", "upright": "Crooked", "downleft": "Smith", "downright": "Feeble"}.get(direction(), "50-50"), 200)
		Pad.rumble(0.5, 0.2, 0.15)
		return true
	return false

func grind(dt: float, steer: float) -> void:
	var ab: Vector3 = rail.b - rail.a
	var dir := ab.normalized()
	rail_d += rail_dir * speed * dt
	speed = clampf(speed - dir.y * rail_dir * 10.0 * dt, 6.0, 40.0)
	step_balance_points(dt, "Grind")
	if not do_balance(dt, steer, wobble * 0.9):
		rail_cd = 0.6
		velocity = dir * rail_dir * speed * 0.3
		bail()
		return
	var travel := dir * rail_dir
	heading = lerp_angle(heading, atan2(-travel.x, -travel.z), minf(1, dt * 14))
	position = rail.a + dir * clampf(rail_d, 0, ab.length())
	velocity = travel * speed
	if ollie_armed and Input.is_action_pressed("ollie"):
		charge = minf(1, charge + dt * 2.5)
	var hop := ollie_armed and not Input.is_action_pressed("ollie")
	if hop or rail_d <= 0 or rail_d >= ab.length():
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
	var target := Basis.looking_at(f, up) * Basis(Vector3.UP, spin)
	if state == GROUND:
		target = target * Basis(Vector3.BACK, -steer * 0.22)
	if manual:
		target = target * Basis(Vector3.RIGHT, 0.3 - balance * 0.3)
	elif state == GRIND:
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
	rider.scale.y = lerpf(1.0, 0.7, charge) * (0.75 if trick_kind == "grab" else 1.0)
	body.visible = invuln <= 0 or state == BAIL or fmod(invuln, 0.16) < 0.1
