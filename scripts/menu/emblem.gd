class_name Emblem
extends SubViewportContainer
## Miniatura 3D de un minijuego para el menú (mundo 3D propio, fondo transparente).

var game_id := "sopa"
var _root: Node3D
var _t := 0.0
var _card: Node3D


static func make(id: String, px := 190) -> Emblem:
	var e := Emblem.new()
	e.game_id = id
	e.custom_minimum_size = Vector2(px, px)
	e.stretch = true
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func _ready() -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(custom_minimum_size)
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	var accent: Color = App.game_info(game_id)["accent"]
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d96ad")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := OmniLight3D.new()
	fill.light_color = accent
	fill.light_energy = 0.8
	fill.omni_range = 12
	fill.position = Vector3(-3, 2, 3)
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = 32
	cam.position = Vector3(0, 5.6, 5.0)
	vp.add_child(cam)
	cam.look_at(Vector3(0, -0.2, 0))
	_root = Node3D.new()
	vp.add_child(_root)
	match game_id:
		"sopa": _sopa(accent)
		"sudoku": _sudoku(accent)
		"nono": _nono(accent)
		_: _memoria(accent)


func _process(delta: float) -> void:
	_t += delta
	if _root:
		_root.rotation.y = sin(_t * 0.6) * 0.45
	if _card:
		_card.rotation.z = PI * (0.5 + 0.5 * sin(_t * 1.3))


func _base(w: float, accent: Color) -> void:
	_root.add_child(Look.slab(w, w, accent))


func _tile(pos: Vector3, h: float, m: Material, text := "", tc := Look.INK) -> void:
	var t := Look.box(Vector3(0.9, h, 0.9), m)
	t.position = pos + Vector3(0, h * 0.5, 0)
	_root.add_child(t)
	if text != "":
		var l := Look.label3d(text, 0.58, tc, 700)
		l.position.y = h * 0.5 + 0.01
		t.add_child(l)


func _sopa(accent: Color) -> void:
	_base(3.4, accent)
	var letters := "LUZSOLMAR"
	for i in 9:
		_tile(Vector3(i % 3 - 1, 0, i / 3 - 1), 0.16, Look.mat(Look.TILE, 0.42), letters[i])
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = 2.84
	var mi := MeshInstance3D.new()
	mi.mesh = cap
	mi.material_override = Look.mat(Color(accent, 0.6), 0.3)
	mi.rotation_degrees = Vector3(90, 90, 0)
	mi.scale = Vector3(1, 1, 0.2)
	mi.position.y = 0.17
	_root.add_child(mi)


func _sudoku(accent: Color) -> void:
	_base(3.4, accent)
	var nums := [5, 0, 7, 0, 9, 1, 3, 0, 4]
	for i in 9:
		var v: int = nums[i]
		var given := v != 0
		_tile(Vector3(i % 3 - 1, 0, i / 3 - 1), 0.3 if given else 0.14,
			Look.mat(Look.TILE if given else accent, 0.4), str(v) if given else "8" if i == 3 else "")


func _nono(accent: Color) -> void:
	_base(5.6, accent)
	var img := [".#.#.", "#####", "#####", ".###.", "..#.."]
	for r in 5:
		for c in 5:
			var p := Vector3(c - 2, 0, r - 2)
			_tile(p, 0.1, Look.mat(Look.TILE_DIM, 0.5))
			if img[r][c] == "#":
				var b := Look.box(Vector3(0.88, 0.45, 0.88), Look.mat(accent, 0.3, 0.1))
				b.position = p + Vector3(0, 0.33, 0)
				_root.add_child(b)


func _memoria(accent: Color) -> void:
	_base(4.0, accent)
	for k in 2:
		var pivot := Node3D.new()
		pivot.position = Vector3(-0.85 + k * 1.7, 0.2, 0)
		_root.add_child(pivot)
		var body := Look.box(Vector3(1.3, 0.1, 1.75), Look.mat(Color("2b3242"), 0.32, 0.3))
		pivot.add_child(body)
		var top := Look.box(Vector3(1.0, 0.02, 1.45), Look.mat(accent.darkened(0.35), 0.35, 0.3))
		top.position.y = 0.06
		pivot.add_child(top)
		var face := Look.box(Vector3(1.22, 0.02, 1.67), Look.mat(Look.TILE, 0.45))
		face.position.y = -0.06
		pivot.add_child(face)
		var s := SphereMesh.new()
		s.radius = 0.34
		s.height = 0.68
		var fig := MeshInstance3D.new()
		fig.mesh = s
		fig.material_override = Look.mat(Color("f2b544"), 0.28, 0.15)
		fig.position.y = -0.07 - 0.34
		pivot.add_child(fig)
		if k == 0:
			pivot.rotation.z = PI
		else:
			_card = pivot
