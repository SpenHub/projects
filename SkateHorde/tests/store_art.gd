extends SceneTree
## Store page images, staged in the game. Saves to store_art/.
## Run with a window (not --headless): godot --path . -s tests/store_art.gd
const SIZES := {
	"header_capsule": Vector2i(920, 430),
	"small_capsule": Vector2i(462, 174),
	"main_capsule": Vector2i(1232, 706),
	"vertical_capsule": Vector2i(748, 896),
	"library_capsule": Vector2i(600, 900),
	"library_hero": Vector2i(3840, 1240), # bigger than most screens: drawn off screen
}

func _initialize() -> void:
	load("res://scripts/save.gd").path = "user://store_art_save.json"
	await process_frame
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	seed(7)
	m.start_run(Data.CHARACTERS[0], Data.BOARDS[0])
	m.spawn_t = 1e9
	m.player.invuln = 0
	m.player.max_hp = 1e9
	m.player.hp = 1e9
	m.xp = -1e9
	m.lesson = 99 # no tutorial text
	# A ring of the horde below a skater in the air.
	# The flattest open spot, so nothing blocks the camera.
	var center := Vector3.ZERO
	var best := INF
	for x in range(-80, 81, 8):
		for z in range(-80, 81, 8):
			var c := Vector3(x, 0, z)
			var bump := 0.0
			for k in 24:
				var o := Vector3(cos(k * TAU / 24), 0, sin(k * TAU / 24))
				for r in [4.0, 9.0, 16.0]:
					bump += absf(m.ground_height(c + o * r) - m.ground_height(c))
			if bump < best:
				best = bump
				center = c
	center.y = m.ground_height(center)
	var cam_dir := Vector3(3.2, 0, 5.2).normalized()
	var placed := 0
	while placed < 60:
		var a := randf() * TAU
		var r := randf_range(3.0, 15.0)
		var o := Vector3(cos(a), 0, sin(a))
		if o.dot(cam_dir) > 0.3: # keep the near side clear
			continue
		placed += 1
		m.spawn(1.0, Data.ENEMIES[placed % Data.ENEMIES.size()])
		var p := center + o * r
		p.y = m.ground_height(p)
		m.enemies[-1].node.position = p
		m.enemies[-1].node.look_at(center, Vector3.UP)
	m.player.position = center + Vector3(0, 3.0, 0)
	var face := cam_dir.rotated(Vector3.UP, 0.9) # three-quarter view toward the camera
	m.player.heading = atan2(-face.x, -face.z)
	m.player.state = m.player.AIR
	m.player.velocity = Vector3.ZERO
	for i in 20: await process_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.player.set_physics_process(false)
	m.hud.visible = false
	for c in m.hud.get_children():
		if c is CanvasItem: c.visible = false
	m.player.board.rotation = Vector3(0.5, 0.3, 0.9) # mid-kickflip
	m.bars.visible_instance_count = 0 # no health bars
	for n in m.find_children("*", "Label3D", true, false): n.visible = false # no damage numbers
	print("spot ", center, " bump ", best)
	var cam: Camera3D = m.cam
	cam.position = center + Vector3(3.2, 1.0, 5.2)
	cam.look_at(m.player.position + Vector3(0, -0.6, 0))
	cam.fov = 64
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED # real pixels, so the title can center
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var title := Label.new()
	title.text = "SKATEHORDE"
	title.add_theme_color_override("font_color", Color("fff3dc"))
	title.add_theme_color_override("font_outline_color", Color("3a2418"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var out := ProjectSettings.globalize_path("res://store_art")
	DirAccess.make_dir_recursive_absolute(out)
	for id in SIZES:
		var size: Vector2i = SIZES[id]
		get_root().size = size
		DisplayServer.window_set_size(size)
		var big := mini(size.x / 8, size.y / 5)
		title.add_theme_font_size_override("font_size", big)
		title.add_theme_constant_override("outline_size", maxi(4, big / 6))
		title.visible = id != "library_hero" # Steam puts the logo over the hero itself
		title.offset_bottom = -size.y * 0.04
		title.offset_top = title.offset_bottom - big * 1.4
		for i in 8: await process_frame
		var img: Image
		if size.x > DisplayServer.screen_get_size().x:
			img = await render_off_screen(cam, size)
		else:
			img = root.get_texture().get_image()
		if img.get_size() != size:
			img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		img.save_png(out + "/" + id + ".png")
		print("saved ", id, " ", img.get_size())
	quit()

## Draws the same scene at a size the window can't reach.
func render_off_screen(cam: Camera3D, size: Vector2i) -> Image:
	var vp := SubViewport.new()
	vp.size = size
	vp.world_3d = root.world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Camera3D.new()
	c.fov = cam.fov
	vp.add_child(c)
	root.add_child(vp)
	c.global_transform = cam.global_transform
	c.make_current()
	for i in 8: await process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
