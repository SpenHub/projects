class_name Hud
extends CanvasLayer

var main: Node
var stats: Label
var bag: Label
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
var pop_t := 0.0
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
	bag = label(18, Control.PRESET_TOP_LEFT, Vector2(24, 240))
	combo = label(34, Control.PRESET_CENTER_BOTTOM, Vector2(0, -130))
	pop = label(48, Control.PRESET_CENTER, Vector2(0, -200))
	hint = label(18, Control.PRESET_CENTER_BOTTOM, Vector2(0, -30))
	bar = ColorRect.new()
	bar.color = Color(0, 0, 0, 0.6)
	add_child(bar)
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.offset_left = -150
	bar.offset_right = 150
	bar.offset_top = 150
	bar.offset_bottom = 168
	needle = rect(Vector2(146, -5), Vector2(8, 28), Color.WHITE, bar)
	menu = ColorRect.new()
	menu.color = Color(0.05, 0.03, 0.1, 0.8)
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 40)
	menu.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	cards = HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 24)
	v.add_child(cards)
	footer = Label.new()
	footer.add_theme_font_size_override("font_size", 22)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(footer)

func show_menu(text: String, options: Array) -> void:
	menu.visible = true
	title.text = text
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	for i in options.size():
		var b := Button.new()
		b.text = "%s\n\n%s" % [options[i].name, options[i].desc]
		b.custom_minimum_size = Vector2(340, 200)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 24)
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
		cards.get_child(i).modulate = Color.WHITE if i == main.selected else Color(0.45, 0.45, 0.45)
	footer.text = "%s  choose      %s  confirm" % ["LS / D-pad" if Pad.using_pad else "A / D", Pad.label("menu_ok")]
	var in_run: bool = main.state not in [main.CHARACTER, main.BOARD]
	for m in meters:
		m.visible = in_run
	for n in [stats, combo, hint, bag]:
		n.visible = in_run
	bar.visible = false
	var p: Player = main.player
	if p == null:
		return
	hp_fill.size.x = 300 * clampf(p.hp / p.max_hp, 0, 1)
	xp_fill.size.x = 300 * clampf(main.xp / main.xp_need, 0, 1)
	var t := int(main.time)
	stats.text = "Level %d    Score %d\n%d:%02d    Kills %d" % [main.level, main.score, t / 60, t % 60, main.kills]
	stats.text += "\nCash $%d    Luck %d%%" % [int(main.cash), roundi(p.luck() * 100)]
	if p.buffs.damage > 0:
		stats.text += "\nGAP DAMAGE x1.5  %ds" % ceili(p.buffs.damage)
	if p.buffs.speed > 0:
		stats.text += "\nSPEED BOOST  %ds" % ceili(p.buffs.speed)
	combo.text = "%s\n%d  x  %d  =  %d     damage x%.1f" % [p.last_trick, p.points, p.mult, p.combo_value(), p.damage_mult()] if p.mult > 0 else ("HYPE   damage x%.1f" % p.damage_mult() if p.hype > 0 else "")
	var list := ""
	for i in Items.LIST:
		if p.item(i.id) > 0:
			list += "%s x%d\n" % [i.name, p.item(i.id)]
	bag.text = list
	var balancing: bool = p.manual or p.state == Player.GRIND
	bar.visible = balancing
	if balancing:
		needle.position.x = 146 + p.balance * 146
		needle.color = Color.WHITE.lerp(Color.RED, absf(p.balance))
	if p.manual:
		combo.text += "\nALL CRITS"
	hint.text = "%s crouch / ollie    Air: %s flip  %s grab  %s grind  + direction    %s / %s spin    Manual: up, down or hold %s    Pull back: brake" % [
		Pad.label("ollie"), Pad.label("flip"), Pad.label("grab"), Pad.label("grind"), Pad.label("spin_left"), Pad.label("spin_right"), Pad.label("manual")]
