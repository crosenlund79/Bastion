class_name UiTheme
extends RefCounted
## The military-industrial interface style: dark olive panels with brass
## edges and amber text. Built in code so it needs no imported resources.

const BG := Color(0.07, 0.08, 0.065, 0.9)
const BG_LIGHT := Color(0.13, 0.14, 0.11, 0.95)
const EDGE := Color(0.55, 0.47, 0.29)
const TEXT := Color(0.93, 0.87, 0.7)
const DIM := Color(0.62, 0.6, 0.5)
const AMBER := Color(1.0, 0.72, 0.28)
const GOOD := Color(0.45, 0.9, 0.45)
const BAD := Color(1.0, 0.35, 0.28)
const CYAN := Color(0.4, 0.85, 1.0)
const ORE := Color(0.85, 0.6, 0.35)
const RARE := Color(0.45, 0.9, 1.0)

static var _theme: Theme
static var _kb_theme: Theme


static func panel(bg: Color = BG, edge: Color = EDGE, border: int = 1, radius: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 14
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_stylebox("panel", "Panel", panel())
	var bn := panel(Color(0.16, 0.17, 0.13, 0.95), Color(0.4, 0.36, 0.24))
	var bh := panel(Color(0.24, 0.24, 0.17, 0.98), AMBER)
	var bp := panel(Color(0.32, 0.28, 0.16, 1.0), AMBER)
	var bd := panel(Color(0.1, 0.1, 0.09, 0.9), Color(0.25, 0.24, 0.2))
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", AMBER)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.43, 0.38))
	t.set_stylebox("panel", "TooltipPanel", panel(Color(0.05, 0.06, 0.05, 0.96), AMBER))
	t.set_color("font_color", "TooltipLabel", TEXT)
	var bar_bg := panel(Color(0.05, 0.05, 0.04, 0.9), Color(0.3, 0.28, 0.2))
	bar_bg.content_margin_top = 0
	bar_bg.content_margin_bottom = 0
	var bar_fg := panel(AMBER, AMBER, 0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fg)
	t.set_font_size("font_size", "ProgressBar", 11)
	t.set_color("font_color", "RichTextLabel", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	_theme = t
	return t


## The same style with a visible focus frame, for keyboard-only test mode (the
## standard style hides button focus: buttons are clicked, not tabbed to).
static func get_keyboard_theme() -> Theme:
	if _kb_theme != null:
		return _kb_theme
	var t: Theme = get_theme().duplicate()
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = CYAN
	f.set_border_width_all(2)
	f.set_corner_radius_all(2)
	f.set_expand_margin_all(1)
	t.set_stylebox("focus", "Button", f)
	_kb_theme = t
	return t


## The theme for the current input profile.
static func current() -> Theme:
	return get_keyboard_theme() if KeyboardMode.enabled else get_theme()


static func label(text: String, size: int = 14, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func fmt_cost(cost: Dictionary) -> String:
	var s := "%d ore" % int(cost.ore)
	if cost.get("rare", 0) > 0:
		s += " + %d rare earths" % int(cost.rare)
	return s
