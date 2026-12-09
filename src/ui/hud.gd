class_name Hud
extends CanvasLayer
## The player's interface: resources and power, personnel, game time and
## speed; notifications; minimap; selection panel; contextual command card
## (orders, construction, production); the engineering panel; intelligence
## overlays (geology, power, personnel); pause menu and end screen.

var match_: Match
var root: Control
var overlay: WorldOverlay
var minimap: Minimap
var markers: Array = []     ## {p, c, t} order confirmations
var alerts: Array = []      ## {p, t} attack pings
var overlay_mode := ""
var _top: Label
var _top_power: Label
var _top_pers: Label
var _top_eng: Label
var _top_rare: Button
var _rare_panel: PanelContainer
var _rare_text: RichTextLabel
var _rare_sig := ""
var _survey_tip_shown := false
var _pave_choice: PanelContainer
var _top_time: Label
var _power_bar: ProgressBar
var _notes: VBoxContainer
var _sel_panel: PanelContainer
var _sel_text: RichTextLabel
var _sel_icons: HFlowContainer
var _cmd_grid: GridContainer
var _cmd_sig := ""
var _sel_sig := ""
var _eng_panel: PanelContainer
var _eng_list: VBoxContainer
var _eng_sig := ""
var _menu: PanelContainer
var _end: PanelContainer
var _hint: Label
var _overlay_btns := {}
var _refresh_t := 0.0
var _overlay_t := 0.0
var _icons := {}
var _resolver: AssetResolver
var objectives := Objectives.new()
var _obj_panel: PanelContainer
var _obj_title: Label
var _obj_text: RichTextLabel
var _obj_list: RichTextLabel
var _obj_t := 0.0
var _obj_expanded := false
var _help: PanelContainer
var _reticle: Control              ## keyboard-only test mode: fixed aim point
var _focus_tip: PanelContainer     ## keyboard-only test mode: what the focused button does
var _focus_tip_text: Label
var _kb_check: CheckButton
var _kb_sens: HSlider
var _hint_mode := ""


func setup(m: Match) -> void:
	match_ = m
	_resolver = AssetResolver.shared()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	overlay = WorldOverlay.new()
	overlay.setup(m)
	root.add_child(overlay)
	_build_top()
	_build_notes()
	_build_bottom()
	_build_engineering()
	_build_rare_guide()
	_build_objectives()
	_build_help()
	_build_menu()
	_hint = UiTheme.label("", 15, UiTheme.AMBER)
	# Mode hint: centred just above the bottom panel, clear of the message log.
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 0
	_hint.offset_right = 0
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = -264
	_hint.offset_bottom = -238
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0, 0, 0, 0.55)
	hs.content_margin_left = 10
	hs.content_margin_right = 10
	_hint.add_theme_stylebox_override("normal", hs)
	_hint.visible = false
	root.add_child(_hint)
	_build_keyboard_aids()
	m.controller.selection_changed.connect(_on_selection)
	apply_keyboard_mode()


# --- layout ---------------------------------------------------------------------------

func _build_top() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 34
	root.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	bar.add_child(h)
	var title := UiTheme.label("BASTION", 16, UiTheme.AMBER)
	h.add_child(title)
	_top = UiTheme.label("", 15)
	_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_top.tooltip_text = "Ore: common minerals. Pays for structures, vehicles and research. Harvesters bring it to refineries."
	h.add_child(_top)
	# Rare earths: a button so hovering explains and clicking opens the guide (#006).
	_top_rare = Button.new()
	_top_rare.flat = true
	_top_rare.focus_mode = Control.FOCUS_NONE
	_focusable(_top_rare)
	_top_rare.add_theme_font_size_override("font_size", 15)
	_top_rare.pressed.connect(toggle_rare_guide)
	h.add_child(_top_rare)
	var pv := HBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_top_power = UiTheme.label("", 15)
	_top_power.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_power.tooltip_text = ("Power demand / generation. Build Power Plants when demand nears generation.\n" +
		"Short of power, defences are supplied first and industry slows. Outside the heartland,\npower only reaches Defence Nodes through pylon lines (F3).")
	pv.add_child(_top_power)
	_power_bar = ProgressBar.new()
	_power_bar.custom_minimum_size = Vector2(90, 12)
	_power_bar.show_percentage = false
	_power_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_child(_power_bar)
	h.add_child(pv)
	_top_pers = UiTheme.label("", 15)
	_top_pers.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_pers.tooltip_text = ("Structures need crews. Crews gain experience while working (a modest bonus);\n" +
		"casualties lose their experience and the reserve refills posts. New personnel arrive over time. F4: overlay.")
	h.add_child(_top_pers)
	_top_eng = UiTheme.label("", 14, UiTheme.CYAN)
	_top_eng.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_eng.clip_text = true
	h.add_child(_top_eng)
	for o in [["geology", "Geology F2"], ["power", "Power F3"], ["personnel", "Personnel F4"]]:
		var b := Button.new()
		b.text = o[1]
		b.toggle_mode = true
		_focusable(b)
		var mode: String = o[0]
		b.pressed.connect(func(): set_overlay("" if overlay_mode == mode else mode))
		h.add_child(b)
		_overlay_btns[mode] = b
	var eb := Button.new()
	eb.text = "Engineering T"
	_focusable(eb)
	eb.pressed.connect(toggle_research)
	h.add_child(eb)
	_top_time = UiTheme.label("", 15)
	h.add_child(_top_time)
	var mb := Button.new()
	mb.text = "Menu"
	_focusable(mb)
	mb.pressed.connect(toggle_menu)
	h.add_child(mb)


func _build_notes() -> void:
	_notes = VBoxContainer.new()
	_notes.position = Vector2(10, 44)
	_notes.custom_minimum_size = Vector2(430, 0)
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_notes)


func _build_bottom() -> void:
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -230
	bottom.add_theme_constant_override("separation", 4)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var mp := PanelContainer.new()
	mp.custom_minimum_size = Vector2(230, 230)
	bottom.add_child(mp)
	minimap = Minimap.new()
	minimap.setup(match_)
	minimap.custom_minimum_size = Vector2(218, 218)
	mp.add_child(minimap)
	_sel_panel = PanelContainer.new()
	_sel_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_sel_panel)
	var sv := VBoxContainer.new()
	_sel_panel.add_child(sv)
	_sel_icons = HFlowContainer.new()
	sv.add_child(_sel_icons)
	_sel_text = RichTextLabel.new()
	_sel_text.bbcode_enabled = true
	_sel_text.fit_content = false
	_sel_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sel_text.scroll_active = false
	_sel_text.add_theme_font_size_override("normal_font_size", 14)
	_sel_text.add_theme_font_size_override("bold_font_size", 16)
	sv.add_child(_sel_text)
	var cp := PanelContainer.new()
	cp.custom_minimum_size = Vector2(420, 230)
	bottom.add_child(cp)
	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 5
	_cmd_grid.add_theme_constant_override("h_separation", 4)
	_cmd_grid.add_theme_constant_override("v_separation", 4)
	cp.add_child(_cmd_grid)


# --- rare-earth guide (Operation 002 #006) ------------------------------------------

