extends SceneTree
## Performance benchmark (headless). Measures the simulation per tick with
## large engagements and with more armies, and the presentation layer's CPU
## cost per frame (WorldView.sync, no GPU work in headless mode).
##   godot --headless --path . -s tools/benchmark.gd -- [--quick]
## Results print as a table; see docs/PERFORMANCE.md.

const TYPES := ["light_tank", "heavy_tank", "artillery", "aa_vehicle", "mech", "light_tank", "gunship", "fighter"]


func _initialize() -> void:
	var quick := "--quick" in OS.get_cmdline_user_args()
	print("BENCHMARK  (Godot %s, %s, %d cores)" % [Engine.get_version_info().string, OS.get_processor_name(), OS.get_processor_count()])
	print("scenario                         armies  units  structs  sim ms/tick (mean / p95 / max)   view ms/frame")
	var cases := [[2, 100], [2, 200], [2, 400], [2, 800], [4, 400], [8, 400], [8, 800]]
	if quick:
		cases = [[2, 100], [2, 400], [8, 400]]
	for c in cases:
		_battle(c[0], c[1])
	quit()


func _battle(armies: int, total: int) -> void:
	var w := SimWorld.create(1, armies)
	w.record_events = true
	var centre := Vector2(128, 128)
	var per := total / armies
	var structs := 0
	for a in armies:
		var ang := TAU * a / armies + 0.3
		var home := centre + Vector2(cos(ang), sin(ang)) * 95.0
		home = home.clamp(Vector2(12, 12), Vector2(244, 244))
		# A small fortified position per army (HQ, power, guns, AA).
		var t := Vector2i(home)
		var hq := w.place_building(a, "hq", t, true)
		w.armies[a].hq_id = hq.id
		for k in 4:
			var g := w.place_building(a, "gun" if k % 2 == 0 else "aa_site", t + Vector2i(8 + k * 3, 8), true)
			structs += 1
		structs += 1
		w.armies[a].res.ore = 1.0e6
		w.armies[a].res.rare = 1.0e5
		for i in per:
			var type: String = TYPES[i % TYPES.size()]
			var p := home + Vector2((i % 12) * 1.6 - 9.0, (i / 12) * 1.6 - 6.0)
			var u := w.spawn_unit(a, type, p)
		PowerGrid.update(w, w.armies[a])
		Personnel.fill_vacancies(w, w.armies[a])
	# Everyone attack-moves to the centre, then towards the next army.
	for a in armies:
		var ids: Array = w.army_units(a).map(func(u): return u.id)
		Commands.issue(w, a, {"type": "amove", "units": ids, "pos": centre})
	var times: Array = []
	var ticks := 600
	for i in ticks:
		var t0 := Time.get_ticks_usec()
		w.tick()
		times.append((Time.get_ticks_usec() - t0) / 1000.0)
		w.drain_events()
	times.sort()
	var mean := 0.0
	for x in times:
		mean += x
	mean /= times.size()
	var alive := 0
	for u in w.units:
		if u.alive:
			alive += 1
	# Presentation CPU cost for the same world (army 0's view).
	var view := WorldView.new()
	root.add_child(view)
	view.reveal_all = true
	view.setup(w, 0)
	var vt := 0.0
	for f in 30:
		var t0 := Time.get_ticks_usec()
		view.sync(0.5, 1.0 / 60.0, 0.4)
		if f >= 10:
			vt += (Time.get_ticks_usec() - t0) / 1000.0
	vt /= 20.0
	view.free()
	print("%-32s %6d %6d %8d   %6.2f / %6.2f / %6.2f            %6.2f" % ["battle %d armies x %d units" % [armies, per], armies, total, structs,
		mean, times[int(times.size() * 0.95)], times[times.size() - 1], vt])
	print("    (after 60 s: %d units alive)" % alive)
