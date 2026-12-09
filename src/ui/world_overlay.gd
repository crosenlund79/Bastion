class_name WorldOverlay
extends Control
## 2D layer drawn over the 3D battlefield: drag box, health bars, strategic
## icons when zoomed out, order waypoints of selected units, placement
## previews, map markers and the personnel overlay labels.

var match_: Match
var show_personnel := false
var _font: Font


func setup(m: Match) -> void:
	match_ = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font


func _process(_dt: float) -> void:
	queue_redraw()


func _sp(p: Vector3) -> Vector2:
	return match_.cam.camera.unproject_position(p)


func _behind(p: Vector3) -> bool:
	return match_.cam.camera.is_position_behind(p)


func _draw() -> void:
	var view := match_.view
	var w := match_.world
	var ctl := match_.controller
	var zt := match_.cam.zoom_t()
	var pl := match_.player
	var vp := get_viewport_rect()
	# Strategic icons and health bars.
	for id in view.views:
		var v: EntityView = view.views[id]
		if not v.visible:
			continue
		var e := w.get_entity(id)
		if e == null:
			continue
		var top := v.position + Vector3(0, v.model_h + 0.3, 0)
		if _behind(top):
			continue
		var sp := _sp(top)
		if not vp.grow(40).has_point(sp):
			continue
		var col: Color = ViewStyle.team(e.army)
		if zt > 0.42 and e is SimUnit:
			_icon(_sp(v.position), e, col, zt)
		var sel := view.selected.has(id)
		var dmg := e.hp < e.max_hp - 0.5
		if sel or (dmg and zt < 0.6) or view.hovered == id:
			var wbar := 26.0 if e is SimUnit else 18.0 + float(e.size.x) * 6.0
			if e is SimBuilding and not e.built:
				_bar(sp, wbar, e.progress, Color(0.4, 0.75, 1.0))
				sp.y -= 5
			_bar(sp, wbar, e.hp_frac(), _hp_col(e.hp_frac()))
		if show_personnel and e is SimBuilding and e.army == pl and e.built and e.staff_required() > 0 and zt < 0.75:
			_crew_label(sp + Vector2(0, -10), e)
	# Waypoints of selected own units.
	for u in ctl.selected_units():
		_waypoints(u)
	if ctl.form_drag:
		_draw_formation(ctl)
	if ctl.mode == "pave" and not ctl.pave_info.is_empty():
		var pp := ctl.pointer() + Vector2(18, 28)
		var font := get_theme_default_font()
		var txt: String = ctl.pave_info.text
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_rect(Rect2(pp - Vector2(6, 16), sz + Vector2(12, 8)), Color(0, 0, 0, 0.6))
		draw_string(font, pp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 1.0, 0.7) if int(ctl.pave_info.n) > 0 else Color(1, 0.5, 0.4))
		# Road / outline points placed so far.
		var view2 := match_.view
		for k in ctl.pave_pts.size():
			var t: Vector2i = ctl.pave_pts[k]
			var p3 := Vector3(t.x + 0.5, view2.ground_h(Vector2(t.x + 0.5, t.y + 0.5)) + 0.2, t.y + 0.5)
			if not _behind(p3):
				draw_circle(_sp(p3), 6.0 if k == 0 else 4.0, Color(1.0, 0.85, 0.3, 0.95))
	# Selected production buildings: link every assisting constructor.
	for e in ctl.selected_entities():
		if e is SimBuilding and e.army == pl and e.def.has("produces"):
			for u in w.army_units(pl, "constructor"):
				if not u.orders.is_empty() and u.orders[0].t == "assist" and int(u.orders[0].id) == e.id:
					var uv: EntityView = view.views.get(u.id)
					if uv == null:
						continue
					var a3 := uv.position + Vector3(0, 0.3, 0)
					var b3 := Vector3(e.pos.x, view.ground_h(e.pos) + 0.3, e.pos.y)
					if not _behind(a3) and not _behind(b3):
						draw_dashed_line(_sp(a3), _sp(b3), Color(1.0, 0.75, 0.3, 0.8), 1.5, 5.0)
						draw_circle(_sp(a3), 4.0, Color(1.0, 0.75, 0.3, 0.9))
	# Map markers (order confirmations).
	for m in match_.hud.markers:
		var p3 := Vector3(m.p.x, view.ground_h(m.p) + 0.1, m.p.y)
		if not _behind(p3):
			var s := _sp(p3)
			draw_arc(s, 6.0 + m.t * 14.0, 0, TAU, 16, Color(m.c, 1.0 - m.t), 2.0)
	# Drag box.
	if ctl.box_rect.size != Vector2.ZERO:
		draw_rect(ctl.box_rect, Color(0.4, 1.0, 0.45, 0.12))
		draw_rect(ctl.box_rect, Color(0.4, 1.0, 0.45, 0.8), false, 1.0)
	# Placement preview.
	if ctl.mode == "build":
		for t in ctl.line_preview():
			var c := Vector2(t.x + 0.5, t.y + 0.5)
			var p3 := Vector3(c.x, view.terrain.height_at(c) + 0.2, c.y)
			if not _behind(p3):
				var ok := Commands.can_place(w, pl, ctl.build_type, t) == ""
				draw_circle(_sp(p3), 4.0, Color(0.4, 1.0, 0.4, 0.8) if ok else Color(1.0, 0.3, 0.2, 0.8))
		var reason := ctl.ghost_reason()
		if reason != "":
			var mp: Vector2 = ctl.pointer()
			_text(mp + Vector2(18, 28), reason, UiTheme.BAD if not reason.begins_with("Construction") else UiTheme.AMBER)
		if ctl.build_type == "node" or ctl.build_type == "pylon":
			_draw_link_hint(ctl)