func _build_rare_guide() -> void:
	_rare_panel = PanelContainer.new()
	_rare_panel.position = Vector2(160, 42)
	_rare_panel.custom_minimum_size = Vector2(520, 0)
	_rare_panel.visible = false
	root.add_child(_rare_panel)
	var v := VBoxContainer.new()
	_rare_panel.add_child(v)
	_rare_text = RichTextLabel.new()
	_rare_text.bbcode_enabled = true
	_rare_text.fit_content = true
	_rare_text.scroll_active = false
	_rare_text.custom_minimum_size = Vector2(500, 0)
	_rare_text.add_theme_font_size_override("normal_font_size", 14)
	_rare_text.add_theme_font_size_override("bold_font_size", 15)
	v.add_child(_rare_text)
	var row := HBoxContainer.new()
	v.add_child(row)
	var geo := Button.new()
	geo.text = "Geology overlay F2"
	_focusable(geo)
	geo.pressed.connect(func(): toggle_overlay("geology"))
	row.add_child(geo)
	var eng := Button.new()
	eng.text = "Engineering T"
	_focusable(eng)
	eng.pressed.connect(toggle_research)
	row.add_child(eng)
	var close := Button.new()
	close.text = "Close"
	_focusable(close)
	close.pressed.connect(toggle_rare_guide)
	row.add_child(close)


# --- paving choice (Operation 002 #010) ----------------------------------------------

## A closed outline was recognised: offer Fill Area or outline only.
func show_pave_choice(fill_n: int, line_n: int, on_fill: Callable, on_line: Callable, on_cancel: Callable) -> void:
	hide_pave_choice()
	_pave_choice = PanelContainer.new()
	_pave_choice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pave_choice.position = Vector2(-260, 90)
	_pave_choice.custom_minimum_size = Vector2(520, 0)
	root.add_child(_pave_choice)
	var v := VBoxContainer.new()
	_pave_choice.add_child(v)
	v.add_child(UiTheme.label("Enclosed outline recognised", 16, UiTheme.AMBER))
	var row := HBoxContainer.new()
	v.add_child(row)
	var made: Array = []
	for c in [["Fill Area — %d tiles, %s" % [fill_n, UiTheme.fmt_cost(Paving.cost_of(fill_n))], on_fill, fill_n > 0],
			["Outline only — %d tiles, %s" % [line_n, UiTheme.fmt_cost(Paving.cost_of(line_n))], on_line, line_n > 0],
			["Cancel", on_cancel, true]]:
		var b := Button.new()
		b.text = c[0]
		b.disabled = not c[2]
		_focusable(b)
		b.pressed.connect(c[1])
		row.add_child(b)
		made.append(b)
	if KeyboardMode.enabled and not made[0].disabled:
		made[0].call_deferred("grab_focus")


func hide_pave_choice() -> void:
	if _pave_choice != null:
		_pave_choice.queue_free()
		_pave_choice = null


func toggle_rare_guide() -> void:
	_rare_panel.visible = not _rare_panel.visible
	_rare_sig = ""
	_refresh_rare_guide()


func rare_guide_open() -> bool:
	return _rare_panel.visible


func _refresh_rare_guide() -> void:
	var w := match_.world
	var pl := match_.player
	var steps := RareEarthGuide.steps(w, pl)
	var sig := ""
	for st in steps:
		sig += "%s%s|" % [st.done, st.hint]
	if sig == _rare_sig:
		return
	_rare_sig = sig
	_top_rare.tooltip_text = RareEarthGuide.summary(w, pl)
	var done_all := RareEarthGuide.next_step(w, pl).is_empty()
	_top_rare.add_theme_color_override("font_color", UiTheme.GOOD if done_all else UiTheme.CYAN)
	var t := "[b][color=#%s]Rare earths — how to obtain them[/color][/b]\n" % _hex(UiTheme.AMBER)
	t += "[color=#9a9580]The advanced mineral. Needed by Composite Armour and later programmes, Heavy Tanks, Mechs and Gunships. Deposits are hidden until a survey aircraft finds them.[/color]\n\n"
	var first := true
	var i := 1
	for st in steps:
		if st.done:
			t += "[color=#%s]✔ %d. %s[/color]\n" % [_hex(UiTheme.GOOD), i, st.label]
		elif first:
			t += "[color=#%s]▶ %d. %s[/color]\n     %s\n" % [_hex(UiTheme.AMBER), i, st.label, st.hint]
			first = false
		else:
			t += "[color=#8a8578]✘ %d. %s[/color]\n" % [i, st.label]
		i += 1
	if done_all:
		t += "\n[color=#%s]The chain is complete. Keep the rare-earth deposit and its harvest route defended.[/color]" % _hex(UiTheme.GOOD)
	_rare_text.text = t


func _build_engineering() -> void:
	_eng_panel = PanelContainer.new()
	_eng_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_eng_panel.position = Vector2(-560, -320)
	_eng_panel.custom_minimum_size = Vector2(540, 0)
	_eng_panel.visible = false
	root.add_child(_eng_panel)
	var v := VBoxContainer.new()
	_eng_panel.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := UiTheme.label("ENGINEERING", 17, UiTheme.AMBER)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var x := Button.new()
	x.text = "Close"
	_focusable(x)
	x.pressed.connect(toggle_research)
	h.add_child(x)
	v.add_child(UiTheme.label("Knowledge comes from research institutes; programmes also consume\nmaterials. Rare-earth programmes need rare earths in stock to progress.", 12, UiTheme.DIM))
	_eng_list = VBoxContainer.new()
	v.add_child(_eng_list)


func _build_menu() -> void:
	_menu = _modal("PAUSED", [
		["Resume", toggle_menu],
		["Save game  (F5)", func(): if match_.save(): _refresh_menu_info()],
		["Load saved game  (F9)", func(): match_.request_load()],
		["Help and controls  (F1)", func(): toggle_menu(); toggle_help()],
		["Restart skirmish", func(): match_.finished.emit("restart")],
		["Quit to title", func(): match_.finished.emit("menu")],
	])
	_add_settings(_menu.get_child(0))
	_end = _modal("", [
		["Continue watching", func(): _end.visible = false],
		["New skirmish", func(): match_.finished.emit("restart")],
		["Quit to title", func(): match_.finished.emit("menu")],
	])


func _modal(title: String, buttons: Array) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(380, 0)
	p.position = Vector2(-190, -150)
	p.visible = false
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var l := UiTheme.label(title, 24, UiTheme.AMBER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.name = "Title"
	v.add_child(l)
	var info := RichTextLabel.new()
	info.name = "Info"
	info.bbcode_enabled = true
	info.fit_content = true
	info.custom_minimum_size = Vector2(360, 0)
	v.add_child(info)
	for b in buttons:
		var bt := Button.new()
		bt.text = b[0]
		bt.custom_minimum_size = Vector2(0, 36)
		bt.pressed.connect(b[1])
		v.add_child(bt)
	return p


# --- queries from the controller ------------------------------------------------------------

func blocks_point(p: Vector2) -> bool:
	var h := root.get_viewport_rect().size.y
	if p.y < 36 or p.y > h - 230:
		return true
	if _pave_choice != null and _pave_choice.get_global_rect().has_point(p):
		return true
	for c in [_eng_panel, _menu, _end, _obj_panel, _help, _rare_panel]:
		if c.visible and c.get_global_rect().has_point(p):
			return true
	return false


func modal_open() -> bool:
	return _menu.visible or _help.visible


func set_cursor_hint(mode: String) -> void:
	_hint_mode = mode
	var t := ""
	match mode:
		"amove": t = "ATTACK-MOVE: left click a destination or target (right click cancels)"
		"patrol": t = "PATROL: left click the far point (Shift adds waypoints)"
		"guard": t = "GUARD: left click a friendly unit or structure"
		"repair": t = "REPAIR: left click a damaged structure"
		"survey": t = "SURVEY: left click the centre of the area to survey"
		"build": t = "PLACE: left click (Shift keeps placing; drag for wall / pylon lines) — right click cancels"
		"pave":
			var tool := match_.controller.pave_tool
			t = {"area": "PAVE AREA: drag a rectangle (click: one tile)",
				"road": "PAVE ROAD: click points; click the last again or Enter to finish",
				"outline": "PAVE OUTLINE: click corners; close on the first to fill"}[tool]
			t += " · B: tool · right click cancels"
	if KeyboardMode.enabled:
		t = t.replace("drag for", "hold F and move for").replace("left click", "F").replace("right click", "Q")
	_hint.text = t
	_hint.visible = t != ""


func add_marker(p: Vector2, c: Color) -> void:
	markers.append({"p": p, "c": c, "t": 0.0})


func message(text: String, kind: String = "info", pos: Vector2 = Vector2.INF) -> void:
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%s  %s" % [_clock(), text]
	b.focus_mode = Control.FOCUS_NONE
	var c := UiTheme.TEXT
	match kind:
		"attack", "loss", "error", "power": c = UiTheme.BAD
		"discovery", "research": c = UiTheme.CYAN
		"built": c = UiTheme.GOOD
	b.add_theme_color_override("font_color", c)
	b.add_theme_font_size_override("font_size", 14)
	# Dark outline keeps notifications readable over bright sand and at strategic zoom.
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 4)
	b.set_meta("t", 0.0)
	if pos != Vector2.INF:
		b.pressed.connect(func(): match_.cam.focus(pos))
		b.tooltip_text = "Click to view"
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes.add_child(b)
	while _notes.get_child_count() > 7:
		_notes.get_child(0).free()


