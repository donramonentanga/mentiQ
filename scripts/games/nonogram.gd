extends BoardGame3D
## Nonogramas 3D: las pistas de filas y columnas dicen cuántas casillas seguidas
## se rellenan. Al resolverlo, los bloques toman color y revelan la imagen oculta.
## Se puede arrastrar para pintar varias casillas de una fila o columna.

const CLUE_STEP := 0.62
const TILE_H := 0.1
const BLOCK_H := 0.42

var pz := {}
var n := 5
var index := 0
var state := PackedByteArray()      # 0 vacía, 1 rellena, 2 marcada con ×
var locked := PackedByteArray()     # casillas puestas por una pista
var tiles: Array[MeshInstance3D] = []
var blocks: Array[MeshInstance3D] = []
var crosses: Array = []
var row_labels: Array = []          # por fila: Array de Label3D
var col_labels: Array = []
var tool := 1                       # 1 rellenar, 2 marcar
var hints_left := 0
var _drag_start := Vector2i(-1, -1)
var _drag_axis := -1                # -1 sin decidir, 0 fila, 1 columna
var _drag_value := 0
var _painted := {}
var _btn_fill: Button
var _btn_cross: Button
var _btn_hint: Button
var _m := {}


func _init() -> void:
	game_id = "nono"


func _status_caption() -> String:
	return "Imagen"


func _status() -> String:
	return "%d/%d" % [index + 1, NonogramLogic.count(level)]


func _setup() -> void:
	var total := NonogramLogic.count(level)
	index = (seed_value % total) if is_daily else Stats.nono_index(level)
	pz = NonogramLogic.puzzle(level, index)
	n = pz["size"]
	state.resize(n * n)
	state.fill(0)
	locked.resize(n * n)
	locked.fill(0)
	crosses.resize(n * n)
	hints_left = NonogramLogic.HINTS[level]
	_m = {
		"tile": Look.mat(Look.TILE_DIM, 0.55),
		"tile_alt": Look.mat(Look.TILE_DIM.darkened(0.08), 0.55),
		"block": Look.mat(Color("2c3342"), 0.3, 0.25),
		"locked": Look.mat(accent.darkened(0.2), 0.3, 0.2),
		"wrong": Look.mat(Look.ERROR, 0.4, 0.0, 0.4),
		"cross": Look.mat(Color("5b6375"), 0.5),
		"plate": Look.mat(Color("1f2430"), 0.5, 0.2),
	}
	_build_board()
	_build_controls()


func _clue_depth(lists: Array) -> int:
	var m := 1
	for l in lists:
		m = maxi(m, l.size())
	return m


func _bounds() -> AABB:
	var left := _clue_depth(pz["rows"]) * CLUE_STEP + 0.6
	var top := _clue_depth(pz["cols"]) * CLUE_STEP + 0.6
	var o := (n - 1) * 0.5
	return AABB(Vector3(-o - 0.5 - left, -0.3, -o - 0.5 - top), Vector3(n + left + 0.2, 0.8, n + top + 0.2))


func _pos(r: int, c: int) -> Vector3:
	var o := (n - 1) * 0.5
	return Vector3(c - o, 0, r - o)


func _build_board() -> void:
	var o := (n - 1) * 0.5
	add_child(Look.slab(n + 0.4, n + 0.4, accent))
	# Placas de pistas
	var left := _clue_depth(pz["rows"]) * CLUE_STEP + 0.3
	var top := _clue_depth(pz["cols"]) * CLUE_STEP + 0.3
	var pl := Look.box(Vector3(left, 0.12, n + 0.4), _m["plate"])
	pl.position = Vector3(-o - 0.2 - left * 0.5 - 0.15, -0.06, 0)
	add_child(pl)
	var pt := Look.box(Vector3(n + 0.4, 0.12, top), _m["plate"])
	pt.position = Vector3(0, -0.06, -o - 0.2 - top * 0.5 - 0.15)
	add_child(pt)
	var lh := 0.5 if n <= 10 else 0.46
	for r in n:
		var arr: Array = []
		var clues: Array = pz["rows"][r]
		if clues.is_empty():
			clues = [0]
		for k in clues.size():
			var l := Look.label3d(str(clues[k]), lh, Look.TEXT, 600)
			l.position = Vector3(-o - 0.85 - (clues.size() - 1 - k) * CLUE_STEP, 0.01, r - o)
			add_child(l)
			arr.append(l)
		row_labels.append(arr)
	for c in n:
		var arr: Array = []
		var clues: Array = pz["cols"][c]
		if clues.is_empty():
			clues = [0]
		for k in clues.size():
			var l := Look.label3d(str(clues[k]), lh, Look.TEXT, 600)
			l.position = Vector3(c - o, 0.01, -o - 1.0 - (clues.size() - 1 - k) * CLUE_STEP)
			add_child(l)
			arr.append(l)
		col_labels.append(arr)
	# Casillas: cada bloque de 5 con un tono distinto para guiar la vista.
	var tm := Look.box_mesh(Vector3(0.92, TILE_H, 0.92))
	var bm := Look.box_mesh(Vector3(0.9, BLOCK_H, 0.9))
	for r in n:
		for c in n:
			var t := MeshInstance3D.new()
			t.mesh = tm
			var alt := n > 5 and ((r / 5) + (c / 5)) % 2 == 1
			t.material_override = _m["tile_alt"] if alt else _m["tile"]
			t.position = _pos(r, c) + Vector3(0, TILE_H * 0.5, 0)
			add_child(t)
			tiles.append(t)
			var b := MeshInstance3D.new()
			b.mesh = bm
			b.material_override = _m["block"]
			b.position = _pos(r, c) + Vector3(0, TILE_H + BLOCK_H * 0.5, 0)
			b.visible = false
			add_child(b)
			blocks.append(b)


