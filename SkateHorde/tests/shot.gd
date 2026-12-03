extends SceneTree
## Saves screenshots: godot --path . -s tests/shot.gd -- <output folder>
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 30: await process_frame
	root.get_texture().get_image().save_png(out + "/menu.png")
	m.start_run(Data.CHARACTERS[0], Data.BOARDS[0])
	for n in 25: m.spawn(1.0)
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
	quit()