func _clock() -> String:
	var t := int(match_.world.time)
	return "%02d:%02d" % [t / 60, t % 60]


func handle_event(ev: Dictionary) -> void:
	var pl := match_.player
	match ev.type:
		"notify":
			if ev.army == pl:
				message(ev.text, ev.kind, ev.pos)
				if ev.kind == "attack" and ev.pos != Vector2.INF:
					alerts.append({"p": ev.pos, "t": 0.0})
		"discovered":
			if ev.army == pl:
				_overlay_t = 0.0
		"produced":
			# First survey aircraft: point at the geology overlay once (#006).
			var u := match_.world.get_entity(int(ev.id)) as SimUnit
			if u != null and u.army == pl and u.type == "survey" and not _survey_tip_shown:
				_survey_tip_shown = true
				message("Survey aircraft airborne: it sweeps for hidden deposits by itself. Press F2 for the geology overlay — warmer readings lead to rare earths.", "discovery", u.pos)


# --- per-frame ----------------------------------------------------------------------------------

func _process(dt: float) -> void:
	for m in markers:
		m.t += dt * 1.5
	markers = markers.filter(func(m): return m.t < 1.0)
	for a in alerts:
		a.t += dt
	alerts = alerts.filter(func(a): return a.t < 4.0)
	for c in _notes.get_children():
		var t: float = c.get_meta("t") + dt
		c.set_meta("t", t)
		c.modulate.a = clampf(1.6 - t / 12.0, 0.0, 1.0)
		if t > 19.0:
			c.queue_free()
	_refresh_t -= dt
	if _refresh_t <= 0.0:
		_refresh_t = 0.2
		_refresh_top()
		_refresh_selection()
		_refresh_commands()
		if _eng_panel.visible:
			_refresh_engineering()
	_obj_t -= dt
	if _obj_t <= 0.0:
		_obj_t = 1.0
		_refresh_objectives()
	if KeyboardMode.enabled:
		_update_focus_tip()
	_overlay_t -= dt
	if overlay_mode != "" and _overlay_t <= 0.0:
		_overlay_t = 1.0
		_update_overlay()


func _refresh_top() -> void:
	var w := match_.world
	var a: Army = w.armies[match_.player]
	_top.text = "ORE %d" % int(a.res.ore)
	_top_rare.text = "RARE EARTHS %d ⓘ" % int(a.res.rare)
	_refresh_rare_guide()
	var surplus := a.power_gen - a.power_use
	_top_power.text = "POWER %d / %d MW" % [int(a.power_use), int(a.power_gen)]
	_top_power.add_theme_color_override("font_color", UiTheme.GOOD if surplus >= 0 else UiTheme.BAD)
	_power_bar.value = clampf(a.power_use / maxf(a.power_gen, 1.0), 0.0, 1.0) * 100.0
	_power_bar.tooltip_text = "Supply to defences %d%%, to industry %d%%" % [int(a.power_def_eff * 100), int(a.power_ind_eff * 100)]
	var crews := w.crew_count(match_.player)
	_top_pers.text = "PERSONNEL %d on duty · %d reserve" % [crews, a.reserves.size()]
	if a.research_queue.is_empty():
		_top_eng.text = "Engineering idle"
	else:
		var t: String = a.research_queue[0]
		var d: Dictionary = Defs.TECHS[t]
		_top_eng.text = "Engineering: %s %d%%%s" % [d.name, int(a.research_progress / d.time * 100.0),
			("  — " + a.research_stalled) if a.research_stalled != "" else ""]
	var spd: float = Match.SPEEDS[match_.speed_i]
	_top_time.text = "%s  %s" % [_clock(), "PAUSED" if match_.paused else "x%.1f" % spd]
	_top_time.add_theme_color_override("font_color", UiTheme.AMBER if match_.paused else UiTheme.TEXT)


func icon(type: String) -> Texture2D:
	if not _icons.has(type):
		_icons[type] = _resolver.get_texture("icons/" + type)
	return _icons[type]


func _on_selection() -> void:
	_sel_sig = ""
	_cmd_sig = ""
	_refresh_t = 0.0


# --- selection panel ---------------------------------------------------------------------------

func _refresh_selection() -> void:
	var ents: Array = match_.controller.selected_entities()
	var sig := ""
	for e in ents:
		sig += "%d," % e.id
	if sig != _sel_sig:
		_sel_sig = sig
		var fi := _focused_index(_sel_icons)
		for c in _sel_icons.get_children():
			c.queue_free()
		var made: Array = []
		if ents.size() > 1:
			var counts := {}
			for e in ents:
				counts[e.type] = counts.get(e.type, 0) + 1
			for t in counts:
				var b := Button.new()
				b.icon = icon(t)
				b.expand_icon = true
				b.custom_minimum_size = Vector2(56, 56)
				b.text = "%d" % counts[t]
				b.tooltip_text = _name_of(t)
				_focusable(b)
				var tt: String = t
				b.pressed.connect(func(): _select_type(tt))
				_sel_icons.add_child(b)
				made.append(b)
		_restore_focus(made, fi)
	if ents.is_empty() and KeyboardMode.enabled:
		_sel_text.text = "[color=#9a9580]No selection. F selects at the aim point (hold F and move to box-select; double-tap F or Ctrl+F: same type).\nQ orders at the aim point. Tab: command card and panels. Space pauses.[/color]"
	elif ents.is_empty():
		_sel_text.text = "[color=#9a9580]No selection. Drag to select units; click structures to manage them.\nRight click to order. Space pauses (orders can still be given).[/color]"
	elif ents.size() == 1:
		_sel_text.text = _describe(ents[0])
	else:
		_sel_text.text = "[b]%d selected[/b]   %s" % [ents.size(), _group_summary(ents)]


func _select_type(t: String) -> void:
	var ids: Array = []
	for e in match_.controller.selected_entities():
		if e.type == t:
			ids.append(e.id)
	match_.controller.set_selection(ids)


func _name_of(t: String) -> String:
	if Defs.UNITS.has(t):
		return Defs.UNITS[t].name
	if Defs.BUILDINGS.has(t):
		return Defs.BUILDINGS[t].name
	return t


