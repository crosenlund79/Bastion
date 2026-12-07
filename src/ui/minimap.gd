class_name Minimap
extends Control
## Strategic minimap: terrain relief, fog of war, known deposits, structures
## and units as the player's intelligence shows them, and the camera's view.
## Left click / drag moves the camera; right click orders selected units.

var match_: Match
var _base: Image
var _tex: ImageTexture
var _fog_ver := -1
var _t := 0.0
var _drag := false


func setup(m: Match) -> void:
	match_ = m
	var map := m.world.map
	_base = Image.create(map.w, map.h, false, Image.FORMAT_RGB8)
	for y in map.h:
		for x in map.w:
			var h := map.height[map.idx(x, y)]
			var k := map.kind[map.idx(x, y)]
			var c: Color = TerrainView.KIND_COLOURS[k]
			c = c.darkened(0.35 - clampf(h, -1.0, 4.0) * 0.09)
			_base.set_pixel(x, y, c)
	_tex = ImageTexture.create_from_image(_base)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(dt: float) -> void:
	_t -= dt
	var fog: FogOfWar = match_.world.armies[match_.player].fog
	if _t <= 0.0 and fog.version != _fog_ver:
		_t = 0.4
		_fog_ver = fog.version
		var img := _base.duplicate() as Image
		if not match_.reveal_all:
			var map := match_.world.map
			for y in map.h:
				for x in map.w:
					var ci := (y / FogOfWar.CELL) * fog.cw + x / FogOfWar.CELL
					if fog.visible[ci] == 0:
						var c := img.get_pixel(x, y)
						img.set_pixel(x, y, c.darkened(0.45 if fog.explored[ci] != 0 else 0.85))
		_tex.update(img)
	queue_redraw()


func _to_mini(p: Vector2) -> Vector2:
	var map := match_.world.map
	return p / Vector2(map.w, map.h) * size


func _to_world(p: Vector2) -> Vector2:
	var map := match_.world.map
	return (p / size * Vector2(map.w, map.h)).clamp(Vector2.ZERO, Vector2(map.w - 1, map.h - 1))


func _draw() -> void:
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
	var w := match_.world
	var pl := match_.player
	var army: Army = w.armies[pl]
	for d in w.map.deposits:
		if d.is_known(pl) or match_.reveal_all:
			var c := UiTheme.RARE if d.type == "rare" else UiTheme.ORE
			draw_circle(_to_mini(d.center), maxf(2.0, d.radius * size.x / w.map.w), Color(c, 0.75))
	for l in army.power_links:
		draw_line(_to_mini(l[0]), _to_mini(l[1]), Color(1.0, 0.85, 0.35, 0.6), 1.0)
	for b in w.buildings:
		if not b.alive:
			continue
		var known: bool = b.army == pl or match_.reveal_all or army.known_buildings.has(b.id)
		if not known:
			continue
		var c: Color = ViewStyle.team(b.army)
		if b.army != pl and not w.visible_to(pl, b) and not match_.reveal_all:
			c = c.darkened(0.4)
		var r := Rect2(_to_mini(Vector2(b.tile)), _to_mini(Vector2(b.size))).grow(0.5)
		draw_rect(r, c)
	for id in army.known_buildings:
		if w.get_entity(id) == null:
			var k: Dictionary = army.known_buildings[id]
			draw_rect(Rect2(_to_mini(Vector2(k.tile)), _to_mini(Vector2(k.size))), ViewStyle.team(k.army).darkened(0.5))
	var sel: Dictionary = match_.view.selected
	for u in w.units:
		if not u.alive:
			continue
		if u.army != pl and not match_.reveal_all and not w.visible_to(pl, u):
			continue
		var c: Color = ViewStyle.team(u.army).lightened(0.25)
		if sel.has(u.id):
			c = Color.WHITE
		var p := _to_mini(u.pos)
		var s := 2.5 if u.is_air() else 2.0
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), c)
	for m in match_.hud.markers:
		draw_arc(_to_mini(m.p), 4.0 + m.t * 6.0, 0, TAU, 12, Color(m.c, 1.0 - m.t), 1.0)
	for a in match_.hud.alerts:
		var k: float = 1.0 - a.t / 4.0
		draw_arc(_to_mini(a.p), 3.0 + fmod(a.t, 1.0) * 10.0, 0, TAU, 12, Color(1, 0.3, 0.2, k), 1.5)
	_draw_frustum()
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.EDGE, false, 1.0)


func _draw_frustum() -> void:
	var cam := match_.cam
	var vp := get_viewport().get_visible_rect().size
	var pts: Array = []
	for s in [Vector2(0, 0), Vector2(vp.x, 0), Vector2(vp.x, vp.y), Vector2(0, vp.y)]:
		var from := cam.camera.project_ray_origin(s)
		var dir := cam.camera.project_ray_normal(s)
		if dir.y > -0.02:
			dir.y = -0.02
		var t := (from.y - 2.0) / -dir.y
		var g := from + dir * minf(t, 900.0)
		pts.append(_to_mini(Vector2(g.x, g.z)).clamp(Vector2.ZERO, size))
	for i in 4:
		draw_line(pts[i], pts[(i + 1) % 4], Color(1, 1, 1, 0.8), 1.0)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				match_.cam.focus(_to_world(mb.position))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var ids := match_.controller.selected_ids_of(match_.controller.selected_units())
			if not ids.is_empty():
				var p := _to_world(mb.position)
				var t := "amove" if match_.controller.mode == "amove" else "move"
				match_.issue({"type": t, "units": ids, "pos": p, "queue": mb.shift_pressed})
				match_.hud.add_marker(p, Color(0.4, 1.0, 0.4))
				match_.controller.cancel_mode()
			accept_event()
	elif ev is InputEventMouseMotion and _drag:
		match_.cam.focus(_to_world((ev as InputEventMouseMotion).position))
		accept_event()
