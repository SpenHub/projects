extends Node3D

const Save = preload("res://scripts/save.gd")
const Sound = preload("res://scripts/sound.gd")
enum { CHARACTER, BOARD, PLAY, LEVEL, PAUSE, OVER, VICTORY, TITLE, DIFFICULTY, LOG, SHOP, SETTINGS, CONTROLS, MODS }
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
var bowls: Array = []
var amp_t := 8.0
var vac_t := 12.0
var gaps: Array = []
var enemies: Array = []
var shots: Array = []
var gems: Array = []
var time := 0.0
var spawn_t := 1.0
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
var hostile: Array = [] # enemy projectiles
var waves: Array = [] # boss shockwaves
var boss := {}
var won := false
var picked_board := 0
var difficulty: Dictionary = Data.DIFFICULTIES[0]
var run_stats := {}
var committed := true
var park: Node3D
var stage := 0
var stages_cleared := 0
var stage_time := 0.0
var boss_spawned := false
var van: Node3D
var world_env: Environment
var sky_mat: ProceduralSkyMaterial
var sun_light: DirectionalLight3D
var stations: Array = []
var sound: Node
var shake := 0.0
var bursts := 0
var flair_at := {}
var rings := 0
var pending: Array = [] # explosions waiting their turn
var blast_gen := 0
const MAX_GEMS := 200
const MAX_FX := 8 # new rings, beams and blast balls per step; damage is never skipped
var fx_used := 0
var bars: MultiMesh
var lesson := -1 # first-run tutorial step, -1 when done
var near := {} # the station in reach

## Pause when the window loses focus; keep a run's coins if the window is closed.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == PLAY:
		open_pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and player and not committed and state in [PLAY, PAUSE, LEVEL, SHOP, VICTORY]:
		end_run("RUN ENDED")

func _ready() -> void:
	Save.load_file()
	sound = Sound.new()
	add_child(sound)
	Pad.unpack(Save.data.binds)
	Pad.rebound.connect(controls_changed)
	Input.joy_connection_changed.connect(func(_id: int, connected: bool):
		if not connected and state == PLAY:
			open_pause())
	apply_settings()
	build_world()
	cam = Camera3D.new()
	cam.fov = 75
	cam.position = Vector3(0, 14, 40)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.look_at(Vector3.ZERO)
	make_bars()
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	to_menu()

func open(s: int, text: String, opts: Array) -> void:
	state = s
	options = opts
	selected = 0
	hud.show_menu(text, opts)

## Locked rows show what it takes to unlock them.
func open_list(s: int, text: String, rows: Array) -> void:
	open(s, text, rows.map(func(r): return r if Save.unlocked(r) else {"id": r.id, "name": r.name, "desc": "LOCKED\n" + Save.goal_text(r), "color": Color("c9bda6"), "row": r}))

## False if it is still locked. Coin unlocks are bought on the spot.
func allowed(row: Dictionary) -> bool:
	return Save.unlocked(row) or Save.buy(row)

func resume() -> void:
	state = PLAY
	hud.menu.visible = false
	if player:
		player.charge = 0
		player.ollie_blocked = true # ignore the confirm press until it is let go

func choose(i: int) -> void:
	sound.play("menu")
	match state:
		CHARACTER:
			if allowed(Data.CHARACTERS[i]):
				picked_character = i
				open_list(BOARD, "CHOOSE A BOARD", Data.BOARDS)
		BOARD:
			if not Save.unlocked(Data.BOARDS[i]):
				if allowed(Data.BOARDS[i]):
					open_list(BOARD, "CHOOSE A BOARD", Data.BOARDS) # bought: show it
					selected = i
			else:
				picked_board = i
				open_list(DIFFICULTY, "HOW HARD?", Data.DIFFICULTIES)
		DIFFICULTY:
			if allowed(Data.DIFFICULTIES[i]):
				difficulty = Data.DIFFICULTIES[i]
				daily_run = false
				randomize() # a Daily Run's fixed luck must not carry over
				if Data.MODS.any(func(m): return Save.unlocked(m)):
					open_mods(0)
				else:
					start_run(Data.CHARACTERS[picked_character], Data.BOARDS[picked_board])
		MODS:
			if i >= Data.MODS.size():
				start_run(Data.CHARACTERS[picked_character], Data.BOARDS[picked_board])
			elif Save.unlocked(Data.MODS[i]):
				mods[Data.MODS[i].id] = not mod(Data.MODS[i].id)
				open_mods(i)
		TITLE:
			match i:
				0: open_list(CHARACTER, "CHOOSE A SKATER", Data.CHARACTERS)
				1: open_log()
				2: open_settings(TITLE)
				3: start_daily()
				4: get_tree().quit()
		SETTINGS:
			change_setting(i)
		CONTROLS:
			if i < Pad.CAN_REBIND.size():
				Pad.waiting = Pad.CAN_REBIND[i]
				hud.title.text = "PRESS A NEW BUTTON (Esc cancels)"
			else:
				open_settings(back_to)
		LOG:
			to_menu()
		SHOP:
			buy_stock(i)
		LEVEL:
			upgrade(options[i].id, options[i].amt)
			resume()
			if xp >= xp_need:
				gain_xp(0)
		PAUSE:
			if i == 0:
				resume()
			elif i == 1:
				open_settings(PAUSE)
			else:
				end_run("RUN ENDED")
		VICTORY:
			if i == 0:
				end_run("THE PARK IS YOURS")
			else:
				resume()
		OVER:
			to_menu()

func to_menu() -> void:
	open(TITLE, "SKATEHORDE", [
		{"name": "Skate", "desc": "Start a run"},
		{"name": "Collection", "desc": "Items and records"},
		{"name": "Settings", "desc": "Sound, screen, controls, help"},
		{"name": "Daily Run", "desc": daily_text()},
		{"name": "Quit", "desc": ""}])

## Daily Run: everyone gets the same skater, board and starting luck for the day.
var daily_run := false

func today() -> String:
	return Time.get_date_string_from_system()

func daily_seed() -> int:
	return int(today().replace("-", ""))

func daily_pick() -> Array:
	var n := daily_seed()
	return [Data.CHARACTERS[n % Data.CHARACTERS.size()], Data.BOARDS[(n / 7) % Data.BOARDS.size()]]

## Today's record; a new day starts fresh.
func daily_record() -> Dictionary:
	var d: Dictionary = Save.data.daily
	if d.get("day", "") != today():
		d.clear()
		d.merge({"day": today(), "best": 0, "tries": 0})
	return d

func daily_text() -> String:
	var pick := daily_pick()
	var d := daily_record()
	var text := "Today: %s on %s, Normal" % [pick[0].name, pick[1].name]
	if d.tries > 0:
		text += "\nBest today %d (%d tries)" % [d.best, d.tries]
	return text

## Mods picked for this run; they stay picked for the next one.
var mods := {}
var kin_pick := 0

func mod(id: String) -> bool:
	return mods.get(id, false)

func open_mods(keep: int) -> void:
	var rows: Array = []
	for m in Data.MODS:
		if Save.unlocked(m):
			rows.append({"name": m.name, "desc": ("ON\n" if mod(m.id) else "off\n") + m.desc, "color": Color("8fd18f") if mod(m.id) else Color.WHITE})
		else:
			rows.append({"name": m.name, "desc": "LOCKED\n" + Save.goal_text(m), "color": Color("c9bda6")})
	rows.append({"name": "Start run", "desc": ""})
	open(MODS, "MODS", rows)
	selected = keep

func start_daily() -> void:
	daily_run = true
	mods = {} # everyone plays the same Daily Run
	difficulty = Data.DIFFICULTIES[0]
	var pick := daily_pick()
	seed(daily_seed())
	start_run(pick[0], pick[1])

func open_pause() -> void:
	open(PAUSE, "PAUSED", [{"name": "Resume", "desc": ""}, {"name": "Settings", "desc": ""}, {"name": "Quit run", "desc": "Bank your coins and stop"}])
	hud.show_cells(hud.controls())

var back_to := TITLE # where the settings screen returns to

func open_settings(from: int, keep := 0) -> void:
	back_to = from
	var rows: Array = Data.SETTINGS.map(func(s): return {"name": s.name, "desc": s.options[posmod(int(Save.data.settings.get(s.id, 0)), s.options.size())]})
	rows.append({"name": "Controls", "desc": "Change buttons"})
	rows.append({"name": "Back", "desc": ""})
	open(SETTINGS, "SETTINGS", rows)
	selected = keep

func change_setting(i: int) -> void:
	if i < Data.SETTINGS.size():
		var s: Dictionary = Data.SETTINGS[i]
		Save.data.settings[s.id] = posmod(int(Save.data.settings.get(s.id, 0)) + 1, s.options.size())
		apply_settings()
		Save.store()
		open_settings(back_to, i)
	elif i == Data.SETTINGS.size():
		open_controls()
	else:
		leave_settings()

func leave_settings() -> void:
	if back_to == PAUSE:
		open_pause()
	else:
		to_menu()