func _group_summary(ents: Array) -> String:
	var hp := 0.0
	var mhp := 0.0
	for e in ents:
		hp += e.hp
		mhp += e.max_hp
	var st := _stance_of(ents)
	return "Integrity %d%%   Stance: %s" % [int(hp / maxf(mhp, 1) * 100), st]


func _stance_of(ents: Array) -> String:
	var names := ["Aggressive", "Defensive", "Hold fire"]
	var s := -1
	for e in ents:
		if e is SimUnit and e.has_weapons():
			if s == -1:
				s = e.stance
			elif s != e.stance:
				return "Mixed"
	return names[s] if s >= 0 else "—"


func _hex(c: Color) -> String:
	return c.to_html(false)


func _describe(e: SimEntity) -> String:
	var w := match_.world
	var own := e.army == match_.player
	var s := "[b]%s[/b]   [color=#%s]%s[/color]\n" % [_name_of(e.type), _hex(ViewStyle.team(e.army)), w.armies[e.army].name]
	var hpc := UiTheme.GOOD if e.hp_frac() > 0.6 else (UiTheme.AMBER if e.hp_frac() > 0.3 else UiTheme.BAD)
	s += "Integrity [color=#%s]%d / %d[/color]   Armour: %s\n" % [_hex(hpc), int(e.hp), int(e.max_hp), e.armour]
	if e is SimUnit:
		var u := e as SimUnit
		s += "[color=#9a9580]%s[/color]\n" % u.def.role
		if not own:
			return s
		if u.has_weapons():
			var ranges: Array = []
			for wp in u.weapons:
				ranges.append("%s %.0f" % [wp.def.kind, Combat.weapon_range(w, u, wp, null)])
			s += "Weapons: %s   Stance: %s   Kills: %d\n" % [", ".join(ranges), _stance_of([u]), u.kills]
		if u.is_harvester():
			var states := ["seeking a deposit", "driving to deposit", "extracting", "returning to refinery", "unloading", "waiting"]
			s += "Cargo: %d %s   %s\n" % [int(u.cargo), "rare earths" if u.cargo_type == "rare" else "ore", states[clampi(u.h_state, 0, 5)]]
			if u.h_manual_deposit >= 0:
				var md: Deposit = w.map.deposits[u.h_manual_deposit]
				var paused := w.time < float(u.h_avoid.get(md.id, 0.0))
				s += "[color=#%s]Assigned to %s deposit #%d[/color] (richness %d%%)%s — right click another deposit to change, Auto-harvest to clear\n" % [
					_hex(UiTheme.CYAN), "rare-earth" if md.type == "rare" else "ore", md.id, int(md.richness() * 100),
					" · paused after enemy fire" if paused else ""]
			elif u.h_deposit >= 0:
				var d: Deposit = w.map.deposits[u.h_deposit]
				s += "Automatic: nearest suitable deposit (#%d, richness %d%%) — right click a deposit to assign\n" % [d.id, int(d.richness() * 100)]
		if u.type == "survey":
			s += "Auto-survey: %s   Scan radius %.0f\n" % ["on" if u.auto_survey else "off", Survey.scan_radius(w.armies[u.army])]
			s += "[color=#%s]Finds hidden rare-earth deposits. Auto-survey sweeps the least-known regions by itself; V surveys a chosen area. Press F2 (geology overlay): warmer readings mean a deposit is near. Escort it — it is unarmed.[/color]\n" % _hex(UiTheme.CYAN)
		var o := u.current_order()
		if u.is_constructor():
			s += "Auto Assist: %s\n" % ("[color=#%s]ON[/color]%s" % [_hex(UiTheme.GOOD), " (working automatically)" if o.get("auto", false) else ""] if u.auto_assist else "OFF — explicit orders only")
		if o.get("t", "") == "pave":
			var j := Paving.job(w, int(o.job))
			if not j.is_empty():
				s += "[color=#%s]Paving[/color] %d / %d tiles (%d constructors)\n" % [_hex(UiTheme.CYAN), int(j.done), int(j.total), Paving.workers(w, j)]
		if o.get("t", "") == "assist":
			var fb := w.get_entity(int(o.id)) as SimBuilding
			if fb != null:
				s += "[color=#%s]Assisting %s[/color] — %s\n" % [_hex(UiTheme.AMBER), fb.def.name,
					"welding (+%d%% speed)" % int(Defs.FACTORY_ASSIST_RATE * 100) if u.work_id == fb.id
					else ("standing by: production idle" if fb.queue.is_empty() else ("standing by: " + fb.stalled if fb.stalled != "" else "moving into position"))]
		s += "Orders: %s%s" % [o.get("t", "hold position" if u.hold else "idle"), (" (+%d queued)" % (u.orders.size() - 1)) if u.orders.size() > 1 else ""]
		return s
	var b := e as SimBuilding
	s += "[color=#9a9580]%s[/color]\n" % b.def.role
	if not own:
		return s
	if not b.built:
		s += "Under construction %d%%\n" % int(b.progress * 100)
		return s
	var pw: float = b.def.power
	if pw > 0:
		s += "Generating %d MW (crew efficiency %d%%)\n" % [int(pw * (0.4 + 0.6 * b.staff_eff()) * (1.0 + b.xp_bonus())), int(b.staff_eff() * 100)]
	elif pw < 0:
		var pc := UiTheme.GOOD if b.power_eff > 0.95 else (UiTheme.AMBER if b.power_eff > 0.05 else UiTheme.BAD)
		var st := "connected" if b.connected else "NOT CONNECTED"
		s += "Power: [color=#%s]%d%% supplied[/color] (%d MW, %s)\n" % [_hex(pc), int(b.power_eff * 100), int(-pw), st]
	if b.staff_required() > 0:
		var xp := b.avg_xp()
		s += "Crew %d / %d   %s (avg %d XP, +%d%%)   Efficiency %d%%\n" % [b.crew.size(), b.staff_required(),
			Defs.level_name(xp), int(xp), int(b.xp_bonus() * 100), int(b.efficiency() * 100)]
	if b.type == "node":
		s += "Defence zone radius %d tiles\n" % Defs.NODE_ZONE_RADIUS
	if b.type == "refinery" and b.unloader >= 0:
		s += "Receiving a harvester load\n"
	if not b.queue.is_empty():
		var q: Array = []
		for t in b.queue:
			q.append(_name_of(t))
		var head: String = b.queue[0]
		s += "Producing %s %d%%%s\nQueue: %s%s\n" % [_name_of(head), int(b.prod_progress * 100.0),
			("  — " + b.stalled) if b.stalled != "" else "", ", ".join(q), "  (repeat)" if b.repeat else ""]
	elif b.stalled != "":
		s += "[color=#ff5a48]%s[/color]\n" % b.stalled
	if b.def.has("produces"):
		var helpers := _assisting_constructors(b)
		if not helpers.is_empty():
			s += "[color=#%s]Assisted by %d constructor%s[/color] — %s\n" % [_hex(UiTheme.AMBER), helpers.size(), "" if helpers.size() == 1 else "s",
				"production speed ×%.1f (same total cost, faster drain)" % Production.speed_mult(b.assist_n) if b.assist_n > 0 else "standing by"]
		else:
			s += "[color=#9a9580]Right click with constructors selected to assist production.[/color]\n"
	return s


func _assisting_constructors(b: SimBuilding) -> Array:
	var out: Array = []
	for u in match_.world.army_units(b.army, "constructor"):
		if not u.orders.is_empty() and u.orders[0].t == "assist" and int(u.orders[0].id) == b.id:
			out.append(u)
	return out


