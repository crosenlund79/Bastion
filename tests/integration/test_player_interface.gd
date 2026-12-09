extends GutTest
## The real match scene driven through the player's interface (controller
## and HUD), headless: selection, construction, orders, pause with orders,
## speed, control groups, production and overlays.

var m: Match


func before_each() -> void:
	m = Match.new()
	add_child_autofree(m)
	m.start(1, {})
	await wait_process_frames(2)


func _click(p: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = p
		ev.shift_pressed = shift
		m.controller._unhandled_input(ev)


func _key(k: Key, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	m.controller._unhandled_input(ev)


func _screen(e: SimEntity) -> Vector2:
	var v: EntityView = m.view.views[e.id]
	return m.cam.camera.unproject_position(v.position + Vector3(0, v.model_h * 0.4, 0))


func test_click_selects_and_card_offers_construction() -> void:
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.cam.snap(c.pos, 30.0)
	await wait_process_frames(2)
	_click(_screen(c))
	assert_eq(m.controller.selection, [c.id])
	m.hud._refresh_commands()
	assert_gt(m.hud._cmd_grid.get_child_count(), Defs.BUILD_MENU.size(), "orders + build menu")


func test_place_power_plant_through_controller() -> void:
	var cons: Array = m.world.army_units(0, "constructor")
	m.controller.set_selection(cons.map(func(u): return u.id))
	m.controller.begin_build("power_plant")
	assert_eq(m.controller.mode, "build")
	var t := SimFixture.spot(m.world, 0, "power_plant", SimFixture.toward_centre(m.world, 0, 10))
	m.controller._ghost_tile = t
	m.controller._place(false, false)
	var site := m.world.building_at(t.x, t.y)
	assert_not_null(site)
	assert_eq(site.type, "power_plant")
	assert_eq(m.controller.mode, "", "placement ends without Shift")
	assert_eq(cons[0].current_order().t, "build")


func test_right_click_moves_selection() -> void:
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.cam.snap(c.pos, 40.0)
	await wait_process_frames(2)
	m.controller.set_selection([c.id])
	var vp := m.get_viewport().get_visible_rect().size
	_click(vp * Vector2(0.5, 0.35), MOUSE_BUTTON_RIGHT)
	assert_eq(c.current_order().get("t", ""), "move")


func test_pause_still_accepts_orders() -> void:
	m.toggle_pause()
	var t0 := m.world.time
	await wait_process_frames(10)
	assert_eq(m.world.time, t0, "time frozen")
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.controller.set_selection([c.id])
	_key(KEY_H)
	assert_true(c.hold, "order given while paused")
	m.toggle_pause()
	m.set_speed(4)
	await wait_seconds(0.5)
	assert_gt(m.world.time, t0)


func test_control_groups() -> void:
	var cons: Array = m.world.army_units(0, "constructor")
	m.controller.set_selection([cons[0].id])
	_key(KEY_1, true)
	m.controller.set_selection([])
	_key(KEY_1)
	assert_eq(m.controller.selection, [cons[0].id])


func test_factory_production_from_card_and_engineering_panel() -> void:
	var w := m.world
	w.armies[0].res.ore = 20000.0
	var f := SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 14))
	m.controller.set_selection([f.id])
	m.hud._refresh_commands()
	var first: Button = m.hud._cmd_grid.get_child(0)
	assert_false(first.disabled)
	first.pressed.emit()
	assert_eq(f.queue.size(), 1)
	m.hud.toggle_research()
	m.hud._refresh_engineering()
	assert_gt(m.hud._eng_list.get_child_count(), Defs.TECHS.size())


func test_overlays_build_images() -> void:
	m.hud.set_overlay("geology")
	m.hud._update_overlay()
	assert_not_null(m.view.terrain.overlay_image)
	m.hud.set_overlay("power")
	m.hud._update_overlay()
	assert_eq(m.view.terrain.overlay_image.get_width(), m.world.map.w)
	m.hud.set_overlay("personnel")
	assert_true(m.hud.overlay.show_personnel)


