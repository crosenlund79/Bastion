class_name PlayerController
extends Node
## Turns mouse and keyboard input into selections and Commands for the
## player's army. Selection: click, Shift-click (add/remove), drag box,
## Ctrl-click / double-click (same type on screen), control groups
## (Ctrl+0-9 set, 0-9 recall, double tap to centre). Orders: right click is
## contextual (move / attack / repair / harvest / rally / guard friendly);
## Shift queues. Command modes: A attack-move, P patrol, G guard, R repair,
## V survey area; build placement with drag for walls and pylons.
## Keyboard-only test mode (KeyboardMode): the battlefield ignores the mouse;
## the aim point is the screen centre, F / Q are the primary / secondary
## buttons there (hold F and move the camera to drag a box or a wall line),
## Tab / Shift+Tab focus the interface and Esc steps back out of it.

signal selection_changed

const DRAG_PX := 6.0

var match_: Match
var world: SimWorld
var view: WorldView
var cam: CameraRig
var selection: Array = []        ## entity ids
var groups := {}                  ## int -> Array of ids
var mode := ""                    ## "" | amove | patrol | guard | repair | survey | attack | build
var build_type := ""
var _press_pos := Vector2.ZERO
var _press_ground = null          ## keyboard mode: ground point where F went down
var _pressing := false
var _dragging := false
var _line_start := Vector2i(-1, -1)
var _ghost: EntityView
var _ghost_type := ""
var _ghost_tile := Vector2i.ZERO
var _ghost_reason := ""
var _last_click_t := 0.0
var _last_click_id := -1
var _last_group_t := 0.0
var _last_group := -1
var box_rect := Rect2()           ## for HUD drawing
var hover_ground = null           ## Vector3 or null
var hover_entity: SimEntity = null
## Drag formations (Operation 002 #004): right drag defines the front line.
var formation_shape := "line"
var _rpressing := false
var _rpress_ground = null         ## Vector2 ground point where the right button went down
var _rpress_screen := Vector2.ZERO
var _rpress_shift := false
var form_drag := false            ## a formation drag is in progress (preview shown)
var form_a := Vector2.ZERO
var form_b := Vector2.ZERO
var form_preview := {}            ## unit id -> slot (preview)
var _q_down := false              ## keyboard mode: Q is acting as the right button
## Paving placement (Operation 002 #010).
const PAVE_TOOLS := ["area", "road", "outline"]
const ROAD_WIDTH := 3
var pave_tool := "area"
var pave_pts: Array = []          ## road / outline points (tiles)
var _pave_start := Vector2i(-1, -1)
var _pave_cur := Vector2i(-1, -1)
var _pave_sig := ""
var pave_info := {}               ## {text, n, blocked} for the overlay label
var pave_closed := false          ## outline closed: waiting for Fill / Outline choice
const FORM_DRAG_MIN := 1.5        ## tiles of drag before it becomes a formation


func setup(m: Match) -> void:
	match_ = m
	world = m.world
	view = m.view
	cam = m.cam


func player() -> int:
	return match_.player


# --- selection --------------------------------------------------------------------

func selected_entities() -> Array:
	var out: Array = []
	for id in selection:
		var e := world.get_entity(id)
		if e != null and e.alive:
			out.append(e)
	return out


func selected_units() -> Array:
	var out: Array = []
	for e in selected_entities():
		if e is SimUnit and e.army == player():
			out.append(e)
	return out


func selected_ids_of(units: Array) -> Array:
	var out: Array = []
	for u in units:
		out.append(u.id)
	return out


func set_selection(ids: Array) -> void:
	selection = ids
	view.selected.clear()
	for id in ids:
		view.selected[id] = true
	selection_changed.emit()


func _prune() -> void:
	var keep: Array = []
	for id in selection:
		var e := world.get_entity(id)
		if e != null and e.alive and view.views.has(id) and view.views[id].visible:
			keep.append(id)
	if keep.size() != selection.size():
		set_selection(keep)


## Where the player is pointing: the mouse, or the screen centre (the fixed
## aim point) in keyboard-only test mode.
func pointer() -> Vector2:
	if KeyboardMode.enabled:
		return get_viewport().get_visible_rect().size * 0.5
	return get_viewport().get_mouse_position()