# --- command card ----------------------------------------------------------------------------

func _refresh_commands() -> void:
	var ctl := match_.controller
	var ents: Array = ctl.selected_entities()
	var w := match_.world
	var pl := match_.player
	var a: Army = w.armies[pl]
	var cmds: Array = []   # [label, icon type or "", tooltip, enabled, callable, key]
	var units: Array = ctl.selected_units()
	if not units.is_empty():
		var armed := false
		var cons := false
		var survey := false
		for u in units:
			armed = armed or u.has_weapons()
			cons = cons or u.is_constructor()
			survey = survey or u.type == "survey"
		cmds.append(["Select type Z", "", "Select every unit of the selected type(s) across the battlefield.\nShift+Z adds them to the selection.", true, func(): ctl.select_all_of_type()])
		if units.any(func(u): return not u.is_constructor() and not u.is_harvester()):
			cmds.append(["Formation N\n" + Formation.SHAPE_NAMES[ctl.formation_shape], "", "Right drag to place the selection in formation: the drag sets the front's width and facing (preview shown).\nClick or press N to cycle Line → Column → Wedge → Block.\nA plain right click keeps the automatic group formation.", true, func(): ctl.cycle_formation()])
		cmds.append(["Stop S", "", "Cancel all orders.", true, func(): match_.issue({"type": "stop", "units": ctl.selected_ids_of(ctl.selected_units())})])
		cmds.append(["Hold H", "", "Hold position: engage only what comes into range.", true, func(): match_.issue({"type": "hold", "units": ctl.selected_ids_of(ctl.selected_units())})])
		cmds.append(["Patrol P", "", "Patrol between here and a point (Shift adds waypoints).", true, func(): ctl.set_mode("patrol")])
		cmds.append(["Guard G", "", "Escort and protect a friendly unit or structure.", true, func(): ctl.set_mode("guard")])
		if armed:
			cmds.append(["Attack-move A", "", "Move, engaging enemies met on the way.", true, func(): ctl.set_mode("amove")])
			var st := _stance_of(units)
			cmds.append(["Stance X\n" + st, "", "Active stance: %s. Click or press X to cycle:\nAggressive — engage and pursue enemies in sight.\nDefensive — engage in range, return to post.\nHold fire — never open fire.\nHold position (H) is a separate command." % st,
				true, func(): ctl.cycle_stance()])
		var harv: Array = units.filter(func(u): return u.is_harvester())
		if not harv.is_empty():
			var assigned := harv.any(func(u): return u.h_manual_deposit >= 0)
			cmds.append(["Auto-harvest", "", "Clear the deposit assignment: harvest the nearest suitable deposit automatically.\nRight click a known deposit to assign harvesters to it permanently.", assigned,
				func(): match_.issue({"type": "harvest_auto", "units": ctl.selected_ids_of(ctl.selected_units())})])
		if survey:
			cmds.append(["Survey V", "", "Survey a 40×40 area for mineral signatures.", true, func(): ctl.set_mode("survey")])
			cmds.append(["Geology F2", "", "Geology overlay: survey readings. Warmer areas lead to hidden rare-earth deposits.", true, func(): toggle_overlay("geology")])
			var on := false
			for u in units:
				on = on or u.auto_survey
			cmds.append(["Auto-survey " + ("ON" if on else "OFF"), "", "Systematically survey the least-known regions.", true,
				func(): match_.issue({"type": "auto_survey", "units": ctl.selected_ids_of(ctl.selected_units()), "on": not on})])
		if cons:
			cmds.append(["Repair R", "", "Repair a damaged structure.", true, func(): ctl.set_mode("repair")])
			cmds.append(["Pave B " + ({"area": "Area", "road": "Road", "outline": "Outline"}[ctl.pave_tool] if ctl.mode == "pave" else ""), "",
				"Ground preparation: concrete paving for roads, courtyards and organised complexes.\nGround vehicles drive %d%% faster on paving and prefer it when pathing.\nB / click again: Area → Road → Outline. Cost %s per tile; constructors lay the whole blueprint automatically." % [int((Defs.PAVE_SPEED_MULT - 1.0) * 100), UiTheme.fmt_cost(Defs.PAVE_COST)],
				true, func(): ctl.begin_pave()])
			var cu: Array = units.filter(func(u): return u.is_constructor())
			var aa := cu.any(func(u): return u.auto_assist)
			cmds.append(["Auto Assist " + ("ON" if aa else "OFF"), "",
				"Auto Assist %s. When on, idle constructors join committed construction, paving blueprints and producing factories near them (in that order), share the work and resume when free — but only while ore stays above %d.\nWhen off they execute explicit orders only. Manual orders always come first." % ["ON" if aa else "OFF", int(Defs.AUTO_ASSIST_RESERVE.ore)],
				true, func(): match_.issue({"type": "auto_assist", "units": ctl.selected_ids_of(cu), "on": not aa})])
			for t in Defs.BUILD_MENU:
				var d: Dictionary = Defs.BUILDINGS[t]
				var ok := a.has_tech(d.tech)
				var tip := "%s\n%s\nCost: %s   Build time %ds\nPower %+d MW   Crew %d\nPlacement: %s" % [d.name, d.role, UiTheme.fmt_cost(d.cost),
					int(d.time), int(d.power), int(d.staff), ["Heartland only", "Heartland or Defence Node zone", "Anywhere explored"][int(d.zone)]]
				if not ok:
					tip += "\nRequires %s" % Defs.TECHS[d.tech].name
				var tt: String = t
				cmds.append(["", t, tip, ok, func(): ctl.begin_build(tt)])
	elif ents.size() == 1 and ents[0] is SimBuilding and ents[0].army == pl and ents[0].built:
		var b: SimBuilding = ents[0]
		for t in b.def.get("produces", []):
			var d: Dictionary = Defs.UNITS[t]
			var why := Production.can_produce(w, b, t)
			var n := b.queue.count(t)
			var tip := "%s\n%s\nCost: %s   Build time %ds" % [d.name, d.role, UiTheme.fmt_cost(d.cost), int(d.time)]
			if why != "":
				tip += "\n" + why
			var rh := RareEarthGuide.shortage_hint(w, pl, float(d.cost.rare))
			if rh != "":
				tip += "\n" + rh
			tip += "\nLeft click: queue   Right click: remove"
			var tt: String = t
			var bid := b.id
			cmds.append([("%d" % n) if n > 0 else "", t, tip, why == "", func(): match_.issue({"type": "produce", "building": bid, "unit": tt}),
				func(): _cancel_one(bid, tt)])
		if b.def.has("produces"):
			var bid := b.id
			var rep := b.repeat
			cmds.append(["Repeat " + ("ON" if rep else "OFF"), "", "Re-queue each finished unit (continuous production).", true,
				func(): match_.issue({"type": "repeat", "building": bid, "on": not rep})])
		if b.type == "research":
			cmds.append(["Engineering T", "", "Open the engineering programme.", true, toggle_research])
	var sig := ""
	for c in cmds:
		sig += "%s|%s|%s|%s;" % [c[0], c[1], c[3], c[2].length()]
	if sig == _cmd_sig:
		return
	_cmd_sig = sig
	var fi := _focused_index(_cmd_grid)
	for c in _cmd_grid.get_children():
		c.queue_free()
	var made: Array = []
	# Fit the card: 5 columns of 60 px rows, tighter when there are more buttons.
	var cols := 5 if cmds.size() <= 15 else (6 if cmds.size() <= 18 else 7)
	var rows := maxi(1, ceili(float(cmds.size()) / cols))
	_cmd_grid.columns = cols
	var bsize := Vector2(floorf((408.0 - 4.0 * (cols - 1)) / cols), minf(60.0, floorf((222.0 - 4.0 * (rows - 1)) / rows)))
	for c in cmds:
		var bt := Button.new()
		bt.custom_minimum_size = bsize
		_focusable(bt)
		bt.tooltip_text = c[2]
		bt.disabled = not c[3]
		bt.clip_text = true
		if c[1] != "":
			bt.icon = icon(c[1])
			bt.expand_icon = true
			bt.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bt.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			bt.text = c[0]
			bt.add_theme_font_size_override("font_size", 16)
			bt.add_theme_color_override("font_color", UiTheme.AMBER)
		else:
			bt.text = c[0]
			bt.add_theme_font_size_override("font_size", 12)
			bt.autowrap_mode = TextServer.AUTOWRAP_WORD
		bt.pressed.connect(c[4])
		if c.size() > 5:
			var right: Callable = c[5]
			bt.set_meta("secondary", right)   # Q on the focused button (keyboard-only test mode)
			bt.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					right.call())
		_cmd_grid.add_child(bt)
		made.append(bt)
	_restore_focus(made, fi)


