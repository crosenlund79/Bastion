extends SceneTree
## Development tool: AI vs AI headless match with periodic reports.
##   godot --headless --path . -s tools/ai_match.gd -- --minutes=30 --seed=1

func _initialize() -> void:
	var minutes := 30.0
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = float(a.substr(10))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	var w := SimWorld.create(seed)
	w.record_events = false
	w.profile = "--profile" in OS.get_cmdline_user_args()
	var ai_us := 0
	w.setup_start(0)
	w.setup_start(1)
	var ais := [AICommander.new(w, 0, seed), AICommander.new(w, 1, seed + 1)]
	var t0 := Time.get_ticks_msec()
	var ticks := int(minutes * 600)
	for i in ticks:
		var ta := Time.get_ticks_usec()
		for ai in ais:
			ai.update(Defs.TICK)
		ai_us += Time.get_ticks_usec() - ta
		w.tick()
		if i % 1800 == 0 or i == ticks - 1 or w.winner >= 0:
			print("--- t=%.0fs units=%d buildings=%d proj=%d wall=%dms" % [w.time, w.units.size(), w.buildings.size(), w.projectiles.size(), Time.get_ticks_msec() - t0])
			if w.profile:
				var pm := {"ai": ai_us / 1000}
				for k in w.perf:
					pm[k] = w.perf[k] / 1000
				print(" perf(ms since last) ", pm)
				w.perf.clear()
				ai_us = 0
			for a in w.armies:
				var counts := {}
				for u in w.army_units(a.index):
					counts[u.type] = counts.get(u.type, 0) + 1
				var bc := {}
				for b in w.army_buildings(a.index, "", false):
					bc[b.type] = bc.get(b.type, 0) + 1
				print(" army%d ore=%d rare=%d pow=%d/%d techs=%s res_q=%s stalled=%s" % [a.index, a.res.ore, a.res.rare, a.power_gen, a.power_use, a.techs.keys(), a.research_queue, a.research_stalled])
				print("   units ", counts)
				print("   bldg  ", bc)
				print("   stats ", a.stats, " reserves=", a.reserves.size())
			if w.winner >= 0:
				print("WINNER ", w.winner)
				break
	for ai in ais:
		print("AI%d log tail: %s" % [ai.army_i, ai.log.slice(-25)])
	quit()