func _process(_dt: float) -> void:
	_prune()
	var mp := pointer()
	if KeyboardMode.enabled and _pressing:
		_track_key_drag(mp)
	hover_ground = cam.ground_point(mp)
	_update_form_drag()
	if mode == "pave":
		_update_pave_preview()
	hover_entity = null
	if not _over_ui(mp):
		hover_entity = view.pick(cam.camera, mp)
	view.hovered = hover_entity.id if hover_entity != null else -1
	_update_ghost()


func _over_ui(p: Vector2) -> bool:
	return match_.hud.blocks_point(p)


## Keyboard-only test mode: holding F while the camera moves drags a box (or a
## wall / pylon line) from where F went down to the aim point.
func _track_key_drag(mp: Vector2) -> void:
	if _press_ground != null and not cam.is_behind(_press_ground):
		_press_pos = cam.unproject(_press_ground)
	if mp.distance_to(_press_pos) > DRAG_PX:
		_dragging = true
	box_rect = Rect2(_press_pos, mp - _press_pos).abs() if _dragging and mode != "build" and mode != "pave" else Rect2()


## Keyboard-only test mode: Space pauses even while a button has focus (a
## focused button would otherwise take Space as "activate").
func _input(ev: InputEvent) -> void:
	if not KeyboardMode.enabled or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if ev.keycode == KEY_SPACE and not match_.hud.modal_open() and get_viewport().gui_get_focus_owner() is BaseButton:
		match_.toggle_pause()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if KeyboardMode.enabled and _keyboard_input(ev):
		get_viewport().set_input_as_handled()
		return
	if match_.hud.modal_open():
		# Only Esc (close) and F1 (help) while a menu or the help is open.
		if ev is InputEventKey and ev.pressed and not ev.echo:
			if ev.keycode == KEY_ESCAPE or ev.keycode == KEY_F1:
				if match_.hud.help_open():
					match_.hud.toggle_help()
				elif ev.keycode == KEY_ESCAPE:
					match_.hud.toggle_menu()
				get_viewport().set_input_as_handled()
		return
	if cam.handle_input(ev):
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton:
		_mouse_button(ev)
	elif ev is InputEventMouseMotion:
		if _pressing:
			var mm := ev as InputEventMouseMotion
			if mm.position.distance_to(_press_pos) > DRAG_PX:
				_dragging = true
			if _dragging and mode != "build" and mode != "pave":
				box_rect = Rect2(_press_pos, mm.position - _press_pos).abs()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)


## Keyboard-only test mode. Returns true when the event is consumed: every
## mouse event on the battlefield (the mode must not depend on the mouse), F /
## Q as primary / secondary (on the focused interface element, else at the aim
## point), Tab into the interface, Esc back out of it, [ / ] sensitivity.
func _keyboard_input(ev: InputEvent) -> bool:
	if ev is InputEventMouse:
		return true
	if not (ev is InputEventKey):
		return false
	var k := ev as InputEventKey
	if k.echo:
		return k.keycode == KEY_F or k.keycode == KEY_Q
	var focus := get_viewport().gui_get_focus_owner()
	match k.keycode:
		KEY_F:
			if focus != null:
				if k.pressed:
					_accept_focused()
				return true
			if match_.hud.modal_open():
				return true
			_emulate_button(MOUSE_BUTTON_LEFT, k)
			return true
		KEY_Q:
			if not k.pressed:
				if _q_down:
					_q_down = false
					_emulate_button(MOUSE_BUTTON_RIGHT, k)
				return true
			if focus != null:
				if focus.has_meta("secondary") and not (focus as BaseButton).disabled:
					(focus.get_meta("secondary") as Callable).call()
				return true
			if not match_.hud.modal_open():
				_q_down = true
				_emulate_button(MOUSE_BUTTON_RIGHT, k)
			return true
		KEY_TAB:
			if k.pressed and focus == null:
				match_.hud.focus_first(k.shift_pressed)
				return true
			return false
		KEY_ESCAPE:
			if k.pressed and focus != null and not match_.hud.modal_open() and mode == "":
				match_.hud.focus_back()
				return true
			return false
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			if k.pressed:
				var step := KeyboardMode.SENS_STEP * (1.0 if k.keycode == KEY_BRACKETRIGHT else -1.0)
				KeyboardMode.set_sensitivity(KeyboardMode.sensitivity + step)
				match_.hud.apply_keyboard_mode()
				match_.hud.message("Keyboard look sensitivity %.2f" % KeyboardMode.sensitivity, "info")
			return true
	return false


