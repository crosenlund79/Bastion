extends GutTest
## Keyboard-only test mode driven through the real match scene, headless:
## the aim point is the screen centre, F / Q act there, holding F while the
## camera moves drags a box, Tab / Enter / Esc work the interface, the
## battlefield ignores the mouse, and the arrows move the camera smoothly.

const SETTINGS := "user://test_keyboard_mode.cfg"

var m: Match


func before_each() -> void:
	KeyboardMode.path = SETTINGS
	KeyboardMode.enabled = true
	KeyboardMode.sensitivity = 1.0
	m = Match.new()
	add_child_autofree(m)
	m.start(1, {})
	await wait_process_frames(2)


func after_each() -> void:
	for k in [KEY_RIGHT, KEY_CTRL, KEY_PAGEDOWN]:
		_input_key(k, false)
	KeyboardMode.enabled = false
	KeyboardMode.sensitivity = 1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	KeyboardMode.path = "user://settings.cfg"


func _key(k: Key, pressed := true, shift := false, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = pressed
	ev.shift_pressed = shift
	ev.ctrl_pressed = ctrl
	m.controller._unhandled_input(ev)


func _tap(k: Key, shift := false, ctrl := false) -> void:
	_key(k, true, shift, ctrl)
	_key(k, false, shift, ctrl)


## Through the engine's input state (for Input.is_key_pressed).
func _input_key(k: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _aim(p: Vector2, d := 30.0) -> void:
	m.cam.snap(p, d)


func _focus() -> Control:
	return m.get_viewport().gui_get_focus_owner()


func test_aim_point_is_the_screen_centre_and_the_mouse_is_ignored() -> void:
	assert_eq(m.controller.pointer(), m.get_viewport().get_visible_rect().size * 0.5)
	assert_true(m.cam.keyboard, "camera in keyboard mode (no edge pan)")
	assert_true(m.hud._reticle.visible, "aim marker shown")
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.controller.set_selection([c.id])
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = Vector2(300, 200)
	m.controller._unhandled_input(ev)
	assert_eq(c.current_order().get("t", ""), "", "a mouse click gives no order")


func test_f_selects_at_the_aim_point_and_q_orders_there() -> void:
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	_aim(c.pos)
	await wait_process_frames(3)
	_tap(KEY_F)
	assert_eq(m.controller.selection, [c.id], "F selects the unit under the aim point")
	_aim(c.pos + Vector2(8, 6))
	await wait_process_frames(3)
	_tap(KEY_Q)
	assert_eq(c.current_order().get("t", ""), "move", "Q gives the contextual order")
	_tap(KEY_F)
	assert_eq(m.controller.selection, [], "F on empty ground clears the selection")


func test_holding_f_while_moving_the_camera_box_selects() -> void:
	var cons: Array = m.world.army_units(0, "constructor")
	var mid := Vector2.ZERO
	for u in cons:
		mid += u.pos
	mid /= cons.size()
	_aim(mid + Vector2(-7, -7), 60.0)
	await wait_process_frames(3)
	_key(KEY_F, true)
	_aim(mid + Vector2(7, 7), 60.0)
	await wait_process_frames(3)
	assert_ne(m.controller.box_rect.size, Vector2.ZERO, "a box is drawn while F is held")
	_key(KEY_F, false)
	for u in cons:
		assert_has(m.controller.selection, u.id)


func test_f_places_a_structure_at_the_aim_point() -> void:
	var cons: Array = m.world.army_units(0, "constructor")
	m.controller.set_selection(cons.map(func(u): return u.id))
	m.controller.begin_build("power_plant")
	var t := SimFixture.spot(m.world, 0, "power_plant", SimFixture.toward_centre(m.world, 0, 10))
	var size: Vector2i = Defs.BUILDINGS["power_plant"].size
	var centre := Vector2(t.x + size.x * 0.5, t.y + size.y * 0.5)
	_aim(centre)
	await wait_process_frames(3)
	_tap(KEY_F)
	var site := m.world.building_at(int(centre.x), int(centre.y))
	assert_not_null(site, "placed under the aim point")
	if site != null:
		assert_eq(site.type, "power_plant")
	assert_eq(m.controller.mode, "", "placement ends")


func test_tab_enter_and_escape_work_the_command_card() -> void:
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.controller.set_selection([c.id])
	m.hud._refresh_commands()
	_tap(KEY_TAB)
	assert_not_null(_focus())
	assert_eq(_focus().get_parent(), m.hud._cmd_grid, "Tab focuses the command card")
	_tap(KEY_ESCAPE)
	assert_null(_focus(), "Esc leaves the interface")
	assert_false(m.hud.modal_open(), "…without opening the menu")
	# Focus the Patrol button and activate it with F (as Enter would).
	var patrol: Button = null
	for b in m.hud._cmd_grid.get_children():
		if b is Button and b.text.begins_with("Patrol"):
			patrol = b
	patrol.grab_focus()
	_tap(KEY_F)
	await wait_process_frames(3)
	assert_eq(m.controller.mode, "patrol", "the focused button was activated")
	assert_null(_focus(), "a targeting mode hands the arrows back to aiming")


func test_q_on_a_focused_production_button_removes_one() -> void:
	var w := m.world
	w.armies[0].res.ore = 20000.0
	var f := SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 14))
	m.controller.set_selection([f.id])
	m.hud._refresh_commands()
	var first: Button = m.hud._cmd_grid.get_child(0)
	first.pressed.emit()
	first.pressed.emit()
	assert_eq(f.queue.size(), 2)
	first.grab_focus()
	_tap(KEY_Q)
	assert_eq(f.queue.size(), 1, "Q is the secondary action on the focused button")
	m.hud._refresh_commands()
	assert_eq(_focus().get_parent(), m.hud._cmd_grid, "focus survives the card rebuild")