func open_controls() -> void:
	var rows: Array = Pad.CAN_REBIND.map(func(a): return {"name": a.replace("_", " ").capitalize(), "desc": "%s\n%s" % [Pad.binds[a][2], Pad.binds[a][3]]})
	rows.append({"name": "Back", "desc": ""})
	open(CONTROLS, "CONTROLS", rows)

func controls_changed() -> void:
	Save.data.binds = Pad.pack()
	Save.store()
	var keep := selected
	open_controls()
	selected = keep

func apply_settings() -> void:
	for pair in [["Music", "music"], ["Sfx", "sfx"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]), linear_to_db(maxf(0.0001, Save.setting(pair[1]))))
	Pad.allow_rumble = Save.setting("rumble") > 0
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if Save.setting("screen") > 0 else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and Save.data.settings.has("screen"):
			DisplayServer.window_set_mode(mode)

## The one place to call Steam from once it is set up.
func award(a: Dictionary) -> void:
	if Engine.has_singleton("Steam"):
		var steam := Engine.get_singleton("Steam")
		steam.setAchievement(a.id)
		steam.storeStats()

func open_log() -> void:
	var found := 0
	var cells: Array = []
	for i in Items.LIST:
		if not Save.unlocked(i):
			cells.append(["LOCKED", Save.goal_text(i), Color("c9bda6")])
		elif i.id in Save.data.seen:
			found += 1
			cells.append([i.name, i.desc, Items.COLORS[i.tier]])
		else:
			cells.append(["???", "Not found yet", Color("c9bda6")])
	var won_total := 0
	for d in Save.data.wins.values():
		won_total += int(d)
	open(LOG, "ITEMS %d / %d     WINS %d     BEST COMBO %d     BEST SCORE %d     COINS %d" % [found, Items.LIST.size(), won_total, Save.best("combo"), Save.best("score"), Save.data.coins], [{"name": "Back", "desc": ""}])
	for a in Data.ACHIEVEMENTS:
		cells.append([a.name, "Done" if Save.unlocked(a) else Save.goal_text(a), Color("f3d3a6") if Save.unlocked(a) else Color("c9bda6")])
	hud.show_cells(cells)

func lockable() -> Array:
	return Data.CHARACTERS + Data.BOARDS + Data.DIFFICULTIES + Items.LIST + Data.ACHIEVEMENTS

## Banks the run into the save exactly once, then shows the summary.
func end_run(heading: String) -> void:
	if committed:
		return
	committed = true
	var locked_before := lockable().filter(func(r): return not Save.unlocked(r))
	run_stats.merge({"kills": kills, "chests": chests_opened, "score": score, "time": time, "runs": 1, "level": level}, true)
	Save.record(run_stats)
	var mod_bonus := 1.0
	var mod_names: Array = []
	for m in Data.MODS:
		if mod(m.id):
			mod_bonus += m.coins
			mod_names.append(m.name)
	var coins := ceili((kills / 10.0 + time / 30.0 + (40.0 if won else 0.0)) * difficulty.coins * mod_bonus)
	Save.data.coins += coins
	var daily_line := "" if mod_names.is_empty() else "\nMods: " + ", ".join(mod_names)
	if daily_run:
		var d := daily_record()
		d.tries += 1
		daily_line = "\nDAILY RUN  " + ("new best today!" if score > d.best else "best today %d" % d.best)
		d.best = maxi(d.best, score)
	Save.store()
	var text := "%s\n%d points     best combo %d     %d kills     level %d     %d:%02d\n+%d coins" % [heading, score, run_stats.get("combo", 0), kills, level, int(time) / 60, int(time) % 60, coins] + daily_line
	for a in Data.ACHIEVEMENTS:
		if Save.unlocked(a):
			award(a)
	var fresh := locked_before.filter(func(r): return Save.unlocked(r)).map(func(r): return r.name)
	if not fresh.is_empty():
		text += "\nUNLOCKED: " + ", ".join(fresh)
	open(OVER, text, [{"name": "Done", "desc": "Back to the menu"}])
	var cells: Array = []
	for i in Items.LIST:
		if player.item(i.id) > 0:
			cells.append(["%s x%d" % [i.name, player.item(i.id)], i.desc, Items.COLORS[i.tier]])
	hud.show_cells(cells)

func tally(stat: String, n: float) -> void:
	run_stats[stat] = run_stats.get(stat, 0.0) + n

func item_pool(tier: int) -> Array:
	return Items.LIST.filter(func(i): return i.tier == tier and Save.unlocked(i))

func game_over() -> void:
	if state == OVER:
		return
	end_run("SLAMMED")

func start_run(c: Dictionary, b: Dictionary) -> void:
	if run:
		run.queue_free()
	run = Node3D.new()
	add_child(run)
	enemies.clear()
	shots.clear()
	hostile.clear()
	waves.clear()
	boss = {}
	stations.clear()
	near = {}
	van = null
	stages_cleared = 0
	won = false
	committed = false
	run_stats = {}
	flair_at = {}
	gems.clear()
	shrines.clear()
	chests.clear()
	chests_opened = 0
	chest_t = 20
	cash = 0
	last_offer = []
	drop_need = 500
	shrine_t = 25
	amp_t = 8
	vac_t = 12
	time = 0
	spawn_t = 1
	score = 0
	kills = 0
	level = 1
	xp = 0
	xp_need = 5
	cam_yaw = 0
	cam_offset = 0
	kin_pick = randi()
	player = Player.new()
	player.main = self
	run.add_child(player)
	player.setup(c, b)
	if player.board_id == "mystery":
		give_item(item_pool(1).pick_random())
	enter_stage(0)
	lesson = 0 if Save.best("runs") == 0 else -1
	resume()

## Moves the run to a stage: new park, new loot, no leftovers.
func enter_stage(i: int) -> void:
	for list in [enemies, shots, hostile, waves, shrines, chests, stations]:
		for x in list:
			x.node.queue_free()
			x["dead"] = true
		list.clear()
	for g in gems:
		g.queue_free()
	gems.clear()
	pending.clear()
	if van:
		van.queue_free()
		van = null
	boss = {}
	near = {}
	boss_spawned = false
	stage_time = 0
	if stage != i or park == null:
		build_stage(i)
	var st: Dictionary = Data.STAGES[i]
	player.bank()
	player.position = st.start[0]
	player.heading = st.start[1]
	player.velocity = Vector3.ZERO
	player.speed = 0
	player.rail = {}
	player.manual = false
	player.launch()
	player.state = Player.GROUND
	player.reset_physics_interpolation()
	cam_yaw = player.heading
	for k in 3:
		add_shrine(shrine_spot())
	for k in 12:
		add_chest(k % 3 == 2)
	for kind in ["trader", "shop", "idol", "blood"]:
		add_station(kind)
	hud.popup("STAGE %d\n%s" % [stages_cleared + 1, st.name], 2.5)

func next_stage() -> void:
	stages_cleared += 1
	tally("stages", 1)
	enter_stage(stages_cleared % Data.STAGES.size())

func open_exit() -> void:
	if van:
		return
	van = Node3D.new()
	var at: Vector3 = Data.STAGES[stage].exit
	at.y = ground_height(at)
	van.position = at
	var shape := BoxMesh.new()
	shape.size = Vector3(3, 2.4, 5.5)
	Build.mesh(van, shape, Color("c97a4a"), Vector3(0, 1.7, 0))
	var top := BoxMesh.new()
	top.size = Vector3(3.05, 0.8, 5.0)
	Build.mesh(van, top, Color("f3e3c4"), Vector3(0, 3.2, 0))
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.6
	beam_mesh.bottom_radius = 0.6
	beam_mesh.height = 80
	var light := Build.mesh(van, beam_mesh, Color.WHITE, Vector3(0, 42, 0))
	light.material_override = see_through(Color("f3d3a6"), 0.35)
	run.add_child(van)
	hud.popup("THE VAN IS HERE\nRide to the light when you are ready", 3.0)

# --- stations: press grab while rolling past ---

func add_station(kind: String) -> void:
	var n := Node3D.new()
	n.position = chest_spot()
	var s := {"node": n, "kind": kind, "cool": 0.0, "uses": 3}
	var c: Color = {"trader": Color("5f8f8a"), "shop": Color("c9a24e"), "idol": Items.COLORS[3], "blood": Color("a84444")}[kind]
	match kind:
		"trader":
			s["item"] = item_pool(weighted([70, 25, 5], 0.0)).pick_random()
			c = c.lerp(Items.COLORS[s.item.tier], 0.4)
		"shop":
			s["stock"] = [item_pool(0).pick_random(), item_pool(1).pick_random(), item_pool(2 if randf() < 0.25 else 1).pick_random()]
		"idol":
			s["item"] = item_pool(3).pick_random()
	var base := CylinderMesh.new()
	base.top_radius = 0.9
	base.bottom_radius = 1.2
	base.height = 0.7
	Build.mesh(n, base, c.darkened(0.4), Vector3(0, 0.35, 0))
	var top: Mesh = PrismMesh.new() if kind == "idol" else BoxMesh.new()
	top.size = Vector3.ONE * 1.2
	Build.mesh(n, top, c, Vector3(0, 1.4, 0), 0.15)
	run.add_child(n)
	n.reset_physics_interpolation()
	stations.append(s)