func _cancel_one(bid: int, t: String) -> void:
	var b := match_.world.get_entity(bid) as SimBuilding
	if b == null:
		return
	for i in range(b.queue.size() - 1, -1, -1):
		if b.queue[i] == t:
			match_.issue({"type": "cancel_produce", "building": bid, "index": i})
			return


# --- engineering ----------------------------------------------------------------------------------

func toggle_research() -> void:
	_eng_panel.visible = not _eng_panel.visible
	_eng_sig = ""
	if _eng_panel.visible:
		_refresh_engineering()
		if KeyboardMode.enabled:
			_focus_in(_eng_list)


func _refresh_engineering() -> void:
	var w := match_.world
	var pl := match_.player
	var a: Army = w.armies[pl]
	var rate := Research.rate(match_.world, a)
	var rows: Array = []
	for t in Defs.TECH_ORDER:
		var d: Dictionary = Defs.TECHS[t]
		var status := ""
		var enabled := false
		if a.has_tech(t):
			status = "COMPLETE"
		elif a.research_queue.has(t):
			var i := a.research_queue.find(t)
			status = "IN PROGRESS %d%%" % int(a.research_progress * 100.0) if i == 0 else "QUEUED #%d" % (i + 1)
			enabled = true
		elif Research.available(a, t):
			status = "AVAILABLE"
			enabled = true
		else:
			var req: Array = []
			for r in d.requires:
				if not a.has_tech(r):
					req.append(Defs.TECHS[r].name)
			status = "Requires " + ", ".join(req)
		if not a.has_tech(t) and float(d.cost.rare) > float(a.res.rare) and not RareEarthGuide.next_step(w, pl).is_empty():
			status += " · needs rare earths ⓘ"
		rows.append([t, d, status, enabled])
	var sig := "%d|" % int(rate * 10)
	for r in rows:
		sig += r[2] + ";"
	sig += a.research_stalled
	if sig == _eng_sig:
		return
	_eng_sig = sig
	var fi := _focused_index(_eng_list)
	for c in _eng_list.get_children():
		c.queue_free()
	var made: Array = []
	var head := "Research capacity: %.1f (institutes × staff × power)" % rate
	if rate <= 0.0:
		head = "No working Research Institute: build one in the heartland."
	_eng_list.add_child(UiTheme.label(head, 13, UiTheme.AMBER if rate > 0 else UiTheme.BAD))
	if a.research_stalled != "":
		_eng_list.add_child(UiTheme.label("Stalled: " + a.research_stalled, 13, UiTheme.BAD))
		if a.research_stalled.contains("rare"):
			var gb := Button.new()
			gb.text = "How do I get rare earths?"
			_focusable(gb)
			gb.pressed.connect(toggle_rare_guide)
			_eng_list.add_child(gb)
	for r in rows:
		var t: String = r[0]
		var d: Dictionary = r[1]
		var bt := Button.new()
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_focusable(bt)
		bt.custom_minimum_size = Vector2(0, 40)
		var queued: bool = a.research_queue.has(t)
		bt.text = "%s   [%s]\n    %s · %ds — %s" % [d.name, r[2], UiTheme.fmt_cost(d.cost), int(d.time), d.unlocks]
		bt.add_theme_font_size_override("font_size", 12)
		bt.disabled = not r[3]
		if a.has_tech(t):
			bt.add_theme_color_override("font_disabled_color", UiTheme.GOOD)
		bt.tooltip_text = "Click to %s." % ("cancel (materials spent are lost)" if queued else "queue this programme")
		var rh := RareEarthGuide.shortage_hint(w, pl, float(d.cost.rare)) if not a.has_tech(t) else ""
		if rh != "":
			bt.tooltip_text += "\n" + rh
		bt.pressed.connect(func():
			if queued:
				match_.issue({"type": "cancel_research", "tech": t})
			else:
				match_.issue({"type": "research", "tech": t})
			_eng_sig = "")
		_eng_list.add_child(bt)
		made.append(bt)
	_restore_focus(made, fi)


# --- overlays ----------------------------------------------------------------------------------------

## Same key again switches the overlay off.
func toggle_overlay(mode: String) -> void:
	set_overlay("" if overlay_mode == mode else mode)


func set_overlay(mode: String) -> void:
	overlay_mode = mode
	for k in _overlay_btns:
		_overlay_btns[k].button_pressed = k == mode
	overlay.show_personnel = mode == "personnel"
	if mode == "" or mode == "personnel":
		match_.view.terrain.set_overlay(null, 0.0)
	_overlay_t = 0.0


func _update_overlay() -> void:
	var img: Image
	match overlay_mode:
		"geology":
			img = Overlays.geology(match_.world, match_.player)
		"power":
			img = Overlays.power(match_.world, match_.player)
		_:
			return
	match_.view.terrain.set_overlay(img, 0.75)


# --- objectives and help ---------------------------------------------------------

func _build_objectives() -> void:
	_obj_panel = PanelContainer.new()
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_obj_panel.offset_left = -360
	_obj_panel.offset_right = -8
	_obj_panel.offset_top = 42
	_obj_panel.modulate = Color(1, 1, 1, 0.94)
	root.add_child(_obj_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_obj_panel.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_obj_title = UiTheme.label("OBJECTIVES", 14, UiTheme.AMBER)
	_obj_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_obj_title)
	var all := Button.new()
	all.text = "All"
	_focusable(all)
	all.tooltip_text = "Show every objective"
	all.pressed.connect(func(): _obj_expanded = not _obj_expanded; _refresh_objectives())
	h.add_child(all)
	var help := Button.new()
	help.text = "Help F1"
	_focusable(help)
	help.pressed.connect(toggle_help)
	h.add_child(help)
	var hide := Button.new()
	hide.text = "–"
	_focusable(hide)
	hide.tooltip_text = "Minimise"
	hide.pressed.connect(func(): _obj_text.visible = not _obj_text.visible; _obj_list.visible = _obj_text.visible and _obj_expanded)
	h.add_child(hide)
	_obj_text = RichTextLabel.new()
	_obj_text.bbcode_enabled = true
	_obj_text.fit_content = true
	_obj_text.scroll_active = false
	_obj_text.custom_minimum_size = Vector2(340, 0)
	_obj_text.add_theme_font_size_override("normal_font_size", 13)
	_obj_text.add_theme_font_size_override("bold_font_size", 14)
	v.add_child(_obj_text)
	_obj_list = RichTextLabel.new()
	_obj_list.bbcode_enabled = true
	_obj_list.fit_content = true
	_obj_list.scroll_active = false
	_obj_list.add_theme_font_size_override("normal_font_size", 12)
	_obj_list.visible = false
	v.add_child(_obj_list)


