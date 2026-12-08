extends Node
## Entry point: title screen with skirmish options, then the match.
## Command-line options (after --): --seed=N, --quick (skip the title),
## --ai-vs-ai (watch two AI commanders), --reveal (no fog of war).

var _match: Match
var _menu: Control
var _seed := 1
var _opts := {}


func _ready() -> void:
	KeyboardMode.load_settings()
	var quick := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif a == "--quick":
			quick = true
		elif a == "--ai-vs-ai":
			_opts["ai_vs_ai"] = true
		elif a == "--reveal":
			_opts["reveal"] = true
		elif a == "--continue":
			quick = true
			_opts["continue"] = true
	if quick and _opts.get("continue", false) and SaveGame.exists():
		_load()
	elif quick:
		_start()
	else:
		_show_menu()


func _show_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = UiTheme.current()
	add_child(_menu)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(bg)
	var tex: Texture2D = AssetResolver.shared().get_texture("ui/title")
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate = Color(1, 1, 1, 0.55)
		_menu.add_child(tr)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(520, 0)
	panel.position = Vector2(-260, -230)
	_menu.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var t := UiTheme.label("BASTION", 54, UiTheme.AMBER)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var st := UiTheme.label("Overnight Build 001 — Qasr Basin skirmish", 16, UiTheme.DIM)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	var brief := RichTextLabel.new()
	brief.bbcode_enabled = true
	brief.fit_content = true
	brief.text = ("You command the [color=#4c86ea]Bastion Directorate[/color] against the [color=#db3321]Ashkar Consortium[/color].\n" +
		"Build industry in your heartland, fortify the canyon crossings, survey the basin for rare earths, " +
		"secure them with Defence Nodes powered by pylon lines, and destroy the enemy's Industrial Command.")
	v.add_child(brief)
	var first: Button = null
	var sh := HBoxContainer.new()
	sh.add_child(UiTheme.label("Map seed  ", 15))
	var seed_box := SpinBox.new()
	seed_box.min_value = 1
	seed_box.max_value = 9999
	seed_box.value = _seed
	seed_box.value_changed.connect(func(x): _seed = int(x))
	sh.add_child(seed_box)
	v.add_child(sh)
	var fog := CheckBox.new()
	fog.text = "Reveal map (no fog of war)"
	fog.button_pressed = _opts.get("reveal", false)
	fog.toggled.connect(func(on): _opts["reveal"] = on)
	v.add_child(fog)
	var watch := CheckBox.new()
	watch.text = "Observer: AI vs AI"
	watch.button_pressed = _opts.get("ai_vs_ai", false)
	watch.toggled.connect(func(on): _opts["ai_vs_ai"] = on)
	v.add_child(watch)
	if SaveGame.exists():
		var c := Button.new()
		c.text = "Continue saved game  (%s)" % SaveGame.describe()
		c.custom_minimum_size = Vector2(0, 40)
		c.pressed.connect(_load)
		v.add_child(c)
		first = c
	var b := Button.new()
	b.text = "New skirmish"
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_start)
	v.add_child(b)
	if first == null:
		first = b
	# Settings: the keyboard-only test mode (a development / playtesting utility).
	var kb := CheckButton.new()
	kb.text = "Keyboard-only test mode (no mouse needed)"
	kb.button_pressed = KeyboardMode.enabled
	v.add_child(kb)
	var sens_row := HBoxContainer.new()
	sens_row.add_child(UiTheme.label("Keyboard look sensitivity  ", 14))
	var sens := HSlider.new()
	sens.min_value = KeyboardMode.SENS_MIN
	sens.max_value = KeyboardMode.SENS_MAX
	sens.step = 0.05
	sens.value = KeyboardMode.sensitivity
	sens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sens.value_changed.connect(func(x): KeyboardMode.set_sensitivity(x))
	sens_row.add_child(sens)
	v.add_child(sens_row)
	var keys := UiTheme.label(_controls_hint(), 12, UiTheme.DIM)
	kb.toggled.connect(func(on):
		KeyboardMode.set_enabled(on)
		_menu.theme = UiTheme.current()
		keys.text = _controls_hint())
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(keys)
	var q := Button.new()
	q.text = "Quit"
	q.pressed.connect(func(): get_tree().quit())
	v.add_child(q)
	# Tab / arrows / Enter work here in any mode; keyboard-only mode starts focused.
	if KeyboardMode.enabled:
		first.grab_focus.call_deferred()


func _controls_hint() -> String:
	if KeyboardMode.enabled:
		return "Keyboard-only test mode: Tab / Shift+Tab move between controls, Enter activates · in game: arrows aim (screen centre) · F select / place · Q order · Ctrl+arrows rotate and zoom · Tab interface · Esc back / menu"
	return "Controls: arrows / edges / middle drag pan · wheel zoom · Q/E rotate · drag select · right click order · Space pause · +/- speed · F1-F4 overlays · T engineering"


func _start() -> void:
	_new_match()
	_match.start(_seed, _opts)


## Continue from the quicksave; back to the title if it cannot be loaded.
func _load() -> void:
	var data := SaveGame.read()
	_new_match()
	if not _match.load_saved(data):
		push_warning("Bastion: the saved game could not be loaded.")
		_match.queue_free()
		_match = null
		_show_menu()
		return
	_seed = _match.seed


func _new_match() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	if _match != null:
		_match.queue_free()
	_match = Match.new()
	add_child(_match)
	_match.finished.connect(_on_finished)


func _on_finished(result: String) -> void:
	var m := _match
	_match = null
	m.queue_free()
	if result == "restart":
		_start.call_deferred()
	elif result == "load":
		_load.call_deferred()
	else:
		_show_menu.call_deferred()
