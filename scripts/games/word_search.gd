extends BoardGame3D
## Sopa de letras 3D. Misma lógica que la versión web (WordSearchLogic).
## Arrastrar sobre las fichas marca una línea; también se puede tocar
## la primera letra y luego la última.

const WORD_COLORS := ["f2b544", "50e3a4", "ff8fab", "6ec6ff", "c9a7ff", "ffa94d", "9be15d",
	"ff6b6b", "4dd4c6", "f7a1ff", "b5c7ff", "ffe066", "7bd389", "ffb3c1"]
const TILE_H := 0.16

static var theme_choice := "Aleatorio"

var data := {}
var n := 8
var found: Array = []
var tiles: Array[MeshInstance3D] = []
var hints_left := 0
var _sel_a := Vector2i(-1, -1)
var _sel_b := Vector2i(-1, -1)
var _pending := Vector2i(-1, -1)
var _sel_mark: Node3D
var _hint_tween: Tween
var _hint_tile: MeshInstance3D
var _chips: Array[PanelContainer] = []
var _btn_hint: Button
var _mat_tile: Material
var _mat_sel: Material
var _mat_pend: Material


func _init() -> void:
	game_id = "sopa"


func _status_caption() -> String:
	return "Cifras" if level == 4 else "Palabras"


func _status() -> String:
	return "%d/%d" % [found.count(true), found.size()]


func _setup() -> void:
	var th := theme_choice if not is_daily else "Aleatorio"
	data = WordSearchLogic.build(level, th, rng)
	n = data["size"]
	found.resize(data["words"].size())
	found.fill(false)
	hints_left = WordSearchLogic.LEVELS[level]["hints"]
	_mat_tile = Look.mat(Look.TILE, 0.42)
	_mat_sel = Look.mat(accent.lerp(Color.WHITE, 0.35), 0.35, 0.0, 0.15)
	_mat_pend = Look.mat(accent, 0.35, 0.0, 0.3)
	_build_board()
	_build_controls()


func _bounds() -> AABB:
	var h := n * 0.5 + 0.3
	return AABB(Vector3(-h, -0.3, -h), Vector3(h * 2.0, 0.6, h * 2.0))


func _cell_pos(c: Vector2i) -> Vector3:
	var o := (n - 1) * 0.5
	return Vector3(c.y - o, 0.0, c.x - o)


func _build_board() -> void:
	add_child(Look.slab(n + 0.5, n + 0.5, accent))
	var mesh := Look.box_mesh(Vector3(0.9, TILE_H, 0.9))
	var lh := 0.56 if n <= 12 else 0.6
	for r in n:
		for c in n:
			var t := MeshInstance3D.new()
			t.mesh = mesh
			t.material_override = _mat_tile
			t.position = _cell_pos(Vector2i(r, c)) + Vector3(0, TILE_H * 0.5, 0)
			add_child(t)
			tiles.append(t)
			var l := Look.label3d(data["grid"][r * n + c], lh, Look.INK, 600)
			l.position = Vector3(0, TILE_H * 0.5 + 0.1, 0)
			t.add_child(l)


func _build_controls() -> void:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	bottom.add_child(flow)
	for w in data["words"]:
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", UI.sb(UI.PANEL, 14, Vector2(14, 6)))
		var l := UI.lbl(w["w"], 22 if n < 15 else 20)
		chip.add_child(l)
		flow.add_child(chip)
		_chips.append(chip)
	var row: Array = []
	_btn_hint = UI.btn("", _hint, "accent", accent)
	row.append(_btn_hint)
	if level != 4 and not is_daily:
		row.append(UI.btn("Tema: " + theme_choice, _next_theme))
	row.append(UI.btn("Nueva", App.restart))
	bottom.add_child(button_row(row))
	_update_hint_btn()


func _update_hint_btn() -> void:
	_btn_hint.text = "Pista (%d)" % hints_left
	_btn_hint.disabled = hints_left <= 0 or finished


func _next_theme() -> void:
	var names: Array = ["Aleatorio"] + WordSearchLogic.theme_names()
	theme_choice = names[(names.find(theme_choice) + 1) % names.size()]
	App.restart()


# ------------------------------------------------------------- Toques

func _cell_at(pos: Vector2) -> Vector2i:
	var p = pick(pos, TILE_H)
	if p == null:
		return Vector2i(-1, -1)
	var o := (n - 1) * 0.5
	var c := int(round(p.x + o))
	var r := int(round(p.z + o))
	if r < 0 or r >= n or c < 0 or c >= n:
		return Vector2i(-1, -1)
	return Vector2i(r, c)


func _clamp_cell(pos: Vector2) -> Vector2i:
	var p = pick(pos, TILE_H)
	if p == null:
		return _sel_b
	var o := (n - 1) * 0.5
	return Vector2i(clampi(int(round(p.z + o)), 0, n - 1), clampi(int(round(p.x + o)), 0, n - 1))


func _on_press(pos: Vector2) -> void:
	var c := _cell_at(pos)
	if c.x < 0:
		return
	_sel_a = c
	_sel_b = c
	_draw_selection()


