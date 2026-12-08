class_name WordSearchLogic
extends RefCounted
## Lógica de la Sopa de letras (sin gráficos), igual a la versión web:
## mismos niveles, temas, direcciones, cantidad de palabras y pistas.

const D8: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1),
	Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(1, -1)]

## Vector2i(fila, columna). dirs = cuántas direcciones de D8 se usan.
const LEVELS := [
	{"size": 8, "count": 6, "dirs": 2, "hints": 3, "desc": "horizontal y vertical"},
	{"size": 10, "count": 8, "dirs": 4, "hints": 3, "desc": "se suman diagonales"},
	{"size": 12, "count": 10, "dirs": 8, "hints": 2, "desc": "también al revés"},
	{"size": 15, "count": 14, "dirs": 8, "hints": 1, "desc": "todas las direcciones"},
	{"size": 10, "count": 8, "dirs": 4, "hints": 2, "num": true, "desc": "cifras de 3 a 5 dígitos"},
]

const THEMES := {
	"Animales": "GATO PERRO LEON TIGRE OSO LOBO ZORRO PATO VACA CABALLO CONEJO RATON JIRAFA CEBRA MONO DELFIN BALLENA TORTUGA SERPIENTE AGUILA BUHO PINGUINO COCODRILO MARIPOSA ARDILLA CANGURO HIPOPOTAMO ELEFANTE TUCAN PEREZOSO",
	"Frutas": "PERA UVA KIWI MANGO PIÑA FRESA MELON SANDIA BANANO CEREZA LIMON NARANJA MANZANA PAPAYA GUAYABA COCO MORA DURAZNO CIRUELA MANDARINA GRANADILLA MARACUYA AGUACATE FRAMBUESA",
	"Escuela": "LAPIZ LIBRO REGLA TIZA AULA MESA SILLA PIZARRA BORRADOR CUADERNO MOCHILA MAESTRO RECREO TAREA EXAMEN LECTURA ESCRITURA DICCIONARIO COMPAS TIJERAS GOMA ALUMNO BIBLIOTECA",
	"Países": "PERU CUBA CHILE CHINA INDIA RUSIA ITALIA FRANCIA ESPAÑA MEXICO BRASIL CANADA JAPON EGIPTO PANAMA COLOMBIA ARGENTINA ALEMANIA PORTUGAL VENEZUELA HONDURAS NICARAGUA GUATEMALA URUGUAY PARAGUAY ECUADOR BOLIVIA",
	"Naturaleza": "RIO MAR SOL LUNA NUBE LAGO MONTE ARBOL FLOR HOJA PLAYA VOLCAN BOSQUE LLUVIA ESTRELLA MONTAÑA CASCADA DESIERTO ARCOIRIS PRADERA SELVA OCEANO",
	"Programación": "CODIGO BUCLE CLASE OBJETO VARIABLE FUNCION ARREGLO LISTA DATO BYTE SERVIDOR ALGORITMO COMPILADOR TECLADO PANTALLA PYTHON JAVA HTML RED PIXEL MEMORIA",
}

const FILL := "AAAAABCCDDEEEEEFGHIIIJLLLMMNNNÑOOOOPPQRRRSSSSTTTUUVYZ"


static func theme_names() -> Array:
	return THEMES.keys()