func station_text(s: Dictionary) -> String:
	match s.kind:
		"trader": return "TRADER: swap a random %s item for %s (%s)" % [["common", "uncommon", "legendary"][s.item.tier], s.item.name, s.item.desc]
		"shop": return "SHOP: look at the stock"
		"idol": return "CURSED IDOL: take %s (%s)" % [s.item.name, s.item.desc]
	return "BLOOD DONOR: lose 35%% of your health for $%d" % blood_pay()

func blood_pay() -> int:
	return int(30 * pow(1.12, chests_opened))

func update_stations(dt: float) -> void:
	near = {}
	for s in stations:
		s.cool -= dt
		if s.cool <= 0 and player.state == Player.GROUND and s.node.position.distance_to(player.position) < 3.5:
			near = s
	if not near.is_empty() and Input.is_action_just_pressed("grab"):
		use_station(near)
	if van and van.position.distance_to(player.position) < 9:
		next_stage()

func close_station(s: Dictionary) -> void:
	s.node.queue_free()
	stations.erase(s)
	near = {}

func use_station(s: Dictionary) -> void:
	s.cool = 1.0
	match s.kind:
		"trader":
			var have := Items.LIST.filter(func(i): return i.tier == s.item.tier and i.id != s.item.id and player.item(i.id) > 0)
			if have.is_empty():
				hud.popup("NOTHING TO SWAP")
				return
			take_item(have.pick_random())
			give_item(s.item)
		"shop":
			open_shop(s)
			return
		"idol":
			give_item(s.item)
		"blood":
			player.hp = maxf(1, player.hp - player.max_hp * 0.35)
			gain_cash(blood_pay())
	s.uses -= 1
	if s.uses <= 0 or s.kind == "idol":
		close_station(s)

## Undoes whatever give_item changed for good.
func take_item(i: Dictionary) -> void:
	player.items[i.id] -= 1
	player.refresh_gear()
	match i.id:
		"burrito": player.max_hp = maxf(1, player.max_hp - 25)
		"glass": player.max_hp *= 2
	player.hp = minf(player.hp, player.max_hp)

var shop := {}

func stock_cost(i: Dictionary) -> int:
	return ceili([20, 50, 140][i.tier] * pow(1.1, chests_opened + stages_cleared * 2))

func open_shop(s: Dictionary) -> void:
	shop = s
	var rows: Array = s.stock.map(func(i): return {"name": "%s  $%d" % [i.name, stock_cost(i)], "desc": i.desc, "color": Items.COLORS[i.tier]})
	rows.append({"name": "Leave", "desc": ""})
	open(SHOP, "SHOP     $%d" % int(cash), rows)

func buy_stock(i: int) -> void:
	if i >= shop.stock.size():
		shop.cool = 2.0
		resume()
		return
	var it: Dictionary = shop.stock[i]
	if cash < stock_cost(it):
		return
	cash -= stock_cost(it)
	give_item(it)
	shop.stock.remove_at(i)
	if shop.stock.is_empty():
		close_station(shop)
		resume()
	else:
		open_shop(shop)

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
	xp += n * (1.0 + (player.stat("xp") if player else 0.0)) * (1.0 + (player.item("knee") if player else 0))
	# Level-up menus wait until the player is rolling, so they never interrupt a trick.
	# A combo can still be going: the menu pauses its timer, and long combos would
	# otherwise hold back every level-up.

var level_ready := -1.0 # when the XP for the next level was reached

func check_level() -> void:
	if xp < xp_need:
		level_ready = -1.0
		return
	if level_ready < 0:
		level_ready = time
	# After 6 seconds it opens anyway, even mid-grind, so no loop can hold it back.
	if time - level_ready < 6.0 and (player.state != Player.GROUND or player.manual):
		return
	level_ready = -1.0
	xp -= xp_need
	xp_need *= 1.2
	level += 1
	sound.play("level")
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
		sound.wheels(0, 0)
		menu_input()
	elif Input.is_action_just_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		open_pause()
	draw_bars()
	if player and state in [PLAY, LEVEL, PAUSE, SHOP, SETTINGS, CONTROLS]:
		camera(dt)

func menu_input() -> void:
	if Pad.waiting != "":
		return
	var x := Input.get_axis("steer_left", "steer_right")
	var move := 0
	if Input.is_action_just_pressed("menu_left"): move = -1
	elif Input.is_action_just_pressed("menu_right"): move = 1
	elif absf(x) > 0.6 and not stick_held: move = int(signf(x))
	stick_held = absf(x) > 0.4
	if move != 0:
		sound.play("menu", 1.2)
	selected = posmod(selected + move, options.size())
	if Input.is_action_just_pressed("menu_ok"):
		choose(selected)
	elif Input.is_action_just_pressed("menu_back") and state in [CHARACTER, BOARD, DIFFICULTY, LOG]:
		to_menu()
	elif Input.is_action_just_pressed("menu_back") and state == SETTINGS:
		leave_settings()
	elif Input.is_action_just_pressed("menu_back") and state == CONTROLS:
		open_settings(back_to)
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
	# Stay inside the walls, or the camera looks down onto the top of one.
	want.x = clampf(want.x, -98.5, 98.5)
	want.z = clampf(want.z, -98.5, 98.5)
	want.y = maxf(want.y, ground_height(want) + 1.0)
	cam.position = cam.position.lerp(want, minf(1, dt * 14))
	cam.look_at(p + Vector3.UP * 1.5)
	shake = move_toward(shake, 0, dt * 1.6)
	cam.h_offset = randf_range(-1, 1) * shake * shake * 0.6 * Save.setting("shake")
	cam.v_offset = randf_range(-1, 1) * shake * shake * 0.6 * Save.setting("shake")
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
		spawn_t = maxf(0.2, 1.4 - time * 0.006) / (difficulty.spawn * (1.0 + 0.3 * player.item("cat")) * (2.0 if mod("swarm") else 1.0))
		for i in 1 + int(time / 60):
			spawn(1.0)
	stage_time += dt
	if stage_time >= Data.BOSS_AT and not boss_spawned:
		boss_spawned = true
		spawn_boss(stage == Data.STAGES.size() - 1 and not won)
	move_enemies(dt)
	if state != PLAY:
		return
	move_hostile(dt)
	if state != PLAY:
		return
	move_shots(dt)
	if state != PLAY:
		return # the final boss may have just died
	move_gems(dt)
	timed_items(dt)
	run_pending()
	teach()
	update_shrines(dt)
	update_chests(dt)
	if state == PLAY:
		update_stations(dt)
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

func pick_kind() -> Dictionary:
	var open_kinds := Data.ENEMIES.filter(func(k): return time >= k.from)
	if mod("kin"):
		return open_kinds[(kin_pick + stage) % open_kinds.size()]
	return open_kinds[weighted(open_kinds.map(func(k): return k.weight), 0.0)]

func spawn_boss(is_final: bool) -> void:
	spawn(5.0)
	var b: Dictionary = enemies[-1]
	b.final = is_final
	b.name = Data.FINAL_BOSS if is_final else Data.BOSSES[stages_cleared % Data.BOSSES.size()]
	if is_final:
		b.hp *= 2.5
		b.max_hp = b.hp
		b.node.scale *= 1.4
	# The health bar stays on the final boss while it lives.
	if boss.is_empty() or not boss.final:
		boss = b
	sound.play("boss")
	shake = 0.8
	hud.popup(b.name + "\nJump over the shockwaves", 2.5)

func spawn(size: float, kind := {}) -> void:
	if kind.is_empty():
		kind = Data.ENEMIES[0] if size > 1 else pick_kind()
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
		crit.material = Build.mat(Color("d9577a"), 3)
		var gem := PrismMesh.new()
		gem.size = Vector3(0.4, 0.5, 0.4)
		gem.material = Build.mat(Color("4dd2ff"), 1.5)
		shared = {"alien": alien, "deck": deck, "ball": ball, "crit": crit, "gem": gem}
	for part in [["alien", 1.0], ["deck", 0.2]]:
		var m := MeshInstance3D.new()
		m.mesh = shared[part[0]]
		m.position.y = part[1]
		if part[0] == "alien":
			m.mesh = body_mesh(kind.id)
			m.material_override = tint(Color("b0413e") if size > 1 else kind.color)
		else: # a thin board's shadow can't be seen; skipping it saves drawing time
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
	n.scale = Vector3.ONE * (kind.scale if size == 1 else 3.0)
	run.add_child(n)
	n.reset_physics_interpolation()
	enemies.append({"node": n, "hp": (14 + time * 0.25 + time * time * 0.0008) * (30.0 if size > 1 else 1.0), "speed": randf_range(kind.speed[0], kind.speed[1]), "size": 1.0 if size == 1 else 3.0, "vel": Vector3.ZERO, "dead": false, "bleed": 0.0, "bleed_t": 0.0, "bleed_dmg": 0.0, "freeze": 0.0})
	var e: Dictionary = enemies[-1]
	e.hp *= kind.hp * difficulty.hp * (0.5 if mod("swarm") else 1.0)
	e.merge({"kind": kind.id, "damage": kind.damage * difficulty.damage * (1.0 + time / 240.0), "elite": "", "act_t": randf_range(2, 4), "dash": 0.0, "windup": 0.0, "final": false, "name": ""})
	if size == 1 and time > 60 and randf() < minf(0.02 + time * 0.0002, 0.15):
		make_elite(e, Data.ELITES.pick_random())
	e["max_hp"] = e.hp

