class_name SudokuLogic
extends RefCounted
## Generador y validador de Sudoku (sin gráficos).
## Los tableros siempre tienen una sola solución.

## Pistas (números dados) por nivel: Fácil, Medio, Difícil, Experto.
const CLUES := [40, 32, 27, 24]
const MISTAKE_LIMIT := [0, 0, 5, 3]   # 0 = sin límite
const HINTS := [5, 3, 2, 1]


static func box_of(i: int) -> int:
	return (i / 27) * 3 + (i % 9) / 3


## Peers: las 20 casillas que comparten fila, columna o caja con i.
static var _peers: Array = []


static func peers(i: int) -> PackedInt32Array:
	if _peers.is_empty():
		for k in 81:
			var p := PackedInt32Array()
			for j in 81:
				if j != k and (j / 9 == k / 9 or j % 9 == k % 9 or box_of(j) == box_of(k)):
					p.append(j)
			_peers.append(p)
	return _peers[i]


## Cuenta soluciones hasta "limit" (backtracking con la casilla más restringida).
static func count_solutions(grid: PackedInt32Array, limit := 2) -> int:
	var g := grid.duplicate()
	var rows := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var cols := rows.duplicate()
	var boxes := rows.duplicate()
	for i in 81:
		var v := g[i]
		if v != 0:
			var bit := 1 << v
			if rows[i / 9] & bit or cols[i % 9] & bit or boxes[box_of(i)] & bit:
				return 0
			rows[i / 9] |= bit
			cols[i % 9] |= bit
			boxes[box_of(i)] |= bit
	return _search(g, rows, cols, boxes, limit, null)


static func _search(g: PackedInt32Array, rows: PackedInt32Array, cols: PackedInt32Array,
		boxes: PackedInt32Array, limit: int, rng) -> int:
	var best := -1
	var best_mask := 0
	var best_n := 10
	for i in 81:
		if g[i] == 0:
			var used := rows[i / 9] | cols[i % 9] | boxes[box_of(i)]
			var mask := ~used & 0x3FE
			var cnt := 0
			var m := mask
			while m:
				m &= m - 1
				cnt += 1
			if cnt == 0:
				return 0
			if cnt < best_n:
				best_n = cnt
				best = i
				best_mask = mask
				if cnt == 1:
					break
	if best < 0:
		return 1
	var vals: Array = []
	for v in range(1, 10):
		if best_mask & (1 << v):
			vals.append(v)
	if rng != null:
		for k in range(vals.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, k)
			var tmp = vals[k]
			vals[k] = vals[j]
			vals[j] = tmp
	var total := 0
	var r := best / 9
	var c := best % 9
	var b := box_of(best)
	for v in vals:
		var bit := 1 << int(v)
		g[best] = v
		rows[r] |= bit
		cols[c] |= bit
		boxes[b] |= bit
		total += _search(g, rows, cols, boxes, limit - total, rng)
		if total >= limit:
			return total
		g[best] = 0
		rows[r] &= ~bit
		cols[c] &= ~bit
		boxes[b] &= ~bit
	return total


## Tablero completo al azar.
static func random_solution(rng: RandomNumberGenerator) -> PackedInt32Array:
	var g := PackedInt32Array()
	g.resize(81)
	var z := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var rows := z.duplicate()
	var cols := z.duplicate()
	var boxes := z.duplicate()
	_fill(g, rows, cols, boxes, rng)
	return g


static func _fill(g: PackedInt32Array, rows: PackedInt32Array, cols: PackedInt32Array,
		boxes: PackedInt32Array, rng: RandomNumberGenerator) -> bool:
	var i := g.find(0)
	if i < 0:
		return true
	var vals := [1, 2, 3, 4, 5, 6, 7, 8, 9]
	for k in range(8, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp = vals[k]
		vals[k] = vals[j]
		vals[j] = tmp
	for v in vals:
		var bit := 1 << int(v)
		if rows[i / 9] & bit or cols[i % 9] & bit or boxes[box_of(i)] & bit:
			continue
		g[i] = v
		rows[i / 9] |= bit
		cols[i % 9] |= bit
		boxes[box_of(i)] |= bit
		if _fill(g, rows, cols, boxes, rng):
			return true
		g[i] = 0
		rows[i / 9] &= ~bit
		cols[i % 9] &= ~bit
		boxes[box_of(i)] &= ~bit
	return false


## Genera {puzzle, solution}. Quita números de a pares simétricos mientras
## la solución siga siendo única, hasta llegar a las pistas del nivel.
static func generate(level: int, rng: RandomNumberGenerator) -> Dictionary:
	var sol := random_solution(rng)
	var puz := sol.duplicate()
	var target: int = CLUES[clampi(level, 0, CLUES.size() - 1)]
	var order: Array = []
	for i in 41:
		order.append(i)
	for k in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp = order[k]
		order[k] = order[j]
		order[j] = tmp
	var clues := 81
	for i in order:
		if clues <= target:
			break
		var j := 80 - int(i)
		var a := puz[i]
		var b := puz[j]
		puz[i] = 0
		puz[j] = 0
		if count_solutions(puz, 2) != 1:
			puz[i] = a
			puz[j] = b
		else:
			clues -= 1 if i == j else 2
	# Segunda pasada: casillas sueltas, para llegar a las pistas de Difícil y Experto.
	if clues > target:
		var cells: Array = []
		for i in 81:
			if puz[i] != 0:
				cells.append(i)
		for k in range(cells.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp = cells[k]
			cells[k] = cells[j]
			cells[j] = tmp
		for i in cells:
			if clues <= target:
				break
			var a := puz[i]
			puz[i] = 0
			if count_solutions(puz, 2) != 1:
				puz[i] = a
			else:
				clues -= 1
	return {"puzzle": puz, "solution": sol}


## true si el tablero está completo y cumple las reglas.
static func is_solved(g: PackedInt32Array) -> bool:
	if g.find(0) >= 0:
		return false
	for i in 81:
		for p in peers(i):
			if g[p] == g[i]:
				return false
	return true
