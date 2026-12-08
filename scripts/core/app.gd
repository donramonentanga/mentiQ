extends Node
## Autoload "App": catálogo de juegos, navegación entre escenas con fundido,
## datos de la partida que se va a iniciar, reto del día y sonidos.

const Synth = preload("res://scripts/core/synth.gd")

## Catálogo de minijuegos. El orden de ORDER es el orden del menú.
const ORDER := ["sopa", "sudoku", "nono", "memoria"]
const GAMES := {
	"sopa": {
		"name": "Sopa de letras",
		"desc": "Encuentra las palabras escondidas en todas las direcciones.",
		"scene": "res://scenes/games/word_search.tscn",
		"levels": ["Fácil", "Medio", "Difícil", "Experto", "Números"],
		"free": [4],               # niveles que no necesitan desbloqueo
		"accent": Color("f2b544"),
	},
	"sudoku": {
		"name": "Sudoku 3D",
		"desc": "Completa el tablero: cada fila, columna y caja del 1 al 9.",
		"scene": "res://scenes/games/sudoku.tscn",
		"levels": ["Fácil", "Medio", "Difícil", "Experto"],
		"free": [],
		"accent": Color("2ec4b6"),
	},
	"nono": {
		"name": "Nonogramas 3D",
		"desc": "Deduce qué casillas se rellenan y revela la imagen oculta.",
		"scene": "res://scenes/games/nonogram.tscn",
		"levels": ["5 × 5", "8 × 8", "10 × 10", "15 × 15"],
		"free": [],
		"accent": Color("ff6f59"),
	},
	"memoria": {
		"name": "Memoria 3D",
		"desc": "Gira las cartas y encuentra las parejas de figuras.",
		"scene": "res://scenes/games/memory.tscn",
		"levels": ["12 cartas", "16 cartas", "20 cartas", "30 cartas"],
		"free": [],
		"accent": Color("4c8dff"),
	},
}

const MENU_SCENE := "res://scenes/main_menu.tscn"
const STATS_SCENE := "res://scenes/stats.tscn"

## Partida pedida: {"game", "level", "seed", "daily"}. La lee BoardGame3D.
var launch := {"game": "sopa", "level": 0, "seed": 0, "daily": false}
## Nivel elegido por última vez en el menú para cada juego.
var menu_level := {}

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_sounds()
	_build_fade()
	# Solo para pruebas: MENTIQ_SHOT=ruta.png guarda una captura y cierra.
	if OS.has_environment("MENTIQ_SHOT"):
		var frames := int(OS.get_environment("MENTIQ_FRAMES")) if OS.has_environment("MENTIQ_FRAMES") else 90
		_shot.call_deferred(OS.get_environment("MENTIQ_SHOT"), frames)


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


# ------------------------------------------------------------- Navegación

func game_info(id: String) -> Dictionary:
	return GAMES.get(id, GAMES["sopa"])


## Inicia un minijuego. seed = 0 genera un tablero al azar.
func start_game(id: String, level: int, seed := 0, daily := false) -> void:
	launch = {"game": id, "level": level, "seed": seed, "daily": daily}
	menu_level[id] = level
	go(game_info(id)["scene"])


## Vuelve a cargar el juego actual con un tablero nuevo (el reto diario repite su semilla).
func restart() -> void:
	if not launch["daily"]:
		launch["seed"] = 0
	go(game_info(launch["game"])["scene"])


func go_menu() -> void:
	go(MENU_SCENE)


## Cambia de escena con un fundido corto.
func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.18)
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.22)
	_busy = false


func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.07, 0.08, 0.1, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade)


## Botón "atrás" de Android: cada escena puede tener on_back(); si no, vuelve al menú.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var cur := get_tree().current_scene
		if cur and cur.has_method("on_back"):
			cur.on_back()
		elif cur and cur.scene_file_path == MENU_SCENE:
			get_tree().quit()
		else:
			go_menu()


# ------------------------------------------------------------- Reto del día

static func today_key() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


## El reto cambia cada día: rota entre los cuatro juegos y alterna Medio y Difícil.
func daily_today() -> Dictionary:
	var d := Time.get_date_dict_from_system()
	var day := int(Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day}) / 86400)
	var gid: String = ORDER[day % ORDER.size()]
	return {
		"game": gid,
		"level": 1 + (day / ORDER.size()) % 2,
		"seed": d.year * 10000 + d.month * 100 + d.day,
		"key": today_key(),
	}


# ------------------------------------------------------------- Sonido

func _build_sounds() -> void:
	_sounds = {
		"tap": Synth.tone(520, 700, 0.045, "tri", 0.25),
		"good": Synth.chime([660.0, 880.0], 0.06, 0.35),
		"bad": Synth.tone(220, 150, 0.16, "square", 0.18),
		"flip": Synth.tone(900, 500, 0.07, "noise", 0.12),
		"win": Synth.chime([523.25, 659.25, 783.99, 1046.5], 0.1, 0.4),
	}
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func sfx(name: String) -> void:
	if not Stats.sound_on or not _sounds.has(name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _sounds[name]
			p.play()
			return