var tints := {}

func tint(c: Color) -> StandardMaterial3D:
	if not tints.has(c):
		tints[c] = Build.mat(c)
	return tints[c]

func make_elite(e: Dictionary, kind: Dictionary) -> void:
	e.elite = kind.id
	e.hp *= 4.0
	e.max_hp = e.hp
	e.damage *= 1.5
	if kind.id == "fast":
		e.speed *= 1.4
	e.node.scale *= 1.25
	var crown := TorusMesh.new() # a halo marks elites
	crown.inner_radius = 0.35
	crown.outer_radius = 0.5
	Build.mesh(e.node, crown, kind.color, Vector3(0, 2.1, 0), 0.5)
	(e.node.get_child(0) as MeshInstance3D).material_override = tint(kind.color)

## What each enemy does besides chasing. Returns the speed to chase at.
func enemy_act(e: Dictionary, to: Vector3, dist: float, dt: float) -> float:
	e.act_t -= dt
	if e.elite == "regen":
		e.hp = minf(e.max_hp, e.hp + e.max_hp * 0.04 * dt)
	if e.size > 1:
		if e.act_t <= 0 and dist < 26:
			e.act_t = 3.5 if e.final else 5.0
			add_wave(e.node.position)
			if e.final:
				for k in [-0.35, 0.0, 0.35]:
					spit(e, to.rotated(Vector3.UP, k))
		return e.speed
	match e.kind:
		"rusher": # stops to wind up, then dashes in a straight line
			if e.windup > 0:
				e.windup -= dt
				e.vel = e.vel.lerp(Vector3.ZERO, minf(1, dt * 10))
				if e.windup <= 0:
					e.dash = 0.7
					e.vel = to.normalized() * 26
				return 0.0
			if e.dash > 0:
				e.dash -= dt
				return -1.0
			if e.act_t <= 0 and dist < 20:
				e.act_t = 4.0
				e.windup = 0.6
		"spitter": # keeps its distance and shoots
			if e.act_t <= 0 and dist < 24:
				e.act_t = 2.8
				spit(e, to + player.velocity * Vector3(1, 0, 1) * 0.4)
			if dist < 12:
				return 0.0
	return e.speed

func spit(e: Dictionary, dir: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = shared.ball
	m.material_override = tint(Color("d9483b"))
	m.scale = Vector3.ONE * 1.6
	m.position = e.node.position + Vector3.UP * 1.1
	run.add_child(m)
	m.reset_physics_interpolation()
	var aim := dir.normalized() * 15
	aim.y = clampf((player.position.y + 0.6 - m.position.y) / maxf(0.3, dir.length() / 15), -8, 8)
	hostile.append({"node": m, "vel": aim, "life": 2.2, "damage": e.damage})

func add_wave(at: Vector3) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.93
	ring.outer_radius = 1.0
	var m := Build.mesh(run, ring, Color("d9483b"), at + Vector3.UP * 0.3, 0.4)
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	waves.append({"node": m, "r": 1.0, "hit": false})

## Shockwaves only hit skaters whose wheels are on the ground.
func move_hostile(dt: float) -> void:
	for h in hostile.duplicate():
		h.life -= dt
		h.node.position += h.vel * dt
		var struck: bool = h.node.position.distance_to(player.position + Vector3.UP * 0.6) < 1.1
		if struck and player.state != Player.BAIL:
			player.hurt(h.damage)
		if struck or h.life <= 0 or h.node.position.y < ground_height(h.node.position) - 0.5:
			h.node.queue_free()
			hostile.erase(h)
		if state != PLAY:
			return
	for w in waves.duplicate():
		w.r += 13.0 * dt
		w.node.scale = Vector3(w.r, 1, w.r)
		var off: Vector3 = player.position - w.node.position
		var flat := Vector2(off.x, off.z).length()
		if not w.hit and absf(flat - w.r) < 0.8 and absf(off.y) < 2.5 and player.state == Player.GROUND:
			w.hit = true
			player.hurt(15)
		if w.r > 26:
			w.node.queue_free()
			waves.erase(w)
		if state != PLAY:
			return

func move_enemies(dt: float) -> void:
	for e in enemies.duplicate(): # a blast can remove some on the way
		if e.dead:
			continue
		if e.bleed > 0:
			e.bleed -= dt
			e.bleed_t -= dt
			if e.bleed_t <= 0:
				e.bleed_t = 0.5
				flair("bleed", e.node.position + Vector3.UP, Color("b3202c"), 8, 0.06)
				hit(e, e.bleed_dmg)
				if e.dead:
					continue
		e.freeze = maxf(0, e.freeze - dt)
		show_ice(e)
		if e.freeze > 0:
			continue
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
		var chase := enemy_act(e, to, dist, dt)
		if chase >= 0:
			e.vel = e.vel.lerp(to.normalized() * chase, minf(1, dt * 2))
		n.position += e.vel * dt
		# Enemies ride up and down the level, popping early for tall ledges.
		var ground := ground_height(n.position)
		var ahead := ground_height(n.position + e.vel.normalized() * 2.0)
		var stand := maxf(ground, ahead)
		if e.kind == "flyer":
			stand = maxf(stand + 1.2, player.position.y + 0.3)
		n.position.y = move_toward(n.position.y, stand, (9.0 if e.kind == "flyer" else 14.0) * dt)
		if e.vel.length() > 0.5:
			n.rotation.y = atan2(-e.vel.x, -e.vel.z)
		if dist < 0.9 * e.size and absf(height) < 1.6 * e.size and player.state != Player.BAIL:
			player.hurt(e.damage * e.size)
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

## Nearest first. Keeps a short sorted list instead of sorting the whole crowd.
func nearest_enemies(from: Vector3, reach: float, count: int) -> Array:
	var best: Array = []
	var dists: Array[float] = []
	if count < 1:
		return best
	var limit := reach * reach
	for e in enemies:
		var d: float = (e.node as Node3D).position.distance_squared_to(from)
		if d >= limit:
			continue
		var at := dists.bsearch(d)
		best.insert(at, e)
		dists.insert(at, d)
		if best.size() > count:
			best.pop_back()
			dists.pop_back()
		if best.size() == count:
			limit = dists[-1]
	return best

func fire(from: Vector3, target: Dictionary, dmg: float, crit: bool) -> void:
	var m := MeshInstance3D.new()
	m.mesh = shared.crit if crit else shared.ball
	m.position = from
	m.scale = Vector3.ONE * minf(1.0 + player.power() * 0.08, 2.5)
	run.add_child(m)
	m.reset_physics_interpolation()
	sound.play("shoot")
	shots.append({"node": m, "target": target, "damage": dmg, "life": 1.5, "crit": crit})

func fx_ok() -> bool:
	fx_used += 1
	return fx_used <= MAX_FX

func move_shots(dt: float) -> void:
	fx_used = 0
	for s in shots.duplicate():
		s.life -= dt
		var done: bool = s.life <= 0 or s.target.dead
		if not done:
			var aim: Vector3 = s.target.node.position + Vector3.UP * s.target.size
			s.node.position = s.node.position.move_toward(aim, 55 * dt)
			if s.get("proc", false):
				if s.node.position.distance_to(aim) > 0.7:
					s.node.quaternion = Quaternion(Vector3.UP, (aim - s.node.position).normalized())
				flair("smoke", s.node.position, Color("d8d0c0"), 5, 0.05)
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
		dmg *= 1.0 + player.stat("boss") + 0.2 * player.item("bully")
	if e.hp > e.max_hp * 0.9:
		dmg *= 1.0 + 0.2 * player.item("shades")
	if e.node.position.distance_to(player.position) < 10:
		dmg *= 1.0 + 0.2 * player.item("elbow")
	e.hp -= dmg
	if e.size == 1 and player.item("guillotine") > 0 and e.hp < e.max_hp * (1.0 - pow(0.87, player.item("guillotine"))):
		e.hp = 0
		ring(e.node.position + Vector3.UP, 2.5, Color("d8dde2"))
	sound.play("hit")
	number(e.node.position + Vector3.UP * 2.2 * e.size, dmg)
	if e.hp > 0:
		return
	e.dead = true
	kills += 1
	sound.play("kill")
	burst(e.node.position + Vector3.UP, (e.node.get_child(0) as MeshInstance3D).material_override.albedo_color, 30 if e.size > 1 else 10)
	if e.size > 1:
		shake = 1.0
	gain_cash(40 if e.size > 1 else (14 if e.elite != "" else 2))
	if e.elite == "volatile":
		blast(e.node.position, 4.5, 0, Color("d9483b"))
		if e.node.position.distance_to(player.position) < 4.5:
			player.hurt(12)
	if e.size > 1:
		boss_down.call_deferred(e.final, e.node.position)
	for i in (12 if e.size > 1 else (5 if e.elite != "" else 1)):
		if gems.size() >= MAX_GEMS: # merge into one that is already there
			var old: MeshInstance3D = gems.pick_random()
			old.set_meta("worth", old.get_meta("worth", 1) + 1)
			old.scale = Vector3.ONE * 1.7
			continue
		var g := MeshInstance3D.new()
		g.mesh = shared.gem
		g.position = e.node.position + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)) * (e.size if i else 1.0)
		g.position.y = ground_height(g.position) + 0.5
		run.add_child(g)
		g.reset_physics_interpolation()
		gems.append(g)
	e.node.queue_free()
	enemies.erase(e)
	if player.protein < 100.0 * player.item("protein"):
		player.protein += 0.5 * player.item("protein")
		player.max_hp += 0.5 * player.item("protein")
	if player.item("bandaid") > 0:
		player.hp = minf(player.max_hp, player.hp + 2 * player.item("bandaid"))
		flair("heal", player.position + Vector3.UP, Color("6fbf5f"), 8)
	if player.chance(0.15 * player.item("cracker")):
		rocket(2.0)
	if player.item("boom") > 0 and blast_gen < 3 and pending.size() < 40:
		pending.append({"at": e.node.position, "dmg": 8.0 * player.item("boom") * player.damage_mult(), "gen": blast_gen + 1})

