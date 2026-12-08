extends Control
## Estadísticas: resumen general, datos de cada minijuego por nivel e historial.

var _reset_armed := false
var _reset_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color("10131a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	UI.safe_margins.call_deferred(m, 22)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	m.add_child(outer)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	outer.add_child(top)
	var back := UI.btn("‹  Menú", App.go_menu)
	back.custom_minimum_size.x = 130
	top.add_child(back)
	top.add_child(UI.lbl("Estadísticas", 38, Look.TEXT, 700))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	outer.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	scroll.add_child(col)
	_summary(col)
	for id in App.ORDER:
		_game(col, id)
	_history(col)
	_reset_btn = UI.btn("Borrar todas las estadísticas", _reset, "ghost", Look.ERROR, 22)
	col.add_child(_reset_btn)
	UI.pass_touch(scroll)


func on_back() -> void:
	App.go_menu()


func _kv(grid: GridContainer, k: String, v: String, vc := Look.TEXT) -> void:
	grid.add_child(UI.lbl(k, 21, Look.SOFT, 400))
	var l := UI.lbl(v, 21, vc)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(l)


func _panel(col: VBoxContainer, title: String, accent := Look.TEXT) -> VBoxContainer:
	var p := PanelContainer.new()
	col.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.lbl(title, 28, accent, 700))
	return v


func _grid(v: VBoxContainer, cols := 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	return g


func _summary(col: VBoxContainer) -> void:
	var v := _panel(col, "Resumen")
	var g := _grid(v)
	var played := 0
	var won := 0
	var secs := 0
	for id in App.ORDER:
		var s := Stats.game(id)
		played += s["played"]
		won += s["won"]
		secs += s["time"]
	_kv(g, "Puntos totales", str(Stats.total_score()))
	_kv(g, "Partidas jugadas", str(played))
	_kv(g, "Partidas ganadas", "%d (%d %%)" % [won, int(round(100.0 * won / played)) if played > 0 else 0])
	_kv(g, "Tiempo de juego", _hours(secs))
	_kv(g, "Retos del día completados", str(Stats.daily["done"].size()))
	_kv(g, "Racha actual / mejor", "%d / %d días" % [Stats.current_streak(), Stats.daily["best_streak"]])


func _hours(secs: int) -> String:
	if secs < 3600:
		return "%d min" % (secs / 60)
	return "%d h %02d min" % [secs / 3600, (secs % 3600) / 60]


func _game(col: VBoxContainer, id: String) -> void:
	var info := App.game_info(id)
	var accent: Color = info["accent"]
	var s := Stats.game(id)
	var v := _panel(col, info["name"], accent)
	var g := _grid(v)
	_kv(g, "Partidas / ganadas", "%d / %d" % [s["played"], s["won"]])
	var acc := Stats.accuracy(id)
	_kv(g, "Aciertos promedio", "%d %%" % acc if acc >= 0 else "—")
	_kv(g, "Puntos", str(s["score"]))
	_kv(g, "Tiempo jugado", _hours(s["time"]))
	var t := _grid(v, 4)
	for h in ["Nivel", "Estado", "Mejor tiempo", "Mejor puntaje"]:
		var hl := UI.lbl(h, 18, Look.SOFT, 400)
		if h.begins_with("Mejor"):
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		t.add_child(hl)
	var levels: Array = info["levels"]
	for i in levels.size():
		var unlocked := Stats.is_unlocked(id, i)
		t.add_child(UI.lbl(levels[i], 20))
		t.add_child(UI.lbl("Disponible" if unlocked else "Bloqueado", 20, accent if unlocked else Color(Look.SOFT, 0.6), 400))
		var bt := UI.lbl(Stats.fmt_time(Stats.best_time(id, i)), 20)
		bt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(bt)
		var bs := UI.lbl(str(Stats.best_score(id, i)) if Stats.best_score(id, i) > 0 else "—", 20)
		bs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		t.add_child(bs)


func _history(col: VBoxContainer) -> void:
	var v := _panel(col, "Historial")
	if Stats.history.is_empty():
		v.add_child(UI.lbl("Todavía no hay partidas registradas.", 21, Look.SOFT, 400))
		return
	var g := _grid(v, 3)
	for e in Stats.history.slice(0, 40):
		var info := App.game_info(e["g"])
		var lvl_names: Array = info["levels"]
		var when: String = e["d"].substr(8, 2) + "/" + e["d"].substr(5, 2) + "  " + e["d"].substr(11, 5)
		var name := "%s · %s%s" % [info["name"], lvl_names[clampi(int(e["l"]), 0, lvl_names.size() - 1)], " · reto" if e.get("daily", false) else ""]
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", -4)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_child(UI.lbl(name, 20))
		left.add_child(UI.lbl(when, 17, Look.SOFT, 400))
		g.add_child(left)
		g.add_child(UI.lbl("Ganada" if e["won"] else "Sin terminar", 19, info["accent"] if e["won"] else Look.SOFT, 400))
		var r := UI.lbl("%s  ·  %d pts" % [Stats.fmt_time(int(e["t"])), int(e["s"])], 19)
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(r)


## Pide un segundo toque para confirmar (no hay ventanas del sistema).
func _reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "Toca otra vez para borrar todo"
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(_reset_btn):
				_reset_armed = false
				_reset_btn.text = "Borrar todas las estadísticas")
		return
	Stats.reset_all()
	App.go(App.STATS_SCENE)
