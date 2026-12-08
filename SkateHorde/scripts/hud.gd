class_name Hud
extends CanvasLayer

var main: Node
var stats: Label
var bag: HFlowContainer
var bag_key := ""
var red: ColorRect
var tip: Label
var combo: Label
var pop: Label
var hint: Label
var bar: ColorRect
var needle: ColorRect
var hp_fill: ColorRect
var xp_fill: ColorRect
var menu: Control
var title: Label
var cards: HBoxContainer
var footer: Label
var cells: GridContainer
var card_on := card(Color("7a4a35"), Color("f3d3a6"))
var card_off := card(Color("33291f"), Color("33291f"))

func card(fill: Color, edge: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(4)
	b.set_corner_radius_all(10)
	b.set_content_margin_all(12)
	return b
var pop_t := 0.0
var van_mark: Label # points to the exit van, even when it is off screen
var boss_back: ColorRect
var boss_fill: ColorRect
var boss_name: Label
var meters: Array = []

func label(size: int, preset: int, offset: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if preset != Control.PRESET_TOP_LEFT else HORIZONTAL_ALIGNMENT_LEFT
	add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset != Control.PRESET_TOP_LEFT else Control.GROW_DIRECTION_END
	l.grow_vertical = Control.GROW_DIRECTION_END if preset == Control.PRESET_TOP_LEFT else Control.GROW_DIRECTION_BEGIN
	l.offset_left += offset.x
	l.offset_right += offset.x
	l.offset_top += offset.y
	l.offset_bottom += offset.y
	return l

func rect(pos: Vector2, size: Vector2, c: Color, parent: Node = self) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.position = pos
	r.size = size
	parent.add_child(r)
	return r

func _ready() -> void:
	rect(Vector2(24, 24), Vector2(304, 24), Color(0, 0, 0, 0.6))
	hp_fill = rect(Vector2(26, 26), Vector2(300, 20), Color("e8455a"))
	rect(Vector2(24, 52), Vector2(304, 12), Color(0, 0, 0, 0.6))
	xp_fill = rect(Vector2(26, 54), Vector2(0, 8), Color("58d68d"))
	meters = get_children()
	stats = label(22, Control.PRESET_TOP_LEFT, Vector2(24, 70))
	bag = HFlowContainer.new()
	add_child(bag)
	bag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bag.offset_left = -330
	bag.offset_right = -20
	bag.offset_top = 24
	bag.alignment = FlowContainer.ALIGNMENT_END
	tip = label(28, Control.PRESET_CENTER, Vector2(0, -90))
	red = ColorRect.new()
	red.color = Color(0.8, 0.2, 0.15, 0)
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(red)
	red.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	combo = label(34, Control.PRESET_CENTER_BOTTOM, Vector2(0, -130))
	pop = label(32, Control.PRESET_CENTER, Vector2(0, -250)) # smaller and higher, so pickups don't hide the fight
	hint = label(18, Control.PRESET_CENTER_BOTTOM, Vector2(0, -30))
	van_mark = Label.new()
	van_mark.add_theme_font_size_override("font_size", 24)
	van_mark.add_theme_constant_override("outline_size", 8)
	van_mark.add_theme_color_override("font_outline_color", Color.BLACK)
	van_mark.add_theme_color_override("font_color", Color("ffd23f"))
	van_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	van_mark.size = Vector2(160, 60)
	add_child(van_mark)
	bar = ColorRect.new()
	bar.color = Color(0, 0, 0, 0.6)
	add_child(bar)
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.offset_left = -150
	bar.offset_right = 150
	bar.offset_top = 150
	bar.offset_bottom = 168
	needle = rect(Vector2(146, -5), Vector2(8, 28), Color.WHITE, bar)
	boss_back = ColorRect.new()
	boss_back.color = Color(0, 0, 0, 0.6)
	add_child(boss_back)
	boss_back.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_back.offset_left = -300
	boss_back.offset_right = 300
	boss_back.offset_top = 56
	boss_back.offset_bottom = 74
	boss_fill = rect(Vector2(2, 2), Vector2(596, 14), Color("d9483b"), boss_back)
	boss_name = Label.new()
	boss_name.add_theme_font_size_override("font_size", 22)
	boss_name.position = Vector2(0, -32)
	boss_name.size = Vector2(600, 30)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_back.add_child(boss_name)
	menu = ColorRect.new()
	menu.color = Color(0.24, 0.19, 0.15, 0.88)
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	menu.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	cards = HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 16)
	cells = GridContainer.new()
	cells.columns = 7
	cells.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cells.add_theme_constant_override("h_separation", 18)
	cells.add_theme_constant_override("v_separation", 4)
	v.add_child(cells)
	v.add_child(cards)
	footer = Label.new()
	footer.add_theme_font_size_override("font_size", 22)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(footer)

func flash() -> void:
	red.color.a = 0.35 * main.Save.setting("flash")

## One badge per item: initials, count, and the rarity colour.
func show_bag(p: Player) -> void:
	var key := str(p.items)
	if key == bag_key:
		return
	bag_key = key
	for c in bag.get_children():
		bag.remove_child(c)
		c.queue_free()
	for i in Items.LIST:
		if p.item(i.id) < 1:
			continue
		var l := Label.new()
		var words: PackedStringArray = i.name.split(" ")
		l.text = (words[0].left(1) + words[1].left(1) if words.size() > 1 else words[0].left(2)).to_upper()
		if p.item(i.id) > 1:
			l.text += str(p.item(i.id))
		l.custom_minimum_size = Vector2(46, 36)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_color", Items.COLORS[i.tier])
		var box := card(Color("33291f"), Items.COLORS[i.tier])
		box.set_border_width_all(2)
		box.set_content_margin_all(2)
		l.add_theme_stylebox_override("normal", box)
		bag.add_child(l)

func controls() -> Array:
	var rows := [["Ollie", "ollie", "Hold to crouch, let go to jump"], ["Flip trick", "flip", "In the air, with a direction"], ["Grab", "grab", "In the air, with a direction. On the ground: use things."],
		["Grind", "grind", "Near rails, edges, bowl lips and walls"], ["Spin", "spin_left", "Or steer in the air. After a bowl air: revert."], ["Manual", "manual", "Or flick up then down"], ["Skill", "skill", "Your skater's special move"]]
	return rows.map(func(r): return ["%s  [%s]" % [r[0], Pad.label(r[1])], r[2], Color("f3e3c4")]) + [["Brake", "Pull back", Color("f3e3c4")], ["Bowl lip", "Hold forward to ride out", Color("f3e3c4")]]

func show_cells(rows: Array) -> void:
	for r in rows:
		var l := Label.new()
		l.text = r[0] + "\n" + r[1]
		l.custom_minimum_size = Vector2(200, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", r[2])
		cells.add_child(l)

func show_menu(text: String, options: Array) -> void:
	menu.visible = true
	title.text = text
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	for c in cells.get_children():
		cells.remove_child(c)
		c.queue_free()
	title.add_theme_font_size_override("font_size", 64 if text == "SKATEHORDE" else (24 if text.length() > 60 else 40))
	var width := minf(340, 1520.0 / options.size() - 20)
	for i in options.size():
		var b := Button.new()
		b.text = "%s\n\n%s" % [options[i].name, options[i].desc]
		b.custom_minimum_size = Vector2(width, 100 if options.size() == 1 else 200)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 24 if width > 250 else 19)
		b.add_theme_color_override("font_color", options[i].get("color", Color.WHITE))
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): main.choose(i))
		cards.add_child(b)