## F / Q stand in for the left / right mouse button at the aim point, so
## selection, orders and placement keep a single code path.
func _emulate_button(button: MouseButton, k: InputEventKey) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = button
	mb.pressed = k.pressed
	mb.position = pointer()
	mb.shift_pressed = k.shift_pressed
	mb.ctrl_pressed = k.ctrl_pressed
	if button == MOUSE_BUTTON_LEFT and k.pressed:
		_press_ground = cam.ground_point(mb.position)
	if button == MOUSE_BUTTON_LEFT and not k.pressed and not _pressing:
		return
	_mouse_button(mb)


## F on a focused interface element activates it, like Enter.
func _accept_focused() -> void:
	var a := InputEventAction.new()
	a.action = "ui_accept"
	a.pressed = true
	Input.parse_input_event(a)
	var r := InputEventAction.new()
	r.action = "ui_accept"
	r.pressed = false
	Input.parse_input_event(r)


func _mouse_button(mb: InputEventMouseButton) -> void:
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_pressing = true
			_dragging = false
			_press_pos = mb.position
			if mode == "pave":
				_pave_start = _pave_tile_at(mb.position)
			if mode == "build" and (build_type == "wall" or build_type == "pylon"):
				_line_start = _ghost_tile
			return
		# release
		var was_drag := _dragging
		_pressing = false
		_dragging = false
		box_rect = Rect2()
		if mode == "build":
			_place(mb.shift_pressed, was_drag)
			return
		if mode == "pave":
			_pave_click(mb.position, mb.shift_pressed, mb.double_click)
			return
		if mode != "":
			_mode_click(mb.position, mb.shift_pressed)
			return
		if was_drag:
			_box_select(Rect2(_press_pos, mb.position - _press_pos).abs(), mb.shift_pressed)
		else:
			_click_select(mb.position, mb.shift_pressed, mb.ctrl_pressed, mb.double_click)
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			if mode != "":
				cancel_mode()
				return
			if selected_units().is_empty():
				_context_order(mb.position, mb.shift_pressed)
				return
			# Orders go out on release, so a drag can become a formation.
			_rpressing = true
			_rpress_screen = mb.position
			_rpress_shift = mb.shift_pressed
			var g = cam.ground_point(mb.position)
			_rpress_ground = Vector2(g.x, g.z) if g != null else null
			form_drag = false
			return
		if not _rpressing:
			return
		_rpressing = false
		if form_drag:
			_commit_formation(mb.shift_pressed or _rpress_shift)
		else:
			_context_order(_rpress_screen if KeyboardMode.enabled else mb.position, mb.shift_pressed or _rpress_shift)
		form_drag = false
		form_preview = {}


## Right button held: once the pointer has moved FORM_DRAG_MIN tiles over the
## ground, the drag is a formation front line with a live slot preview.
func _update_form_drag() -> void:
	if not _rpressing or _rpress_ground == null:
		return
	var units := selected_units()
	if units.is_empty() or hover_ground == null:
		return
	var a: Vector2 = _rpress_ground
	var b := Vector2(hover_ground.x, hover_ground.z)
	if not form_drag and a.distance_to(b) < FORM_DRAG_MIN:
		return
	form_drag = true
	form_a = a
	form_b = b
	var face := Formation.drag_facing(units, a, b)
	form_preview = Formation.shaped_slots(world, units, (a + b) * 0.5, face, a.distance_to(b), formation_shape)


func _commit_formation(queue: bool) -> void:
	var units := selected_units()
	if units.is_empty():
		return
	var face := Formation.drag_facing(units, form_a, form_b)
	match_.issue({"type": "move", "units": selected_ids_of(units), "pos": (form_a + form_b) * 0.5, "queue": queue,
		"formation": {"shape": formation_shape, "facing": face, "width": form_a.distance_to(form_b)}})
	match_.audio.play("ack")
	_marker((form_a + form_b) * 0.5, Color(0.4, 1.0, 0.4))


## N / card button: Line -> Column -> Wedge -> Block.
func cycle_formation() -> void:
	var i := Formation.SHAPES.find(formation_shape)
	formation_shape = Formation.SHAPES[(i + 1) % Formation.SHAPES.size()]
	match_.hud.message("Formation: %s (right drag to place)" % Formation.SHAPE_NAMES[formation_shape], "info")
	match_.audio.play("click")
	if form_drag:
		_update_form_drag()