func test_save_and_load_through_the_match() -> void:
	var slot := "test_interface"
	for i in 300:
		m._tick()
	var c: SimUnit = m.world.army_units(0, "constructor")[0]
	m.controller.set_selection([c.id])
	_key(KEY_1, true)
	m.paused = true
	assert_true(m.save(slot), "saved")
	var t_saved := m.world.time
	var m2 := Match.new()
	add_child_autofree(m2)
	assert_true(m2.load_saved(SaveGame.read(slot)), "loaded")
	await wait_process_frames(2)
	assert_almost_eq(m2.world.time, t_saved, 0.001)
	assert_eq(m2.world.units.size(), m.world.units.size())
	assert_true(m2.paused, "a loaded game starts paused")
	assert_eq(m2.controller.groups.get(1, []), [c.id], "control groups kept")
	assert_true(m2.view.views.has(c.id), "units are presented")
	m2.toggle_pause()
	await wait_seconds(0.3)
	assert_gt(m2.world.time, t_saved, "the loaded match runs")
	DirAccess.remove_absolute(SaveGame.path_for(slot))


func test_help_and_objectives() -> void:
	assert_false(m.hud.help_open())
	_key(KEY_F1)
	assert_true(m.hud.help_open(), "F1 opens help")
	assert_true(m.paused, "help pauses")
	_key(KEY_ESCAPE)
	assert_false(m.hud.help_open())
	assert_false(m.paused, "closing help resumes")
	_key(KEY_ESCAPE)
	assert_true(m.hud.modal_open(), "Esc opens the menu")
	_key(KEY_ESCAPE)
	assert_false(m.hud.modal_open(), "Esc closes the menu")
	assert_false(m.paused)
	assert_eq(m.hud.objectives.current().id, "power", "first objective: power")
	var plant := SimFixture.build_near(m.world, 0, "power_plant", m.world.hq(0).pos + Vector2(-9, 0))
	assert_not_null(plant)
	m.hud._refresh_objectives()
	assert_true(m.hud.objectives.done.has("power"))
	assert_eq(m.hud.objectives.current().id, "refinery")


# --- Operation 002 #003 / #009 -------------------------------------------------------

func test_z_selects_every_unit_of_the_selected_types_across_the_map() -> void:
	var w := m.world
	var far := w.spawn_unit(0, "light_tank", Vector2(w.map.w - 20, w.map.h - 20))
	var near := w.spawn_unit(0, "light_tank", SimFixture.toward_centre(w, 0, 6))
	var art := w.spawn_unit(0, "artillery", SimFixture.toward_centre(w, 0, 7))
	var enemy := w.spawn_unit(1, "light_tank", SimFixture.toward_centre(w, 0, 8))
	var con: SimUnit = w.army_units(0, "constructor")[0]
	m.controller.set_selection([near.id])
	_key(KEY_Z)
	var sel: Array = m.controller.selection
	assert_true(sel.has(far.id), "off-screen unit of the same type")
	assert_true(sel.has(near.id))
	assert_false(sel.has(art.id), "other type")
	assert_false(sel.has(enemy.id), "enemy")
	# Mixed selection: every represented type.
	m.controller.set_selection([near.id, con.id])
	_key(KEY_Z)
	sel = m.controller.selection
	assert_true(sel.has(far.id) and sel.has(con.id))
	assert_eq(sel.size(), 2 + w.army_units(0, "constructor").size())


func test_x_cycles_stance_for_all_selected_units() -> void:
	var w := m.world
	var a := w.spawn_unit(0, "light_tank", SimFixture.toward_centre(w, 0, 6))
	var b := w.spawn_unit(0, "artillery", SimFixture.toward_centre(w, 0, 7))
	b.stance = SimUnit.STANCE_HOLD_FIRE
	m.controller.set_selection([a.id, b.id])
	_key(KEY_X)
	assert_eq(a.stance, SimUnit.STANCE_DEFENSIVE, "mixed selection becomes uniform")
	assert_eq(b.stance, SimUnit.STANCE_DEFENSIVE)
	_key(KEY_X)
	assert_eq(a.stance, SimUnit.STANCE_HOLD_FIRE)
	_key(KEY_X)
	assert_eq(a.stance, SimUnit.STANCE_AGGRESSIVE)
	assert_false(a.hold, "hold position is separate")
	m.hud._refresh_commands()
	var found := false
	for c in m.hud._cmd_grid.get_children():
		if c is Button and c.text.begins_with("Stance X") and c.text.contains("Aggressive"):
			found = true
	assert_true(found, "card shows the active stance")