func _refresh_objectives() -> void:
	for id in objectives.update(match_.world, match_.player):
		for st in Objectives.STEPS:
			if st.id == id:
				message("Objective complete: " + st.title, "built")
				match_.audio.play("built")
	var n := Objectives.STEPS.size()
	_obj_title.text = "OBJECTIVES  %d / %d" % [objectives.count_done(), n]
	var cur := objectives.current()
	if cur.is_empty():
		_obj_text.text = "[b]All objectives complete.[/b]"
	else:
		_obj_text.text = "[b][color=#f0c060]▶ %s[/color][/b]\n[color=#c8c0b0]%s[/color]" % [cur.title, cur.hint]
	_obj_list.visible = _obj_expanded and _obj_text.visible
	if _obj_list.visible:
		var lines: Array = []
		for st in Objectives.STEPS:
			if objectives.done.has(st.id):
				lines.append("[color=#7fc77f]✔ %s[/color]" % st.title)
			elif st == cur:
				lines.append("[color=#f0c060]▶ %s[/color]" % st.title)
			else:
				lines.append("[color=#8a8478]○ %s[/color]" % st.title)
		_obj_list.text = "\n".join(lines)


const HELP_TEXT := """[font_size=22][color=#f0c060]BASTION — field manual[/color][/font_size]

[b][color=#f0c060]Goal[/color][/b]  Destroy the enemy's Industrial Command while keeping yours. The enemy will not attack during the first minutes: use them to build industry and fortify. The [b]Objectives[/b] panel (top right) walks you through a full campaign.

[b][color=#f0c060]Industry[/color][/b]  Construction Vehicles build everything. Industry (power plants, refineries, factories, research, aircraft plant) must stand in your [b]heartland[/b] around the Industrial Command. Watch POWER: when demand exceeds generation, industry slows (defences are supplied first).

[b][color=#f0c060]Economy[/color][/b]  Harvesters mine [b]ore[/b] by themselves and deliver it to refineries. Deposits are compact, very rich strip mines; their yield declines as they are worked but never runs out. [b]Rare earths[/b] are hidden: build a Geological Survey Aircraft (needs Aviation Engineering) and watch the geology overlay (F2) — rising readings lead to a deposit. Click the RARE EARTHS counter for the step-by-step guide.

[b][color=#f0c060]Harvesters[/color][/b]  Several harvesters can share one deposit. Right click a deposit with harvesters selected to [b]assign[/b] them: they keep returning there, even after retreating from danger. [b]Auto-harvest[/b] on their card clears the assignment (nearest known deposit again).

[b][color=#f0c060]Construction support[/color][/b]  Right click a factory or aircraft plant with Construction Vehicles to [b]assist[/b] it: each one speeds production up by half (materials drain faster; the total cost stays the same). [b]Auto Assist[/b] (on by default, card button) sends idle constructors to nearby construction sites first, then paving work, then producing factories, while your ore stays above the reserve.

[b][color=#f0c060]Paving[/color][/b]  Press B with constructors selected: drag an [b]Area[/b], draw a [b]Road[/b] through clicked points (Enter finishes), or click an [b]Outline[/b]; a closed outline offers Fill Area. The preview shows tiles, cost and time; constructors then lay the concrete. Ground vehicles drive faster on paved ground.

[b][color=#f0c060]Power lines and outposts[/color][/b]  Outside the heartland, power only travels along [b]Power Pylons[/b] (at most 12 tiles apart) to [b]Defence Nodes[/b]. A Node lets you build defences around it. Destroying a pylon cuts everything behind it — protect your lines. F3 shows the grid.

[b][color=#f0c060]Defence[/color][/b]  Walls block vehicles. Gun Emplacements kill armour; AA Batteries kill aircraft; Radar sees far. Defences need power and crew. A wall line with guns behind it at a ramp or canyon crossing beats a much larger attack. Artillery outranges guns — answer it with your own armour or gunships.

[b][color=#f0c060]Engineering[/color][/b]  Press T. Programmes give knowledge; building what they unlock still needs materials — Heavy Tanks, Mechs and Gunships cost rare earths for every vehicle.

[b][color=#f0c060]Personnel[/color][/b]  Structures need crews. Crews gain experience while working (up to +15%). Casualties take their experience with them; the reserve refills posts automatically. F4 shows crews.

[b][color=#f0c060]Controls[/color][/b]
Left click / drag: select · Shift: add · Ctrl+click or double click: all of that type on screen
Right click: move / attack / repair / harvest / assist / guard / rally (contextual) · Shift+right click: queue
Right drag: move in formation (drag sets width and facing) · N cycle formation (line / column / wedge / block)
Z select every unit of the selected type(s) on the map · X cycle stance (aggressive → defensive → hold fire)
A attack-move · P patrol · G guard · H hold position · S stop · R repair · V survey area · B pave (constructors)
Ctrl+0–9 assign group · 0–9 select (double tap: centre) · C centre · Home: base
Wheel zoom (all the way out = strategic view) · Arrows / screen edges / middle drag pan · Q/E rotate
Space tactical pause (orders still work) · +/- speed · F2/F3/F4 overlays · T engineering
F5 quick save · F9 quick load · F1 this help · Esc menu
[b]Keyboard-only test mode[/b] (title screen or Esc menu): arrows aim at the screen centre · F / Q act there like left / right click · Ctrl+arrows rotate and zoom · Tab / Shift+Tab / Enter work the interface · Esc steps back · [ / ] sensitivity"""


func _build_help() -> void:
	_help = PanelContainer.new()
	_help.set_anchors_preset(Control.PRESET_CENTER)
	_help.custom_minimum_size = Vector2(860, 600)
	_help.position = Vector2(-430, -320)
	_help.visible = false
	root.add_child(_help)
	var v := VBoxContainer.new()
	_help.add_child(v)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.text = HELP_TEXT
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("normal_font_size", 14)
	t.add_theme_font_size_override("bold_font_size", 15)
	_focusable(t)   # keyboard-only test mode: arrows / Page Up / Page Down scroll it
	v.add_child(t)
	var b := Button.new()
	b.text = "Close (F1)"
	b.custom_minimum_size = Vector2(0, 34)
	b.pressed.connect(toggle_help)
	v.add_child(b)


func help_open() -> bool:
	return _help.visible


func toggle_help() -> void:
	_help.visible = not _help.visible
	if _help.visible and KeyboardMode.enabled:
		_focus_in(_help)
	if _help.visible and not match_.paused:
		match_.toggle_pause()
		_help.set_meta("unpause", true)
	elif not _help.visible and _help.get_meta("unpause", false):
		_help.set_meta("unpause", false)
		if match_.paused:
			match_.toggle_pause()


# --- menus ----------------------------------------------------------------------------------------------

func toggle_menu() -> void:
	_menu.visible = not _menu.visible
	if _menu.visible:
		_refresh_menu_info()
		if KeyboardMode.enabled:
			_focus_in(_menu)
	if _menu.visible and not match_.paused:
		match_.toggle_pause()
		_menu.set_meta("unpause", true)
	elif not _menu.visible and _menu.get_meta("unpause", false):
		_menu.set_meta("unpause", false)
		if match_.paused:
			match_.toggle_pause()


func _refresh_menu_info() -> void:
	var info: RichTextLabel = _menu.find_child("Info", true, false)
	var d := SaveGame.describe()
	info.text = "[center][color=#9a9282]%s[/color][/center]" % ("Saved game: " + d if d != "" else "No saved game yet.")


