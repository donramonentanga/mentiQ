extends Node
## Autoload "Stats": guardado local del progreso (sin internet).
## Archivo: user://mentiq_save.json
##
## Por juego: partidas, victorias, puntos, mejores tiempos y puntajes por nivel,
## promedio de aciertos, tiempo total y niveles desbloqueados.
## General: historial de partidas, racha de retos diarios y opciones.

## Las pruebas automáticas usan otro archivo para no tocar el progreso real.
var SAVE_PATH := "user://mentiq_test.json" if OS.has_environment("MENTIQ_TEST") else "user://mentiq_save.json"
const HISTORY_MAX := 100

## Puntos base por nivel (índice) y tiempo de referencia en segundos.
const BASE_POINTS := [100, 200, 350, 500, 250]
const PAR_TIME := {
	"sopa": [90, 150, 240, 420, 150],
	"sudoku": [300, 540, 900, 1500],
	"nono": [60, 240, 420, 1200],
	"memoria": [45, 75, 120, 210],
}

var sound_on := true
var games := {}
var history: Array = []
var daily := {"done": [], "streak": 0, "best_streak": 0, "last": ""}
## Avance de imágenes de nonogramas por nivel: {"0": 3, ...}
var nono_next := {}


func _ready() -> void:
	load_data()


func _empty_game() -> Dictionary:
	return {"played": 0, "won": 0, "score": 0, "time": 0, "acc_sum": 0.0, "acc_n": 0,
		"best_time": {}, "best_score": {}, "unlocked": 0}


func game(id: String) -> Dictionary:
	if not games.has(id):
		games[id] = _empty_game()
	return games[id]


# ------------------------------------------------------------- Consultas

func is_unlocked(id: String, level: int) -> bool:
	if level in App.game_info(id)["free"]:
		return true
	return level <= int(game(id)["unlocked"])


func best_time(id: String, level: int) -> int:
	return int(game(id)["best_time"].get(str(level), -1))


func best_score(id: String, level: int) -> int:
	return int(game(id)["best_score"].get(str(level), 0))


## Porcentaje de aciertos promedio (0-100) o -1 si no hay datos.
func accuracy(id: String) -> int:
	var g := game(id)
	if int(g["acc_n"]) == 0:
		return -1
	return int(round(float(g["acc_sum"]) / float(g["acc_n"]) * 100.0))


func total_score() -> int:
	var t := 0
	for id in App.ORDER:
		t += int(game(id)["score"])
	return t


func daily_done_today() -> bool:
	return App.today_key() in daily["done"]


static func fmt_time(secs: int) -> String:
	if secs < 0:
		return "—"
	return "%d:%02d" % [secs / 60, secs % 60]


# ------------------------------------------------------------- Registro

## Calcula los puntos de una partida ganada.
static func compute_score(id: String, level: int, secs: int, acc: float, hints: int, is_daily: bool) -> int:
	var base: int = BASE_POINTS[clampi(level, 0, BASE_POINTS.size() - 1)]
	var pars: Array = PAR_TIME.get(id, [120])
	var par: int = pars[clampi(level, 0, pars.size() - 1)]
	var time_bonus := maxf(0.0, float(par - secs)) / float(par) * base
	var mult := (0.5 + 0.5 * clampf(acc, 0.0, 1.0)) * maxf(0.4, 1.0 - 0.1 * hints)
	var pts := int(round((base + time_bonus) * mult))
	if is_daily:
		pts = int(pts * 1.5)
	return maxi(pts, 10)


## Guarda una partida terminada o abandonada.
## r: {game, level, won, time, acc (0-1), hints, daily}
## Devuelve: {score, best_time, record_time, record_score, unlocked (nivel nuevo o -1), streak}
func record(r: Dictionary) -> Dictionary:
	var id: String = r["game"]
	var lvl: int = r["level"]
	var won: bool = r["won"]
	var secs: int = r["time"]
	var acc: float = r.get("acc", 1.0)
	var g := game(id)
	var out := {"score": 0, "best_time": best_time(id, lvl), "record_time": false,
		"record_score": false, "unlocked": -1, "streak": daily["streak"]}
	g["played"] += 1
	g["time"] += secs
	g["acc_sum"] += acc
	g["acc_n"] += 1
	if won:
		g["won"] += 1
		var pts := compute_score(id, lvl, secs, acc, r.get("hints", 0), r.get("daily", false))
		out["score"] = pts
		g["score"] += pts
		var key := str(lvl)
		var prev := best_time(id, lvl)
		if prev < 0 or secs < prev:
			g["best_time"][key] = secs
			out["record_time"] = prev >= 0
		out["best_time"] = best_time(id, lvl)
		if pts > best_score(id, lvl):
			g["best_score"][key] = pts
			out["record_score"] = true
		# Desbloquear el siguiente nivel (los niveles "libres" no cuentan)
		var count: int = App.game_info(id)["levels"].size()
		if not (lvl in App.game_info(id)["free"]) and lvl == int(g["unlocked"]) and lvl + 1 < count \
				and not ((lvl + 1) in App.game_info(id)["free"]):
			g["unlocked"] = lvl + 1
			out["unlocked"] = lvl + 1
		if r.get("daily", false) and not daily_done_today():
			_mark_daily()
			out["streak"] = daily["streak"]
	history.push_front({"g": id, "l": lvl, "won": won, "t": secs, "s": out["score"],
		"a": int(round(acc * 100.0)), "d": Time.get_datetime_string_from_system(false, true).left(16),
		"daily": r.get("daily", false)})
	if history.size() > HISTORY_MAX:
		history.resize(HISTORY_MAX)
	save()
	return out


func _mark_daily() -> void:
	var today := App.today_key()
	var yesterday := Time.get_date_string_from_unix_time(Time.get_unix_time_from_system() - 86400)
	if daily["last"] == yesterday:
		daily["streak"] += 1
	else:
		daily["streak"] = 1
	daily["best_streak"] = maxi(daily["best_streak"], daily["streak"])
	daily["last"] = today
	daily["done"].push_front(today)
	if daily["done"].size() > 60:
		daily["done"].resize(60)


## Racha vigente: se pierde si ayer no se hizo el reto (y hoy tampoco).
func current_streak() -> int:
	var yesterday := Time.get_date_string_from_unix_time(Time.get_unix_time_from_system() - 86400)
	if daily["last"] == App.today_key() or daily["last"] == yesterday:
		return daily["streak"]
	return 0


func nono_index(level: int) -> int:
	return int(nono_next.get(str(level), 0))


func nono_advance(level: int, count: int) -> void:
	nono_next[str(level)] = (nono_index(level) + 1) % maxi(count, 1)
	save()


func reset_all() -> void:
	games = {}
	history = []
	daily = {"done": [], "streak": 0, "best_streak": 0, "last": ""}
	nono_next = {}
	save()


# ------------------------------------------------------------- Archivo

func save() -> void:
	var data := {"version": 1, "sound": sound_on, "games": games, "history": history,
		"daily": daily, "nono_next": nono_next}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	sound_on = data.get("sound", true)
	games = data.get("games", {})
	for id in games.keys():
		var base := _empty_game()
		base.merge(games[id], true)
		games[id] = base
	history = data.get("history", [])
	daily.merge(data.get("daily", {}), true)
	nono_next = data.get("nono_next", {})
