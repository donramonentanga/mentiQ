extends SceneTree
## Capturas para revisar el aspecto. Uso:
## MENTIQ_TEST=1 MENTIQ_CASE=nono_win godot --path . -s res://tests/capture.gd
func _initialize() -> void:
	_run.call_deferred()

func f(n: int) -> void:
	for i in n: await process_frame

func _run() -> void:
	var app = root.get_node("App")
	var stats = root.get_node("Stats")
	var c := OS.get_environment("MENTIQ_CASE")
	var out := "/tmp/cap_%s.png" % c
	match c:
		"nono_win":
			app.launch = {"game": "nono", "level": 3, "seed": 0, "daily": false}
			var g = load("res://scenes/games/nonogram.tscn").instantiate(); root.add_child(g); await f(5)
			for i in g.pz["solution"].size():
				if g.pz["solution"][i] == 1: g._set_state(i, 1, false)
			g._after_change()
			await create_timer(1.0).timeout
			root.get_viewport().get_texture().get_image().save_png("/tmp/cap_nono_reveal.png")
			await create_timer(1.5).timeout
		"sudoku_sel":
			app.launch = {"game": "sudoku", "level": 2, "seed": 3, "daily": false}
			var g = load("res://scenes/games/sudoku.tscn").instantiate(); root.add_child(g); await f(5)
			var e: int = g.cur.find(0)
			g.selected = e; g._enter((g.solution[e] % 9) + 1)
			var e2: int = g.cur.find(0)
			g._toggle_notes(); g.selected = e2; g._enter(2); g._enter(5); g._enter(9); g._toggle_notes()
			g.selected = g.cur.find(g.solution[40]) if g.puzzle[40] == 0 else 40
			g._refresh(); await f(30)
		"stats":
			stats.reset_all()
			for k in [["sudoku",0,true,320,0.9],["sopa",1,true,140,1.0],["memoria",0,true,52,0.75],["nono",0,false,20,1.0],["sopa",0,true,70,0.8]]:
				stats.record({"game":k[0],"level":k[1],"won":k[2],"time":k[3],"acc":k[4],"hints":0,"daily":false})
			var s = load("res://scenes/stats.tscn").instantiate(); root.add_child(s); await f(20)
		"menu_scroll":
			var m = load("res://scenes/main_menu.tscn").instantiate(); root.add_child(m); await f(10)
			var sc: ScrollContainer = m.find_children("*", "ScrollContainer", true, false)[0]
			sc.scroll_vertical = 900; await f(30)
		"sopa_exp":
			app.launch = {"game": "sopa", "level": 3, "seed": 5, "daily": false}
			var g = load("res://scenes/games/word_search.tscn").instantiate(); root.add_child(g); await f(5)
			for k in 5:
				var w = g.data["words"][k]; g._check(w["a"], w["b"])
			await f(40)
	root.get_viewport().get_texture().get_image().save_png(out)
	stats.reset_all()
	quit()