func _click_select(p: Vector2, add: bool, same_type: bool, dbl: bool) -> void:
	var e := view.pick(cam.camera, p)
	if e == null:
		if not add:
			set_selection([])
		return
	var now := Time.get_ticks_msec() / 1000.0
	if (dbl or (now - _last_click_t < 0.35 and _last_click_id == e.id)) and e.army == player():
		same_type = true
	_last_click_t = now
	_last_click_id = e.id
	if same_type and e.army == player():
		var ids: Array = []
		for id in view.views:
			var o := world.get_entity(id)
			if o != null and o.alive and o.army == player() and o.type == e.type and _on_screen(o):
				ids.append(id)
		if add:
			for id in selection:
				if not ids.has(id):
					ids.append(id)
		set_selection(ids)
		return
	if add:
		var ids := selection.duplicate()
		if ids.has(e.id):
			ids.erase(e.id)
		elif e.army == player() and _all_own():
			ids.append(e.id)
		else:
			ids = [e.id]
		set_selection(ids)
	else:
		set_selection([e.id])


func _all_own() -> bool:
	for e in selected_entities():
		if e.army != player():
			return false
	return true


func _on_screen(e: SimEntity) -> bool:
	var v: EntityView = view.views.get(e.id)
	if v == null or not v.visible or cam.camera.is_position_behind(v.position):
		return false
	var sp := cam.camera.unproject_position(v.position)
	return get_viewport().get_visible_rect().has_point(sp)


func _box_select(r: Rect2, add: bool) -> void:
	var units: Array = []
	var blds: Array = []
	for id in view.views:
		var v: EntityView = view.views[id]
		if not v.visible:
			continue
		var e := world.get_entity(id)
		if e == null or not e.alive or e.army != player():
			continue
		var c := v.position + Vector3(0, v.model_h * 0.4, 0)
		if cam.camera.is_position_behind(c):
			continue
		if r.has_point(cam.camera.unproject_position(c)):
			if e is SimUnit:
				units.append(id)
			else:
				blds.append(id)
	var ids: Array = units if not units.is_empty() else blds
	if add:
		var merged := selection.duplicate()
		for id in ids:
			if not merged.has(id):
				merged.append(id)
		ids = merged
	set_selection(ids)


# --- orders -------------------------------------------------------------------------

func _ground_tile(p: Vector2) -> Vector2:
	var g = cam.ground_point(p)
	if g == null:
		return Vector2.INF
	return Vector2(g.x, g.z)


func _context_order(p: Vector2, queue: bool) -> void:
	var units := selected_units()
	var target := view.pick(cam.camera, p)
	var gp := _ground_tile(p)
	if units.is_empty():
		# Production buildings: set the rally point.
		for e in selected_entities():
			if e is SimBuilding and e.army == player() and e.def.has("produces") and gp != Vector2.INF:
				match_.issue({"type": "rally", "building": e.id, "pos": gp})
				match_.audio.play("ack")
		return
	var ids := selected_ids_of(units)
	if target != null and target.army != player():
		if match_.issue({"type": "attack", "units": ids, "target": target.id, "queue": queue}):
			match_.audio.play("ack_attack")
			_marker(target.pos, Color(1, 0.3, 0.2))
			return
	if target != null and target.army == player() and target is SimBuilding:
		var cons: Array = []
		for u in units:
			if u.is_constructor():
				cons.append(u.id)
		if not cons.is_empty() and target.built and target.def.has("produces"):
			# Factory assistance (repairs the factory first if it is damaged).
			match_.issue({"type": "assist", "units": cons, "target": target.id, "queue": queue})
			match_.audio.play("ack")
			_marker(target.pos, Color(1.0, 0.75, 0.3))
			return
		if not cons.is_empty() and (target.hp < target.max_hp or not target.built):
			if not target.built:
				match_.issue({"type": "construct", "units": cons, "site": target.id, "queue": queue})
			else:
				match_.issue({"type": "repair", "units": cons, "target": target.id, "queue": queue})
			match_.audio.play("ack")
			return
	if target != null and target.army == player() and target is SimUnit and target.id not in ids:
		match_.issue({"type": "guard", "units": ids, "target": target.id, "queue": queue})
		match_.audio.play("ack")
		return
	if gp == Vector2.INF:
		return
	# Harvesters ordered onto a known deposit mine it.
	var dep_i: int = world.map.deposit_at[world.map.idx(int(gp.x), int(gp.y))] if world.map.in_bounds(int(gp.x), int(gp.y)) else -1
	var harv: Array = []
	for u in units:
		if u.is_harvester():
			harv.append(u.id)
	if dep_i >= 0 and not harv.is_empty() and world.map.deposits[dep_i].is_known(player()):
		match_.issue({"type": "harvest", "units": harv, "deposit": dep_i})
		match_.audio.play("ack")
		_marker(gp, Color(0.4, 0.9, 1.0))
		return
	match_.issue({"type": "move", "units": ids, "pos": gp, "queue": queue})
	match_.audio.play("ack")
	_marker(gp, Color(0.4, 1.0, 0.4))


