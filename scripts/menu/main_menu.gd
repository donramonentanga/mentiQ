extends Control
## Menú principal: reto del día, los cuatro minijuegos con su miniatura 3D,
## selector de nivel (con niveles bloqueados), récords y acceso a estadísticas.

var _cards := {}          # id -> {chips: Array[Button], info: Label}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color("1a1e27"))
	g.set_color(1, Color("0c0e12"))
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0)
	gt.fill_to = Vector2(0.5, 1)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	UI.safe_margins.call_deferred(m, 22)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	m.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 18)
	scroll.add_child(col)

	_header(col)
	_daily(col)
	for id in App.ORDER:
		_game_card(col, id)
	var foot := UI.lbl("Ing. Mauricio Araya  ·  mauricioarro@gmail.com", 18, Color(Look.SOFT, 0.7), 400)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)
	UI.pass_touch(scroll)


func _header(col: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	col.add_child(h)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -6)
	h.add_child(titles)
	var logo := HBoxContainer.new()
	logo.add_theme_constant_override("separation", 0)
	logo.add_child(UI.lbl("Menti", 56, Look.TEXT, 700))
	logo.add_child(UI.lbl("Q", 56, App.GAMES["sopa"]["accent"], 700))
	titles.add_child(logo)
	var streak := Stats.current_streak()
	var sub := "Entrenamiento mental  ·  %d puntos" % Stats.total_score()
	if streak > 0:
		sub += "  ·  racha de %d %s" % [streak, "día" if streak == 1 else "días"]
	var s := UI.lbl(sub, 20, Look.SOFT, 400)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(s)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	h.add_child(right)
	right.add_child(UI.btn("Estadísticas", func(): App.go(App.STATS_SCENE), "normal", Look.TEXT, 22))
	var snd := UI.btn("", Callable(), "ghost", Look.SOFT, 20)
	snd.custom_minimum_size.y = 52
	snd.text = "Sonido: sí" if Stats.sound_on else "Sonido: no"
	snd.pressed.connect(func():
		Stats.sound_on = not Stats.sound_on
		Stats.save()
		snd.text = "Sonido: sí" if Stats.sound_on else "Sonido: no"
		App.sfx("tap"))
	right.add_child(snd)


func _daily(col: VBoxContainer) -> void:
	var d := App.daily_today()
	var info := App.game_info(d["game"])
	var accent: Color = info["accent"]
	var done := Stats.daily_done_today()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color(accent, 0.12), 26, Vector2(24, 18), Color(accent, 0.7)))
	col.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(UI.lbl("Reto del día", 20, accent))
	var t := UI.lbl("%s · %s" % [info["name"], info["levels"][d["level"]]], 30, Look.TEXT, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	v.add_child(UI.lbl("Completado hoy. Vuelve mañana." if done else "Puntos ×1,5 y suma a tu racha diaria.", 19, Look.SOFT, 400))
	var b := UI.btn("Repetir" if done else "Jugar reto", func(): App.start_game(d["game"], d["level"], d["seed"], true),
		"ghost" if done else "accent", accent)
	b.custom_minimum_size.x = 170
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)


func _default_level(id: String) -> int:
	if App.menu_level.has(id) and Stats.is_unlocked(id, App.menu_level[id]):
		return App.menu_level[id]
	return int(Stats.game(id)["unlocked"])


func _game_card(col: VBoxContainer, id: String) -> void:
	var info := App.game_info(id)
	var accent: Color = info["accent"]
	var p := PanelContainer.new()
	col.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var em := Emblem.make(id, 170)
	em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(em)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	v.add_child(UI.lbl(info["name"], 32, Look.TEXT, 700))
	var d := UI.lbl(info["desc"], 20, Look.SOFT, 400)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	v.add_child(flow)
	var chips: Array[Button] = []
	var levels: Array = info["levels"]
	for i in levels.size():
		var unlocked := Stats.is_unlocked(id, i)
		var c := UI.btn(levels[i], _select.bind(id, i), "normal", accent, 19)
		c.custom_minimum_size = Vector2(0, 46)
		c.disabled = not unlocked
		flow.add_child(c)
		chips.append(c)
	var line := UI.lbl("", 19, Look.SOFT, 400)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	var play := UI.btn("Jugar", func(): App.start_game(id, App.menu_level.get(id, 0)), "accent", accent)
	v.add_child(play)
	_cards[id] = {"chips": chips, "info": line, "accent": accent}
	_select(id, _default_level(id))


func _select(id: String, lvl: int) -> void:
	App.menu_level[id] = lvl
	var c: Dictionary = _cards[id]
	var accent: Color = c["accent"]
	for i in c["chips"].size():
		var b: Button = c["chips"][i]
		if i == lvl:
			b.add_theme_stylebox_override("normal", UI.sb(accent, 14, Vector2(14, 6)))
			b.add_theme_stylebox_override("hover", UI.sb(accent.lightened(0.1), 14, Vector2(14, 6)))
			b.add_theme_color_override("font_color", Look.INK)
			b.add_theme_color_override("font_hover_color", Look.INK)
		else:
			b.add_theme_stylebox_override("normal", UI.sb(UI.BTN, 14, Vector2(14, 6)))
			b.add_theme_stylebox_override("hover", UI.sb(UI.BTN_HI, 14, Vector2(14, 6)))
			b.add_theme_stylebox_override("disabled", UI.sb(Color(UI.BTN, 0.4), 14, Vector2(14, 6)))
			b.remove_theme_color_override("font_color")
			b.remove_theme_color_override("font_hover_color")
	var bt := Stats.best_time(id, lvl)
	var bs := Stats.best_score(id, lvl)
	var g := Stats.game(id)
	var txt := "Mejor tiempo %s  ·  Mejor puntaje %d" % [Stats.fmt_time(bt), bs] if bt >= 0 else "Aún sin récord en este nivel"
	if id == "nono":
		txt += "  ·  Imagen %d de %d" % [Stats.nono_index(lvl) + 1, NonogramLogic.count(lvl)]
	txt += "\nPartidas %d  ·  Ganadas %d" % [g["played"], g["won"]]
	for i in c["chips"].size():
		if c["chips"][i].disabled:
			txt += "\nGana un nivel para desbloquear el siguiente."
			break
	c["info"].text = txt