## Arma una sopa. theme = "Aleatorio" o un nombre de THEMES.
## Devuelve {size, grid: PackedStringArray (fila*size+col), words: [{w, a, b}], theme}
static func build(level: int, theme: String, rng: RandomNumberGenerator) -> Dictionary:
	var cfg: Dictionary = LEVELS[level]
	var n: int = cfg["size"]
	var dirs := D8.slice(0, cfg["dirs"])
	for attempt in 60:
		var name := theme
		var pool: Array = []
		if cfg.get("num", false):
			name = "Números"
			var seen := {}
			while seen.size() < cfg["count"] * 3:
				var length := 3 + rng.randi_range(0, 2)
				var s := str(rng.randi_range(1, 9))
				while s.length() < length:
					s += str(rng.randi_range(0, 9))
				seen[s] = true
			pool = seen.keys()
		else:
			if name == "Aleatorio" or not THEMES.has(name):
				name = THEMES.keys()[rng.randi_range(0, THEMES.size() - 1)]
			for w in THEMES[name].split(" "):
				if w.length() >= 3 and w.length() <= n:
					pool.append(w)
		_shuffle(pool, rng)
		var grid := PackedStringArray()
		grid.resize(n * n)
		var words: Array = []
		for w in pool:
			if words.size() >= cfg["count"]:
				break
			var placed := _place(grid, n, w, dirs, rng)
			if not placed.is_empty():
				words.append(placed)
		if words.size() < cfg["count"]:
			continue
		for i in grid.size():
			if grid[i] == "":
				grid[i] = str(rng.randi_range(0, 9)) if cfg.get("num", false) else FILL[rng.randi_range(0, FILL.length() - 1)]
		if cfg.get("num", false):
			words.sort_custom(func(x, y): return x["w"].length() < y["w"].length() or (x["w"].length() == y["w"].length() and x["w"] < y["w"]))
		else:
			words.sort_custom(func(x, y): return x["w"] < y["w"])
		return {"size": n, "grid": grid, "words": words, "theme": name}
	return {}


static func _place(grid: PackedStringArray, n: int, w: String, dirs: Array, rng: RandomNumberGenerator) -> Dictionary:
	var length := w.length()
	for t in 300:
		var d: Vector2i = dirs[rng.randi_range(0, dirs.size() - 1)]
		var a := Vector2i(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
		var b := a + d * (length - 1)
		if b.x < 0 or b.x >= n or b.y < 0 or b.y >= n:
			continue
		var ok := true
		for i in length:
			var p := a + d * i
			var v := grid[p.x * n + p.y]
			if v != "" and v != w[i]:
				ok = false
				break
		if not ok:
			continue
		for i in length:
			var p := a + d * i
			grid[p.x * n + p.y] = w[i]
		return {"w": w, "a": a, "b": b}
	return {}


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## Ajusta el punto p a la línea recta válida más cercana que sale de a.
static func snap(a: Vector2i, p: Vector2i, n: int) -> Vector2i:
	var dr := p.x - a.x
	var dc := p.y - a.y
	if dr == 0 or dc == 0 or absi(dr) == absi(dc):
		return p
	var k := int(round((absi(dr) + absi(dc)) / 2.0))
	var sr := signi(dr)
	var sc := signi(dc)
	while k > 0 and (a.x + sr * k < 0 or a.x + sr * k >= n or a.y + sc * k < 0 or a.y + sc * k >= n):
		k -= 1
	var opts := [Vector2i(a.x, p.y), Vector2i(p.x, a.y), Vector2i(a.x + sr * k, a.y + sc * k)]
	var best: Vector2i = opts[0]
	for o in opts:
		if (o - p).length_squared() < (best - p).length_squared():
			best = o
	return best


## Celdas de la línea de a hasta b (incluidas).
static func cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var length := maxi(absi(b.x - a.x), absi(b.y - a.y)) + 1
	var out: Array[Vector2i] = []
	for i in length:
		out.append(a + d * i)
	return out


static func read(grid: PackedStringArray, n: int, a: Vector2i, b: Vector2i) -> String:
	var s := ""
	for p in cells(a, b):
		s += grid[p.x * n + p.y]
	return s


## Índice de la palabra (sin encontrar) que coincide con la selección, o -1.
static func match_word(words: Array, found: Array, s: String) -> int:
	var rev := ""
	for i in range(s.length() - 1, -1, -1):
		rev += s[i]
	for i in words.size():
		if not found[i] and (words[i]["w"] == s or words[i]["w"] == rev):
			return i
	return -1
