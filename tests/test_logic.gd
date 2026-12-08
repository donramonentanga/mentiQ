extends SceneTree
## Pruebas de la lógica de los cuatro juegos (sin gráficos).
## Uso: MENTIQ_TEST=1 godot --headless -s res://tests/test_logic.gd

var fails := 0


func ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		fails += 1
		print("  FALLA  ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rng := RandomNumberGenerator.new()

	print("Sopa de letras")
	for lvl in 5:
		for s in 5:
			rng.seed = 100 + s
			var d := WordSearchLogic.build(lvl, "Aleatorio", rng)
			var cfg: Dictionary = WordSearchLogic.LEVELS[lvl]
			var good: bool = d["words"].size() == cfg["count"] and d["grid"].size() == cfg["size"] * cfg["size"]
			for w in d["words"]:
				good = good and WordSearchLogic.read(d["grid"], d["size"], w["a"], w["b"]) == w["w"]
			if s == 0:
				ok(good, "nivel %d: %d palabras colocadas y legibles en la cuadrícula" % [lvl, cfg["count"]])
			elif not good:
				ok(false, "nivel %d semilla %d" % [lvl, s])
	var found := [false, false]
	var words := [{"w": "SOL"}, {"w": "MAR"}]
	ok(WordSearchLogic.match_word(words, found, "LOS") == 0, "acepta palabras al revés")
	ok(WordSearchLogic.snap(Vector2i(0, 0), Vector2i(2, 3), 8) == Vector2i(0, 3) or WordSearchLogic.snap(Vector2i(0, 0), Vector2i(2, 3), 8) == Vector2i(3, 3), "ajusta la selección a una línea recta")
	rng.seed = 7
	var dn := WordSearchLogic.build(4, "Aleatorio", rng)
	var digits := true
	for ch in dn["grid"]:
		digits = digits and ch >= "0" and ch <= "9"
	ok(digits, "modo Números: la cuadrícula solo tiene dígitos")

	print("Sudoku")
	for lvl in 4:
		rng.seed = 40 + lvl
		var t0 := Time.get_ticks_msec()
		var sd := SudokuLogic.generate(lvl, rng)
		var ms := Time.get_ticks_msec() - t0
		var clues := 0
		for v in sd["puzzle"]:
			if v != 0:
				clues += 1
		ok(SudokuLogic.is_solved(sd["solution"]), "nivel %d: la solución cumple las reglas" % lvl)
		ok(SudokuLogic.count_solutions(sd["puzzle"], 3) == 1, "nivel %d: solución única (%d pistas, %d ms)" % [lvl, clues, ms])
		var consistent := true
		for i in 81:
			if sd["puzzle"][i] != 0 and sd["puzzle"][i] != sd["solution"][i]:
				consistent = false
		ok(consistent, "nivel %d: las pistas coinciden con la solución" % lvl)

	print("Nonogramas")
	for lvl in 4:
		for i in NonogramLogic.count(lvl):
			var pz := NonogramLogic.puzzle(lvl, i)
			var n: int = pz["size"]
			ok(NonogramLogic.is_solved(pz["solution"], n, pz["rows"], pz["cols"]), "%s (%d×%d): la imagen cumple sus pistas" % [pz["name"], n, n])
			ok(NonogramLogic.line_solve_unknowns(n, pz["rows"], pz["cols"]) == 0, "%s: se resuelve solo con lógica (solución única)" % pz["name"])

	print("Memoria")
	for lvl in 4:
		var cfg: Dictionary = MemoryLogic.LEVELS[lvl]
		rng.seed = 9
		var deck := MemoryLogic.deck(cfg["pairs"], rng)
		var figs := MemoryLogic.figures(cfg["pairs"], rng)
		var counts := {}
		for p in deck:
			counts[p] = counts.get(p, 0) + 1
		var pairs_ok: bool = counts.size() == cfg["pairs"]
		for k in counts:
			pairs_ok = pairs_ok and counts[k] == 2
		ok(pairs_ok and deck.size() == cfg["cols"] * cfg["rows"], "nivel %d: %d cartas, cada figura dos veces" % [lvl, deck.size()])
		var keys := {}
		for f in figs:
			keys["%s%s" % [f["shape"], f["color"].to_html()]] = true
		ok(keys.size() == cfg["pairs"], "nivel %d: todas las figuras son distintas" % lvl)

	print("Puntuación y progreso")
	var stats = root.get_node("Stats")
	stats.reset_all()
	ok(not stats.is_unlocked("sudoku", 1), "Sudoku Medio empieza bloqueado")
	var r: Dictionary = stats.record({"game": "sudoku", "level": 0, "won": true, "time": 200, "acc": 0.9, "hints": 1, "daily": false})
	ok(r["score"] > 0 and r["unlocked"] == 1 and stats.is_unlocked("sudoku", 1), "ganar Fácil da puntos (%d) y desbloquea Medio" % r["score"])
	ok(stats.is_unlocked("sopa", 4), "Sopa de letras: Números está disponible desde el inicio")
	var r2: Dictionary = stats.record({"game": "sudoku", "level": 0, "won": true, "time": 150, "acc": 1.0, "hints": 0, "daily": true})
	ok(r2["record_time"] and stats.best_time("sudoku", 0) == 150, "registra el nuevo mejor tiempo")
	ok(stats.daily_done_today() and stats.current_streak() == 1, "el reto del día suma la racha")
	stats.record({"game": "memoria", "level": 0, "won": false, "time": 30, "acc": 0.5})
	ok(stats.history.size() == 3 and stats.accuracy("sudoku") == 95, "historial y porcentaje de aciertos")
	stats.load_data()
	ok(stats.best_time("sudoku", 0) == 150, "los datos se guardan y se vuelven a cargar")
	stats.reset_all()

	print("RESULTADO: ", "OK" if fails == 0 else "%d FALLAS" % fails)
	quit(0 if fails == 0 else 1)