func boss_down(was_final: bool, at: Vector3) -> void:
	if state == OVER or not boss_spawned: # the stage may have changed
		return
	tally("bosses", 1)
	if not boss.is_empty() and boss.dead:
		boss = {}
		for e in enemies: # show another boss if one is still alive
			if e.size > 1:
				boss = e
	at.y = ground_height(at) + 1.2
	add_shrine(at, true)
	open_exit()
	if was_final and not won:
		won = true
		# Saved straight away: a win always counts.
		Save.data.wins[difficulty.id] = Save.wins(difficulty.id) + 1
		Save.store()
		open(VICTORY, "THE PARK IS YOURS\n%d points   %d kills   %d:%02d" % [score, kills, int(time) / 60, int(time) % 60], [
			{"name": "Finish", "desc": "End the run as a win"},
			{"name": "Keep skating", "desc": "Endless mode. It only gets harder."}])

func move_gems(dt: float) -> void:
	for g in gems.duplicate():
		var d: float = g.position.distance_to(player.position)
		if d < 7 * (1.0 + 0.5 * player.item("magnet") + player.stat("pickup") + (0.6 if player.board_id == "cruiser" else 0.0)):
			g.position = g.position.move_toward(player.position, 35 * dt)
		if d < 1.2:
			gain_xp(g.get_meta("worth", 1))
			g.queue_free()
			gems.erase(g)

func add_rail(a: Vector3, b: Vector3, posts := true) -> void:
	rails.append({"a": a, "b": b})
	var c := CylinderMesh.new()
	c.top_radius = 0.08
	c.bottom_radius = 0.08
	c.height = a.distance_to(b)
	var m := Build.mesh(park, c, Color("e8c547"), (a + b) / 2, 0.1)
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	for p in ([a.lerp(b, 0.05), a.lerp(b, 0.5), a.lerp(b, 0.95)] if posts else [a, b]):
		var post := CylinderMesh.new()
		post.top_radius = 0.06
		post.bottom_radius = 0.06
		post.height = p.y
		Build.mesh(park, post, Color("888888"), Vector3(p.x, p.y / 2, p.z))

## Two facing ramps with a gap between them, running along local Z.
func add_gap(gap_name: String, pos: Vector3, yaw: float, width: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	ramp(Vector3(9, 3, 8), pos + b * Vector3(0, 0, width / 2 + 4), yaw, Color("3f6f73"))
	ramp(Vector3(9, 3, 8), pos + b * Vector3(0, 0, -width / 2 - 4), yaw + PI, Color("3f6f73"))
	# Yaw is a multiple of 90 degrees, so an axis-aligned box fits.
	var s := (b * Vector3(9, 0, 1.5)).abs() + Vector3.UP * 14
	gaps.append({"name": gap_name, "box": AABB(pos - Vector3(s.x / 2, -1.5, s.z / 2), s)})
	var strip := BoxMesh.new()
	strip.size = (b * Vector3(9, 0, width)).abs() + Vector3.UP * 0.05
	Build.mesh(park, strip, Color("d9a441"), pos + Vector3.UP * 0.03)

func build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	world_env = e
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sky_mat = sm
	sm.sky_top_color = Color("6fa3b5")
	sm.sky_horizon_color = Color("f3d3a6")
	sm.ground_horizon_color = Color("f3d3a6")
	sm.ground_bottom_color = Color("d9b98f")
	sm.sun_angle_max = 12
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = Color("efcfa4")
	e.fog_density = 0.0016
	e.fog_aerial_perspective = 0.4
	e.fog_sky_affect = 0.15
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-28, 50, 0) # low, warm, long shadows
	sun.light_color = Color("ffdcae")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS # each split draws the scene again
	add_child(sun)
	build_stage(0)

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
		if player.item("juice") > 0:
			flair("juice", player.position + Vector3.UP, Color("ff9a3c"), 8)
	for i in 1 + player.item("lamp"):
		on_hit_effects(s, e, at, dmg)

func on_hit_effects(s: Dictionary, e: Dictionary, at: Vector3, dmg: float) -> void:
	if player.chance(0.08 * player.item("bomb")):
		blast(at, 4.0, dmg * 1.8, Color("ffb347"))
	if player.item("cherry") > 0 and player.chance(0.25):
		blast(at, 4.0 + player.item("cherry"), dmg * 0.65, Color("ff3d6e"))
	if player.chance(0.02 * player.item("bonk")):
		hit(e, dmg * 20)
		hud.popup("BONK!")
		ring(at, 6.0, Color("f2c14e"))
		burst(at + Vector3.UP, Color("f2c14e"), 30)
		sound.play("boom", 1.4)
		shake = maxf(shake, 0.6)
	if player.chance(0.1 * player.item("nail")):
		e.bleed = 3.0
		e.bleed_dmg = maxf(e.bleed_dmg, dmg * 0.4)
	if player.chance(0.08 * player.item("slush")):
		e.freeze = maxf(e.freeze, 1.5 if e.size == 1 else 0.4)
		burst(at + Vector3.UP, Color("9fdcff"), 12)
	if player.item("chain") > 0 and player.chance(0.25):
		for o in nearest_enemies(at, 12.0, 2 + player.item("chain")):
			beam(at + Vector3.UP, o.node.position + Vector3.UP)
			hit(o, dmg * 0.8)
	if player.chance(0.1 * player.item("rocket")) and not s.get("proc", false):
		rocket(3.0, dmg)

## Rockets cannot launch rockets.
func rocket(power: float, dmg := 0.0) -> void:
	var t := nearest_enemies(player.position, 40.0, 1)
	if not t.is_empty():
		fire(player.position + Vector3.UP * 2, t[0], (dmg if dmg > 0 else 10.0 * player.damage_mult()) * power, false)
		shots[-1]["proc"] = true
		shots[-1].node.mesh = rocket_mesh()
		shots[-1].node.scale = Vector3.ONE * 1.6
		burst(player.position + Vector3.UP * 2, Color("ff9a3c"), 10)

func timed_items(dt: float) -> void:
	amp_t -= dt
	if amp_t <= 0:
		amp_t = 8.0
		if player.item("amp") > 0:
			blast(player.position, 12.0, 40.0 * player.item("amp") * player.damage_mult(), Color("b86bff"))
	vac_t -= dt
	if vac_t <= 0:
		vac_t = 12.0 / maxi(1, player.item("vacuum"))
		if player.item("vacuum") > 0:
			ring(player.position, 18.0, Color("5aa9d6"))
			for g in gems:
				g.position = player.position
				g.reset_physics_interpolation()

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
	if fx_ok():
		var m := MeshInstance3D.new()
		m.mesh = SphereMesh.new() # radius 0.5
		m.material_override = see_through(c, 0.5)
		m.position = at
		m.scale = Vector3.ONE
		fade(m, Vector3.ONE * radius * 2, 0.35)
	ring(at, radius * 1.15, c)
	flair("blast", at + Vector3.UP * 0.5, c, 12, 0.08)
	if radius >= 5 and blast_depth == 0:
		sound.play("boom")
		shake = maxf(shake, minf(radius / 20.0, 0.7))
	blast_depth += 1
	for e in enemies.duplicate():
		if not e.dead and e.node.position.distance_to(at) < radius + e.size * 0.4:
			e.vel += (e.node.position - at).normalized() * 10 / e.size
			hit(e, dmg)
	blast_depth -= 1