func popup(t: String, time_len := 1.0) -> void:
	if pop_t > 1.0 and time_len <= 1.0:
		return # keep item pickups readable
	pop.text = t
	pop_t = time_len

func _process(dt: float) -> void:
	pop_t = maxf(0, pop_t - dt)
	pop.modulate.a = minf(1, pop_t * 2)
	for i in cards.get_child_count():
		cards.get_child(i).modulate = Color.WHITE if i == main.selected else Color(0.8, 0.8, 0.8)
		var style := card_on if i == main.selected else card_off
		for kind in ["normal", "hover", "pressed"]:
			cards.get_child(i).add_theme_stylebox_override(kind, style)
	footer.text = "%s  choose      %s  confirm" % ["LS / D-pad" if Pad.using_pad else "A / D", Pad.label("menu_ok")]
	var in_run: bool = main.state not in [main.CHARACTER, main.BOARD, main.TITLE, main.DIFFICULTY, main.LOG, main.MODS] and not (main.state in [main.SETTINGS, main.CONTROLS] and main.back_to == main.TITLE)
	for m in meters:
		m.visible = in_run
	for n in [stats, combo, hint, bag]:
		n.visible = in_run
	bar.visible = false
	boss_back.visible = in_run and not main.boss.is_empty()
	if boss_back.visible:
		boss_name.text = main.boss.name
		boss_fill.size.x = 596 * clampf(main.boss.hp / main.boss.max_hp, 0, 1)
	var p: Player = main.player
	van_mark.visible = false
	if p == null:
		return
	if main.van and main.state == main.PLAY:
		point_at_van(p)
	hp_fill.size.x = 300 * clampf(p.hp / p.max_hp, 0, 1)
	xp_fill.size.x = 300 * clampf(main.xp / main.xp_need, 0, 1)
	var t := int(main.time)
	stats.text = "Level %d    Score %d\n%d:%02d    Kills %d" % [main.level, main.score, t / 60, t % 60, main.kills]
	stats.text += "\nStage %d  %s    " % [main.stages_cleared + 1, Data.STAGES[main.stage].name]
	if main.van:
		stats.text += "Find the van"
	elif not main.boss_spawned:
		var left := maxi(0, int(Data.BOSS_AT - main.stage_time))
		stats.text += "Boss in %d:%02d" % [left / 60, left % 60]
	else:
		stats.text += "Beat the boss"
	var sk: Dictionary = Data.SKILLS[p.skill]
	stats.text += "\n%s  %s: %s" % [Pad.label("skill"), sk.name, "READY" if p.skill_t <= 0 else "%ds" % ceili(p.skill_t)]
	stats.text += "\nCash $%d    Luck %d%%" % [int(main.cash), roundi(p.luck() * 100)]
	if p.buffs.damage > 0:
		stats.text += "\nGAP DAMAGE x1.5  %ds" % ceili(p.buffs.damage)
	if p.buffs.speed > 0:
		stats.text += "\nSPEED BOOST  %ds" % ceili(p.buffs.speed)
	combo.text = "%s\n%d  x  %d  =  %d     damage x%.1f" % [p.last_trick, p.points, p.mult, p.combo_value(), p.damage_mult()] if p.mult > 0 else ("HYPE   damage x%.1f" % p.damage_mult() if p.hype > 0 else "")
	red.color.a = move_toward(red.color.a, 0, get_process_delta_time())
	red.visible = in_run
	show_bag(p)
	tip.visible = in_run and main.lesson >= 0
	if tip.visible:
		tip.text = main.lesson_text()
	var balancing: bool = p.manual or p.state == Player.GRIND or p.state == Player.LIP
	bar.visible = balancing
	if balancing:
		needle.position.x = 146 + p.balance * 146
		needle.color = Color.WHITE.lerp(Color.RED, absf(p.balance))
	if p.manual:
		combo.text += "\nALL CRITS"
	hint.text = ""
	if not main.near.is_empty():
		hint.text = "%s   %s" % [Pad.label("grab"), main.station_text(main.near)]

## A label over the van, kept inside the screen edge when the van is out of view.
func point_at_van(p: Node3D) -> void:
	var cam: Camera3D = main.cam
	var at: Vector3 = main.van.position + Vector3.UP * 4.0
	var screen := get_viewport().get_visible_rect().size
	var spot := cam.unproject_position(at)
	var behind := cam.is_position_behind(at)
	if behind: # mirror it, so the arrow still points the right way
		spot = screen - spot
		spot.y = screen.y - 80
	var margin := Vector2(90, 70)
	var inside := not behind and Rect2(margin, screen - margin * 2).has_point(spot)
	spot = spot.clamp(margin, screen - margin)
	var arrow := ""
	if not inside:
		var d := spot - screen / 2
		arrow = ("→ " if d.x > 0 else "← ") if absf(d.x) * screen.y > absf(d.y) * screen.x else ("↓ " if d.y > 0 else "↑ ")
	van_mark.text = "%sVAN\n%d m" % [arrow, int(p.position.distance_to(main.van.position))]
	van_mark.position = spot - van_mark.size / 2
	van_mark.visible = true