func test_right_drag_previews_and_commits_a_formation() -> void:
	var w := m.world
	var ids: Array = []
	for i in 6:
		ids.append(w.spawn_unit(0, "light_tank", SimFixture.toward_centre(w, 0, 8) + Vector2(i * 1.5, 0)).id)
	m.controller.set_selection(ids)
	var c := SimFixture.toward_centre(w, 0, 26)
	m.cam.snap(c, 60.0)
	await wait_process_frames(2)
	var a3 := Vector3(c.x - 6, m.view.ground_h(c), c.y)
	var b3 := Vector3(c.x + 6, m.view.ground_h(c), c.y)
	var sa := m.cam.camera.unproject_position(a3)
	var sb := m.cam.camera.unproject_position(b3)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = sa
	m.controller._unhandled_input(ev)
	# Simulate the pointer moving to the end of the line.
	m.controller.hover_ground = b3
	m.controller._update_form_drag()
	assert_true(m.controller.form_drag, "drag becomes a formation")
	assert_eq(m.controller.form_preview.size(), 6, "preview for every unit")
	_key(KEY_N)
	assert_eq(m.controller.formation_shape, "column", "N cycles the shape")
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_RIGHT
	ev2.pressed = false
	ev2.position = sb
	m.controller._unhandled_input(ev2)
	assert_false(m.controller.form_drag)
	var u := w.get_entity(ids[0]) as SimUnit
	assert_eq(u.current_order().get("t", ""), "move")
	assert_true(u.current_order().has("face"), "formation move")


# --- Operation 002 #010 / #011 ---------------------------------------------------------

func _screen_of(p: Vector2) -> Vector2:
	return m.cam.camera.unproject_position(Vector3(p.x, m.view.ground_h(p), p.y))


func test_pave_area_and_outline_through_the_controller() -> void:
	var w := m.world
	w.armies[0].res.ore = 20000.0
	var cons: Array = w.army_units(0, "constructor")
	m.controller.set_selection(cons.map(func(u): return u.id))
	var c := SimFixture.toward_centre(w, 0, 10)
	for i in 5:
		m._tick() # fog: explore around the base
	m.cam.snap(c, 40.0)
	await wait_process_frames(3)
	_key(KEY_B)
	assert_eq(m.controller.mode, "pave")
	assert_eq(m.controller.pave_tool, "area")
	# Drag a rectangle.
	var a := _screen_of(c + Vector2(-3, -2))
	var b := _screen_of(c + Vector2(3, 2))
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = a
	m.controller._unhandled_input(ev)
	var mm := InputEventMouseMotion.new()
	mm.position = b
	m.controller._unhandled_input(mm)
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.pressed = false
	ev2.position = b
	m.controller._unhandled_input(ev2)
	assert_eq(w.pave_jobs.size(), 1, "area committed as one blueprint")
	assert_eq(m.controller.mode, "", "placement ends without Shift")
	assert_eq(cons[0].current_order().get("t", ""), "pave")
	# Outline tool: closing it offers Fill Area.
	_key(KEY_B)
	_key(KEY_B)
	_key(KEY_B)
	assert_eq(m.controller.pave_tool, "outline")
	var base := c + Vector2(8, 6)
	m.controller.pave_pts = [Vector2i(base), Vector2i(base) + Vector2i(5, 0), Vector2i(base) + Vector2i(5, 5), Vector2i(base) + Vector2i(0, 5)]
	m.controller.pave_closed = true
	var fill := Paving.fill_tiles(m.controller.pave_pts)
	m.controller.commit_pave(fill)
	assert_eq(w.pave_jobs.size(), 2, "filled outline committed")
	assert_gt((w.pave_jobs[1].tiles as Array).size(), 0)
	# Auto Assist toggle from the card.
	m.hud._refresh_commands()
	var toggled := false
	for btn in m.hud._cmd_grid.get_children():
		if btn is Button and btn.text.begins_with("Auto Assist"):
			btn.pressed.emit()
			toggled = true
	assert_true(toggled)
	assert_false(cons[0].auto_assist, "Auto Assist switched off")