func _icon(p: Vector2, e: SimEntity, col: Color, zt: float) -> void:
	var s := 4.0 + zt * 2.0
	var sel := match_.view.selected.has(e.id)
	var c := col.lightened(0.2)
	if e.is_air():
		var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, s * 0.7), p + Vector2(-s, s * 0.7)])
		draw_colored_polygon(pts, c)
		if sel:
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color.WHITE, 1.5)
	else:
		var r := Rect2(p - Vector2(s, s * 0.7), Vector2(s * 2, s * 1.4))
		draw_rect(r, c)
		draw_rect(r, Color.WHITE if sel else Color(0, 0, 0, 0.6), false, 1.5 if sel else 1.0)
		var role: String = e.type
		var mark := ""
		match role:
			"artillery": mark = "•"
			"aa_vehicle": mark = "^"
			"constructor": mark = "c"
			"harvester": mark = "h"
			"heavy_tank": mark = "H"
			"mech": mark = "M"
		if mark != "":
			draw_string(_font, p + Vector2(-3, 4), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.85))


func _bar(p: Vector2, w: float, f: float, c: Color) -> void:
	var r := Rect2(p - Vector2(w * 0.5, 0), Vector2(w, 4))
	draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position, Vector2(w * clampf(f, 0, 1), 4)), c)


func _hp_col(f: float) -> Color:
	if f > 0.6:
		return UiTheme.GOOD
	if f > 0.3:
		return UiTheme.AMBER
	return UiTheme.BAD


func _crew_label(p: Vector2, b: SimBuilding) -> void:
	var lvl := Defs.level_name(b.avg_xp())
	var txt := "%d/%d %s" % [b.crew.size(), b.staff_required(), lvl]
	var c := UiTheme.TEXT
	if b.crew.size() < b.staff_required():
		c = UiTheme.BAD
	elif lvl == "Elite" or lvl == "Veteran":
		c = UiTheme.AMBER
	_text(p - Vector2(30, 0), txt, c)


func _text(p: Vector2, s: String, c: Color) -> void:
	draw_string(_font, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.8))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c)


func _waypoints(u: SimUnit) -> void:
	var view := match_.view
	var v: EntityView = view.views.get(u.id)
	if v == null:
		return
	var prev := v.position + Vector3(0, 0.2, 0)
	# Persistent deposit assignment (Operation 002 #005): a dashed cyan link.
	if u.is_harvester() and u.h_manual_deposit >= 0 and u.orders.is_empty():
		var d: Deposit = match_.world.map.deposits[u.h_manual_deposit]
		var q := Vector3(d.center.x, view.ground_h(d.center) + 0.2, d.center.y)
		if not _behind(prev) and not _behind(q):
			draw_dashed_line(_sp(prev), _sp(q), Color(0.35, 0.85, 1.0, 0.55), 1.5, 6.0)
			draw_arc(_sp(q), 9.0, 0, TAU, 20, Color(0.35, 0.85, 1.0, 0.7), 1.5)
	for o in u.orders:
		var pts: Array = []
		var col := Color(0.4, 1.0, 0.4, 0.6)
		match o.t:
			"move":
				pts = [o.p]
			"amove":
				pts = [o.p]
				col = Color(1.0, 0.5, 0.2, 0.6)
			"patrol":
				pts = o.pts
				col = Color(0.4, 0.7, 1.0, 0.6)
			"attack":
				var t := match_.world.get_entity(o.id)
				if t != null:
					pts = [t.pos]
				col = Color(1.0, 0.3, 0.2, 0.7)
			"assist":
				var t := match_.world.get_entity(o.id)
				if t != null:
					pts = [t.pos]
				col = Color(1.0, 0.75, 0.3, 0.75)
			"build", "repair":
				var t := match_.world.get_entity(o.get("site", o.get("id", -1)))
				if t != null:
					pts = [t.pos]
				col = Color(0.4, 0.75, 1.0, 0.6)
		for p in pts:
			var q := Vector3(p.x, view.ground_h(p) + 0.2, p.y)
			if not _behind(prev) and not _behind(q):
				draw_line(_sp(prev), _sp(q), col, 1.5)
				draw_circle(_sp(q), 3.0, col)
			prev = q


