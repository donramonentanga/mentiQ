extends BoardGame3D
## Memoria 3D: cartas con relieve que giran y muestran figuras 3D.
## Se tocan dos cartas por turno; si forman pareja quedan boca arriba.

const CW := 1.3
const CD := 1.72
const CT := 0.1
const SX := 1.52
const SZ := 1.95

var cfg := {}
var deck: Array = []
var figs: Array = []
var cards: Array[Node3D] = []
var figure_nodes: Array[Node3D] = []
var face_up: Array = []
var matched: Array = []
var first := -1
var busy := false
var pairs_found := 0
var lbl_pairs: Label


func _init() -> void:
	game_id = "memoria"


func _tilt() -> float:
	return 36.0


func _status_caption() -> String:
	return "Movimientos"


func _status() -> String:
	return str(good + bad)


func _setup() -> void:
	cfg = MemoryLogic.LEVELS[level]
	figs = MemoryLogic.figures(cfg["pairs"], rng)
	deck = MemoryLogic.deck(cfg["pairs"], rng)
	face_up.resize(deck.size())
	face_up.fill(false)
	matched.resize(deck.size())
	matched.fill(false)
	_build_board()
	lbl_pairs = UI.lbl("", 26, Look.SOFT)
	lbl_pairs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(lbl_pairs)
	bottom.add_child(button_row([UI.btn("Nueva partida", App.restart)]))
	_update_pairs()
	_intro()


func _bounds() -> AABB:
	var w: float = cfg["cols"] * SX + 0.3
	var d: float = cfg["rows"] * SZ + 0.3
	return AABB(Vector3(-w * 0.5, -0.3, -d * 0.5), Vector3(w, 0.9, d))


func _card_pos(i: int) -> Vector3:
	var c: int = i % int(cfg["cols"])
	var r: int = i / int(cfg["cols"])
	return Vector3((c - (cfg["cols"] - 1) * 0.5) * SX, 0, (r - (cfg["rows"] - 1) * 0.5) * SZ)


func _build_board() -> void:
	var w: float = cfg["cols"] * SX + 0.35
	var d: float = cfg["rows"] * SZ + 0.35
	add_child(Look.slab(w, d, accent))
	var m_back := Look.mat(Color("2b3242"), 0.32, 0.3)
	var m_back_top := Look.mat(accent.darkened(0.35), 0.35, 0.3)
	var m_face := Look.mat(Look.TILE, 0.45)
	var body := Look.box_mesh(Vector3(CW, CT, CD))
	var inlay := Look.box_mesh(Vector3(CW - 0.3, 0.02, CD - 0.3))
	var face := Look.box_mesh(Vector3(CW - 0.08, 0.02, CD - 0.08))
	for i in deck.size():
		var pivot := Node3D.new()
		pivot.position = _card_pos(i) + Vector3(0, CT * 0.5 + 0.02, 0)
		add_child(pivot)
		var b := MeshInstance3D.new()
		b.mesh = body
		b.material_override = m_back
		pivot.add_child(b)
		# Dorso: placa de acento con un rombo en relieve
		var top := MeshInstance3D.new()
		top.mesh = inlay
		top.material_override = m_back_top
		top.position.y = CT * 0.5 + 0.01
		pivot.add_child(top)
		var gem := Look.box(Vector3(0.36, 0.06, 0.36), Look.mat(Look.TILE, 0.3, 0.3))
		gem.rotation_degrees.y = 45
		gem.position.y = CT * 0.5 + 0.04
		pivot.add_child(gem)
		# Frente (debajo): placa clara con la figura, que queda arriba al girar
		var f := MeshInstance3D.new()
		f.mesh = face
		f.material_override = m_face
		f.position.y = -CT * 0.5 - 0.01
		pivot.add_child(f)
		var fig := _figure(figs[deck[i]])
		var holder := Node3D.new()
		holder.rotation.z = PI
		holder.position.y = -CT * 0.5 - 0.02
		holder.add_child(fig)
		pivot.add_child(holder)
		fig.scale = Vector3.ONE * 0.01
		fig.visible = false
		cards.append(pivot)
		figure_nodes.append(fig)


