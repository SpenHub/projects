extends SceneTree
## godot --headless --path . --fixed-fps 120 -s tests/run_test.gd

const Save = preload("res://scripts/save.gd")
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
	main.player.reset_physics_interpolation()
	main.player.heading = 0
	await wait(10)

func _initialize() -> void:
	await process_frame
	Save.path = "user://test_save.json" # never touch the real save
	DirAccess.remove_absolute(Save.path)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(3)

	# Real joypad events, not just actions.
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_TRIGGER_RIGHT
	axis.axis_value = 1.0
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	for i in 4:
		a.pressed = true
		Input.parse_input_event(a.duplicate())
		await wait(4)
		a.pressed = false
		Input.parse_input_event(a.duplicate())
		await wait(4)
	check(main.state == main.PLAY, "controller A walks through the menus")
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
	await begin(Vector3(0, 0.1, 64))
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
	check(absf(main.ground_height(Vector3(95, 0, -8)) - 3) < 0.01 and absf(main.ground_height(Vector3(0, 0, -8)) + 4) < 0.01 and main.ground_height(Vector3(0, 0, 60)) == 0, "height map")
	await begin(Vector3(4.6, 2.2, 48))
	main.player.heading = 0
	main.player.velocity = Vector3(0, 0, -8)
	main.player.speed = 8
	main.player.launch()
	Input.action_press("grind")
	await wait(6)
	check(main.player.state == 2, "ramp side edge is grindable")
	Input.action_release("grind")
	await begin(Vector3(95, 3.2, 0))
	main.player.position = Vector3(93.5, 1.4, 48)
	main.player.position = Vector3(79.5, 1.3, 50)
	main.player.velocity = Vector3(0, 0, -8)
	main.player.launch()
	Input.action_press("grind")
	await wait(6)
	check(main.player.state == 2, "platform edge is grindable")
	Input.action_release("grind")
	await begin(Vector3(95, 3.2, -8))
	main.spawn(1.0)
	main.enemies[0].node.position = Vector3(75, 0, -6)
	for n in 600: main.move_enemies(1.0 / 120)
	check(main.enemies[0].node.position.y > 2.5, "enemies climb to the player (y %.1f)" % main.enemies[0].node.position.y)
	# Bowls: ride up, air out of the lip, come back in, for a long time
	await begin(Vector3(0, -3.9, -8))
	main.player.heading = PI
	main.player.speed = 18
	main.xp_need = 1e9
	var airs := 0
	var low := 0.0
	var high := 0.0
	var was_vert := false
	var bails := 0
	for n in 1800:
		await physics_frame
		if main.player.vert and not was_vert: airs += 1
		was_vert = main.player.vert
		bails += int(main.player.state == 3)
		low = minf(low, main.player.position.y)
		high = maxf(high, main.player.position.y)
	check(airs >= 3 and high > 2 and bails == 0, "vert airs out of the pool (%d airs, high %.1f, bail ticks %d)" % [airs, high, bails])
	check(low > -4.3, "never falls through the pool (low %.2f)" % low)
	for b in main.bowls:
		for k in 8:
			await begin(b.pos + Vector3.UP * (0.1 - b.depth))
			main.player.heading = TAU * k / 8 + 0.2
			main.player.speed = 16
			main.xp_need = 1e9
			low = 0
			for n in 400:
				await physics_frame
				low = minf(low, main.player.position.y)
			if low < -b.depth - 0.3 or main.player.position.length() > 150:
				check(false, "%s direction %d (low %.1f)" % [b.name, k, low])
	check(true, "rode every bowl in 8 directions")
	await begin(Vector3(0, -3.9, -8))
	main.player.heading = 0
	main.player.speed = 18
	Input.action_press("lean_fwd")
	for n in 300:
		await physics_frame
		if main.player.position.y > -0.1 and main.player.state == 0: break
	check(main.player.position.y > -0.1 and main.player.state == 0, "holding forward rides out of the pool")
	Input.action_release("lean_fwd")
	# Channel gap: crossing counts, hopping in place does not
	await begin(Vector3(0, 0.1, 60))
	for land_x in [-31.0, -24.0]:
		main.player.clear_combo()
		main.player.launch_x = -23.0
		main.player.gap_hit = {"Kidney Channel": main.gaps[0]}
		main.player.position.x = land_x
		main.player.score_gaps()
		check((main.player.mult == 1) == (land_x < -27), "channel gap from -23 to %.0f" % land_x)
	# Coping grind goes round more than one piece
	await begin(Vector3(0, 0.1, 60))
	var lip = main.rails[10]
	main.player.position = lip.a + Vector3.UP * 0.5
	main.player.heading = atan2(-(lip.b - lip.a).x, -(lip.b - lip.a).z)
	main.player.speed = 14
	main.player.velocity = Vector3.ZERO
	main.player.launch()
	Input.action_press("grind")
	for n in 150:
		await physics_frame
		main.player.balance = 0
		main.player.balance_v = 0
	check(main.player.state == 2 and main.player.rail != lip, "coping grind follows the lip")
	Input.action_release("grind")
	# A lip grind always ends, even with perfect balance
	main.player.position = main.rails[10].a + Vector3.UP * 0.5
	main.player.heading = atan2(-(lip.b - lip.a).x, -(lip.b - lip.a).z)
	main.player.speed = 40
	main.player.rail_cd = 0
	main.player.velocity = Vector3.ZERO
	main.player.launch()
	Input.action_press("grind")
	await wait(5)
	var grinding: bool = main.player.state == 2
	Input.action_release("grind")
	var held_for := 0
	while main.player.state == 2 and held_for < 3000:
		await physics_frame
		main.player.balance = 0
		main.player.balance_v = 0
		held_for += 1
	check(grinding and held_for < 1800, "lip grinds wear out (%.1fs)" % (held_for / 120.0))
	# Drop in from the roll-in with no input
	await begin(Vector3(0, 3.1, 94))
	main.xp_need = 1e9
	var dropped := false
	for n in 1500:
		await physics_frame
		dropped = dropped or (main.player.position.y < -3.5 and absf(main.player.position.x) < 4)
	check(dropped, "opening line drops straight into the pool")
	check(main.player.position.y > -6 and absf(main.player.position.x) < 101 and absf(main.player.position.z) < 101, "opening line stays in the park (%s)" % main.player.position)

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
	await begin(Vector3(15, 0.1, 60))
	base = main.player.damage_mult()
	var hp0: float = main.player.max_hp
	main.give_item(Items.LIST.filter(func(x): return x.id == "glass")[0])
	check(absf(main.player.damage_mult() - base * 2) < 0.01 and main.player.max_hp == hp0 / 2, "glass deck")
	main.spawn(1.0)
	var foe = main.enemies[0]
	foe.node.position = main.player.position + Vector3(30, 0, 0)
	main.player.items["guillotine"] = 1
	main.hit(foe, foe.max_hp * 0.8)
	check(not foe.dead, "paper cutter spares healthy enemies")
	main.hit(foe, foe.max_hp * 0.1)
	check(foe.dead, "paper cutter finishes weak enemies")
	main.spawn(1.0)
	foe = main.enemies[0]
	foe.freeze = 1.0
	var spot: Vector3 = foe.node.position
	main.move_enemies(0.1)
	check(foe.node.position == spot, "frozen enemies stop")
	foe.freeze = 0.0
	foe.bleed = 3.0
	foe.bleed_dmg = 1.0
	var foe_hp: float = foe.hp
	main.move_enemies(0.1)
	check(foe.hp < foe_hp, "bleeding hurts")
	var ids := {}
	for it in Items.LIST: ids[it.id] = true
	check(ids.size() == Items.LIST.size(), "item ids are unique (%d)" % ids.size())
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

	# Enemy kinds, elites, bosses, winning
	for kind in Data.ENEMIES:
		await begin(Vector3(15, 0.1, 60))
		main.player.max_hp = 1e6
		main.player.hp = 1e6
		main.xp_need = 1e9
		main.spawn(1.0, kind)
		var k: Dictionary = main.enemies[0]
		k.hp = 1e9
		k.max_hp = 1e9
		k.act_t = 0.1
		k.node.position = main.player.position + Vector3(0, 0, -15)
		var shots_seen := 0
		for n in 360:
			await physics_frame
			shots_seen = maxi(shots_seen, main.hostile.size())
		check(main.player.hp < 1e6 or shots_seen > 0, "%s is a threat" % kind.id)
	await begin(Vector3(15, 0.1, 60))
	main.time = 1000.0
	check(main.pick_kind() != null and Data.ENEMIES.all(func(x): return x.from < 1000), "all kinds open late")
	main.time = 0.0
	main.spawn(1.0)
	var el: Dictionary = main.enemies[0]
	var plain_hp: float = el.hp
	main.make_elite(el, Data.ELITES[2])
	check(el.hp > plain_hp * 3.9, "elites are tougher")
	el.node.position = main.player.position + Vector3(2, 0, 0)
	main.player.invuln = 0
	var before_hp: float = main.player.hp
	main.hit(el, 1e9)
	check(main.player.hp < before_hp, "volatile elite bursts")
	# Shockwave: hits on the ground, misses in the air
	for airborne in [false, true]:
		main.player.invuln = 0
		main.player.hp = main.player.max_hp
		main.player.state = 1 if airborne else 0
		main.add_wave(main.player.position + Vector3(5, 0, 0))
		main.waves[-1].r = 4.9
		main.move_hostile(0.01)
		check((main.player.hp == main.player.max_hp) == airborne, "shockwave, airborne %s" % airborne)
	# Stages: boss, van, next park, final boss, endless
	await begin(Vector3(15, 0.1, 60))
	main.difficulty = Data.DIFFICULTIES[0]
	for st in Data.STAGES.size():
		main.player.max_hp = 1e6
		main.player.hp = 1e6
		main.xp = -1e9
		main.spawn_t = 1e9
		check(main.stage == st and main.chests.size() == 12 and main.stations.size() == 4, "stage %s set up" % Data.STAGES[st].id)
		var lowest := 0.0
		for n in 900:
			await physics_frame
			lowest = minf(lowest, main.player.position.y)
		check(lowest > -8 and absf(main.player.position.x) < 102, "riding stage %s blind (low %.1f)" % [Data.STAGES[st].id, lowest])
		main.stage_time = Data.BOSS_AT
		await wait(3)
		check(not main.boss.is_empty() and main.boss.final == (st == 2), "right boss on stage %d" % (st + 1))
		main.hit(main.boss, 1e9)
		await wait(3)
		if st == 2:
			check(main.state == main.VICTORY, "killing the final boss wins")
			main.choose(1)
		check(main.van != null, "van arrives")
		main.player.position = main.van.position
		await wait(3)
		check(main.stage == (st + 1) % 3 and main.van == null and main.enemies.is_empty(), "van leads to the next stage")
	main.stages_cleared = 5
	main.enter_stage(2)
	main.stage_time = Data.BOSS_AT
	await wait(3)
	check(not main.boss.final, "final boss comes once")
	main.enter_stage(0)

	# Stations
	await begin(Vector3(15, 0.1, 60))
	var by := {}
	for st in main.stations: by[st.kind] = st
	main.use_station(by.trader)
	check(main.player.items.is_empty(), "trader needs something to swap")
	var mine: Dictionary = main.item_pool(by.trader.item.tier).filter(func(x): return x.id != by.trader.item.id)[0]
	main.give_item(mine)
	main.use_station(by.trader)
	check(main.player.item(mine.id) == 0 and main.player.item(by.trader.item.id) == 1, "trader swaps")
	var dollars: float = main.cash
	main.use_station(by.blood)
	check(main.player.hp < main.player.max_hp * 0.7 and main.cash > dollars, "blood for cash")
	main.use_station(by.idol)
	check(main.player.item(by.idol.item.id) == 1 and not main.stations.has(by.idol), "idol curses once")
	main.use_station(by.shop)
	main.cash = 0
	main.choose(0)
	check(main.state == main.SHOP and by.shop.stock.size() == 3, "shop needs cash")
	main.cash = 1000
	main.choose(0)
	check(by.shop.stock.size() == 2 and main.cash < 1000, "shop sells")
	main.choose(2)
	check(main.state == main.PLAY, "leaving the shop")
	# Skills
	for sk in Data.SKILLS:
		await begin(Vector3(15, 0.1, 60))
		main.player.use_skill(sk)
		await wait(5)
		check(main.player.skill_t > 0, "skill " + sk)
	# Tricks
	await begin(Vector3(0, -3.9, -8))
	main.player.heading = PI
	main.player.speed = 18
	main.xp = -1e9
	Input.action_press("grind")
	var stalled := false
	for n in 300:
		await physics_frame
		main.player.balance = 0
		if main.player.state == 4: stalled = true
		if stalled and n > 280: Input.action_release("grind")
	Input.action_release("grind")
	check(stalled, "lip stall")
	for n in 120: await physics_frame
	check(main.player.state != 4 and main.player.position.y > -4.5, "drops back in from a stall")
	await begin(Vector3(98, 3, 60))
	main.player.heading = -0.5
	main.player.velocity = main.player.forward() * 16
	main.player.launch()
	main.player.rail_cd = 9
	Input.action_press("grind")
	var rode := false
	for n in 60:
		await physics_frame
		rode = rode or main.player.state == 5
	Input.action_release("grind")
	check(rode, "wall ride")
	await wait(200)
	check(main.player.state != 5, "wall ride ends")

	# Saves and unlocks
	await begin(Vector3(15, 0.1, 60))
	Save.data = Save.fresh()
	var grom: Dictionary = Data.CHARACTERS.filter(func(x): return x.id == "grom")[0]
	check(not Save.unlocked(grom) and Save.unlocked(Data.CHARACTERS[0]), "locked by default")
	main.combo_banked(6000)
	main.kills = 100
	main.player.hp = 0
	main.game_over()
	check(main.state == main.OVER and Save.unlocked(grom) and main.hud.title.text.contains("Grom"), "goal unlocks and is announced")
	var coins: int = Save.data.coins
	main.end_run("again")
	check(coins >= 10 and Save.data.coins == coins, "coins are paid once (%d)" % coins)
	Save.load_file()
	check(Save.data.coins == coins and Save.unlocked(grom), "save survives a reload")
	var cruiser: Dictionary = Data.BOARDS[3]
	Save.data.coins = 59
	check(not Save.buy(cruiser), "cannot overspend")
	Save.data.coins = 61
	check(Save.buy(cruiser) and Save.unlocked(cruiser) and Save.data.coins == 1 and not Save.buy(cruiser), "buying a board")
	main.open_list(main.DIFFICULTY, "x", Data.DIFFICULTIES)
	main.choose(3)
	check(main.state == main.DIFFICULTY, "locked difficulty cannot be started")
	var bad := FileAccess.open(Save.path, FileAccess.WRITE)
	bad.store_string("{broken")
	bad.close()
	Save.load_file()
	check(Save.data.coins == 0 and FileAccess.file_exists(Save.path + ".bad"), "damaged save is kept and replaced")
	var locked_items := Items.LIST.filter(func(x): return not Save.unlocked(x))
	check(locked_items.size() == 8 and [0, 1, 2].all(func(t): return main.item_pool(t).size() > 3), "locked items stay out of the pool")
	main.open_log()
	check(main.hud.cells.get_child_count() == Items.LIST.size() + Data.ACHIEVEMENTS.size(), "collection lists every item")
	for ch in Data.CHARACTERS:
		for bo in Data.BOARDS:
			main.start_run(ch, bo)
			main.spawn_t = 1e9
			await wait(5)
			if main.player.damage_mult() <= 0 or main.player.hp <= 0: check(false, ch.id + " " + bo.id)
	check(true, "every skater rides every board")
	main.start_run(Data.CHARACTERS[0], Data.BOARDS[0])
	main.difficulty = Data.DIFFICULTIES[3]
	main.spawn(1.0, Data.ENEMIES[0])
	check(main.enemies[0].max_hp == 14.0 * Data.DIFFICULTIES[3].hp, "difficulty scales enemies")
	main.difficulty = Data.DIFFICULTIES[0]

	# Sound and tutorial
	var snd = load("res://scripts/sound.gd")
	for k in snd.RECIPES:
		if snd.make(k).data.size() < 1000: check(false, "sound " + k)
	var t_music := Time.get_ticks_msec()
	var samples: PackedFloat32Array = snd.tune()
	var loudest := 0.0
	for v in samples: loudest = maxf(loudest, absf(v))
	check(loudest > 0.2 and loudest < 1.2, "music is audible and not distorted (%.2f, %d ms to make)" % [loudest, Time.get_ticks_msec() - t_music])
	var used := {}
	for f in ["main", "player"]:
		var re := RegEx.create_from_string('sound\\.play\\("(\\w+)"')
		for hit in re.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)): used[hit.get_string(1)] = true
	check(used.keys().all(func(x): return snd.RECIPES.has(x)), "every played sound exists")
	Save.data = Save.fresh()
	await begin(Vector3(15, 0.1, 60))
	check(main.lesson == 0 and main.lesson_text() != "", "tutorial on the first run")
	main.player.velocity.y = 9
	main.player.launch()
	await wait(2)
	check(main.lesson == 1, "tutorial moves on")
	Save.data.best["runs"] = 1.0
	await begin(Vector3(15, 0.1, 60))
	check(main.lesson == -1, "tutorial only once")

	# Settings and rebinding
	Save.data = Save.fresh()
	var pad = root.get_node("Pad")
	main.to_menu()
	main.choose(2)
	for k in Data.SETTINGS.size():
		for n in Data.SETTINGS[k].options.size():
			main.choose(k)
		check(main.state == main.SETTINGS and int(Save.data.settings[Data.SETTINGS[k].id]) == 0, "setting %s cycles round" % Data.SETTINGS[k].id)
	main.choose(2 + Data.SETTINGS.size() - 1)
	check(main.state == main.TITLE, "settings go back to the title")
	await begin(Vector3(15, 0.1, 60))
	main.open_pause()
	main.choose(1)
	main.leave_settings()
	check(main.state == main.PAUSE, "settings go back to the pause menu")
	main.choose(0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E # grind's key
	key.pressed = true
	check(pad.rebind("ollie", key) and pad.binds["ollie"][3] == "E" and pad.binds["grind"][3] == "Space", "rebinding trades keys")
	check(InputMap.event_is_action(key, "ollie") and not InputMap.event_is_action(key, "grind"), "new key works")
	var packed: Dictionary = JSON.parse_string(JSON.stringify(pad.pack()))
	key.physical_keycode = KEY_SPACE
	pad.rebind("ollie", key)
	pad.unpack(packed)
	check(pad.binds["ollie"][3] == "E", "buttons survive saving")
	pad.rebind("ollie", key)
	check(pad.binds["ollie"][3] == "Space" and pad.binds["grind"][3] == "E", "back to normal")
	key.physical_keycode = KEY_ESCAPE
	check(not pad.rebind("ollie", key), "Esc cannot be taken")

	await begin(Vector3(15, 0.1, 60))
	for n in 10: main.player.add_trick("Kickflip", 250)
	check(main.player.mult == 4, "spamming one trick stops paying (x%d)" % main.player.mult)
	var early_grace: float = main.player.grace()
	main.player.mult = 60
	check(main.player.grace() < early_grace * 0.3, "long combos get harder to keep")
	main.player.clear_combo()

	# Jump, gear, health bars
	for hold in [4, 30]:
		await begin(Vector3(15, 0.1, 80))
		main.player.speed = 5
		Input.action_press("ollie")
		await wait(hold)
		Input.action_release("ollie")
		var top_y := 0.0
		for n in 160:
			await physics_frame
			top_y = maxf(top_y, main.player.position.y)
		check(top_y > (1.8 if hold == 4 else 2.4), "jump after %d ms: %.2f m" % [hold * 1000 / 120, top_y])
	var Gear = load("res://scripts/gear.gd")
	check(Items.LIST.all(func(x): return Gear.PARTS.has(x.id)) and Gear.PARTS.size() == Items.LIST.size(), "every item can be seen on the skater")
	await begin(Vector3(15, 0.1, 60))
	for it in Items.LIST: main.give_item(it)
	check(main.player.gear.size() == Items.LIST.size(), "gear appears")
	main.take_item(Items.LIST[0])
	check(not main.player.gear.has(Items.LIST[0].id), "gear goes away")
	await begin(Vector3(15, 0.1, 60))
	for n in 20:
		main.spawn(1.0)
		main.enemies[-1].node.position = main.player.position + Vector3(n - 10, 0, -12)
	await process_frame
	await process_frame
	check(main.bars.visible_instance_count == 40, "a health bar per enemy (%d)" % main.bars.visible_instance_count)
	var iced: Dictionary = main.enemies[0]
	iced.freeze = 0.5
	main.move_enemies(0.01)
	check(iced.get("ice") != null, "frozen enemies show ice")
	iced.freeze = 0.0
	main.move_enemies(0.01)
	check(iced.get("ice") == null, "ice melts")

	# The quick search must match a full sort
	await begin(Vector3(15, 0.1, 60))
	for n in 100:
		main.spawn(1.0, Data.ENEMIES[0])
		main.enemies[-1].node.position = main.player.position + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
	var from: Vector3 = main.player.position
	var same := true
	for q in [[12.0, 5], [40.0, 1], [28.0, 200], [1.0, 3], [40.0, 0]]:
		var full: Array = main.enemies.filter(func(x): return x.node.position.distance_to(from) < q[0])
		full.sort_custom(func(x, y): return x.node.position.distance_squared_to(from) < y.node.position.distance_squared_to(from))
		var quick: Array = main.nearest_enemies(from, q[0], q[1])
		same = same and quick.map(func(x): return x.node) == full.slice(0, q[1]).map(func(x): return x.node)
	check(same, "nearest enemy search is correct")

	# Pausing and closing
	await begin(Vector3(15, 0.1, 60))
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var paused_on_focus: bool = main.state == main.PAUSE
	main.resume()
	Input.joy_connection_changed.emit(0, false)
	check(paused_on_focus and main.state == main.PAUSE, "pauses when the window loses focus or a controller drops")
	main.resume()
	await wait(30)
	var coins_before: int = Save.data.coins
	main._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(main.committed and Save.data.coins > coins_before, "closing the window keeps the run's coins")

	# The van marker
	await begin(Vector3(15, 0.1, 60))
	main.open_exit()
	await wait(3)
	var vm: Label = main.hud.van_mark
	var vr := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	check(vm.visible and vm.text.contains("VAN") and vr.encloses(vm.get_rect()), "van marker shows on screen (%s at %s)" % [vm.text.replace("\n", " "), vm.position])
	main.player.heading += PI
	await wait(60)
	check(vm.visible and vr.encloses(vm.get_rect()), "van marker stays on screen when the van is behind you")

	# Mods
	Save.data.wins["normal"] = 1
	main.to_menu()
	main.choose(0)
	main.choose(0)
	main.choose(0)
	main.choose(0) # title, skater, board, difficulty
	var at_mods: bool = main.state == main.MODS
	main.choose(0)
	main.choose(1)
	main.choose(1)
	main.choose(Data.MODS.size())
	check(at_mods and main.state == main.PLAY and main.mod("swarm") and not main.mod("fragile"), "mods can be turned on and off before a run (at_mods %s, state %d, mods %s)" % [at_mods, main.state, main.mods])
	main.spawn(1.0, Data.ENEMIES[0])
	var swarm_hp: float = main.enemies[-1].max_hp
	main.mods = {}
	main.spawn(1.0, Data.ENEMIES[0])
	check(is_equal_approx(swarm_hp * 2.0, main.enemies[-1].max_hp), "swarm halves enemy health (%.1f vs %.1f)" % [swarm_hp, main.enemies[-1].max_hp])
	Save.data.wins.erase("normal")

	# Daily Run
	main.to_menu()
	main.choose(3)
	var pick: Array = main.daily_pick()
	var daily_luck: float = randf()
	main.to_menu()
	main.choose(3)
	check(main.daily_run and main.player.char_id == pick[0].id and main.player.board_id == pick[1].id and randf() == daily_luck, "daily run uses the day's skater, board and luck")
	main.score = 1234
	main.end_run("TEST")
	check(main.daily_record().tries == 1 and main.daily_record().best == 1234, "daily run keeps today's best")
	Save.data.daily.day = "2000-01-01"
	check(main.daily_record().tries == 0, "a new day starts fresh")
	main.to_menu()
	main.choose(0)

	# The camera stays inside the park
	await begin(Vector3(0, 0.1, 97))
	await wait(30)
	check(absf(main.cam.position.z) <= 98.6, "camera stays inside the walls (z %.1f)" % main.cam.position.z)

	# Level-ups are not held back by a combo
	await begin(Vector3(15, 0.1, 60))
	main.player.mult = 3
	main.player.state = main.player.GROUND
	main.xp = main.xp_need
	main.check_level()
	check(main.state == main.LEVEL and main.player.mult == 3, "level-up opens during a combo, combo kept")
	await begin(Vector3(15, 0.1, 60))
	main.player.state = main.player.GRIND
	main.xp = main.xp_need
	main.check_level()
	var held: bool = main.state == main.PLAY
	main.time += 7.0
	main.check_level()
	check(held and main.state == main.LEVEL, "level-up waits for a grind, but not forever")
	main.player.state = main.player.GROUND

	# Load limits
	await begin(Vector3(15, 0.1, 60))
	main.xp = -1e9
	for n in 250:
		main.spawn(1.0, Data.ENEMIES[0])
		main.enemies[-1].node.position = Vector3(80, 0, -60)
		main.hit(main.enemies[-1], 1e9)
	var worth := 0
	for g in main.gems: worth += g.get_meta("worth", 1)
	check(main.gems.size() == 200 and worth == 250, "crystals merge without losing XP (%d hold %d)" % [main.gems.size(), worth])
	main.player.items["boom"] = 1
	for n in 60:
		main.spawn(1.0, Data.ENEMIES[0])
		main.enemies[-1].node.position = Vector3(80 + n % 8, 0, -60 + n / 8)
	main.hit(main.enemies[0], 1e9)
	check(main.pending.size() == 1, "explosions wait their turn")
	await wait(120)
	check(main.pending.is_empty(), "explosion chain ends")
	main.fx_used = 99
	main.spawn(1.0, Data.ENEMIES[0])
	main.enemies[-1].node.position = Vector3(-80, 0, -60)
	var hp_then: float = main.enemies[-1].hp
	var target_e: Dictionary = main.enemies[-1]
	main.blast(Vector3(-80, 0, -60), 4.0, 5.0, Color.WHITE)
	check(target_e.hp < hp_then, "damage lands even when effects are skipped")

	# Combat, levelling, stress
	await begin(Vector3(15, 0.1, 60))
	for n in 5: main.spawn(1.0)
	main.player.max_hp = 1e6
	main.player.hp = 1e6
	await wait(900)
	check(main.kills > 0, "auto-fire kills (%d)" % main.kills)
	main.player.position = Vector3(15, 0.1, 60)
	main.player.clear_combo()
	main.player.state = 0
	main.player.manual = false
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
