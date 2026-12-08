extends SceneTree
## Juega cada minijuego de principio a fin con toques simulados en pantalla
## (como un dedo) y revisa que termine, guarde el resultado y muestre el resumen.
## Uso: MENTIQ_TEST=1 godot --headless -s res://tests/test_scenes.gd

var fails := 0
var app
var stats


func ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		fails += 1
		print("  FALLA  ", msg)


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	root.push_input(e)


func drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	root.push_input(e)


func tap(pos: Vector2) -> void:
	touch(pos, true)
	await frames(1)
	touch(pos, false)
	await frames(1)


func swipe(a: Vector2, b: Vector2) -> void:
	touch(a, true)
	await frames(1)
	for k in range(1, 9):
		drag(a.lerp(b, k / 8.0))
		await frames(1)
	touch(b, false)
	await frames(1)


func load_game(id: String, level: int, seed := 11) -> Node:
	app.launch = {"game": id, "level": level, "seed": seed, "daily": false}
	var scene: PackedScene = load(app.game_info(id)["scene"])
	var g := scene.instantiate()
	root.add_child(g)
	await frames(6)
	return g


func done(g: Node, name: String) -> void:
	await create_timer(3.2).timeout
	ok(g.finished and g._overlay != null, "%s: termina y muestra el resumen" % name)
	g.queue_free()
	await frames(2)


func _run() -> void:
	app = root.get_node("App")
	stats = root.get_node("Stats")
	stats.reset_all()

	print("Sopa de letras (arrastrando sobre las letras)")
	var ws = await load_game("sopa", 0)
	for w in ws.data["words"]:
		var pa: Vector2 = ws.camera.unproject_position(ws._cell_pos(w["a"]) + Vector3(0, 0.16, 0))
		var pb: Vector2 = ws.camera.unproject_position(ws._cell_pos(w["b"]) + Vector3(0, 0.16, 0))
		await swipe(pa, pb)
	ok(ws.found.count(true) == ws.found.size(), "encuentra las %d palabras con el dedo" % ws.found.size())
	await done(ws, "Sopa de letras")
	var wn = await load_game("sopa", 4)
	for w in wn.data["words"]:
		var pa: Vector2 = wn.camera.unproject_position(wn._cell_pos(w["a"]) + Vector3(0, 0.16, 0))
		var pb: Vector2 = wn.camera.unproject_position(wn._cell_pos(w["b"]) + Vector3(0, 0.16, 0))
		await tap(pa)
		await tap(pb)
	ok(wn.found.count(true) == wn.found.size(), "modo Números con dos toques (inicio y fin)")
	await done(wn, "Sopa · Números")

	print("Sudoku (toque en la casilla + teclado del juego)")
	var sd = await load_game("sudoku", 0)
	var first_empty: int = sd.cur.find(0)
	await tap(sd.camera.unproject_position(sd._pos(first_empty) + Vector3(0, 0.14, 0)))
	ok(sd.selected == first_empty, "el toque selecciona la casilla correcta")
	var wrong: int = (sd.solution[first_empty] % 9) + 1
	sd._enter(wrong)
	ok(sd.mistakes == 1, "detecta un número equivocado")
	sd._undo()
	ok(sd.cur[first_empty] == 0, "deshacer quita el número")
	sd._toggle_notes()
	sd._enter(3)
	ok(sd.notes[first_empty] & (1 << 3) != 0, "anota notas")
	sd._toggle_notes()
	sd._hint()
	ok(sd.hints_used == 1, "la pista coloca un número")
	for i in 81:
		if sd.cur[i] != sd.solution[i]:
			sd.selected = i
			sd._enter(sd.solution[i])
	await done(sd, "Sudoku")

	print("Nonogramas (arrastrando para rellenar filas)")
	var nn = await load_game("nono", 0)
	var n: int = nn.n
	for r in n:
		var c := 0
		while c < n:
			if nn.pz["solution"][r * n + c] == 1:
				var e := c
				while e + 1 < n and nn.pz["solution"][r * n + e + 1] == 1:
					e += 1
				var pa: Vector2 = nn.camera.unproject_position(nn._pos(r, c) + Vector3(0, 0.1, 0))
				var pb: Vector2 = nn.camera.unproject_position(nn._pos(r, e) + Vector3(0, 0.1, 0))
				if c == e:
					await tap(pa)
				else:
					await swipe(pa, pb)
				c = e + 1
			else:
				c += 1
	await done(nn, "Nonograma 5×5")
	ok(stats.nono_index(0) == 1, "avanza a la siguiente imagen")
	ok(stats.is_unlocked("nono", 1), "desbloquea el tamaño 8×8")
	var n2 = await load_game("nono", 1)
	var bad: int = n2.pz["solution"].find(0)
	n2._set_state(bad, 1, false)
	n2._check()
	ok(n2.bad == 1, "Comprobar marca la casilla mal rellenada")
	n2._clear()
	n2._hint()
	ok(n2.locked.count(1) == 1, "la pista fija una casilla")
	n2.queue_free()
	await frames(2)

	print("Memoria (tocando cartas)")
	var mm = await load_game("memoria", 0)
	var seen := {}
	for i in mm.deck.size():
		if mm.matched[i]:
			continue
		var j: int = mm.deck.find(mm.deck[i], i + 1)
		for k in [i, j]:
			await tap(mm.camera.unproject_position(mm._card_pos(k) + Vector3(0, 0.1, 0)))
			await frames(2)
		await create_timer(0.4).timeout
	ok(mm.pairs_found == mm.cfg["pairs"] and mm.bad == 0, "encuentra las %d parejas sin errores" % mm.cfg["pairs"])
	await done(mm, "Memoria")
	var m2 = await load_game("memoria", 0)
	var x: int = 0
	var y: int = 1 if m2.deck[1] != m2.deck[0] else 2
	m2._tap(x)
	m2._tap(y)
	await create_timer(1.3).timeout
	ok(m2.bad == 1 and not m2.face_up[x] and not m2.face_up[y], "una pareja incorrecta se vuelve a tapar")
	m2.queue_free()
	await frames(2)

	print("Menú y estadísticas")
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await frames(5)
	ok(menu._cards.size() == 4, "el menú muestra los cuatro juegos")
	menu.queue_free()
	var st = load("res://scenes/stats.tscn").instantiate()
	root.add_child(st)
	await frames(5)
	ok(stats.history.size() >= 5, "el historial guarda las partidas (%d)" % stats.history.size())
	st.queue_free()
	await frames(2)
	stats.reset_all()

	print("RESULTADO: ", "OK" if fails == 0 else "%d FALLAS" % fails)
	quit(0 if fails == 0 else 1)
