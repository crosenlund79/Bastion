extends SceneTree
## Development tool: runs the headless simulation and prints a summary.

func _initialize() -> void:
	var w := SimWorld.create(1)
	w.setup_start(0)
	w.setup_start(1)
	var hq := w.hq(0)
	var cons := w.army_units(0, "constructor")
	var t := Vector2i(hq.tile.x + 8, hq.tile.y)
	print("place power: ", Commands.can_place(w, 0, "power_plant", t))
	Commands.issue(w, 0, {"type": "build", "units": [cons[0].id], "building": "power_plant", "tile": t})
	var t2 := Vector2i(hq.tile.x, hq.tile.y - 7)
	print("place refinery: ", Commands.can_place(w, 0, "refinery", t2))
	Commands.issue(w, 0, {"type": "build", "units": [cons[1].id], "building": "refinery", "tile": t2})
	var t0 := Time.get_ticks_msec()
	for i in 1200:
		w.tick()
	print("1200 ticks in %d ms" % (Time.get_ticks_msec() - t0))
	print("res ", w.armies[0].res, " power ", w.armies[0].power_gen, "/", w.armies[0].power_use)
	for b in w.buildings:
		print(b.type, " built=", b.built, " prog=", snapped(b.progress, 0.01), " crew=", b.crew.size(), " eff=", b.power_eff)
	for u in w.units:
		print(u.type, " ", u.pos, " state=", u.h_state, " cargo=", u.cargo, " orders=", u.orders.size())
	quit()
