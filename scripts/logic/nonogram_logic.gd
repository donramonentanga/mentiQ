class_name NonogramLogic
extends RefCounted
## Lógica de Nonogramas (sin gráficos): imágenes ocultas, pistas y comprobación.
## Todas las imágenes se revisaron con un resolvedor por líneas: cada una
## tiene una sola solución que se deduce sin adivinar (ver tests/test_logic.gd).

## Imágenes por nivel (0: 5×5, 1: 8×8, 2: 10×10, 3: 15×15). "#" = casilla rellena.
const IMAGES := {
	0: [
		{"name": "Corazón", "color": "ff5d73", "rows": [".#.#.", "#####", "#####", ".###.", "..#.."]},
		{"name": "Copa", "color": "f2b544", "rows": ["#####", "#####", ".###.", "..#..", ".###."]},
		{"name": "Flecha", "color": "4c8dff", "rows": ["..#..", ".###.", "#.#.#", "..#..", "..#.."]},
		{"name": "Árbol", "color": "50e3a4", "rows": [".###.", "#####", ".###.", "..#..", ".###."]},
		{"name": "Casa", "color": "e8a15a", "rows": ["..#..", ".###.", "#####", "##.##", "##.##"]},
		{"name": "Taza", "color": "c8a27a", "rows": ["####.", "#####", "####.", "####.", ".##.."]},
		{"name": "Rombo", "color": "2ec4b6", "rows": ["..#..", ".###.", "#####", ".###.", "..#.."]},
	],
	1: [
		{"name": "Barco de vela", "color": "e9edf5", "rows": ["...#....", "...##...", "...###..", "...####.", "...#....", "########", ".######.", "..####.."]},
		{"name": "Campana", "color": "f2b544", "rows": ["...##...", "..####..", "..####..", ".######.", ".######.", "########", "........", "...##..."]},
		{"name": "Pez", "color": "ff8f5a", "rows": ["........", "..###..#", ".#####.#", "#.######", ".#####.#", "..###..#", "........", "........"]},
		{"name": "Reloj de arena", "color": "e0c27a", "rows": ["########", ".######.", "..####..", "...##...", "...##...", "..#..#..", ".######.", "########"]},
		{"name": "Taza de café", "color": "c8a27a", "rows": ["..#.#...", "..#.#...", "........", "######..", "#######.", "######.#", "#######.", ".####..."]},
		{"name": "Estrella", "color": "ffd84d", "rows": ["...##...", "...##...", "########", ".######.", "..####..", ".######.", ".##..##.", "##....##"]},
	],
	2: [
		{"name": "Hongo", "color": "ff6f59", "rows": ["...####...", ".########.", "##.####.##", "##########", "#.######.#", "...####...", "...####...", "...#..#...", "...####...", "..######.."]},
		{"name": "Bombillo", "color": "ffe066", "rows": ["...####...", "..######..", ".########.", ".########.", ".########.", "..######..", "...####...", "...####...", "....##....", "...####..."]},
		{"name": "Paraguas", "color": "4c8dff", "rows": ["....##....", "..######..", ".########.", "##########", "#.#.##.#.#", "....##....", "....##....", "....##....", "##..##....", ".####....."]},
		{"name": "Avión", "color": "b5c7ff", "rows": ["....##....", "....##....", "...####...", ".########.", "##########", "....##....", "....##....", "...####...", "..######..", "....##...."]},
		{"name": "Cohete", "color": "ff6b6b", "rows": ["....##....", "...####...", "...####...", "...##.#...", "...####...", "..######..", ".########.", ".##.##.##.", "##..##..##", "....##...."]},
		{"name": "Gato", "color": "f2b544", "rows": [".#......#.", ".##....##.", ".########.", "##.####.##", "##########", "####..####", "##########", ".########.", "..######..", "...####..."]},
	],
	3: [
		{"name": "Faro", "color": "ff6f59", "rows": [".......#.......", "......###......", "##...#####...##", ".....##.##.....", ".....#####.....", "......###......", ".....##.##.....", ".....#####.....", "....###.###....", "....#######....", "...####.####...", "...#########...", "..###########..", "##..##..##..##.", "###############"]},
		{"name": "Velero", "color": "6ec6ff", "rows": [".......#.......", ".......##......", "......#.##.....", "......#.###....", ".....##.####...", ".....##.#####..", "....###.######.", "....###.######.", "...####.#######", ".......#.......", "###############", ".#############.", "..###########..", "...............", ".##..##..##..##"]},
		{"name": "Taza de café", "color": "c8a27a", "rows": ["...#...#.......", "..#...#........", "...#...#.......", "...............", "###########....", "#############..", "###########.##.", "###########..#.", "###########.##.", "#############..", ".#########.....", "..#######......", "...............", "###############", ".#############."]},
		{"name": "Pino", "color": "50e3a4", "rows": [".......#.......", "......###......", ".....#####.....", "....#######....", "......###......", ".....#####.....", "....#######....", "...#########...", ".....#####.....", "....#######....", "...#########...", "..###########..", ".#############.", "......###......", "......###......"]},
	],
}

