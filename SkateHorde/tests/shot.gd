extends SceneTree
## Saves screenshots: godot --path . -s tests/shot.gd -- <output folder>
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	load("res://scripts/save.gd").path = "user://shot_save.json"
	await process_frame
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 30: await process_frame
	root.get_texture().get_image().save_png(out + "/menu.png")
	m.open_list(m.CHARACTER, "CHOOSE A SKATER", Data.CHARACTERS)
	for i in 5: await process_frame
	root.get_texture().get_image().save_png(out + "/skaters.png")
	m.open_log()
	for i in 5: await process_frame
	root.get_texture().get_image().save_png(out + "/log.png")
	m.start_run(Data.CHARACTERS[0], Data.BOARDS[0])
	for n in 25: m.spawn(1.0, Data.ENEMIES[n % 5])
	m.make_elite(m.enemies[2], Data.ELITES[1])
	m.give_item(Items.LIST[0])
	m.player.mult = 6
	m.player.points = 300
	m.player.combo_grace = 99
	for sh in m.shrines: sh.need = 99999
	for i in 90: await process_frame
	root.get_texture().get_image().save_png(out + "/play.png")
	m.player.max_hp = 1e6
	m.player.hp = 1e6
	m.player.heading = -1.2
	m.player.speed = 15
	Input.action_press("manual")
	for i in 45: await process_frame
	root.get_texture().get_image().save_png(out + "/manual.png")
	Input.action_release("manual")
	m.set_process(false)
	m.hud.visible = false
	m.cam.position = Vector3(0, 70, 130)
	m.cam.look_at(Vector3(0, 0, 0))
	for i in 5: await process_frame
	root.get_texture().get_image().save_png(out + "/level.png")
	m.cam.position = Vector3(26, 5, 30)
	m.cam.look_at(Vector3(-8, -3, -14))
	for i in 5: await process_frame
	root.get_texture().get_image().save_png(out + "/pool.png")
	m.build_stage(0)
	m.set_process(true)
	m.hud.visible = true
	m.start_run(Data.CHARACTERS[0], Data.BOARDS[0])
	for n in 14:
		m.spawn(1.0, Data.ENEMIES[n % 5])
		m.enemies[-1].node.position = m.player.position + Vector3(n * 1.6 - 11, 0, -9 - n % 3)
		m.enemies[-1].hp *= 0.3 + 0.05 * n
		m.enemies[-1].freeze = 9.0 if n % 4 == 0 else 0.0
	for k in Items.LIST.size():
		if k % 2 == 0 and Items.LIST[k].id != "glass": m.give_item(Items.LIST[k])
	m.player.invuln = 0
	m.player.max_hp = 1e6
	m.player.hp = 1e6
	m.xp = -1e9
	for i in 400: await process_frame
	m.lesson = -1
	m.blast(m.player.position + Vector3(4, 0, -6), 5, 1, Color("ffb347"))
	for i in 8: await process_frame
	root.get_texture().get_image().save_png(out + "/gear.png")
	m.set_process(false)
	m.player.set_physics_process(false)
	m.player.body.visible = true
	m.cam.position = m.player.position + Vector3(2.2, 2.0, 2.6)
	m.cam.look_at(m.player.position + Vector3.UP)
	for i in 60: await process_frame
	root.get_texture().get_image().save_png(out + "/closeup.png")
	m.set_process(false)
	m.hud.visible = false
	for st in [1, 2]:
		m.build_stage(st)
		m.cam.position = Vector3(40, 60, 125)
		m.cam.look_at(Vector3(0, 0, 0))
		for i in 5: await process_frame
		root.get_texture().get_image().save_png(out + "/stage%d.png" % (st + 1))
	quit()