func _on_drag(pos: Vector2) -> void:
	if _sel_a.x < 0:
		return
	var b := WordSearchLogic.snap(_sel_a, _clamp_cell(pos), n)
	if b != _sel_b:
		_sel_b = b
		_draw_selection()


func _on_release(_pos: Vector2) -> void:
	if _sel_a.x < 0:
		return
	var a := _sel_a
	var b := _sel_b
	_sel_a = Vector2i(-1, -1)
	if a == b:
		# Modo de dos toques: primera letra y luego la última.
		if _pending.x >= 0 and _pending != a:
			var start := _pending
			_pending = Vector2i(-1, -1)
			_check(start, WordSearchLogic.snap(start, a, n))
		else:
			_pending = Vector2i(-1, -1) if _pending == a else a
			App.sfx("tap")
			_draw_selection()
		return
	_pending = Vector2i(-1, -1)
	_check(a, b)


func _draw_selection() -> void:
	for t in tiles:
		t.material_override = _mat_tile
	if _hint_tile and _hint_tween and _hint_tween.is_running():
		_hint_tile.material_override = _mat_pend
	if _pending.x >= 0:
		tiles[_pending.x * n + _pending.y].material_override = _mat_pend
	if _sel_a.x >= 0:
		for c in WordSearchLogic.cells(_sel_a, _sel_b):
			tiles[c.x * n + c.y].material_override = _mat_sel


func _check(a: Vector2i, b: Vector2i) -> void:
	var s := WordSearchLogic.read(data["grid"], n, a, b)
	var i := WordSearchLogic.match_word(data["words"], found, s)
	_draw_selection()
	if i >= 0:
		found[i] = true
		good += 1
		touch_move()
		var col := Color(WORD_COLORS[i % WORD_COLORS.size()])
		_add_band(a, b, col)
		_chips[i].add_theme_stylebox_override("panel", UI.sb(Color(col, 0.22), 14, Vector2(14, 6), Color(col, 0.7)))
		(_chips[i].get_child(0) as Label).add_theme_color_override("font_color", Look.SOFT)
		if _hint_tile and data["words"][i]["a"] == _hint_cell():
			_stop_hint()
		App.sfx("good")
		refresh_status()
		if found.count(false) == 0:
			_update_hint_btn()
			finish(true, "¡Sopa completa!", "Tema: %s" % data["theme"])
	elif a != b:
		bad += 1
		touch_move()
		App.sfx("bad")
		var tw := create_tween()
		for t in WordSearchLogic.cells(a, b):
			var tile := tiles[t.x * n + t.y]
			tw.parallel().tween_property(tile, "position:y", TILE_H * 0.5 - 0.06, 0.08)
		tw.tween_interval(0.05)
		for t in WordSearchLogic.cells(a, b):
			var tile := tiles[t.x * n + t.y]
			tw.parallel().tween_property(tile, "position:y", TILE_H * 0.5, 0.12)


## Banda translúcida (como resaltador) sobre la palabra encontrada.
func _add_band(a: Vector2i, b: Vector2i, col: Color) -> void:
	var pa := _cell_pos(a)
	var pb := _cell_pos(b)
	var pivot := Node3D.new()
	pivot.position = (pa + pb) * 0.5 + Vector3(0, TILE_H + 0.01, 0)
	var d := pb - pa
	pivot.rotation.y = atan2(d.x, d.z)
	add_child(pivot)
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = d.length() + 0.84
	cap.radial_segments = 24
	cap.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = cap
	mi.material_override = Look.mat(Color(col, 0.55), 0.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees.x = 90.0
	mi.scale = Vector3(1, 1, 0.2)
	pivot.add_child(mi)
	pivot.scale = Vector3(0.2, 1, 0.2)
	create_tween().tween_property(pivot, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------- Pistas

func _hint_cell() -> Vector2i:
	for i in tiles.size():
		if tiles[i] == _hint_tile:
			return Vector2i(i / n, i % n)
	return Vector2i(-1, -1)


func _hint() -> void:
	var left: Array = []
	for i in found.size():
		if not found[i]:
			left.append(i)
	if left.is_empty() or hints_left <= 0:
		return
	_stop_hint()
	var w: Dictionary = data["words"][left[rng.randi_range(0, left.size() - 1)]]
	hints_left -= 1
	hints_used += 1
	touch_move()
	_update_hint_btn()
	var cell: Vector2i = w["a"]
	_hint_tile = tiles[cell.x * n + cell.y]
	_hint_tile.material_override = _mat_pend
	_hint_tween = create_tween().set_loops(4)
	_hint_tween.tween_property(_hint_tile, "position:y", TILE_H * 0.5 + 0.25, 0.25)
	_hint_tween.tween_property(_hint_tile, "position:y", TILE_H * 0.5, 0.25)
	_hint_tween.finished.connect(_stop_hint)


func _stop_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
	if _hint_tile:
		_hint_tile.position.y = TILE_H * 0.5
	_hint_tile = null
	_hint_tween = null
	_draw_selection()
