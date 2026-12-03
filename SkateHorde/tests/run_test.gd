extends SceneTree
## godot --headless --path . --fixed-fps 120 -s tests/run_test.gd

var main
var fails := 0

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	fails += int(not ok)

func wait(n: int) -> void:
	for i in n:
		await physics_frame

func begin(pos := Vector3(0, 0.1, 60)) -> void:
	main.start_run(Data.CHARACTERS[0], Data.BOARDS[0])
	main.spawn_t = 1e9
	main.player.position = pos
	main.player.heading = 0
	await wait(10)

func _initialize() -> void:
	await process_frame
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(3)

	# Real joypad events, not just actions.
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_TRIGGER_RIGHT
	axis.axis_value = 1.0
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	for i in 2:
		a.pressed = true
		Input.parse_input_event(a.duplicate())
		await wait(4)
		a.pressed = false
		Input.parse_input_event(a.duplicate())
		await wait(4)
	check(main.state == main.PLAY, "controller A walks through both menus")
	main.spawn_t = 1e9
	var hopped := false
	for n in 30:
		hopped = hopped or main.player.velocity.y > 1
		await physics_frame
	check(not hopped, "menu confirm does not cause an ollie")
	await wait(60)
	check(main.player.speed > 5, "auto-push (speed %.1f)" % main.player.speed)
	main.to_menu()
	OS.delay_msec(1100)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await wait(4)
	check(not root.get_node("Pad").using_pad, "click switches prompts to mouse")
	axis.axis = JOY_AXIS_LEFT_X
	Input.parse_input_event(axis.duplicate())
	await wait(4)
	check(main.selected == 1 and root.get_node("Pad").using_pad, "stick takes over after a mouse click")
	axis.axis_value = 0
	Input.parse_input_event(axis.duplicate())
	click.pressed = false
	Input.parse_input_event(click.duplicate())
	await wait(3)

	# Ollie + kickflip
	await begin(Vector3(15, 0.1, 60))
	main.player.speed = 10
	Input.action_press("ollie")
	await wait(50)
	Input.action_release("ollie")
	await wait(4)
	check(main.player.state == 1, "ollie leaves the ground")
	Input.action_press("flip")
	await wait(3)
	Input.action_release("flip")
	var i := 0
	while main.player.state == 1 and i < 300:
		await physics_frame
		i += 1
	check(main.player.mult == 1, "kickflip lands (mult %d)" % main.player.mult)
	await wait(140)
	check(main.score > 0 and main.player.mult == 0, "combo banks (score %d)" % main.score)

	# Gap
	await begin(Vector3(0, 0.1, 50))
	main.player.speed = 22
	i = 0
	while main.player.buffs.damage <= 0 and i < 400:
		main.player.speed = maxf(main.player.speed, 20)
		await physics_frame
		i += 1
	check(main.player.buffs.damage > 0, "clearing the gap gives the damage buff (z %.1f)" % main.player.position.z)

	# Grind
	await begin(Vector3(30, 0.1, 55))
	main.player.speed = 12
	Input.action_press("ollie")
	await wait(30)
	Input.action_release("ollie")
	Input.action_press("grind")
	i = 0
	while main.player.state != 2 and i < 200:
		await physics_frame
		i += 1
	check(main.player.state == 2, "grind snaps to rail")
	Input.action_release("grind")

	# Manual: crits, and unbalanced bail
	await begin(Vector3(15, 0.1, 60))
	main.player.speed = 12
	Input.action_press("manual")
	await wait(5)
	check(main.player.manual, "manual starts")
	main.player.balance = 0.95
	main.player.balance_v = 1
	await wait(20)
	check(main.player.state == 3, "losing balance bails")
	Input.action_release("manual")
	await wait(200)
	check(main.player.state == 0, "recovers from bail")

	await begin(Vector3(15, 0.1, 60))
	main.player.speed = 12
	Input.action_press("lean_fwd")
	await wait(8)
	Input.action_release("lean_fwd")
	Input.action_press("lean_back")
	await wait(4)
	Input.action_release("lean_back")
	await wait(2)
	check(main.player.manual, "up-down flick starts a manual")

	# Spin ramps
	await begin(Vector3(15, 0.1, 60))
	main.player.velocity.y = 14
	main.player.launch()
	Input.action_press("spin_right")
	await wait(10)
	var early: float = absf(main.player.spin_v)
	await wait(50)
	check(absf(main.player.spin_v) > early * 2, "spin ramps (%.1f to %.1f)" % [early, absf(main.player.spin_v)])
	Input.action_release("spin_right")

	# Combos and combat
	await begin(Vector3(15, 0.1, 60))
	var base: float = main.player.damage_mult()
	main.player.mult = 8
	main.player.points = 1000
	check(main.player.damage_mult() >= base * 2.9 and main.player.rate_mult() > 1.5, "combo x8 boosts damage and fire rate")
	for n in 5: main.spawn(1.0)
	for e in main.enemies: e.node.position = main.player.position + Vector3(3, 0, randf())
	var drops: int = main.shrines.size()
	main.player.bank()
	check(main.kills == 5, "banking blasts nearby enemies (%d)" % main.kills)
	check(main.shrines.size() == drops + 1, "big combo drops an item")
	check(main.player.damage_mult() > base, "hype lingers")

	# Shrines
	var s = main.shrines[0]
	main.player.position = Vector3(s.node.position.x + 5, 0.1, s.node.position.z)
	main.player.points = s.need - 1
	main.player.mult = 1
	main.player.combo_grace = 9
	main.update_shrines(0.01)
	check(main.shrines.has(s), "too-small combo does not unlock")
	main.player.points = s.need
	main.update_shrines(0.01)
	check(not main.shrines.has(s) and main.player.item(s.item.id) == 1, "big enough combo unlocks")

	# Wall crash: get up and ride away without help
	await begin(Vector3(15, 0.1, -80))
	main.player.speed = 22
	await wait(500)
	check(main.player.position.z > -95 and main.player.speed > 5, "rides away after hitting a wall (z %.0f)" % main.player.position.z)
	main.spawn(1.0)
	main.enemies[0].node.position = main.player.position + Vector3(0, 0, 90)
	main.move_enemies(0.01)
	check(main.enemies[0].node.position.distance_to(main.player.position) < 55, "left-behind enemy catches up")

	# Speed curve
	await begin(Vector3(15, 0.1, 95))
	await wait(120)
	var one: float = main.player.speed
	check(one > 5 and one < 14, "speed builds gently (%.1f after 1s)" % one)

	# Edges and height
	check(main.rails.size() > 60, "edges registered (%d)" % main.rails.size())
	check(absf(main.ground_height(Vector3(73, 0, 0)) - 8) < 0.01 and main.ground_height(Vector3(0, 0, 60)) == 0, "height map")
	await begin(Vector3(4.6, 2.2, 36))
	main.player.heading = 0
	main.player.velocity = Vector3(0, 0, -8)
	main.player.speed = 8
	main.player.launch()
	Input.action_press("grind")
	await wait(6)
	check(main.player.state == 2, "ramp side edge is grindable")
	Input.action_release("grind")
	await begin(Vector3(63, 8.6, 0))
	main.player.position = Vector3(65.5, 8.5, 5)
	main.player.velocity = Vector3(0, 0, -8)
	main.player.launch()
	Input.action_press("grind")
	await wait(6)
	check(main.player.state == 2, "platform edge is grindable")
	Input.action_release("grind")
	await begin(Vector3(73, 8.2, 0))
	main.spawn(1.0)
	main.enemies[0].node.position = Vector3(60, 0, 2)
	for n in 600: main.move_enemies(1.0 / 120)
	check(main.enemies[0].node.position.y > 7, "enemies climb to the player (y %.1f)" % main.enemies[0].node.position.y)
	# Ride the whole side line up to the skyway, touching nothing
	await begin(Vector3(73, 0.1, 62))
	main.player.position = Vector3(73, 0.1, 53)
	main.player.speed = 14
	var peak := 0.0
	for n in 500:
		await physics_frame
		peak = maxf(peak, main.player.position.y)
	check(peak > 7.9, "ramps lead up to the skyway (peak %.1f)" % peak)

	# Cash, chests, luck
	await begin(Vector3(15, 0.1, 60))
	check(main.chests.size() == 12, "chests placed")
	var c = main.chests[0]
	main.player.position = c.node.position
	main.cash = main.chest_cost(false) - 1
	main.update_chests(0.01)
	check(main.chests.has(c), "cannot open without cash")
	main.cash += 1
	main.update_chests(0.01)
	check(not main.chests.has(c) and main.player.items.size() >= 1 and main.cash == 0, "chest pays out")
	var plain := 0
	var lucky := 0
	for n in 4000:
		plain += int(main.weighted([79, 19, 2], 0.0) > 0)
		lucky += int(main.weighted([79, 19, 2], 1.0) > 0)
	check(lucky > plain * 1.4, "luck improves rolls (%d vs %d of 4000)" % [lucky, plain])
	main.player.items["penny"] = 2
	main.player.bonus["luck"] = 0.1
	main.player.items["clover"] = 0
	main.player.items["foot"] = 0
	main.player.items["streak"] = 0
	check(absf(main.player.luck() - 0.3) < 0.001, "luck adds up")
	var first: Array = main.offer().map(func(u): return u.id)
	var second: Array = main.offer().map(func(u): return u.id)
	check(first.all(func(x): return x not in second), "consecutive level-ups do not repeat")

	# Upgrades, and every item at once under fire
	for u in Data.UPGRADES: main.upgrade(u.id, u.amt)
	check(main.player.legs > 1 and main.player.tough == 1 and main.player.jump > 9.5, "new upgrades apply")
	for it in Items.LIST:
		for n in 3: main.give_item(it)
	for n in 60: main.spawn(1.0)
	main.player.max_hp = 1e6
	main.player.hp = 1e6
	main.xp_need = 1e9
	for n in 1200:
		if main.state == main.LEVEL: main.choose(0)
		await physics_frame
	check(main.kills > 30, "all items together (%d kills)" % main.kills)
	main.player.items["spare"] = 1
	main.player.items["block"] = 0
	main.player.invuln = 0
	main.player.hurt(1e9)
	check(main.state == main.PLAY, "spare board revives")

	# Combat, levelling, stress
	await begin(Vector3(15, 0.1, 60))
	for n in 5: main.spawn(1.0)
	main.player.max_hp = 1e6
	main.player.hp = 1e6
	await wait(900)
	check(main.kills > 0, "auto-fire kills (%d)" % main.kills)
	main.gain_xp(100)
	await wait(5)
	check(main.state == main.LEVEL, "level-up opens")
	main.choose(0)
	await wait(1)
	var levels := 0
	while levels < 40:
		if main.state == main.LEVEL: main.choose(0)
		else: await wait(1)
		levels += 1
	main.xp = -1e9
	if main.state == main.LEVEL: main.choose(0)
	for n in 150 - main.enemies.size(): main.spawn(1.0)
	var t0 := Time.get_ticks_usec()
	for n in 60: main.move_enemies(1.0 / 120)
	print("INFO 150 enemies: %.2f ms/tick" % ((Time.get_ticks_usec() - t0) / 60000.0))
	main.player.invuln = 0
	main.player.hurt(1e9)
	check(main.state == main.OVER, "death ends run")
	print("FAILURES: ", fails)
	quit(fails)