## Drag formation preview (Operation 002 #004): the front line, the facing and
## a marker on every unit's intended position.
func _draw_formation(ctl: PlayerController) -> void:
	var view := match_.view
	var a := Vector3(ctl.form_a.x, view.ground_h(ctl.form_a) + 0.15, ctl.form_a.y)
	var b := Vector3(ctl.form_b.x, view.ground_h(ctl.form_b) + 0.15, ctl.form_b.y)
	var col := Color(0.45, 1.0, 0.55, 0.9)
	if not _behind(a) and not _behind(b):
		draw_line(_sp(a), _sp(b), col, 2.5)
		var units := ctl.selected_units()
		var face := Formation.drag_facing(units, ctl.form_a, ctl.form_b)
		var m2 := (ctl.form_a + ctl.form_b) * 0.5
		var m3 := Vector3(m2.x, view.ground_h(m2) + 0.15, m2.y)
		var tip2 := m2 + face * 3.0
		var tip3 := Vector3(tip2.x, view.ground_h(tip2) + 0.15, tip2.y)
		if not _behind(tip3):
			var s0 := _sp(m3)
			var s1 := _sp(tip3)
			draw_line(s0, s1, col, 2.0)
			var d := (s1 - s0).normalized()
			draw_colored_polygon(PackedVector2Array([s1 + d * 6, s1 + d.orthogonal() * 6, s1 - d.orthogonal() * 6]), col)
		var lbl := "%s · %d units · N: change formation" % [Formation.SHAPE_NAMES[ctl.formation_shape], units.size()]
		draw_string(get_theme_default_font(), _sp(m3) + Vector2(12, 24), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
	for id in ctl.form_preview:
		var p: Vector2 = ctl.form_preview[id]
		var u := match_.world.get_entity(id)
		var p3 := Vector3(p.x, view.ground_h(p) + 0.1, p.y)
		if _behind(p3) or u == null:
			continue
		var s := _sp(p3)
		var r := 5.0 if u is SimUnit and not u.is_air() else 4.0
		draw_arc(s, r, 0, TAU, 12, Color(0.45, 1.0, 0.55, 0.85), 1.5)
		draw_circle(s, 1.6, Color(0.45, 1.0, 0.55, 0.85))


func _draw_link_hint(ctl: PlayerController) -> void:
	# Show which grid points a new pylon / node would connect to.
	var g = ctl.hover_ground
	if g == null:
		return
	var p := Vector2(g.x, g.z)
	var w := match_.world
	var view := match_.view
	var from := Vector3(p.x, view.ground_h(p) + 1.5, p.y)
	if _behind(from):
		return
	var any := false
	for b in w.buildings:
		if b.alive and b.army == match_.player and (b.type == "pylon" or b.type == "node") and b.pos.distance_to(p) <= Defs.PYLON_LINK:
			var q := Vector3(b.pos.x, view.ground_h(b.pos) + 1.5, b.pos.y)
			if not _behind(q):
				draw_dashed_line(_sp(from), _sp(q), Color(1.0, 0.85, 0.3, 0.8), 1.5, 6.0)
				any = true
	var hc := w.heartland_center(match_.player)
	var dh := hc.distance_to(p) - Defs.HEARTLAND_RADIUS
	if dh <= Defs.PYLON_LINK:
		any = true
	var ok := PowerGrid.would_connect(w, match_.player, ctl.build_type, p)
	_text(_sp(from) + Vector2(14, -14), "Grid link" if ok else "No grid link in reach (12 tiles)", UiTheme.GOOD if ok else UiTheme.BAD)
