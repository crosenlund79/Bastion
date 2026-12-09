class_name SaveGame
extends RefCounted
## Save / load of a running skirmish.
##
## The battlefield terrain is regenerated from the match seed (map generation
## is deterministic), so a save holds only the dynamic state: armies (resources,
## research, personnel, fog, survey, memory of enemy structures), deposits
## (extraction, discovery), every living unit and structure, projectiles in
## flight, the AI commanders' plans and a few match settings.
##
## Objects are captured generically from their script variables; references to
## other objects are skipped and rebuilt on load (weapon definitions, the
## navigation grid, the occupancy map, fog objects).

const VERSION := 1
const DIR := "user://saves"
const QUICK := "quicksave"

const _SKIP_ENTITY := ["def", "weapons"]
const _SKIP_ARMY := ["fog"]
const _SKIP_AI := ["world", "army", "rng"]


static func path_for(slot: String) -> String:
	return DIR.path_join(slot + ".bsave")


static func exists(slot: String = QUICK) -> bool:
	return FileAccess.file_exists(path_for(slot))


## Everything needed to rebuild the match. `meta` carries presentation-side
## settings (player, speed, reveal, control groups …).
static func snapshot(world: SimWorld, ais: Array, seed: int, meta: Dictionary = {}) -> Dictionary:
	var d := {
		"version": VERSION,
		"seed": seed,
		"armies_n": world.armies.size(),
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"meta": meta,
		"world": {
			"next_id": world.next_id, "tick_n": world.tick_n, "time": world.time, "winner": world.winner,
			"rng_seed": world.rng.seed, "rng_state": world.rng.state,
			"attack_warned": world._attack_warned.duplicate(true),
			"projectiles": world.projectiles.duplicate(true),
			"paved": world.paved,
			"pave_jobs": world.pave_jobs.duplicate(true),
		},
		"armies": [],
		"deposits": [],
		"units": [],
		"buildings": [],
		"ais": [],
	}
	for a in world.armies:
		var ad := _props(a, _SKIP_ARMY)
		ad["fog_visible"] = a.fog.visible
		ad["fog_explored"] = a.fog.explored
		d.armies.append(ad)
	for dep in world.map.deposits:
		d.deposits.append(_props(dep, []))
	for b in world.buildings:
		if b.alive:
			d.buildings.append(_entity(b))
	for u in world.units:
		if u.alive:
			d.units.append(_entity(u))
	for ai in ais:
		var a := _props(ai, _SKIP_AI)
		a["rng_seed"] = ai.rng.seed
		a["rng_state"] = ai.rng.state
		d.ais.append(a)
	return d


## Rebuilds the world and AI commanders. Returns {world, ais, seed, meta} or
## {} if the data is not a usable save.
static func restore(d: Dictionary) -> Dictionary:
	if int(d.get("version", -1)) != VERSION:
		return {}
	var seed: int = d.seed
	var w := SimWorld.create(seed, int(d.armies_n))
	for i in w.armies.size():
		var a: Army = w.armies[i]
		var ad: Dictionary = d.armies[i]
		_apply(a, ad, ["fog_visible", "fog_explored"])
		a.fog.visible = ad.fog_visible
		a.fog.explored = ad.fog_explored
		a.fog.version += 1
	for i in mini(w.map.deposits.size(), d.deposits.size()):
		_apply(w.map.deposits[i], d.deposits[i], [])
	# Structures first (they block navigation), then units.
	for bd in d.buildings:
		w.next_id = int(bd.id)
		var b := w.place_building(int(bd.army), String(bd.type), bd.tile, bool(bd.built))
		_apply(b, bd, _SKIP_ENTITY)
		_restore_weapons(b, bd)
	for ud in d.units:
		var u := SimUnit.new(int(ud.id), int(ud.army), String(ud.type), ud.pos)
		_apply(u, ud, _SKIP_ENTITY)
		_restore_weapons(u, ud)
		w.entities[u.id] = u
		w.units.append(u)
	var wd: Dictionary = d.world
	w.next_id = int(wd.next_id)
	w.tick_n = int(wd.tick_n)
	w.time = float(wd.time)
	w.winner = int(wd.winner)
	w.rng.seed = int(wd.rng_seed)
	w.rng.state = int(wd.rng_state)
	w._attack_warned = wd.attack_warned
	w.projectiles = wd.projectiles
	# Paving (Operation 002): absent in older saves.
	var pv = wd.get("paved", null)
	if pv is PackedByteArray and pv.size() == w.paved.size():
		w.paved = pv
		Paving.restore(w)
	w.pave_jobs = wd.get("pave_jobs", [])
	w._bhash_dirty = true
	w.drain_events()
	var ais: Array = []
	for ad in d.ais:
		var ai := AICommander.new(w, int(ad.army_i), seed)
		_apply(ai, ad, ["rng_seed", "rng_state"])
		ai.rng.seed = int(ad.rng_seed)
		ai.rng.state = int(ad.rng_state)
		ais.append(ai)
	return {"world": w, "ais": ais, "seed": seed, "meta": d.get("meta", {})}


static func write(data: Dictionary, slot: String = QUICK) -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(path_for(slot), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_var(data)
	f.close()
	return OK


static func read(slot: String = QUICK) -> Dictionary:
	if not exists(slot):
		return {}
	var f := FileAccess.open(path_for(slot), FileAccess.READ)
	if f == null:
		return {}
	var v = f.get_var()
	f.close()
	return v if v is Dictionary else {}


## Short description of a save for menus ("12:03 · saved 2026-12-07 21:14").
static func describe(slot: String = QUICK) -> String:
	var d := read(slot)
	if d.is_empty():
		return ""
	var t := int(d.world.time)
	return "%02d:%02d game time · saved %s" % [t / 60, t % 60, String(d.get("saved_at", "")).replace("T", " ").left(16)]


# --- helpers ------------------------------------------------------------------

static func _entity(e: SimEntity) -> Dictionary:
	var d := _props(e, _SKIP_ENTITY)
	var ws: Array = []
	for w in e.weapons:
		ws.append({"id": w.id, "cd": w.cd, "tgt": w.tgt, "scan": w.scan})
	d["weapon_state"] = ws
	return d


static func _restore_weapons(e: SimEntity, d: Dictionary) -> void:
	var ws: Array = d.get("weapon_state", [])
	for i in mini(ws.size(), e.weapons.size()):
		var w: Dictionary = e.weapons[i]
		if w.id == ws[i].id:
			w.cd = ws[i].cd
			w.tgt = ws[i].tgt
			w.scan = ws[i].scan


static func _props(o: Object, skip: Array) -> Dictionary:
	var d := {}
	for p in o.get_property_list():
		if (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var n: String = p.name
		if n in skip:
			continue
		var v = o.get(n)
		if v is Object:
			continue
		if v is Array or v is Dictionary:
			v = v.duplicate(true)
		d[n] = v
	return d


static func _apply(o: Object, d: Dictionary, skip: Array) -> void:
	for k in d:
		if k in skip or k == "weapon_state":
			continue
		if k in o:
			o.set(k, d[k])