func _marker(p: Vector2, c: Color) -> void:
	match_.hud.add_marker(p, c)


func set_mode(m: String) -> void:
	if selected_units().is_empty() and m != "build":
		return
	mode = m
	match_.hud.set_cursor_hint(m)
	_release_focus()


## Keyboard-only test mode: after a command card button starts a targeting
## mode, the arrows go back to aiming.
func _release_focus() -> void:
	if KeyboardMode.enabled and get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()


func cancel_mode() -> void:
	if mode == "pave":
		pave_pts.clear()
		pave_closed = false
		pave_info = {}
		_pave_sig = ""
		view.pave_preview = {}
		match_.hud.hide_pave_choice()
	mode = ""
	build_type = ""
	_line_start = Vector2i(-1, -1)
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
		_ghost_type = ""
	view.terrain.set_grid(0.0)
	match_.hud.set_cursor_hint("")


func _mode_click(p: Vector2, queue: bool) -> void:
	var ids := selected_ids_of(selected_units())
	var gp := _ground_tile(p)
	var target := view.pick(cam.camera, p)
	var ok := false
	match mode:
		"amove":
			if target != null and target.army != player():
				ok = match_.issue({"type": "attack", "units": ids, "target": target.id, "queue": queue})
			elif gp != Vector2.INF:
				ok = match_.issue({"type": "amove", "units": ids, "pos": gp, "queue": queue})
				_marker(gp, Color(1, 0.5, 0.2))
		"patrol":
			if gp != Vector2.INF:
				ok = match_.issue({"type": "patrol", "units": ids, "pos": gp, "queue": queue})
				_marker(gp, Color(0.4, 0.7, 1.0))
		"guard":
			if target != null and target.army == player():
				ok = match_.issue({"type": "guard", "units": ids, "target": target.id, "queue": queue})
		"repair":
			if target != null and target.army == player() and target is SimBuilding:
				ok = match_.issue({"type": "repair", "units": ids, "target": target.id, "queue": queue})
		"survey":
			if gp != Vector2.INF:
				ok = match_.issue({"type": "survey", "units": ids, "pos": gp, "queue": queue})
				_marker(gp, Color(0.4, 0.9, 1.0))
	if ok:
		match_.audio.play("ack")
	if not queue:
		cancel_mode()


# --- paving (Operation 002 #010) ---------------------------------------------------------

## B / card button: enter paving; again cycles the tool Area -> Road -> Outline.
func begin_pave() -> void:
	if not selected_units().any(func(u): return u.is_constructor()):
		return
	if mode == "pave":
		pave_tool = PAVE_TOOLS[(PAVE_TOOLS.find(pave_tool) + 1) % PAVE_TOOLS.size()]
		pave_pts.clear()
		pave_closed = false
		match_.hud.hide_pave_choice()
	else:
		cancel_mode()
		mode = "pave"
	_pave_sig = ""
	view.terrain.set_grid(0.35)
	match_.hud.set_cursor_hint("pave")
	_release_focus()


func _pave_tile_at(p: Vector2) -> Vector2i:
	var g = cam.ground_point(p)
	if g == null:
		return Vector2i(-1, -1)
	return Vector2i(floori(g.x), floori(g.z))


## Tiles the current tool would pave with the pointer at `cur`.
func pave_shape(cur: Vector2i) -> Array:
	match pave_tool:
		"area":
			if _pressing and _pave_start.x >= 0:
				return Paving.rect_tiles(_pave_start, cur)
			return [cur]
		"road":
			var pts := pave_pts.duplicate()
			pts.append(cur)
			if pts.size() == 1:
				pts.append(cur)
			return Paving.corridor_tiles(pts, ROAD_WIDTH)
		"outline":
			if pave_closed:
				return Paving.fill_tiles(pave_pts)
			var pts := pave_pts.duplicate()
			if pts.size() >= 3 and Vector2(cur).distance_to(Vector2(pts[0])) <= 1.5:
				return Paving.fill_tiles(pts) # about to close: show the fill
			pts.append(cur)
			if pts.size() == 1:
				pts.append(cur)
			return Paving.corridor_tiles(pts, 1)
	return []