func test_menu_and_panels_take_focus_and_escape_steps_back() -> void:
	_tap(KEY_ESCAPE)
	assert_true(m.hud.modal_open(), "Esc opens the menu")
	assert_true(_focus() is Button and m.hud._menu.is_ancestor_of(_focus()), "the menu is focused")
	_tap(KEY_ESCAPE)
	assert_false(m.hud.modal_open())
	assert_null(_focus())
	_tap(KEY_T)
	assert_true(m.hud._eng_panel.visible)
	assert_true(m.hud._eng_panel.is_ancestor_of(_focus()), "engineering panel focused")
	_tap(KEY_ESCAPE)
	assert_false(m.hud._eng_panel.visible, "Esc closes the panel")
	assert_null(_focus())
	_tap(KEY_F1)
	assert_true(m.hud.help_open())
	assert_true(m.hud._help.is_ancestor_of(_focus()), "help text focused for scrolling")
	_tap(KEY_ESCAPE)
	assert_false(m.hud.help_open())


func test_space_pauses_while_a_button_has_focus() -> void:
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.controller.set_selection([c.id])
	m.hud._refresh_commands()
	_tap(KEY_TAB)
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	m.controller._input(ev)
	assert_true(m.paused)


func test_arrows_move_the_aim_smoothly_and_ctrl_arrows_rotate_and_zoom() -> void:
	m.cam.snap(Vector2(100, 100), 60.0)
	var t0 := m.cam.target
	_input_key(KEY_RIGHT, true)
	await wait_process_frames(10)
	assert_gt(m.cam.target.distance_to(t0), 1.0, "held arrow pans")
	_input_key(KEY_CTRL, true)
	await wait_process_frames(2)   # the key state applies from the next frame
	var yaw0 := m.cam.yaw
	var t1 := m.cam._want_target
	await wait_process_frames(10)
	assert_gt(m.cam.yaw, yaw0, "Ctrl+Right rotates")
	assert_eq(m.cam._want_target, t1, "…without panning")
	_input_key(KEY_RIGHT, false)
	_input_key(KEY_CTRL, false)
	var d0 := m.cam._want_dist
	_input_key(KEY_PAGEDOWN, true)
	await wait_process_frames(10)
	_input_key(KEY_PAGEDOWN, false)
	assert_gt(m.cam._want_dist, d0, "Page Down zooms out")


func test_sensitivity_keys_and_turning_the_mode_off() -> void:
	_tap(KEY_BRACKETRIGHT)
	assert_almost_eq(KeyboardMode.sensitivity, 1.25, 0.001)
	assert_almost_eq(m.cam.key_sens, 1.25, 0.001)
	KeyboardMode.set_enabled(false)
	m.hud.apply_keyboard_mode()
	assert_false(m.cam.keyboard)
	assert_false(m.hud._reticle.visible)
	m.controller.set_selection([m.world.army_units(0, "constructor")[0].id])
	m.hud._refresh_commands()
	var b: Button = m.hud._cmd_grid.get_child(0)
	assert_eq(b.focus_mode, Control.FOCUS_NONE, "standard profile: HUD buttons take no focus")


# --- Operation 002: formations and paving without a mouse ------------------------------

func test_holding_q_while_moving_the_camera_drags_a_formation() -> void:
	var w := m.world
	var ids: Array = []
	for i in 6:
		ids.append(w.spawn_unit(0, "light_tank", SimFixture.toward_centre(w, 0, 8) + Vector2(i * 1.5, 0)).id)
	m.controller.set_selection(ids)
	var c := SimFixture.toward_centre(w, 0, 26)
	_aim(c + Vector2(-6, 0), 60.0)
	await wait_process_frames(3)
	_key(KEY_Q, true)
	_aim(c + Vector2(6, 0), 60.0)
	await wait_process_frames(3)
	assert_true(m.controller.form_drag, "holding Q while the aim moves drags a formation")
	assert_eq(m.controller.form_preview.size(), 6, "preview for every unit")
	_tap(KEY_N)
	assert_eq(m.controller.formation_shape, "column", "N cycles the shape")
	_key(KEY_Q, false)
	assert_false(m.controller.form_drag)
	var u := w.get_entity(ids[0]) as SimUnit
	assert_eq(u.current_order().get("t", ""), "move")
	assert_true(u.current_order().has("face"), "formation move")


func test_b_then_f_paves_an_area_at_the_aim_point() -> void:
	var w := m.world
	w.armies[0].res.ore = 20000.0
	var cons: Array = w.army_units(0, "constructor")
	m.controller.set_selection(cons.map(func(u): return u.id))
	for i in 5:
		m._tick()
	var c := SimFixture.toward_centre(w, 0, 10)
	_aim(c + Vector2(-3, -2), 40.0)
	await wait_process_frames(3)
	_tap(KEY_B)
	assert_eq(m.controller.mode, "pave")
	_key(KEY_F, true)
	_aim(c + Vector2(3, 2), 40.0)
	await wait_process_frames(3)
	_key(KEY_F, false)
	assert_eq(w.pave_jobs.size(), 1, "F held while the aim moves paves an area")
	assert_gt((w.pave_jobs[0].tiles as Array).size(), 4)
	assert_eq(cons[0].current_order().get("t", ""), "pave")
