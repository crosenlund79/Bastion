class_name RareEarthGuide
extends RefCounted
## Operation 002 #006: how to obtain rare earths, as a checklist the HUD shows
## on the RARE EARTHS counter (hover: summary, click: panel) and that
## programmes / vehicles needing rare earths point to. Reads the simulation.
##
## Chain: Research Institute -> Aviation Engineering -> Aircraft Plant ->
## Geological Survey Aircraft -> discover a rare-earth deposit -> harvest it.


## [{label, done, hint}] in chain order.
static func steps(w: SimWorld, army: int) -> Array:
	var a: Army = w.armies[army]
	var inst := _has_building(w, army, "research")
	var avi := a.has_tech("aviation")
	var plant := _has_building(w, army, "airfield")
	var survey := not w.army_units(army, "survey").is_empty()
	var found := false
	for d in w.map.deposits:
		if d.type == "rare" and d.is_known(army):
			found = true
			break
	var harvesting := float(a.stats.rare_mined) > 0.0
	if not harvesting:
		for u in w.army_units(army, "harvester"):
			if u.cargo_type == "rare" or (u.h_deposit >= 0 and w.map.deposits[u.h_deposit].type == "rare"):
				harvesting = true
				break
	var avi_hint := "Open Engineering (T) and queue Aviation Engineering."
	if a.research_queue.has("aviation"):
		avi_hint = "Aviation Engineering is being researched (%d%%)." % int(a.research_progress * 100.0) \
			if not a.research_queue.is_empty() and a.research_queue[0] == "aviation" else "Aviation Engineering is queued."
	return [
		{"label": "Research Institute", "done": inst, "hint": "Build a Research Institute in the heartland (constructor card)."},
		{"label": "Aviation Engineering", "done": avi, "hint": avi_hint if inst else "Needs a working Research Institute first."},
		{"label": "Aircraft Plant", "done": plant, "hint": "Build an Aircraft Plant (constructor card) once Aviation Engineering is known."},
		{"label": "Geological Survey Aircraft", "done": survey, "hint": "Select the Aircraft Plant and build a Geological Survey Aircraft."},
		{"label": "Discover a rare-earth deposit", "done": found, "hint": "Survey aircraft sweep the map by themselves (Auto-survey). Press F2 for the geology overlay: rising readings lead to a deposit."},
		{"label": "Harvest rare earths", "done": harvesting, "hint": "Harvesters prefer rare earths while stocks are low; right click the rare-earth deposit with harvesters to assign them. Defend the route."},
	]


## The first unfinished step, or {} when the whole chain is in place.
static func next_step(w: SimWorld, army: int) -> Dictionary:
	for s in steps(w, army):
		if not s.done:
			return s
	return {}


## One-paragraph tooltip: the chain with ticks and the next action.
static func summary(w: SimWorld, army: int) -> String:
	var lines: Array = ["Rare earths: the advanced mineral for advanced programmes and vehicles.", "How to obtain them (click for details):"]
	var i := 1
	for s in steps(w, army):
		lines.append("  %s %d. %s" % ["✔" if s.done else "✘", i, s.label])
		i += 1
	var n := next_step(w, army)
	lines.append("Next: " + (n.hint if not n.is_empty() else "the chain is complete — keep the deposit defended."))
	return "\n".join(lines)


## Short hint for something that costs rare earths the army cannot pay.
static func shortage_hint(w: SimWorld, army: int, need: float) -> String:
	var a: Army = w.armies[army]
	if need <= 0.0 or float(a.res.rare) >= need:
		return ""
	var n := next_step(w, army)
	if n.is_empty():
		return "Needs %d rare earths (you have %d): your harvesters are bringing them in." % [int(need), int(a.res.rare)]
	return "Needs %d rare earths (you have %d). Next step to get them: %s — click RARE EARTHS in the top bar for the full chain." % [int(need), int(a.res.rare), n.label]


static func _has_building(w: SimWorld, army: int, type: String) -> bool:
	for b in w.army_buildings(army):
		if b.type == type and b.built:
			return true
	return false