## HUD state kept in saved games (objective progress).
func save_state() -> Dictionary:
	return {"objectives": objectives.done.duplicate(), "obj_expanded": _obj_expanded}


func restore_state(d: Dictionary) -> void:
	objectives.done = d.get("objectives", {})
	_obj_expanded = d.get("obj_expanded", false)
	_obj_t = 0.0


func game_over(won: bool) -> void:
	var a: Army = match_.world.armies[match_.player]
	var title: Label = _end.find_child("Title", true, false)
	title.text = "VICTORY" if won else "DEFEAT"
	title.add_theme_color_override("font_color", UiTheme.GOOD if won else UiTheme.BAD)
	var info: RichTextLabel = _end.find_child("Info", true, false)
	var st: Dictionary = a.stats
	info.text = ("[center]%s\n\nTime %s\nOre mined %d · Rare earths mined %d\nUnits built %d · lost %d · kills %d\nStructures lost %d · Personnel lost %d\nDeposits discovered %d[/center]" %
		["The enemy's Industrial Command has fallen." if won else "Industrial Command has been destroyed.",
		_clock(), int(st.ore_mined), int(st.rare_mined), st.units_built, st.units_lost, st.kills, st.buildings_lost, st.personnel_lost, st.deposits_found])
	_end.visible = true
	if KeyboardMode.enabled:
		_focus_in(_end)


# --- keyboard-only test mode ------------------------------------------------------------------
# A development and playtesting utility (see KeyboardMode): HUD buttons take
# keyboard focus only while the mode is on, a fixed marker shows the aim point,
# and the focused button's tooltip is shown as text (tooltips need a mouse).

## HUD buttons ignore keyboard focus in the standard profile (Space and Enter
## stay game keys) and take it in keyboard-only test mode.
func _focusable(c: Control) -> void:
	c.focus_mode = Control.FOCUS_ALL if KeyboardMode.enabled else Control.FOCUS_NONE
	c.add_to_group("hud_kb_focus")


func _build_keyboard_aids() -> void:
	_reticle = Control.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.draw.connect(func():
		var c := _reticle.size * 0.5
		var col := Color(1.0, 0.85, 0.4, 0.9)
		_reticle.draw_arc(c, 9.0, 0.0, TAU, 24, col, 1.5)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_reticle.draw_line(c + d * 4.0, c + d * 14.0, col, 1.5))
	_reticle.resized.connect(_reticle.queue_redraw)
	root.add_child(_reticle)
	_focus_tip = PanelContainer.new()
	_focus_tip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_focus_tip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_focus_tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_focus_tip.offset_right = -6
	_focus_tip.offset_bottom = -236
	_focus_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_tip.visible = false
	root.add_child(_focus_tip)
	_focus_tip_text = UiTheme.label("", 13)
	_focus_tip_text.custom_minimum_size = Vector2(420, 0)
	_focus_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_focus_tip.add_child(_focus_tip_text)


## Settings rows in the pause menu (the title screen has the same two).
func _add_settings(v: Control) -> void:
	v.add_child(HSeparator.new())
	_kb_check = CheckButton.new()
	_kb_check.text = "Keyboard-only test mode"
	_kb_check.tooltip_text = "Development utility: play without a mouse (see Help)."
	_kb_check.button_pressed = KeyboardMode.enabled
	_kb_check.toggled.connect(func(on):
		KeyboardMode.set_enabled(on)
		apply_keyboard_mode())
	v.add_child(_kb_check)
	var h := HBoxContainer.new()
	h.add_child(UiTheme.label("Keyboard look sensitivity  ", 14))
	_kb_sens = HSlider.new()
	_kb_sens.min_value = KeyboardMode.SENS_MIN
	_kb_sens.max_value = KeyboardMode.SENS_MAX
	_kb_sens.step = 0.05
	_kb_sens.value = KeyboardMode.sensitivity
	_kb_sens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kb_sens.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kb_sens.value_changed.connect(func(x):
		KeyboardMode.set_sensitivity(x)
		match_.cam.key_sens = KeyboardMode.sensitivity)
	h.add_child(_kb_sens)
	v.add_child(h)


## Applies the current KeyboardMode settings to the camera, the controller's
## aids and the HUD's focusable controls (also when toggled mid-match).
func apply_keyboard_mode() -> void:
	var on := KeyboardMode.enabled
	root.theme = UiTheme.current()
	match_.cam.keyboard = on
	match_.cam.key_sens = KeyboardMode.sensitivity
	_reticle.visible = on
	if not on:
		_focus_tip.visible = false
		var f := _focus_owner()
		if f != null and f.is_in_group("hud_kb_focus"):
			root.get_viewport().gui_release_focus()
	for c in root.find_children("*", "Control", true, false):
		if c.is_in_group("hud_kb_focus"):
			(c as Control).focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	if _kb_check != null:
		_kb_check.set_pressed_no_signal(on)
		_kb_sens.set_value_no_signal(KeyboardMode.sensitivity)
	set_cursor_hint(_hint_mode)
	_sel_sig = ""
	_refresh_t = 0.0


## Tab with nothing focused: the open panel, else the command card, else the
## first HUD control (Shift+Tab: the last one).
func focus_first(backwards := false) -> void:
	var box: Control = root
	for p in [_menu, _end, _help, _eng_panel]:
		if p.visible:
			box = p
			break
	if box == root and _first_focusable(_cmd_grid) != null:
		box = _cmd_grid
	_focus_in(box, backwards)


## Esc with a focused HUD control: close the engineering panel if the focus is
## in it, otherwise just leave the interface (the arrows aim again).
func focus_back() -> void:
	var f := _focus_owner()
	if f != null and _eng_panel.visible and _eng_panel.is_ancestor_of(f):
		toggle_research()
	root.get_viewport().gui_release_focus()


func _focus_in(box: Control, backwards := false) -> void:
	var c := _first_focusable(box, backwards)
	if c != null:
		c.grab_focus()


func _first_focusable(n: Node, backwards := false) -> Control:
	var kids := n.get_children()
	if backwards:
		kids.reverse()
	for k in kids:
		if not (k is Control) or k.is_queued_for_deletion() or not (k as Control).visible:
			continue
		if (k as Control).focus_mode == Control.FOCUS_ALL:
			return k
		var c := _first_focusable(k, backwards)
		if c != null:
			return c
	return null


## Index of the focused button among a container's buttons (-1 if none), so a
## rebuilt panel can hand the focus to the button in the same place.
func _focused_index(box: Control) -> int:
	var f := _focus_owner()
	if f == null or f.get_parent() != box:
		return -1
	var i := 0
	for c in box.get_children():
		if c == f:
			return i
		if c is Button:
			i += 1
	return -1


func _focus_owner() -> Control:
	return root.get_viewport().gui_get_focus_owner() if root.is_inside_tree() else null


func _restore_focus(made: Array, i: int) -> void:
	if i >= 0 and not made.is_empty():
		(made[mini(i, made.size() - 1)] as Control).grab_focus()


func _update_focus_tip() -> void:
	var f := _focus_owner()
	var t := ""
	if f != null and f.is_in_group("hud_kb_focus"):
		t = f.tooltip_text if f.tooltip_text != "" else (f.text if f is Button else "")
		t = t.replace("Left click", "Enter / F").replace("Right click", "Q").replace("Click", "Enter")
		if f is Button and (f as Button).disabled and t != "":
			t = "[unavailable] " + t
	_focus_tip.visible = t != ""
	_focus_tip_text.text = t