func _update_pave_preview() -> void:
	var cur := _pave_tile_at(pointer())
	if cur.x < 0 and not pave_closed:
		return
	var sig := "%s|%s|%s|%s|%s|%d" % [pave_tool, cur, _pressing, pave_pts, pave_closed, world.pave_version]
	if sig == _pave_sig:
		return
	_pave_sig = sig
	_pave_cur = cur
	var tiles := pave_shape(cur)
	var valid := Paving.valid_tiles(world, player(), tiles)
	var vs := {}
	for t in valid:
		vs[t] = true
	var blocked: Array = tiles.filter(func(t): return not vs.has(t))
	view.pave_preview = {"valid": valid, "blocked": blocked, "sig": sig}
	var cost := Paving.cost_of(valid.size())
	var cons := selected_units().filter(func(u): return u.is_constructor()).size()
	var secs := valid.size() * Defs.PAVE_TIME / maxf(1.0, cons)
	var what: String = {"area": "Area", "road": "Road", "outline": "Outline"}[pave_tool]
	if pave_tool == "area" and _pressing and _pave_start.x >= 0:
		what += " %d×%d" % [absi(cur.x - _pave_start.x) + 1, absi(cur.y - _pave_start.y) + 1]
	var text := "%s · %d tiles · %s · ~%ds with %d constructor%s" % [what, valid.size(), UiTheme.fmt_cost(cost), int(secs), cons, "" if cons == 1 else "s"]
	if not blocked.is_empty():
		text += " · %d blocked" % blocked.size()
	if valid.size() > Defs.PAVE_MAX_TILES:
		text += " · TOO LARGE (max %d)" % Defs.PAVE_MAX_TILES
	pave_info = {"text": text, "n": valid.size(), "blocked": blocked.size()}


func _pave_click(p: Vector2, keep: bool, dbl: bool) -> void:
	var cur := _pave_tile_at(p)
	if cur.x < 0 or pave_closed:
		return
	match pave_tool:
		"area":
			var tiles := Paving.rect_tiles(_pave_start if _pave_start.x >= 0 else cur, cur)
			_pave_start = Vector2i(-1, -1)
			commit_pave(tiles, keep)
		"road":
			if not pave_pts.is_empty() and (dbl or cur == pave_pts[-1]):
				commit_pave(Paving.corridor_tiles(pave_pts, ROAD_WIDTH), keep)
				return
			pave_pts.append(cur)
		"outline":
			if pave_pts.size() >= 3 and Vector2(cur).distance_to(Vector2(pave_pts[0])) <= 1.5:
				pave_closed = true
				_pave_sig = ""
				var fill := Paving.valid_tiles(world, player(), Paving.fill_tiles(pave_pts))
				var line := Paving.valid_tiles(world, player(), Paving.outline_tiles(pave_pts))
				match_.hud.show_pave_choice(fill.size(), line.size(),
					func(): commit_pave(Paving.fill_tiles(pave_pts), false),
					func(): commit_pave(Paving.outline_tiles(pave_pts), false),
					cancel_mode)
				return
			if not pave_pts.is_empty() and (dbl or cur == pave_pts[-1]):
				commit_pave(Paving.corridor_tiles(pave_pts, 1), keep) # open outline: a path
				return
			pave_pts.append(cur)
	_pave_sig = ""


## Enter: finish a road / open outline.
func finish_pave() -> void:
	if mode != "pave" or pave_pts.size() < 1:
		return
	if pave_tool == "road":
		commit_pave(Paving.corridor_tiles(pave_pts + ([pave_pts[0]] if pave_pts.size() == 1 else []), ROAD_WIDTH), false)
	elif pave_tool == "outline" and not pave_closed:
		commit_pave(Paving.corridor_tiles(pave_pts + ([pave_pts[0]] if pave_pts.size() == 1 else []), 1), false)