func _build_controls() -> void:
	_btn_fill = UI.btn("■  Rellenar", _set_tool.bind(1))
	_btn_cross = UI.btn("×  Marcar", _set_tool.bind(2))
	bottom.add_child(button_row([_btn_fill, _btn_cross]))
	_btn_hint = UI.btn("", _hint, "accent", accent)
	bottom.add_child(button_row([UI.btn("Comprobar", _check), _btn_hint, UI.btn("Limpiar", _clear)]))
	_set_tool(1)
	_update_hint_btn()


func _set_tool(t: int) -> void:
	tool = t
	for pair in [[_btn_fill, 1], [_btn_cross, 2]]:
		var b: Button = pair[0]
		if pair[1] == t:
			b.add_theme_stylebox_override("normal", UI.sb(Color(accent, 0.25), 18, Vector2(18, 10), accent))
			b.add_theme_stylebox_override("hover", UI.sb(Color(accent, 0.3), 18, Vector2(18, 10), accent))
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")


func _update_hint_btn() -> void:
	_btn_hint.text = "Pista (%d)" % hints_left
	_btn_hint.disabled = hints_left <= 0 or finished


# ------------------------------------------------------------- Toques

func _cell_at(pos: Vector2, clamp_to := false) -> Vector2i:
	var p = pick(pos, TILE_H)
	if p == null:
		return Vector2i(-1, -1)
	var o := (n - 1) * 0.5
	var c := int(round(p.x + o))
	var r := int(round(p.z + o))
	if clamp_to:
		return Vector2i(clampi(r, 0, n - 1), clampi(c, 0, n - 1))
	if r < 0 or r >= n or c < 0 or c >= n:
		return Vector2i(-1, -1)
	return Vector2i(r, c)


func _on_press(pos: Vector2) -> void:
	var cell := _cell_at(pos)
	if cell.x < 0:
		return
	_drag_start = cell
	_drag_axis = -1
	_painted = {}
	var s := state[cell.x * n + cell.y]
	_drag_value = 0 if s == tool else tool
	_paint(cell)


func _on_drag(pos: Vector2) -> void:
	if _drag_start.x < 0:
		return
	var cell := _cell_at(pos, true)
	if cell == _drag_start and _drag_axis < 0:
		return
	if _drag_axis < 0:
		_drag_axis = 0 if absi(cell.y - _drag_start.y) >= absi(cell.x - _drag_start.x) else 1
	if _drag_axis == 0:
		cell.x = _drag_start.x
	else:
		cell.y = _drag_start.y
	var step := Vector2i(signi(cell.x - _drag_start.x), signi(cell.y - _drag_start.y))
	var p := _drag_start
	while p != cell:
		p += step
		_paint(p)


func _on_release(_pos: Vector2) -> void:
	if _drag_start.x < 0:
		return
	_drag_start = Vector2i(-1, -1)
	if not _painted.is_empty():
		_after_change()


func _paint(cell: Vector2i) -> void:
	var i := cell.x * n + cell.y
	if _painted.has(i) or locked[i] == 1 or state[i] == _drag_value:
		return
	# Al pintar con "rellenar" no se borran las ×, y viceversa.
	if _drag_value != 0 and state[i] != 0 and state[i] != _drag_value:
		return
	if _drag_value == 0 and state[i] != tool:
		return
	_painted[i] = true
	_set_state(i, _drag_value, true)
	touch_move()
	App.sfx("tap")


