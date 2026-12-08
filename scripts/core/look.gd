class_name Look
extends RefCounted
## Identidad visual 3D compartida por los cuatro minijuegos:
## paleta, materiales, luz, cámara, fichas y textos 3D.

const BG := Color("11141a")
const FLOOR := Color("0b0d12")
const BASE := Color("262c38")
const TILE := Color("e6e1d7")
const TILE_DIM := Color("a7aebd")
const INK := Color("1a1e26")
const TEXT := Color("eef0f4")
const SOFT := Color("9aa3b6")
const ERROR := Color("ff4d5e")
const SUCCESS := Color("50e3a4")

static var _mats := {}
static var _meshes := {}
static var _fonts := {}


## Fuente Outfit (licencia OFL). weight: 400, 600 o 700.
static func font(weight := 600) -> Font:
	if not _fonts.has(weight):
		_fonts[weight] = load("res://assets/fonts/outfit-latin-%d-normal.woff2" % weight)
	return _fonts[weight]


## Material PBR compartido (se reutiliza para ahorrar memoria).
static func mat(c: Color, rough := 0.45, metal := 0.0, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.55
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_BACK
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "box%s" % size
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = size
		_meshes[key] = b
	return _meshes[key]


static func box(size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh(size)
	mi.material_override = m
	return mi


## Texto 3D acostado sobre el tablero (se lee desde arriba).
static func label3d(text: String, height := 0.5, color := INK, weight := 600) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font(weight)
	l.font_size = 96
	l.pixel_size = height / 96.0
	l.modulate = color
	l.outline_size = 0
	l.rotation_degrees.x = -90.0
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


## Crea fondo, piso, luces y cámara. Devuelve la cámara.
static func setup_world(root: Node3D, accent: Color) -> Camera3D:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d96ad")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, -32, 0)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	root.add_child(sun)

	var fill := OmniLight3D.new()
	fill.light_color = accent.lerp(Color.WHITE, 0.35)
	fill.light_energy = 0.45
	fill.omni_range = 40.0
	fill.position = Vector3(-9, 6, 8)
	root.add_child(fill)

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	floor_mi.mesh = pm
	floor_mi.material_override = mat(FLOOR, 0.92)
	floor_mi.position.y = -0.4
	root.add_child(floor_mi)

	var cam := Camera3D.new()
	cam.fov = 36.0
	cam.near = 0.1
	cam.far = 300.0
	root.add_child(cam)
	cam.current = true
	return cam


## Base del tablero: losa oscura con borde de acento.
static func slab(w: float, d: float, accent: Color) -> Node3D:
	var n := Node3D.new()
	var body := box(Vector3(w, 0.3, d), mat(BASE, 0.38, 0.25))
	body.position.y = -0.15
	n.add_child(body)
	var rim := box(Vector3(w + 0.12, 0.06, d + 0.12), mat(accent, 0.3, 0.4))
	rim.position.y = -0.31
	n.add_child(rim)
	return n


## Encuadra la cámara para que la caja (centro, mitades) quepa en rect (fracciones de pantalla).
static func fit_camera(cam: Camera3D, center: Vector3, half: Vector3, rect: Rect2, tilt_deg := 24.0) -> void:
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x < 2.0 or vp.y < 2.0:
		return
	var target := Rect2(rect.position * vp, rect.size * vp)
	var t := deg_to_rad(tilt_deg)
	var dir := Vector3(0.0, cos(t), sin(t))
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(center + Vector3(half.x * sx, half.y * sy, half.z * sz))
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	var lo := 1.0
	var hi := 400.0
	var bb := Rect2()
	for i in 28:
		var d := (lo + hi) * 0.5
		cam.position = center + dir * d
		cam.look_at(center, Vector3.UP)
		bb = _bbox(cam, corners)
		if bb.size.x <= target.size.x and bb.size.y <= target.size.y:
			hi = d
		else:
			lo = d
	cam.position = center + dir * hi
	cam.look_at(center, Vector3.UP)
	bb = _bbox(cam, corners)
	var wpp := 2.0 * hi * tan(deg_to_rad(cam.fov) * 0.5) / vp.y
	cam.v_offset = (target.get_center().y - bb.get_center().y) * wpp
	cam.h_offset = (bb.get_center().x - target.get_center().x) * wpp


static func _bbox(cam: Camera3D, pts: Array[Vector3]) -> Rect2:
	var r := Rect2(cam.unproject_position(pts[0]), Vector2.ZERO)
	for p in pts:
		r = r.expand(cam.unproject_position(p))
	return r