## Commit a blueprint; the selected constructors start on it.
func commit_pave(tiles: Array, keep: bool = false) -> void:
	var valid := Paving.valid_tiles(world, player(), tiles)
	if valid.is_empty():
		match_.hud.message("Nothing to pave there (explored open ground only; not under structures or deposits)", "error")
		match_.audio.play("error")
	elif valid.size() > Defs.PAVE_MAX_TILES:
		match_.hud.message("Blueprint too large: %d tiles (max %d)" % [valid.size(), Defs.PAVE_MAX_TILES], "error")
		match_.audio.play("error")
	else:
		var cons := selected_ids_of(selected_units().filter(func(u): return u.is_constructor()))
		if match_.issue({"type": "pave", "units": cons, "tiles": valid}):
			match_.audio.play("place")
			match_.hud.message("Paving blueprint: %d tiles, %s — constructors lay it automatically" % [valid.size(), UiTheme.fmt_cost(Paving.cost_of(valid.size()))], "info")
	pave_pts.clear()
	pave_closed = false
	_pave_sig = ""
	match_.hud.hide_pave_choice()
	if not keep:
		cancel_mode()


# --- construction -----------------------------------------------------------------------

func begin_build(type: String) -> void:
	var cons: Array = []
	for u in selected_units():
		if u.is_constructor():
			cons.append(u)
	if cons.is_empty():
		return
	mode = "build"
	build_type = type
	view.terrain.set_grid(0.35)
	match_.hud.set_cursor_hint("build")
	_release_focus()


func _update_ghost() -> void:
	if mode != "build":
		return
	if _ghost_type != build_type:
		if _ghost != null:
			_ghost.queue_free()
		_ghost = EntityView.make_model(build_type, player())
		_ghost.set_shadows(false)
		view.add_child(_ghost)
		_ghost_type = build_type
		_ghost.set_param("ghost", 0.25)
	if hover_ground == null:
		_ghost.visible = false
		return
	_ghost.visible = true
	var size: Vector2i = Defs.BUILDINGS[build_type].size
	var g: Vector3 = hover_ground
	var tile := Vector2i(int(floor(g.x - size.x * 0.5 + 0.5)), int(floor(g.z - size.y * 0.5 + 0.5)))
	_ghost_tile = tile
	var centre := Vector2(tile.x + size.x * 0.5, tile.y + size.y * 0.5)
	_ghost.position = Vector3(centre.x, view.terrain.height_at(centre), centre.y)
	_ghost_reason = Commands.can_place(world, player(), build_type, tile)
	if _ghost_reason == "" and not world.armies[player()].can_afford(Defs.BUILDINGS[build_type].cost):
		_ghost_reason = "Construction will wait for materials"
		_ghost.set_param("hl_color", Color(1.0, 0.8, 0.2))
	else:
		_ghost.set_param("hl_color", Color(0.3, 1.0, 0.4) if _ghost_reason == "" else Color(1.0, 0.2, 0.15))
	_ghost.set_param("highlight", 0.9)


func ghost_reason() -> String:
	return _ghost_reason if mode == "build" else ""


func line_preview() -> Array:
	if mode != "build" or not _pressing or _line_start.x < 0:
		return []
	return Commands.line_tiles(_line_start, _ghost_tile, 1 if build_type == "wall" else 10)


func _place(keep: bool, was_drag: bool) -> void:
	var ids: Array = []
	for u in selected_units():
		if u.is_constructor():
			ids.append(u.id)
	if ids.is_empty():
		cancel_mode()
		return
	var ok := false
	if was_drag and (build_type == "wall" or build_type == "pylon") and _line_start.x >= 0:
		ok = match_.issue({"type": "build_line", "units": ids, "building": build_type,
			"from": _line_start, "to": _ghost_tile, "queue": keep})
	else:
		var reason := Commands.can_place(world, player(), build_type, _ghost_tile)
		if reason != "":
			match_.hud.message(reason, "error")
			match_.audio.play("error")
			_line_start = Vector2i(-1, -1)
			return
		ok = match_.issue({"type": "build", "units": ids, "building": build_type, "tile": _ghost_tile, "queue": keep})
	_line_start = Vector2i(-1, -1)
	if ok:
		match_.audio.play("place")
	if not keep:
		cancel_mode()


# --- keys ---------------------------------------------------------------------------

