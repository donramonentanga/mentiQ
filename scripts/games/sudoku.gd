extends BoardGame3D
## Sudoku 3D: fichas con relieve (las dadas más altas), teclado táctil del 1 al 9,
## notas, deshacer, pistas y detección inmediata de errores.

const GAP := 0.16
const H_GIVEN := 0.3
const H_USER := 0.14

var puzzle := PackedInt32Array()
var solution := PackedInt32Array()
var cur := PackedInt32Array()       # valores actuales
var notes := PackedInt32Array()     # notas: bit v = nota v
var given := []                     # true si el número venía dado (o lo puso una pista)
var tiles: Array[MeshInstance3D] = []
var labels: Array[Label3D] = []
var note_nodes: Array = []          # por casilla: Array de 9 Label3D (se crean al usarse)
var selected := -1
var notes_mode := false
var mistakes := 0
var hints_left := 0
var undo_stack: Array = []

var _pad: Array[Button] = []
var _btn_notes: Button
var _btn_hint: Button
var _m := {}


func _init() -> void:
	game_id = "sudoku"


func _status_caption() -> String:
	return "Errores"


func _status() -> String:
	var lim: int = SudokuLogic.MISTAKE_LIMIT[level]
	return "%d/%d" % [mistakes, lim] if lim > 0 else str(mistakes)


func _setup() -> void:
	var d := SudokuLogic.generate(level, rng)
	puzzle = d["puzzle"]
	solution = d["solution"]
	cur = puzzle.duplicate()
	notes.resize(81)
	notes.fill(0)
	given.resize(81)
	note_nodes.resize(81)
	for i in 81:
		given[i] = puzzle[i] != 0
	hints_left = SudokuLogic.HINTS[level]
	_m = {
		"given": Look.mat(Look.TILE, 0.4),
		"user": Look.mat(Look.TILE_DIM, 0.5),
		"peer": Look.mat(Look.TILE_DIM.lerp(accent, 0.22), 0.5),
		"peer_g": Look.mat(Look.TILE.lerp(accent, 0.2), 0.4),
		"same": Look.mat(accent.lerp(Color.WHITE, 0.45), 0.35),
		"sel": Look.mat(accent, 0.3, 0.0, 0.25),
		"err": Look.mat(Look.ERROR.lerp(Color.WHITE, 0.55), 0.45),
	}
	_build_board()
	_build_controls()
	_refresh()


func _bounds() -> AABB:
	var h := 4.5 + GAP + 0.3
	return AABB(Vector3(-h, -0.3, -h), Vector3(h * 2, 0.7, h * 2))


func _pos(i: int) -> Vector3:
	var r := i / 9
	var c := i % 9
	var o := 4.0 + GAP
	return Vector3(c + (c / 3) * GAP - o, 0, r + (r / 3) * GAP - o)


func _build_board() -> void:
	var w := 9.0 + GAP * 2 + 0.45
	add_child(Look.slab(w, w, accent))
	for i in 81:
		var t := MeshInstance3D.new()
		var h := H_GIVEN if given[i] else H_USER
		t.mesh = Look.box_mesh(Vector3(0.92, h, 0.92))
		t.position = _pos(i) + Vector3(0, h * 0.5, 0)
		add_child(t)
		tiles.append(t)
		var l := Look.label3d("", 0.62, Look.INK, 700 if given[i] else 600)
		l.position.y = h * 0.5 + 0.005
		t.add_child(l)
		labels.append(l)