func _set_state(i: int, v: int, animate: bool) -> void:
	state[i] = v
	var b := blocks[i]
	b.material_override = _m["locked"] if locked[i] == 1 else _m["block"]
	if v == 1:
		b.visible = true
		if animate:
			b.scale = Vector3(0.6, 0.1, 0.6)
			create_tween().tween_property(b, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			b.scale = Vector3.ONE
	else:
		b.visible = false
	if v == 2:
		_cross(i).visible = true
	elif crosses[i] != null:
		crosses[i].visible = false


func _cross(i: int) -> Node3D:
	if crosses[i] == null:
		var x := Node3D.new()
		x.position = _pos(i / n, i % n) + Vector3(0, TILE_H + 0.03, 0)
		for a in [45.0, -45.0]:
			var bar := Look.box(Vector3(0.62, 0.05, 0.1), _m["cross"])
			bar.rotation_degrees.y = a
			x.add_child(bar)
		add_child(x)
		crosses[i] = x
	return crosses[i]


func _after_change() -> void:
	_dim_clues()
	var filled := PackedByteArray()
	filled.resize(n * n)
	for i in n * n:
		filled[i] = 1 if state[i] == 1 else 0
	if NonogramLogic.is_solved(filled, n, pz["rows"], pz["cols"]):
		_win()


## Atenúa las pistas de las filas y columnas que ya se cumplen.
func _dim_clues() -> void:
	for r in n:
		var line: Array = []
		for c in n:
			line.append(1 if state[r * n + c] == 1 else 0)
		var ok: bool = NonogramLogic.line_clues(line) == pz["rows"][r]
		for l in row_labels[r]:
			l.modulate = Color(Look.SOFT, 0.45) if ok else Look.TEXT
	for c in n:
		var line: Array = []
		for r in n:
			line.append(1 if state[r * n + c] == 1 else 0)
		var ok: bool = NonogramLogic.line_clues(line) == pz["cols"][c]
		for l in col_labels[c]:
			l.modulate = Color(Look.SOFT, 0.45) if ok else Look.TEXT


# ------------------------------------------------------------- Botones

## Muestra en rojo las casillas mal rellenas o mal marcadas (cuentan como error).
func _check() -> void:
	if finished:
		return
	var wrong: Array = []
	for i in n * n:
		var sol: int = pz["solution"][i]
		if (state[i] == 1 and sol == 0) or (state[i] == 2 and sol == 1):
			wrong.append(i)
	touch_move()
	if wrong.is_empty():
		good += 1
		App.sfx("good")
		_flash_all()
		return
	bad += wrong.size()
	App.sfx("bad")
	for i in wrong:
		var t := tiles[i]
		var keep := t.material_override
		t.material_override = _m["wrong"]
		if state[i] == 1:
			blocks[i].material_override = _m["wrong"]
		get_tree().create_timer(1.1).timeout.connect(func():
			t.material_override = keep
			if is_instance_valid(blocks[i]):
				blocks[i].material_override = _m["locked"] if locked[i] == 1 else _m["block"])


func _flash_all() -> void:
	for i in n * n:
		var t := tiles[i]
		var tw := create_tween()
		tw.tween_interval(((i / n) + (i % n)) * 0.015)
		tw.tween_property(t, "position:y", TILE_H * 0.5 + 0.1, 0.08)
		tw.tween_property(t, "position:y", TILE_H * 0.5, 0.12)


func _hint() -> void:
	if finished or hints_left <= 0:
		return
	var cand: Array = []
	for i in n * n:
		var sol: int = pz["solution"][i]
		if locked[i] == 0 and ((sol == 1 and state[i] != 1) or (sol == 0 and state[i] == 1)):
			cand.append(i)
	if cand.is_empty():
		return
	var i: int = cand[rng.randi_range(0, cand.size() - 1)]
	hints_left -= 1
	hints_used += 1
	touch_move()
	locked[i] = 1
	_set_state(i, 1 if pz["solution"][i] == 1 else 2, true)
	App.sfx("good")
	_update_hint_btn()
	_after_change()


func _clear() -> void:
	if finished:
		return
	for i in n * n:
		if locked[i] == 0 and state[i] != 0:
			_set_state(i, 0, false)
	_dim_clues()


# ------------------------------------------------------------- Revelar

func _win() -> void:
	good += 1
	if not is_daily:
		Stats.nono_advance(level, NonogramLogic.count(level))
	_update_hint_btn()
	var col: Color = pz["color"]
	var reveal := Look.mat(col, 0.3, 0.1, 0.35)
	for i in n * n:
		var r := i / n
		var c := i % n
		var tw := create_tween()
		tw.tween_interval((r + c) * 0.03)
		if state[i] == 1:
			var b := blocks[i]
			tw.tween_callback(func(): b.material_override = reveal)
			tw.tween_property(b, "position:y", b.position.y + 0.18, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			if crosses[i] != null:
				crosses[i].visible = false
			tw.tween_property(tiles[i], "position:y", TILE_H * 0.5 - 0.06, 0.2)
	for arr in row_labels + col_labels:
		for l in arr:
			l.modulate = Color(Look.SOFT, 0.3)
	finish(true, pz["name"], "Imagen revelada: %d de %d de este tamaño." % [index + 1, NonogramLogic.count(level)], 2.6)
