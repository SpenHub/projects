extends SceneTree
## Plays whole runs to check balance:
## godot --headless --path . --fixed-fps 120 -s tests/bot.gd -- <difficulty 0-3> <runs, 7 is one per skater> [seed]
const Save = preload("res://scripts/save.gd")

var m
var held := {}

func press(a: String, on: bool) -> void:
	if held.get(a, false) != on:
		held[a] = on
		if on: Input.action_press(a)
		else: Input.action_release(a)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	Save.path = "user://bot_save_%s.json" % OS.get_process_id()
	await process_frame
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.difficulty = Data.DIFFICULTIES[int(args[0])]
	if args.size() > 3: # mods, comma separated
		for id in args[3].split(","): m.mods[id] = true
	for r in int(args[1]):
		seed(1000 + r / Data.CHARACTERS.size() + (int(args[2]) if args.size() > 2 else 0)) # same luck for every skater
		m.start_run(Data.CHARACTERS[r % Data.CHARACTERS.size()], Data.BOARDS[0])
		await play()
		print("RUN %s %s time %d stage %d level %d kills %d combo %d items %d won %s | state %d mult %d grace %.1f manual %s lip %s at %s | boss seen %s, boss hp %d%%, van %s, %dm from van, hp %d" % [m.difficulty.id, m.player.char_id, m.time, m.stages_cleared + 1, m.level, m.kills, m.run_stats.get("combo", 0), m.player.items.values().reduce(func(x, y): return x + y, 0), m.won, m.player.state, m.player.mult, m.player.combo_grace, m.player.manual, m.player.rail.has("next"), m.player.position.snappedf(0.1), m.boss_spawned, 0 if m.boss.is_empty() else int(100 * m.boss.hp / m.boss.max_hp), m.van != null, 0 if m.van == null else int(m.van.position.distance_to(m.player.position)), m.player.hp])
	DirAccess.remove_absolute(Save.path)
	quit()

func play() -> void:
	var n := 0
	while m.state != m.OVER and m.time < 900:
		await physics_frame
		n += 1
		if m.state == m.LEVEL: m.choose(randi() % 3)
		elif m.state == m.SHOP: m.choose(m.options.size() - 1)
		elif m.state == m.VICTORY: m.choose(0)
		if m.state != m.PLAY: continue
		var p = m.player
		# Head for the van, then an affordable chest, then loose XP.
		var goal: Vector3 = Vector3.ZERO
		var best := 1e9
		if m.van: goal = m.van.position
		else:
			for c in m.chests:
				var d: float = c.node.position.distance_to(p.position)
				if m.cash >= m.chest_cost(c.uncommon) and d < best:
					best = d
					goal = c.node.position
			if best > 1e8:
				for g in m.gems:
					var d: float = g.position.distance_to(p.position)
					if d < best:
						best = d
						goal = g.position
		var to: Vector3 = goal - p.position
		var off := angle_difference(p.heading, atan2(-to.x, -to.z))
		press("steer_left", off > 0.15 and p.state == 0)
		press("steer_right", off < -0.15 and p.state == 0)
		# Slow down to make a tight turn, as a person would.
		var turning: bool = p.state == 0 and not p.manual and to.length() < 25 and absf(off) > 0.5 and p.speed > 8
		# An average player: an ollie and a kickflip every couple of seconds, the odd manual, spends its skill.
		press("ollie", (p.state == 0 and n % 200 < 40) or (p.state == 2 and n % 200 > 150))
		press("flip", p.state == 1 and n % 30 < 3 and p.velocity.y > 2)
		press("grind", m.van == null and p.state == 1 and p.velocity.y < 0)
		press("skill", n % 240 < 3)
		press("manual", m.van == null and p.state == 0 and n % 200 > 90 and n % 200 < 150)
		if p.manual:
			press("lean_back", p.balance < -0.1)
			press("lean_fwd", p.balance > 0.1)
		else:
			press("lean_back", turning)
			press("lean_fwd", false)
		if p.state == 2:
			press("steer_left", p.balance > 0.1)
			press("steer_right", p.balance < -0.1)
	if m.state != m.OVER: m.end_run("TIME")