const HINTS := [2, 3, 3, 4]


static func count(level: int) -> int:
	return IMAGES[level].size()


## Devuelve {name, color, size, solution: PackedByteArray (1 = rellena), rows, cols}
static func puzzle(level: int, index: int) -> Dictionary:
	var img: Dictionary = IMAGES[level][index % count(level)]
	var rows_txt: Array = img["rows"]
	var n := rows_txt.size()
	var sol := PackedByteArray()
	sol.resize(n * n)
	for r in n:
		for c in n:
			sol[r * n + c] = 1 if rows_txt[r][c] == "#" else 0
	return {"name": img["name"], "color": Color(img["color"]), "size": n, "solution": sol,
		"rows": row_clues(sol, n), "cols": col_clues(sol, n)}


static func line_clues(line: Array) -> Array:
	var out: Array = []
	var k := 0
	for v in line:
		if v == 1:
			k += 1
		elif k > 0:
			out.append(k)
			k = 0
	if k > 0:
		out.append(k)
	return out


static func row_clues(g: PackedByteArray, n: int) -> Array:
	var out: Array = []
	for r in n:
		var line: Array = []
		for c in n:
			line.append(1 if g[r * n + c] == 1 else 0)
		out.append(line_clues(line))
	return out


static func col_clues(g: PackedByteArray, n: int) -> Array:
	var out: Array = []
	for c in n:
		var line: Array = []
		for r in n:
			line.append(1 if g[r * n + c] == 1 else 0)
		out.append(line_clues(line))
	return out


## true si las casillas rellenas cumplen todas las pistas (cualquier solución vale).
static func is_solved(g: PackedByteArray, n: int, rows: Array, cols: Array) -> bool:
	return row_clues(g, n) == rows and col_clues(g, n) == cols


# ------------------------------------------------------------- Resolvedor por líneas
## Se usa en las pruebas para garantizar que cada imagen tenga solución única.

static func _placements(n: int, clues: Array, known: Array) -> Array:
	var res: Array = []
	_rec(n, clues, known, 0, [], res)
	return res


static func _rec(n: int, clues: Array, known: Array, i: int, cur: Array, res: Array) -> void:
	if i == clues.size():
		var arr := cur.duplicate()
		while arr.size() < n:
			arr.append(0)
		for j in range(cur.size(), n):
			if known[j] >= 0 and known[j] != 0:
				return
		res.append(arr)
		return
	var rem := 0
	for k in range(i + 1, clues.size()):
		rem += int(clues[k]) + 1
	for s in range(cur.size(), n - rem - int(clues[i]) + 1):
		var seg: Array = []
		for k in s - cur.size():
			seg.append(0)
		for k in int(clues[i]):
			seg.append(1)
		if i < clues.size() - 1:
			seg.append(0)
		var ok := true
		for j in seg.size():
			var p := cur.size() + j
			if p < n and known[p] >= 0 and known[p] != seg[j]:
				ok = false
				break
		if ok:
			_rec(n, clues, known, i + 1, cur + seg, res)


## Devuelve cuántas casillas quedan sin deducir (0 = solución única por lógica).
static func line_solve_unknowns(n: int, rows: Array, cols: Array) -> int:
	var k: Array = []
	k.resize(n * n)
	k.fill(-1)
	var changed := true
	while changed:
		changed = false
		for i in n:
			for is_row in [true, false]:
				var known: Array = []
				for j in n:
					known.append(k[i * n + j] if is_row else k[j * n + i])
				var ps := _placements(n, rows[i] if is_row else cols[i], known)
				if ps.is_empty():
					return -1
				for j in n:
					if known[j] < 0:
						var v: int = ps[0][j]
						var same := true
						for p in ps:
							if p[j] != v:
								same = false
								break
						if same:
							k[i * n + j if is_row else j * n + i] = v
							changed = true
	return k.count(-1)