func beam(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.1 or not fx_ok():
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, a.distance_to(b), 0.28)
	m.mesh = box
	m.material_override = see_through(Color("8fe8ff"), 0.9)
	m.position = (a + b) / 2
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	fade(m, Vector3(0.1, 1, 0.1), 0.35)
	burst(b, Color("8fe8ff"), 6)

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
	run_stats["combo"] = maxf(run_stats.get("combo", 0.0), total)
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

func add_shrine(at: Vector3, reward := false) -> void:
	var tier := weighted([0, 80, 20] if reward else [65, 28, 7], player.luck())
	var pool := item_pool(tier)
	var owned := 0
	for n in player.items.values():
		owned += n
	var need: int = roundi([400, 1500, 5000][tier] * (1.0 + 0.1 * owned) / 50.0) * 50
	if reward:
		need = 400 # boss drops are easy to unlock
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
	if i.id not in Save.data.seen:
		Save.data.seen.append(i.id)
	player.items[i.id] = player.item(i.id) + 1
	player.refresh_gear()
	ring(player.position, 4.0, Items.COLORS[i.tier])
	burst(player.position + Vector3.UP, Items.COLORS[i.tier], 24)
	match i.id:
		"burrito":
			player.max_hp += 25
			player.hp += 25
		"cinder":
			player.max_hp += 100
			player.hp += 100
		"glass":
			player.max_hp *= 0.5
			player.hp = minf(player.hp, player.max_hp)
	hud.popup("%s\n%s" % [i.name, i.desc], 2.5)
	Pad.rumble(0.6, 0.6, 0.3)
	sound.play("item")

# --- chests ---

func chest_cost(uncommon: bool) -> int:
	return ceili((60.0 if uncommon else 25.0) * pow(1.12, chests_opened) * pow(0.92, player.item("coupon")) * (0.75 if player.char_id == "gambler" else 1.0))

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
	if player.chance(1.0 - pow(0.9, player.item("key"))):
		hud.popup("FREE CHEST")
		burst(player.position + Vector3.UP, Color("f2c14e"), 24)
	else:
		cash -= cost
	chests_opened += 1
	var count := 2 if player.item("dice") > 0 and player.chance(0.15 * player.item("dice")) else 1
	for i in count:
		var tier := weighted([25, 65, 10] if c.uncommon else [79, 19, 2], player.luck())
		give_item(item_pool(tier).pick_random())
	blast(c.node.position, 4, 0, Items.COLORS[1] if c.uncommon else Color("c9a26b"))
	c.node.queue_free()
	chests.erase(c)

# --- level geometry: every solid also records its height and its edges ---

func platform(size: Vector3, pos: Vector3, c: Color) -> void:
	Build.box(park, size, pos + Vector3.UP * size.y / 2, c)
	solids.append({"size": size, "pos": pos, "yaw": 0.0, "ramp": false})
	var x := size.x / 2
	var z := size.z / 2
	var y := size.y
	var k := [Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(-x, y, z)]
	for i in 4:
		edges.append([pos + k[i], pos + k[(i + 1) % 4]])

func ramp(size: Vector3, pos: Vector3, yaw: float, c: Color) -> void:
	Build.ramp(park, size, pos, yaw, c)
	solids.append({"size": size, "pos": pos, "yaw": yaw, "ramp": true})
	var b := Basis(Vector3.UP, yaw)
	var x := size.x / 2
	var z := size.z / 2
	for e in [[Vector3(-x, size.y, -z), Vector3(x, size.y, -z)], [Vector3(-x, 0, z), Vector3(-x, size.y, -z)], [Vector3(x, 0, z), Vector3(x, size.y, -z)]]:
		edges.append([pos + b * e[0], pos + b * e[1]])

## One height per square metre, so lookups stay cheap for 150 enemies.
func bake_heights() -> void:
	heights.resize(204 * 204)
	for b in bowls:
		for gx in 204:
			for gz in 204:
				var off := Vector2(gx - 101.5 - b.pos.x, gz - 101.5 - b.pos.z)
				var d := Build.bowl_radius(b, off.angle()) - off.length()
				if d > 0:
					heights[gx * 204 + gz] = Build.bowl_height(b, d)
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
		var i := Build.mesh(park, m, Color("e8c547"), mid, 0.1)
		i.quaternion = Quaternion(Vector3.UP, (e[1] - e[0]).normalized())

## Builds stage geometry and scenery, replacing whatever was there.
func build_stage(i: int) -> void:
	if park:
		remove_child(park)
		park.queue_free()
	park = Node3D.new()
	add_child(park)
	for list in [rails, bowls, gaps, solids, edges]:
		list.clear()
	heights = PackedFloat32Array()
	stage = i
	var st: Dictionary = Data.STAGES[i]
	sky_mat.sky_top_color = st.sky
	for prop in ["sky_horizon_color", "ground_horizon_color"]:
		sky_mat.set(prop, st.haze)
	sky_mat.ground_bottom_color = st.haze.darkened(0.15)
	world_env.fog_light_color = st.haze
	sun_light.light_color = st.sun
	match st.id:
		"marseille": build_marseille()
		"hilltown": build_hilltown()
		"quarry": build_quarry()
	for k in [-1, 1]:
		var tall := 13.0 if st.id == "hilltown" else 5.0
		Build.box(park, Vector3(204, tall, 2), Vector3(0, tall / 2, k * 101), Color("e6dcc6"))
		Build.box(park, Vector3(2, tall, 204), Vector3(k * 101, tall / 2, 0), Color("e6dcc6"))
		invisible_wall(Vector3(204, 60, 2), Vector3(0, 35, k * 102))
		# Open land past the walls, so the camera never sees the edge of the world.
		Build.box(park, Vector3(800, 1, 298), Vector3(0, -0.5, k * 251), st.haze.darkened(0.25))
		Build.box(park, Vector3(298, 1, 204), Vector3(k * 251, -0.5, 0), st.haze.darkened(0.25))
		invisible_wall(Vector3(2, 60, 204), Vector3(k * 102, 35, 0))
		if st.id != "hilltown":
			rails.append({"a": Vector3(-100, 5, k * 100), "b": Vector3(100, 5, k * 100)})
			rails.append({"a": Vector3(k * 100, 5, -100), "b": Vector3(k * 100, 5, 100)})
	bake_heights()
	add_edges()
	scenery(st)

## Terraces stepping down to a plaza with a fountain bowl.
func build_hilltown() -> void:
	var stone := Color("b08a6a")
	var brick := Color("9c5238")
	bowls = [{"name": "Fountain", "pos": Vector3(0, 0, 55), "r": 17.0, "amp": 0.12, "lobes": 5, "turn": PI / 2, "depth": 3.0, "half": 20.0}]
	Build.bowl(park, bowls[0], Color("6f8f86"), stone)
	add_coping(bowls[0])
	build_floor(stone)
	platform(Vector3(200, 8, 40), Vector3(0, 0, -80), brick.darkened(0.1))
	platform(Vector3(200, 4, 60), Vector3(0, 0, -30), brick)
	for x in [-60, 0, 60]:
		ramp(Vector3(22, 4, 12), Vector3(x, 4, -54), 0.0, stone)
		ramp(Vector3(22, 4, 12), Vector3(x, 0, 6), 0.0, stone)
		# Handrails down both flights.
		for side in [-14, 14]:
			add_rail(Vector3(x + side, 9.0, -62), Vector3(x + side, 5.0, -46))
			add_rail(Vector3(x + side, 5.0, -2), Vector3(x + side, 1.0, 14))
	for x in [-1, 1]:
		platform(Vector3(3, 0.8, 24), Vector3(x * 35, 8, -80), stone)
		platform(Vector3(18, 0.8, 3), Vector3(x * 30, 4, -25), stone)
		platform(Vector3(3, 0.8, 22), Vector3(x * 40, 0, 55), brick)
		add_rail(Vector3(x * 75, 5.0, -38), Vector3(x * 75, 5.0, -10))
		add_rail(Vector3(x * 70, 1.0, 35), Vector3(x * 70, 1.0, 75))
		platform(Vector3(24, 3, 12), Vector3(x * 85, 0, 92), brick)
		ramp(Vector3(24, 3, 10), Vector3(x * 85, 0, 81), PI, stone)
	add_rail(Vector3(-50, 9.0, -70), Vector3(50, 9.0, -70))
	add_rail(Vector3(-60, 1.0, 84), Vector3(60, 1.0, 84))
	for x in [-1, 1]:
		add_gap("Alley" if x < 0 else "Market", Vector3(x * 85, 0, 35), 0, 8)