func _key(k: InputEventKey) -> void:
	var code := k.keycode
	if code >= KEY_0 and code <= KEY_9:
		var g := code - KEY_0
		if k.ctrl_pressed:
			groups[g] = selection.duplicate()
			match_.hud.message("Group %d assigned (%d)" % [g, selection.size()], "info")
		elif k.shift_pressed:
			var ids: Array = selection.duplicate()
			for id in groups.get(g, []):
				if not ids.has(id):
					ids.append(id)
			set_selection(ids)
		else:
			var ids: Array = []
			for id in groups.get(g, []):
				var e := world.get_entity(id)
				if e != null and e.alive:
					ids.append(id)
			groups[g] = ids
			var now := Time.get_ticks_msec() / 1000.0
			if _last_group == g and now - _last_group_t < 0.4:
				centre_on_selection()
			_last_group = g
			_last_group_t = now
			set_selection(ids)
		get_viewport().set_input_as_handled()
		return
	if code == KEY_Z and not k.ctrl_pressed:
		select_all_of_type(k.shift_pressed)
		get_viewport().set_input_as_handled()
		return
	var ids := selected_ids_of(selected_units())
	match code:
		KEY_ESCAPE:
			if mode != "":
				cancel_mode()
			elif match_.hud.help_open():
				match_.hud.toggle_help()
			else:
				match_.hud.toggle_menu()
		KEY_SPACE:
			match_.toggle_pause()
		KEY_EQUAL, KEY_KP_ADD:
			match_.set_speed(match_.speed_i + 1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			match_.set_speed(match_.speed_i - 1)
		KEY_F1:
			match_.hud.toggle_help()
		KEY_F5:
			match_.save()
		KEY_F9:
			match_.request_load()
		KEY_F2:
			match_.hud.toggle_overlay("geology")
		KEY_F3:
			match_.hud.toggle_overlay("power")
		KEY_F4:
			match_.hud.toggle_overlay("personnel")
		KEY_T:
			match_.hud.toggle_research()
		KEY_HOME:
			cam.focus(world.hq(player()).pos if world.hq(player()) != null else cam.map_size * 0.5, 70.0)
		KEY_C:
			if not k.ctrl_pressed:
				centre_on_selection()
		_:
			if ids.is_empty():
				return
			match code:
				KEY_A:
					if not k.ctrl_pressed:
						set_mode("amove")
				KEY_P:
					set_mode("patrol")
				KEY_G:
					set_mode("guard")
				KEY_R:
					set_mode("repair")
				KEY_V:
					set_mode("survey")
				KEY_S:
					if not k.ctrl_pressed:
						match_.issue({"type": "stop", "units": ids})
				KEY_H:
					match_.issue({"type": "hold", "units": ids})
				KEY_X:
					cycle_stance()
				KEY_N:
					cycle_formation()
				KEY_B:
					begin_pave()
				KEY_ENTER, KEY_KP_ENTER:
					finish_pave()


## Z (Operation 002 #003): every own unit (or structure) of the selected
## type(s) anywhere on the battlefield. Shift+Z keeps the current selection too.
func select_all_of_type(add: bool = false) -> void:
	var types := {}
	for e in selected_entities():
		if e.army == player():
			types[e.type] = true
	if types.is_empty():
		match_.hud.message("Select a unit first: Z then selects every unit of its type", "info")
		return
	var ids := same_type_ids(world, player(), types.keys())
	if add:
		for id in selection:
			if not ids.has(id):
				ids.append(id)
	set_selection(ids)
	match_.audio.play("click")
	match_.hud.message("Selected %d (%s)" % [ids.size(), ", ".join(types.keys().map(func(t): return match_.hud._name_of(t)))], "info")


static func same_type_ids(w: SimWorld, army: int, types: Array) -> Array:
	var ids: Array = []
	for u in w.army_units(army):
		if types.has(u.type):
			ids.append(u.id)
	for b in w.army_buildings(army):
		if types.has(b.type):
			ids.append(b.id)
	return ids


## X (Operation 002 #009): Aggressive -> Defensive -> Hold fire -> Aggressive
## for every selected armed unit, starting from the selection's most common
## stance so a mixed selection ends up uniform.
func cycle_stance() -> void:
	var s := next_stance(selected_units())
	if s >= 0:
		set_stance(s)
		match_.hud.message("Stance: %s" % ["Aggressive", "Defensive", "Hold fire"][s], "info")


static func next_stance(units: Array) -> int:
	var count := [0, 0, 0]
	for u in units:
		if u.has_weapons():
			count[u.stance] += 1
	if count[0] + count[1] + count[2] == 0:
		return -1
	var cur := 0
	for i in 3:
		if count[i] > count[cur]:
			cur = i
	return (cur + 1) % 3


func set_stance(s: int) -> void:
	var ids := selected_ids_of(selected_units())
	if not ids.is_empty():
		match_.issue({"type": "stance", "units": ids, "stance": s})
		match_.audio.play("ack")


func centre_on_selection() -> void:
	var es := selected_entities()
	if es.is_empty():
		return
	var c := Vector2.ZERO
	for e in es:
		c += e.pos
	cam.focus(c / es.size())