## Figura 3D de una pareja (apoyada sobre y = 0 de su nodo).
func _figure(f: Dictionary) -> Node3D:
	var mi := MeshInstance3D.new()
	var h := 0.6
	match f["shape"]:
		"cubo":
			var m := BoxMesh.new()
			m.size = Vector3(0.52, 0.52, 0.52)
			mi.mesh = m
			h = 0.52
		"esfera":
			var m := SphereMesh.new()
			m.radius = 0.33
			m.height = 0.66
			mi.mesh = m
			h = 0.66
		"cilindro":
			var m := CylinderMesh.new()
			m.top_radius = 0.28
			m.bottom_radius = 0.28
			m.height = 0.62
			mi.mesh = m
			h = 0.62
		"cono":
			var m := CylinderMesh.new()
			m.top_radius = 0.0
			m.bottom_radius = 0.36
			m.height = 0.7
			mi.mesh = m
			h = 0.7
		"anillo":
			var m := TorusMesh.new()
			m.inner_radius = 0.18
			m.outer_radius = 0.36
			mi.mesh = m
			mi.rotation_degrees.x = 90
			h = 0.72
		"prisma":
			var m := PrismMesh.new()
			m.size = Vector3(0.62, 0.6, 0.42)
			mi.mesh = m
			h = 0.6
		"cápsula":
			var m := CapsuleMesh.new()
			m.radius = 0.2
			m.height = 0.74
			mi.mesh = m
			h = 0.74
		_:
			var m := CylinderMesh.new()
			m.top_radius = 0.0
			m.bottom_radius = 0.42
			m.height = 0.62
			m.radial_segments = 4
			mi.mesh = m
			h = 0.62
	mi.material_override = Look.mat(f["color"], 0.28, 0.15)
	mi.position.y = h * 0.5
	var n := Node3D.new()
	n.add_child(mi)
	return n


func _update_pairs() -> void:
	lbl_pairs.text = "Parejas: %d de %d" % [pairs_found, cfg["pairs"]]


## Las cartas caen en cascada al empezar.
func _intro() -> void:
	for i in cards.size():
		var c := cards[i]
		var y := c.position.y
		c.position.y = y + 3.0
		var tw := create_tween()
		tw.tween_interval(i * 0.025)
		tw.tween_property(c, "position:y", y, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	super(delta)
	for i in figure_nodes.size():
		if face_up[i]:
			figure_nodes[i].rotate_y(delta * 0.9)


# ------------------------------------------------------------- Toques

func _on_press(pos: Vector2) -> void:
	if busy:
		return
	var p = pick(pos, CT)
	if p == null:
		return
	for i in cards.size():
		var q := _card_pos(i)
		if absf(p.x - q.x) <= CW * 0.5 + 0.05 and absf(p.z - q.z) <= CD * 0.5 + 0.05:
			_tap(i)
			return


func _tap(i: int) -> void:
	if face_up[i] or matched[i] or finished:
		return
	_flip(i, true)
	if first < 0:
		first = i
		return
	var a := first
	first = -1
	touch_move()
	if deck[a] == deck[i]:
		good += 1
		pairs_found += 1
		matched[a] = true
		matched[i] = true
		refresh_status()
		_update_pairs()
		get_tree().create_timer(0.35).timeout.connect(func():
			App.sfx("good")
			_settle(a)
			_settle(i))
		if pairs_found == cfg["pairs"]:
			finish(true, "¡Todas las parejas!", "%d movimientos." % (good + bad))
	else:
		bad += 1
		refresh_status()
		busy = true
		get_tree().create_timer(0.85).timeout.connect(func():
			App.sfx("bad")
			_flip(a, false)
			_flip(i, false)
			get_tree().create_timer(0.3).timeout.connect(func(): busy = false))


func _flip(i: int, up: bool) -> void:
	face_up[i] = up
	App.sfx("flip")
	var c := cards[i]
	var base_y := CT * 0.5 + 0.02
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(c, "rotation:z", PI if up else 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "position:y", base_y + 0.7, 0.16).set_ease(Tween.EASE_OUT)
	# La figura crece al voltear la carta (así no atraviesa el tablero).
	var fig := figure_nodes[i]
	fig.visible = true
	tw.tween_property(fig, "scale", Vector3.ONE * (1.0 if up else 0.01), 0.32)
	tw.chain().tween_property(c, "position:y", base_y, 0.16).set_ease(Tween.EASE_IN)


## Pareja encontrada: la carta se hunde un poco y su borde brilla.
func _settle(i: int) -> void:
	var c := cards[i]
	var ring := Look.box(Vector3(CW + 0.12, 0.03, CD + 0.12), Look.mat(accent, 0.3, 0.0, 0.6))
	ring.position = _card_pos(i) + Vector3(0, 0.0, 0)
	add_child(ring)
	create_tween().tween_property(c, "position:y", CT * 0.5 - 0.02, 0.2)
