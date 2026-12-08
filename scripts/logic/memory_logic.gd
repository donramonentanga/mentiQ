class_name MemoryLogic
extends RefCounted
## Lógica de Memoria (sin gráficos): mazos por nivel y figuras de cada pareja.

const LEVELS := [
	{"pairs": 6, "cols": 3, "rows": 4},
	{"pairs": 8, "cols": 4, "rows": 4},
	{"pairs": 10, "cols": 4, "rows": 5},
	{"pairs": 15, "cols": 5, "rows": 6},
]

const SHAPES := ["cubo", "esfera", "cilindro", "cono", "anillo", "prisma", "cápsula", "pirámide"]
const COLORS := ["f2b544", "2ec4b6", "ff6f59", "4c8dff", "ece8e0", "9be15d"]


## Figuras distintas para cada pareja: primero cambia la forma y luego el color,
## para que en los niveles fáciles no haya figuras parecidas.
static func figures(pairs: int, rng: RandomNumberGenerator) -> Array:
	var all: Array = []
	for round_i in COLORS.size():
		for s in SHAPES.size():
			all.append({"shape": SHAPES[s], "color": Color(COLORS[(s + round_i * 3 + round_i / 2) % COLORS.size()])})
	var out: Array = []
	var used := {}
	for f in all:
		var key := "%s%s" % [f["shape"], f["color"].to_html()]
		if used.has(key):
			continue
		used[key] = true
		out.append(f)
		if out.size() >= pairs:
			break
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Mazo barajado: cada número de pareja aparece dos veces.
static func deck(pairs: int, rng: RandomNumberGenerator) -> Array:
	var d: Array = []
	for p in pairs:
		d.append(p)
		d.append(p)
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = d[i]
		d[i] = d[j]
		d[j] = tmp
	return d