## One huge pit with a tightrope across it.
func build_quarry() -> void:
	var rock := Color("8f877f")
	var rust := Color("8a5a48")
	bowls = [
		{"name": "Pit", "pos": Vector3(0, 0, 0), "r": 38.0, "amp": 0.12, "lobes": 4, "turn": PI / 4, "depth": 6.0, "half": 44.0},
		{"name": "Sink", "pos": Vector3(-70, 0, 0), "r": 18.0, "amp": 0.1, "lobes": 3, "turn": 0.0, "depth": 4.0, "half": 20.5},
		{"name": "Crater", "pos": Vector3(70, 0, 0), "r": 18.0, "amp": 0.1, "lobes": 3, "turn": PI, "depth": 4.0, "half": 20.5},
	]
	for b in bowls:
		Build.bowl(park, b, Color("6f6a78"), rock)
		add_coping(b)
	build_floor(rock)
	gaps.append({"name": "West Cut", "cross": -45.0, "box": AABB(Vector3(-50, 0.5, -20), Vector3(14, 14, 40))})
	gaps.append({"name": "East Cut", "cross": 45.0, "box": AABB(Vector3(36, 0.5, -20), Vector3(14, 14, 40))})
	platform(Vector3(24, 3, 12), Vector3(0, 0, 93), rust)
	ramp(Vector3(24, 3, 12), Vector3(0, 0, 81), PI, rust)
	add_rail(Vector3(-42, 1.0, 0), Vector3(42, 1.0, 0), false)
	add_rail(Vector3(0, 1.0, 46), Vector3(0, 1.0, 64))
	for x in [-1, 1]:
		for z in [-1, 1]:
			platform(Vector3(30, 3, 12), Vector3(x * 70, 0, z * 70), rust)
			ramp(Vector3(30, 3, 10), Vector3(x * 70, 0, z * 70 - 11), PI, rock.darkened(0.2))
			ramp(Vector3(30, 3, 10), Vector3(x * 70, 0, z * 70 + 11), 0.0, rock.darkened(0.2))
			add_rail(Vector3(x * 70, 3.9, z * 70 - 6), Vector3(x * 70, 3.9, z * 70 + 6))
			platform(Vector3(4, 0.8, 18), Vector3(x * 40, 0, z * 70), rock.darkened(0.3))
	add_gap("Conveyor", Vector3(0, 0, -64), PI / 2, 10)
	add_rail(Vector3(-50, 1.0, -84), Vector3(50, 1.0, -84))

func build_marseille() -> void:
	var concrete := Color("a39178")
	var paint := Color("5d8a8c")
	var brick := Color("b5664a")
	# The pool: a three-lobed clover, with a narrow channel to the bowl on each side.
	bowls = [
		{"name": "Clover", "pos": Vector3(0, 0, -8), "r": 24.0, "amp": 0.2, "lobes": 3, "turn": PI / 2, "depth": 4.0, "half": 29.2},
		{"name": "Kidney", "pos": Vector3(-52.7, 0, -8), "r": 21.0, "amp": 0.1, "lobes": 2, "turn": 0.0, "depth": 3.0, "half": 23.5},
		{"name": "Deep End", "pos": Vector3(48.8, 0, -8), "r": 17.0, "amp": 0.12, "lobes": 2, "turn": 0.0, "depth": 5.0, "half": 19.6},
	]
	for b in bowls:
		Build.bowl(park, b, paint, concrete)
		add_coping(b)
	build_floor(concrete)
	# Slab joints, so speed is easy to see. Kept off the bowls.
	for z in [-98, -88, -78, -68, -58, -48, 28, 38, 48, 58, 68, 78, 88, 98]:
		var joint := BoxMesh.new()
		joint.size = Vector3(200, 0.02, 0.12)
		Build.mesh(park, joint, concrete.darkened(0.3), Vector3(0, 0.01, z))
	for x in range(-90, 91, 20):
		for z in [-70, 64]:
			var joint := BoxMesh.new()
			joint.size = Vector3(0.12, 0.02, 60 if z < 0 else 72)
			Build.mesh(park, joint, concrete.darkened(0.3), Vector3(x, 0.01, z))
	gaps.append({"name": "Kidney Channel", "cross": -27.0, "box": AABB(Vector3(-30, 0.5, -20), Vector3(6, 14, 24))})
	gaps.append({"name": "Deep End Channel", "cross": 27.0, "box": AABB(Vector3(24, 0.5, -20), Vector3(6, 14, 24))})
	# Roll-in, then the table gap that drops you into the pool.
	platform(Vector3(24, 3, 12), Vector3(0, 0, 93), brick)
	ramp(Vector3(24, 3, 12), Vector3(0, 0, 81), PI, brick)
	add_gap("Table", Vector3(0, 0, 44), 0, 6)
	for x in [-1, 1]:
		# Street rails beside the table.
		add_rail(Vector3(x * 30, 1.0, 50), Vector3(x * 30, 1.0, 28))
		# Funbox with a rail over the top.
		platform(Vector3(12, 1.6, 10), Vector3(x * 58, 0, 48), brick)
		ramp(Vector3(12, 1.6, 7), Vector3(x * 58, 0, 56.5), 0.0, concrete.darkened(0.2))
		ramp(Vector3(12, 1.6, 7), Vector3(x * 58, 0, 39.5), PI, concrete.darkened(0.2))
		add_rail(Vector3(x * 58, 2.4, 53), Vector3(x * 58, 2.4, 43))
		# Low ledges, like the benches round the park.
		platform(Vector3(3, 0.8, 18), Vector3(x * 78, 0, 46), concrete.darkened(0.3))
		platform(Vector3(22, 0.8, 3), Vector3(x * 45, 0, 72), concrete.darkened(0.3))
		platform(Vector3(22, 0.8, 3), Vector3(x * 42, 0, -50), concrete.darkened(0.3))
		# Banks up to grandstand decks in the corners.
		platform(Vector3(36, 3, 10), Vector3(x * 70, 0, -95), brick)
		ramp(Vector3(36, 3, 10), Vector3(x * 70, 0, -85), 0.0, concrete.darkened(0.2))
		platform(Vector3(26, 3, 14), Vector3(x * 80, 0, 93), brick)
		ramp(Vector3(26, 3, 10), Vector3(x * 80, 0, 81), PI, concrete.darkened(0.2))
		platform(Vector3(10, 3, 30), Vector3(x * 95, 0, -8), brick)
		ramp(Vector3(30, 3, 10), Vector3(x * 85, 0, -8), -x * PI / 2, concrete.darkened(0.2))
	add_gap("Back Deck", Vector3(0, 0, -66), PI / 2, 10)
	add_rail(Vector3(-45, 1.0, -76), Vector3(45, 1.0, -76))
	for x in [-1, 1]:
		add_rail(Vector3(x * 67, 3.6, 97), Vector3(x * 16, 3.6, 97))
	add_rail(Vector3(-52, 3.6, -95), Vector3(52, 3.6, -95))

## Flat deck everywhere that is not a bowl's own square.
func build_floor(c: Color) -> void:
	var xs: Array = [-102.0, 102.0]
	var zs: Array = [-102.0, 102.0]
	for b in bowls:
		xs.append_array([b.pos.x - b.half, b.pos.x + b.half])
		zs.append_array([b.pos.z - b.half, b.pos.z + b.half])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for k in zs.size() - 1:
			var size := Vector3(xs[i + 1] - xs[i], 1, zs[k + 1] - zs[k])
			if size.x < 0.01 or size.z < 0.01:
				continue
			var mid := Vector3((xs[i] + xs[i + 1]) / 2, -0.5, (zs[k] + zs[k + 1]) / 2)
			if not bowls.any(func(b): return absf(mid.x - b.pos.x) < b.half and absf(mid.z - b.pos.z) < b.half):
				Build.box(park, size, mid, c)

## Grindable lip. Each piece knows its neighbours, so grinds go all the way round.
func add_coping(b: Dictionary) -> void:
	var first := rails.size()
	var n := Build.BOWL_STEPS
	for i in n:
		var ends: Array = []
		for j in [i, i + 1]:
			var a: float = TAU * j / n
			ends.append(b.pos + Vector3(cos(a), 0, sin(a)) * Build.bowl_radius(b, a) + Vector3.UP * 0.1)
		rails.append({"a": ends[0], "b": ends[1], "next": first + (i + 1) % n, "prev": first + (i + n - 1) % n})
		var m := BoxMesh.new()
		m.size = Vector3(0.22, ends[0].distance_to(ends[1]) + 0.05, 0.22)
		var part := Build.mesh(park, m, Color("f4f0e6"), (ends[0] + ends[1]) / 2 - Vector3.UP * 0.1)
		part.quaternion = Quaternion(Vector3.UP, (ends[1] - ends[0]).normalized())

