class_name BoardGame3D
extends Node3D
## Base común de los cuatro minijuegos: mundo 3D, cámara, barra superior,
## panel inferior, temporizador, toques sobre el tablero, aciertos y
## pantalla de resultado. Cada juego hereda de esta clase y define:
##   _setup()            arma el tablero y los controles inferiores
##   _bounds() -> AABB   caja que la cámara debe encuadrar
##   _status() -> String texto del indicador derecho (ej. "3/8")
##   _on_press/_on_drag/_on_release(pos: Vector2)  toques sobre el tablero

var game_id := "sopa"
var level := 0
var seed_value := 0
var is_daily := false
var accent := Color.WHITE
var rng := RandomNumberGenerator.new()
var camera: Camera3D

## Contadores para el porcentaje de aciertos y la puntuación.
var good := 0
var bad := 0
var hints_used := 0
var moves := 0

var elapsed := 0.0
var running := false
var finished := false

var ui: Control
var top_bar: HBoxContainer
var bottom: VBoxContainer
var lbl_time: Label
var lbl_status: Label
var lbl_status_cap: Label
var _overlay: Control
var _tick := 0.0
var _focus := true


func _ready() -> void:
	# Cada juego fija su game_id en _init(); la partida pedida solo se usa si es de este juego.
	var l: Dictionary = App.launch
	if l.get("game", "") == game_id:
		level = l.get("level", 0)
		seed_value = l.get("seed", 0)
		is_daily = l.get("daily", false)
	accent = App.game_info(game_id)["accent"]
	if seed_value != 0:
		rng.seed = seed_value * 31 + level
	else:
		rng.randomize()
	camera = Look.setup_world(self, accent)
	_build_hud()
	_setup()
	refresh_status()
	get_viewport().size_changed.connect(_queue_fit)
	_queue_fit()
	running = true


# ------------------------------------------------------------- Para los juegos

func _setup() -> void:
	pass


func _bounds() -> AABB:
	return AABB(Vector3(-4, 0, -4), Vector3(8, 0.5, 8))


func _status() -> String:
	return ""


## Inclinación de la cámara en grados (0 = vista desde arriba).
func _tilt() -> float:
	return 24.0


func _status_caption() -> String:
	return "Progreso"


func _on_press(_pos: Vector2) -> void:
	pass


func _on_drag(_pos: Vector2) -> void:
	pass


func _on_release(_pos: Vector2) -> void:
	pass


func level_name() -> String:
	return App.game_info(game_id)["levels"][level]


func refresh_status() -> void:
	if lbl_status:
		lbl_status.text = _status()


## Marca que la partida ya empezó (cuenta para el registro si se abandona).
func touch_move() -> void:
	moves += 1


## Punto del plano horizontal y = height bajo el dedo (o null).
func pick(pos: Vector2, height := 0.0) -> Variant:
	var o := camera.project_ray_origin(pos)
	var n := camera.project_ray_normal(pos)
	if absf(n.y) < 0.0001:
		return null
	var t := (height - o.y) / n.y
	if t < 0.0:
		return null
	return o + n * t


# ------------------------------------------------------------- Interfaz

func _build_hud() -> void:
	ui = UI.layer(self)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(m)
	UI.safe_margins.call_deferred(m, 20)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 12)
	m.add_child(col)

	top_bar = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 14)
	col.add_child(top_bar)
	var back := UI.btn("‹  Menú", on_back)
	back.custom_minimum_size = Vector2(130, 64)
	top_bar.add_child(back)
	var titles := VBoxContainer.new()
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -4)
	top_bar.add_child(titles)
	var t1 := UI.lbl(App.game_info(game_id)["name"], 28, Look.TEXT, 700)
	t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(t1)
	var sub := level_name() + ("  ·  Reto del día" if is_daily else "")
	titles.add_child(UI.lbl(sub, 20, accent))
	var st := _stat("Tiempo")
	lbl_time = st[1]
	top_bar.add_child(st[0])
	var st2 := _stat(_status_caption())
	lbl_status_cap = st2[2]
	lbl_status = st2[1]
	top_bar.add_child(st2[0])

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	bottom = VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	bottom.resized.connect(_queue_fit)
	top_bar.resized.connect(_queue_fit)


func _stat(caption: String) -> Array:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -6)
	var c := UI.lbl(caption, 17, Look.SOFT)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var val := UI.lbl("0:00", 30, Look.TEXT, 700)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size.x = 84
	v.add_child(c)
	v.add_child(val)
	return [v, val, c]


