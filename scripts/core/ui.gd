class_name UI
extends RefCounted
## Interfaz 2D compartida (botones, textos, paneles) con el mismo estilo en toda la app.

const PANEL := Color("1b1f29")
const BTN := Color("272d3a")
const BTN_HI := Color("323a4b")

static var _theme: Theme


static func sb(c: Color, radius := 18, pad := Vector2(18, 10), border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	if border.a > 0.0:
		s.set_border_width_all(2)
		s.border_color = border
	s.anti_aliasing = true
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = Look.font(600)
	t.default_font_size = 26
	t.set_stylebox("normal", "Button", sb(BTN))
	t.set_stylebox("hover", "Button", sb(BTN_HI))
	t.set_stylebox("pressed", "Button", sb(BTN.darkened(0.25)))
	t.set_stylebox("disabled", "Button", sb(Color(BTN, 0.45)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", Look.TEXT)
	t.set_color("font_disabled_color", "Button", Color(Look.SOFT, 0.6))
	t.set_color("font_color", "Label", Look.TEXT)
	t.set_stylebox("panel", "PanelContainer", sb(PANEL, 26, Vector2(24, 20)))
	t.set_stylebox("panel", "Panel", sb(PANEL, 26))
	var grab := sb(Color(1, 1, 1, 0.18), 6, Vector2.ZERO)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	_theme = t
	return t


## Botón. kind: "normal", "accent" (relleno de color) o "ghost" (solo borde).
static func btn(text: String, cb: Callable, kind := "normal", accent := Look.TEXT, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # permite desplazar listas arrastrando sobre el botón
	if kind == "accent":
		b.add_theme_stylebox_override("normal", sb(accent))
		b.add_theme_stylebox_override("hover", sb(accent.lightened(0.1)))
		b.add_theme_stylebox_override("pressed", sb(accent.darkened(0.15)))
		b.add_theme_stylebox_override("disabled", sb(Color(accent, 0.35)))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, Look.INK)
	elif kind == "ghost":
		b.add_theme_stylebox_override("normal", sb(Color(0, 0, 0, 0), 18, Vector2(18, 10), Color(accent, 0.55)))
		b.add_theme_stylebox_override("hover", sb(Color(accent, 0.12), 18, Vector2(18, 10), accent))
		b.add_theme_stylebox_override("pressed", sb(Color(accent, 0.22), 18, Vector2(18, 10), accent))
	if cb.is_valid():
		b.pressed.connect(func():
			App.sfx("tap")
			cb.call())
	return b


static func lbl(text: String, size := 26, color := Look.TEXT, weight := 600) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if weight != 600:
		l.add_theme_font_override("font", Look.font(weight))
	return l


## Hace que todo lo de dentro deje pasar el arrastre del dedo a la lista
## (si no, en el celular la lista no se desplaza al tocar una tarjeta).
static func pass_touch(node: Node) -> void:
	for c in node.get_children():
		if c is Control and not (c is ScrollContainer) and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		pass_touch(c)


## Capa de interfaz a pantalla completa con el tema aplicado.
static func layer(parent: Node) -> Control:
	var cl := CanvasLayer.new()
	parent.add_child(cl)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme()
	cl.add_child(root)
	return root


## Márgenes seguros (muesca y barra del sistema en celulares).
static func safe_margins(c: MarginContainer, extra := 20) -> void:
	var top := extra
	var bottom := extra
	# Solo en la app instalada: en el navegador la página ya respeta la muesca.
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if OS.get_name() in ["Android", "iOS"] and screen.y > 0 and safe.size.y > 0:
		var vp := c.get_viewport().get_visible_rect().size
		var k := vp.y / float(screen.y)
		top += clampi(int(safe.position.y * k), 0, 120)
		bottom += clampi(int((screen.y - safe.end.y) * k), 0, 120)
	c.add_theme_constant_override("margin_left", extra)
	c.add_theme_constant_override("margin_right", extra)
	c.add_theme_constant_override("margin_top", top)
	c.add_theme_constant_override("margin_bottom", bottom)