func invisible_wall(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	park.add_child(body)

## Looks only: park trees, the town, and the sea.
func scenery(stage_data: Dictionary) -> void:
	hills(stage_data)
	var sea := BoxMesh.new()
	sea.size = Vector3(900, 1, 600)
	Build.mesh(park, sea, Color("5b8f9c"), Vector3(-560, -7, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13 + stage # same every time
	for i in 44:
		var along := rng.randf_range(-100, 100)
		var out := rng.randf_range(108, 122)
		var at: Vector3 = [Vector3(along, -7, -out), Vector3(out, -7, along), Vector3(along, -7, out), Vector3(-out, -7, along)][i % 4]
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.4
		trunk.bottom_radius = 0.7
		trunk.height = 16
		Build.mesh(park, trunk, Color("7a5a3a"), at + Vector3.UP * 8)
		var top := SphereMesh.new()
		top.radius = rng.randf_range(4, 6)
		top.height = top.radius * 1.3
		Build.mesh(park, top, Color("4e7a3a").lightened(rng.randf() * 0.15), at + Vector3.UP * 17)
	for i in 20:
		var h := rng.randf_range(24, 46)
		var at := Vector3(rng.randf_range(150, 230), h / 2 - 8, -150 + i * 16)
		if i >= 10:
			at = Vector3(-60 + (i - 10) * 22, h / 2 - 8, rng.randf_range(-230, -160))
		var house := BoxMesh.new()
		house.size = Vector3(14, h, 14)
		Build.mesh(park, house, Color("ead9b8").darkened(rng.randf() * 0.15), at)
		var roof := PrismMesh.new()
		roof.size = Vector3(15, 4, 15)
		Build.mesh(park, roof, Color("c8643c"), at + Vector3.UP * (h / 2 + 2))

## Rolling low-poly hills that rise away from the park; the west side stays open sea.
func hills(stage_data: Dictionary) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7 + stage
	noise.frequency = 0.012
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # flat faces
	var step := 20.0
	var at := func(x: float, z: float) -> Vector3:
		var far := maxf(0, maxf(absf(x), absf(z)) - 125)
		var lift := far * 0.28 * (0.35 + 0.65 * (noise.get_noise_2d(x, z) + 0.5)) * clampf((x + 130) / 120, 0, 1)
		return Vector3(x, -8 + lift, z)
	for i in range(-8, 24):
		for k in range(-24, 24):
			var x := i * step
			var z := k * step
			if x >= -100 and x < 100 and z >= -100 and z < 100:
				continue # under the park
			var q: Array = [at.call(x, z), at.call(x + step, z), at.call(x + step, z + step), at.call(x, z + step)]
			var c := (stage_data.grass as Color).lerp(stage_data.rock, clampf((q[0] as Vector3).y / 60.0 + noise.get_noise_2d(z, x) * 0.4, 0, 1))
			for j in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.add_vertex(q[j])
	st.generate_normals()
	var m := Build.mesh(park, st.commit(), Color.WHITE)
	var mat := m.material_override as StandardMaterial3D
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true

# --- feel ---

## Each enemy kind has its own outline, so a crowd can be read at a glance.
func body_mesh(id: String) -> Mesh:
	if id == "grunt":
		return shared.alien
	if not shared.has(id):
		match id:
			"rusher":
				var c := CylinderMesh.new()
				c.top_radius = 0.1
				c.bottom_radius = 0.55
				c.height = 1.6
				c.radial_segments = 8
				shared[id] = c
			"spitter":
				var s := SphereMesh.new()
				s.radius = 0.65
				s.height = 1.4
				s.radial_segments = 8
				s.rings = 4
				shared[id] = s
			"flyer":
				var p := PrismMesh.new()
				p.size = Vector3(1.8, 0.6, 1.0)
				shared[id] = p
			_:
				var b := BoxMesh.new()
				b.size = Vector3(1.2, 1.3, 0.9)
				shared[id] = b
	return shared[id]

func burst(at: Vector3, c: Color, count: int) -> void:
	if bursts >= 28 or run == null:
		return
	bursts += 1
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.18
	m.material = tint(c)
	p.mesh = m
	p.amount = count
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 70
	p.initial_velocity_min = 3
	p.initial_velocity_max = 8
	p.gravity = Vector3(0, -18, 0)
	p.position = at
	run.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(0.8)
	tw.tween_callback(p.queue_free)
	p.tree_exited.connect(func(): bursts -= 1)

# --- first run ---

func lesson_text() -> String:
	match lesson:
		0: return "Hold %s to crouch, let go to ollie" % Pad.label("ollie")
		1: return "In the air, press %s to kickflip. Land it." % Pad.label("flip")
		2: return "Jump at a yellow rail or edge and hold %s to grind" % Pad.label("grind")
		3: return "Hold %s on flat ground to manual. Steer up and down to balance." % Pad.label("manual")
		4: return "Tricks in a row make a combo. A big combo inside a ring unlocks the item."
		5: return "You shoot by yourself. Enemies drop cash for chests. Beat the boss, then find the van."
	return ""

var lesson_t := 0.0

func teach() -> void:
	if lesson < 0:
		return
	lesson_t += get_physics_process_delta_time()
	var done := false
	match lesson:
		0: done = player.state == Player.AIR and player.velocity.y > 2
		1: done = player.last_trick == player.flip_name and player.combo_active()
		2: done = player.state == Player.GRIND
		3: done = player.manual
		4, 5: done = lesson_t > 9
	if done:
		sound.play("trick")
		lesson_t = 0
		lesson = lesson + 1 if lesson < 5 else -1

## A few per step, so a chain reaction never freezes the game.
func run_pending() -> void:
	for i in mini(3, pending.size()):
		var b: Dictionary = pending.pop_front()
		blast_gen = b.gen
		blast(b.at, 4.0, b.dmg, Color("58d68d"))
		blast_gen = 0

## A burst that can fire often without flooding the screen.
func flair(id: String, at: Vector3, c: Color, count: int, wait := 0.2) -> void:
	if time - flair_at.get(id, -9.0) >= wait or time < flair_at.get(id, -9.0):
		flair_at[id] = time
		burst(at, c, count)

## A flat ring that spreads out and fades.
func ring(at: Vector3, radius: float, c: Color) -> void:
	if rings >= 24 or run == null or not fx_ok():
		return
	rings += 1
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.82
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	m.mesh = t
	m.material_override = see_through(c, 0.9)
	m.position = at + Vector3.UP * 0.25
	m.scale = Vector3.ONE * 0.3
	m.tree_exited.connect(func(): rings -= 1)
	fade(m, Vector3(radius, 1.0, radius), 0.4)

func rocket_mesh() -> Mesh:
	if not shared.has("rocket"):
		var c := CylinderMesh.new()
		c.top_radius = 0.02
		c.bottom_radius = 0.16
		c.height = 0.8
		c.material = Build.mat(Color("d9483b"), 0.6)
		shared["rocket"] = c
	return shared.rocket

## Frozen enemies sit inside a block of ice.
func show_ice(e: Dictionary) -> void:
	var ice: Node3D = e.get("ice")
	if e.freeze > 0 and ice == null:
		var b := BoxMesh.new()
		b.size = Vector3(1.4, 2.0, 1.6)
		ice = Build.mesh(e.node, b, Color.WHITE, Vector3(0, 0.95, 0))
		ice.material_override = see_through(Color("9fdcff"), 0.5)
		e["ice"] = ice
	elif e.freeze <= 0 and ice != null:
		ice.queue_free()
		e["ice"] = null

# --- enemy health bars: one draw call for all of them ---

func make_bars() -> void:
	bars = MultiMesh.new()
	bars.transform_format = MultiMesh.TRANSFORM_3D
	bars.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	q.material = m
	bars.mesh = q
	bars.instance_count = (MAX_ENEMIES + 60) * 2
	bars.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = bars
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 200, 400))
	add_child(node)

func draw_bars() -> void:
	var n := 0
	var face := cam.global_basis
	for e in enemies:
		if n + 2 > bars.instance_count:
			break
		var node: Node3D = e.node
		var at := node.get_global_transform_interpolated().origin
		if at.distance_squared_to(cam.global_position) > 60 * 60:
			continue
		var left := clampf(e.hp / e.max_hp, 0, 1)
		var wide := 1.3 * node.scale.x
		var tall := 0.16 * maxf(1.0, node.scale.x * 0.8)
		at.y += 2.45 * node.scale.y
		var fill: Color = Color("e8c547") if e.elite != "" else Color("d9483b").lerp(Color("7fbf5f"), left)
		bars.set_instance_transform(n, Transform3D(face * Basis.from_scale(Vector3(wide + 0.1, tall + 0.1, 1)), at))
		bars.set_instance_color(n, Color("2a221b"))
		var shift := face.x * (left - 1.0) * wide * 0.5 + face.z * 0.04
		bars.set_instance_transform(n + 1, Transform3D(face * Basis.from_scale(Vector3(maxf(0.001, left) * wide, tall, 1)), at + shift))
		bars.set_instance_color(n + 1, fill)
		n += 2
	bars.visible_instance_count = n