## Fila horizontal de botones del mismo ancho.
func button_row(buttons: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	for b in buttons:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


## Zona libre de la pantalla para el tablero (en píxeles).
func board_area() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var top := top_bar.get_global_rect().end.y + 10.0
	var bot := bottom.get_global_rect().position.y - 10.0
	if bottom.get_child_count() == 0:
		bot = vp.y - 20.0
	return Rect2(0, top, vp.x, maxf(bot - top, 50.0))


func _queue_fit() -> void:
	_fit.call_deferred()


func _fit() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var a := board_area()
	var r := Rect2(Vector2(0.03, a.position.y / vp.y), Vector2(0.94, a.size.y / vp.y))
	var b := _bounds()
	Look.fit_camera(camera, b.get_center(), b.size * 0.5, r, _tilt())


# ------------------------------------------------------------- Ciclo

func _process(delta: float) -> void:
	if running and not finished and _focus:
		elapsed += delta
		_tick += delta
		if _tick >= 0.25:
			_tick = 0.0
			lbl_time.text = Stats.fmt_time(int(elapsed))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_focus = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_focus = true


func _unhandled_input(event: InputEvent) -> void:
	if finished or _overlay:
		return
	if event is InputEventScreenTouch and event.index == 0:
		if event.pressed:
			if board_area().has_point(event.position):
				_on_press(event.position)
		else:
			_on_release(event.position)
	elif event is InputEventScreenDrag and event.index == 0:
		_on_drag(event.position)


func accuracy() -> float:
	if good + bad == 0:
		return 1.0
	return float(good) / float(good + bad)


func on_back() -> void:
	if _overlay:
		App.go_menu()
		return
	if not finished and moves > 0:
		Stats.record({"game": game_id, "level": level, "won": false, "time": int(elapsed),
			"acc": accuracy(), "hints": hints_used, "daily": is_daily})
	App.go_menu()


# ------------------------------------------------------------- Resultado

## Termina la partida, guarda el resultado y muestra el resumen.
## delay: segundos antes del resumen (para ver la animación final).
func finish(won: bool, headline := "", detail := "", delay := -1.0) -> void:
	if finished:
		return
	finished = true
	running = false
	var secs := int(elapsed)
	lbl_time.text = Stats.fmt_time(secs)
	var res := Stats.record({"game": game_id, "level": level, "won": won, "time": secs,
		"acc": accuracy(), "hints": hints_used, "daily": is_daily})
	if won:
		App.sfx("win")
	if delay < 0.0:
		delay = 0.9 if won else 0.3
	await get_tree().create_timer(delay).timeout
	_show_result(won, secs, res, headline, detail)


func _show_result(won: bool, secs: int, res: Dictionary, headline: String, detail: String) -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.03, 0.04, 0.06, 0.0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_overlay)
	create_tween().tween_property(_overlay, "color:a", 0.72, 0.3)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(minf(600.0, get_viewport().get_visible_rect().size.x - 40.0), 0)
	p.add_theme_stylebox_override("panel", UI.sb(UI.PANEL, 28, Vector2(32, 28), Color(accent, 0.6)))
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var title := UI.lbl(headline if headline != "" else ("¡Completado!" if won else "Partida terminada"), 40, Look.TEXT, 700)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	if detail != "":
		var d := UI.lbl(detail, 22, Look.SOFT, 400)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
	var big := UI.lbl(Stats.fmt_time(secs), 72, accent, 700)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(big)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var rows := [
		["Nivel", level_name()],
		["Aciertos", "%d %%" % int(round(accuracy() * 100.0))],
		["Pistas usadas", str(hints_used)],
		["Puntos", str(res["score"])],
		["Mejor tiempo", Stats.fmt_time(res["best_time"])],
	]
	if is_daily and won:
		rows.append(["Racha de retos", "%d días" % res["streak"]])
	for row in rows:
		grid.add_child(UI.lbl(row[0], 22, Look.SOFT, 400))
		var val := UI.lbl(row[1], 22)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(val)
	var notes: Array[String] = []
	if res["record_time"]:
		notes.append("Nuevo récord de tiempo en este nivel.")
	if res["unlocked"] >= 0:
		notes.append("Desbloqueaste el nivel %s." % App.game_info(game_id)["levels"][res["unlocked"]])
	if not notes.is_empty():
		var nl := UI.lbl("\n".join(notes), 22, accent)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nl)
	var sp := Control.new()
	sp.custom_minimum_size.y = 8
	v.add_child(sp)
	var levels: Array = App.game_info(game_id)["levels"]
	if won and not is_daily and level + 1 < levels.size() and Stats.is_unlocked(game_id, level + 1) \
			and not ((level + 1) in App.game_info(game_id)["free"]):
		v.add_child(UI.btn("Siguiente nivel: %s" % levels[level + 1],
			func(): App.start_game(game_id, level + 1), "accent", accent))
	v.add_child(UI.btn("Repetir reto" if is_daily else "Otra partida", App.restart,
		"normal" if won and not is_daily else "accent", accent))
	v.add_child(UI.btn("Volver al menú", App.go_menu, "ghost", Look.SOFT))