func _build_controls() -> void:
	var pad := HBoxContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("separation", 6)
	for v in range(1, 10):
		var b := UI.btn(str(v), _enter.bind(v), "normal", accent, 34)
		b.custom_minimum_size = Vector2(0, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", UI.sb(UI.BTN, 14, Vector2(4, 8)))
		b.add_theme_stylebox_override("hover", UI.sb(UI.BTN_HI, 14, Vector2(4, 8)))
		b.add_theme_stylebox_override("pressed", UI.sb(accent.darkened(0.3), 14, Vector2(4, 8)))
		b.add_theme_stylebox_override("disabled", UI.sb(Color(UI.BTN, 0.3), 14, Vector2(4, 8)))
		pad.add_child(b)
		_pad.append(b)
	bottom.add_child(pad)
	_btn_notes = UI.btn("Notas: no", _toggle_notes)
	_btn_hint = UI.btn("", _hint, "accent", accent)
	bottom.add_child(button_row([UI.btn("Deshacer", _undo), UI.btn("Borrar", _erase), _btn_notes, _btn_hint]))


# ------------------------------------------------------------- Toques

func _on_press(pos: Vector2) -> void:
	var p = pick(pos, H_USER)
	if p == null:
		return
	var best := -1
	var bd := 0.5
	for i in 81:
		var q := _pos(i)
		var d := maxf(absf(q.x - p.x), absf(q.z - p.z))
		if d < bd:
			bd = d
			best = i
	if best >= 0:
		selected = best
		App.sfx("tap")
		_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if finished or not (event is InputEventKey) or not event.pressed:
		return
	var k: int = event.keycode
	if k >= KEY_1 and k <= KEY_9:
		_enter(k - KEY_0)
	elif k >= KEY_KP_1 and k <= KEY_KP_9:
		_enter(k - KEY_KP_0)
	elif k == KEY_BACKSPACE or k == KEY_DELETE:
		_erase()
	elif selected >= 0 and k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		var r := selected / 9
		var c := selected % 9
		match k:
			KEY_LEFT: c = (c + 8) % 9
			KEY_RIGHT: c = (c + 1) % 9
			KEY_UP: r = (r + 8) % 9
			KEY_DOWN: r = (r + 1) % 9
		selected = r * 9 + c
		_refresh()


# ------------------------------------------------------------- Acciones

func _enter(v: int) -> void:
	if finished or selected < 0 or given[selected]:
		return
	var i := selected
	if notes_mode:
		if cur[i] != 0:
			return
		undo_stack.append([i, cur[i], notes[i]])
		notes[i] ^= 1 << v
		touch_move()
		_refresh()
		return
	if cur[i] == v:
		return
	undo_stack.append([i, cur[i], notes[i]])
	cur[i] = v
	notes[i] = 0
	touch_move()
	if v == solution[i]:
		good += 1
		App.sfx("good")
		for p in SudokuLogic.peers(i):
			notes[p] &= ~(1 << v)
		_pop(i)
	else:
		bad += 1
		mistakes += 1
		App.sfx("bad")
		_shake(i)
	refresh_status()
	_refresh()
	var lim: int = SudokuLogic.MISTAKE_LIMIT[level]
	if lim > 0 and mistakes >= lim:
		finish(false, "Demasiados errores", "Llegaste al límite de %d errores de este nivel." % lim)
	elif cur == solution:
		_celebrate()
		finish(true, "¡Sudoku resuelto!")


func _erase() -> void:
	if finished or selected < 0 or given[selected]:
		return
	if cur[selected] == 0 and notes[selected] == 0:
		return
	undo_stack.append([selected, cur[selected], notes[selected]])
	cur[selected] = 0
	notes[selected] = 0
	_refresh()


func _undo() -> void:
	if finished or undo_stack.is_empty():
		return
	var u: Array = undo_stack.pop_back()
	if given[u[0]]:
		return
	cur[u[0]] = u[1]
	notes[u[0]] = u[2]
	selected = u[0]
	_refresh()


func _toggle_notes() -> void:
	notes_mode = not notes_mode
	_btn_notes.text = "Notas: sí" if notes_mode else "Notas: no"
	if notes_mode:
		_btn_notes.add_theme_stylebox_override("normal", UI.sb(Color(accent, 0.25), 18, Vector2(18, 10), accent))
	else:
		_btn_notes.remove_theme_stylebox_override("normal")


func _hint() -> void:
	if finished or hints_left <= 0:
		return
	var i := selected
	if i < 0 or given[i] or cur[i] == solution[i]:
		var empty: Array = []
		for k in 81:
			if not given[k] and cur[k] != solution[k]:
				empty.append(k)
		if empty.is_empty():
			return
		i = empty[rng.randi_range(0, empty.size() - 1)]
	hints_left -= 1
	hints_used += 1
	touch_move()
	cur[i] = solution[i]
	notes[i] = 0
	given[i] = true
	selected = i
	for p in SudokuLogic.peers(i):
		notes[p] &= ~(1 << cur[i])
	_pop(i)
	App.sfx("good")
	_refresh()
	if cur == solution:
		_celebrate()
		finish(true, "¡Sudoku resuelto!")


# ------------------------------------------------------------- Dibujo

func _refresh() -> void:
	var sel_v := cur[selected] if selected >= 0 else 0
	var counts := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	for i in 81:
		if cur[i] != 0 and cur[i] == solution[i]:
			counts[cur[i]] += 1
	for i in 81:
		var v := cur[i]
		var wrong := v != 0 and v != solution[i]
		var m: Material = _m["given"] if given[i] else _m["user"]
		if selected >= 0 and i != selected and (i / 9 == selected / 9 or i % 9 == selected % 9 \
				or SudokuLogic.box_of(i) == SudokuLogic.box_of(selected)):
			m = _m["peer_g"] if given[i] else _m["peer"]
		if sel_v != 0 and v == sel_v:
			m = _m["same"]
		if wrong:
			m = _m["err"]
		if i == selected:
			m = _m["sel"]
		tiles[i].material_override = m
		labels[i].text = str(v) if v != 0 else ""
		if wrong:
			labels[i].modulate = Look.ERROR.darkened(0.25)
		elif given[i]:
			labels[i].modulate = Look.INK
		else:
			labels[i].modulate = accent.darkened(0.45)
		_draw_notes(i)
	for v in range(1, 10):
		_pad[v - 1].disabled = counts[v] >= 9
	_btn_hint.text = "Pista (%d)" % hints_left
	_btn_hint.disabled = hints_left <= 0 or finished


func _draw_notes(i: int) -> void:
	var nm := notes[i] if cur[i] == 0 else 0
	if nm == 0 and note_nodes[i] == null:
		return
	if note_nodes[i] == null:
		var arr: Array = []
		for v in range(1, 10):
			var l := Look.label3d(str(v), 0.24, Look.SOFT.darkened(0.35), 600)
			l.position = Vector3(((v - 1) % 3 - 1) * 0.27, H_USER * 0.5 + 0.005, ((v - 1) / 3 - 1) * 0.27)
			tiles[i].add_child(l)
			arr.append(l)
		note_nodes[i] = arr
	for v in range(1, 10):
		note_nodes[i][v - 1].visible = (nm & (1 << v)) != 0


func _pop(i: int) -> void:
	var t := tiles[i]
	var y := t.position.y
	var tw := create_tween()
	tw.tween_property(t, "position:y", y + 0.25, 0.09)
	tw.tween_property(t, "position:y", y, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _shake(i: int) -> void:
	var t := tiles[i]
	var x := _pos(i).x
	var tw := create_tween()
	for k in 3:
		tw.tween_property(t, "position:x", x + 0.08, 0.04)
		tw.tween_property(t, "position:x", x - 0.08, 0.04)
	tw.tween_property(t, "position:x", x, 0.04)


## Ola de celebración: las fichas suben en diagonal.
func _celebrate() -> void:
	selected = -1
	_refresh()
	for i in 81:
		var t := tiles[i]
		var y := t.position.y
		var tw := create_tween()
		tw.tween_interval(((i / 9) + (i % 9)) * 0.035)
		tw.tween_property(t, "position:y", y + 0.45, 0.14)
		tw.tween_property(t, "position:y", y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
