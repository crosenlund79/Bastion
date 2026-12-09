class_name Paving
extends RefCounted
## Ground preparation and paving (Operation 002 #010): modern "Dune II
## concrete". The player outlines an area, a corridor or an enclosed shape;
## the valid tiles are committed as one blueprint (a job) and constructors pave
## them tile by tile, materials draining as each tile is laid. Paved tiles
## give ground vehicles a movement bonus (Defs.PAVE_SPEED_MULT) and lower the
## path cost, so routes prefer roads. Paving is optional.
##
## State lives on SimWorld: `paved` (army + 1 per tile, 0 = bare ground) and
## `pave_jobs` (dictionaries, saved with the match):
##   {id, army, tiles: Array[Vector2i] still to pave, total, done}
## A constructor works a job through the order {t: "pave", job, tile, prog}.

const REACH := 2.2             ## tiles: how close a constructor works from


## Why `t` cannot be paved by `army` ("" = allowed): explored, open ground for
## tracked vehicles, no structure, no deposit, not already paved or planned.
static func why_not(w: SimWorld, army: int, t: Vector2i, planned: Dictionary = {}) -> String:
	if not w.map.in_bounds(t.x, t.y) or t.x == 0 or t.y == 0 or t.x >= w.map.w - 1 or t.y >= w.map.h - 1:
		return "Outside the battlefield"
	var i := w.map.idx(t.x, t.y)
	if not w.armies[army].fog.is_explored(Vector2(t.x + 0.5, t.y + 0.5)):
		return "Unexplored"
	if w.map.passable[Defs.MOVE_TRACKED][i] == 0:
		return "Impassable terrain"
	if w.nav.blocked[i] == 1:
		return "Structure in the way"
	if w.map.deposit_at[i] >= 0:
		return "Mineral deposit"
	if w.paved[i] != 0:
		return "Already paved"
	if planned.has(t):
		return "Already planned"
	return ""


## Tiles of `army`'s open jobs (to avoid planning a tile twice).
static func planned_tiles(w: SimWorld, army: int) -> Dictionary:
	var out := {}
	for j in w.pave_jobs:
		if int(j.army) == army:
			for t in j.tiles:
				out[t] = true
	return out


## Valid tiles among `tiles` (in order, duplicates removed).
static func valid_tiles(w: SimWorld, army: int, tiles: Array) -> Array:
	var planned := planned_tiles(w, army)
	var seen := {}
	var out: Array = []
	for t in tiles:
		if seen.has(t):
			continue
		seen[t] = true
		if why_not(w, army, t, planned) == "":
			out.append(t)
	return out


static func cost_of(n: int) -> Dictionary:
	return {"ore": float(Defs.PAVE_COST.ore) * n, "rare": float(Defs.PAVE_COST.rare) * n}


## Commit a blueprint: returns the job id, or -1 if no tile is valid.
static func commit(w: SimWorld, army: int, tiles: Array) -> int:
	var ok := valid_tiles(w, army, tiles)
	if ok.is_empty():
		return -1
	var id := w.next_id
	w.next_id += 1
	w.pave_jobs.append({"id": id, "army": army, "tiles": ok, "total": ok.size(), "done": 0})
	w.emit("pave_planned", {"job": id, "army": army, "n": ok.size()})
	return id


static func job(w: SimWorld, id: int) -> Dictionary:
	for j in w.pave_jobs:
		if int(j.id) == id:
			return j
	return {}


static func cancel(w: SimWorld, army: int, id: int) -> bool:
	for k in w.pave_jobs.size():
		if int(w.pave_jobs[k].id) == id and int(w.pave_jobs[k].army) == army:
			w.pave_jobs.remove_at(k)
			return true
	return false


## Lay one tile: terrain becomes concrete for every ground class.
static func pave_tile(w: SimWorld, army: int, t: Vector2i) -> void:
	var i := w.map.idx(t.x, t.y)
	w.paved[i] = army + 1
	_apply_cost(w, i, t)
	w.paved_log.append(i)
	w.pave_version += 1


static func _apply_cost(w: SimWorld, i: int, t: Vector2i) -> void:
	var c := 1.0 / Defs.PAVE_SPEED_MULT
	for mc in 3:
		if w.map.passable[mc][i] == 1:
			w.map.cost[mc][i] = c
			w.nav.grids[mc].set_point_weight_scale(t, c)


## After loading a save: re-apply paved tiles to the regenerated terrain.
static func restore(w: SimWorld) -> void:
	w.paved_log.clear()
	for i in w.paved.size():
		if w.paved[i] != 0:
			_apply_cost(w, i, Vector2i(i % w.map.w, i / w.map.w))
			w.paved_log.append(i)
	w.pave_version += 1


## Constructor order {t: "pave", job, tile?, prog}: claim the nearest unclaimed
## tile of the job, drive to it, lay it (draining PAVE_COST progressively),
## repeat. Finishes when the job is done or gone.
static func work(w: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var j := job(w, int(o.job))
	if j.is_empty():
		UnitControl.finish(u)
		return
	if not o.has("tile") or not (j.tiles as Array).has(o.tile):
		o.erase("tile")
		o["prog"] = 0.0
		var t := _claim(w, u, j)
		if t.x < 0:
			if (j.tiles as Array).is_empty():
				_complete(w, j)
			UnitControl.finish(u)
			return
		o["tile"] = t
	var tile: Vector2i = o.tile
	var c := Vector2(tile.x + 0.5, tile.y + 0.5)
	if u.pos.distance_to(c) > REACH:
		if UnitControl.go_to(w, u, c, REACH * 0.8, dt):
			pass
		if u.stuck_count > 3:
			# Unreachable from here: drop the tile from the plan.
			(j.tiles as Array).erase(tile)
			j.total = int(j.total) - 1
			u.stuck_count = 0
			o.erase("tile")
		return
	if why_not(w, int(j.army), tile) != "":
		(j.tiles as Array).erase(tile) # built over, or paved meanwhile
		j.total = int(j.total) - 1
		o.erase("tile")
		return
	UnitControl._face(u, c, dt)
	var dp := minf(dt / Defs.PAVE_TIME, 1.0 - float(o.get("prog", 0.0)))
	if w.armies[u.army].try_spend(Defs.PAVE_COST, dp) != "":
		return
	u.work_tile = tile
	o["prog"] = float(o.get("prog", 0.0)) + dp
	if float(o.prog) >= 0.9999:
		pave_tile(w, int(j.army), tile)
		(j.tiles as Array).erase(tile)
		j.done = int(j.done) + 1
		o.erase("tile")
		if (j.tiles as Array).is_empty():
			_complete(w, j)


static func _complete(w: SimWorld, j: Dictionary) -> void:
	if w.pave_jobs.has(j):
		w.pave_jobs.erase(j)
		w.emit("pave_done", {"job": j.id, "army": j.army, "n": j.done})
		w.notify(int(j.army), "Paving complete (%d tiles)" % int(j.done), Vector2.INF, "info")


## Nearest tile of the job that no other constructor is working.
static func _claim(w: SimWorld, u: SimUnit, j: Dictionary) -> Vector2i:
	var taken := {}
	for o2 in w.army_units(u.army, "constructor"):
		if o2 != u and not o2.orders.is_empty() and o2.orders[0].t == "pave" and int(o2.orders[0].job) == int(j.id) and o2.orders[0].has("tile"):
			taken[o2.orders[0].tile] = true
	var best := Vector2i(-1, -1)
	var bd := INF
	for t in j.tiles:
		if taken.has(t):
			continue
		var d := u.pos.distance_squared_to(Vector2(t.x + 0.5, t.y + 0.5))
		if d < bd:
			bd = d
			best = t
	return best


## Constructors working a job (for the panel and coordination).
static func workers(w: SimWorld, j: Dictionary) -> int:
	var n := 0
	for u in w.army_units(int(j.army), "constructor"):
		if not u.orders.is_empty() and u.orders[0].t == "pave" and int(u.orders[0].job) == int(j.id):
			n += 1
	return n


# --- Shapes (placement tools) -------------------------------------------------------

static func rect_tiles(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			out.append(Vector2i(x, y))
	return out


## A corridor `width` tiles wide along the polyline `pts` (roads).
static func corridor_tiles(pts: Array, width: int) -> Array:
	var out: Array = []
	var seen := {}
	var r := (width - 1) * 0.5
	for k in range(pts.size() - 1):
		var a: Vector2 = Vector2(pts[k]) + Vector2(0.5, 0.5)
		var b: Vector2 = Vector2(pts[k + 1]) + Vector2(0.5, 0.5)
		var steps := maxi(1, int(ceil(a.distance_to(b) * 2.0)))
		var n := (b - a).normalized().orthogonal() if a.distance_to(b) > 0.01 else Vector2(1, 0)
		for s in steps + 1:
			var p := a.lerp(b, float(s) / steps)
			for q in range(-int(ceil(r * 2)), int(ceil(r * 2)) + 1):
				var off := q * 0.5
				if absf(off) > r + 0.01:
					continue
				var pp := p + n * off
				var t := Vector2i(floori(pp.x), floori(pp.y))
				if not seen.has(t):
					seen[t] = true
					out.append(t)
	return out


## Tiles on a closed outline (polygon of tile points), 1 tile wide.
static func outline_tiles(pts: Array) -> Array:
	if pts.size() < 2:
		return []
	var loop: Array = pts.duplicate()
	loop.append(pts[0])
	return corridor_tiles(loop, 1)


## Interior of a closed outline (tile centres inside the polygon) plus the
## outline itself: "Fill Area".
static func fill_tiles(pts: Array) -> Array:
	var out := outline_tiles(pts)
	if pts.size() < 3:
		return out
	var seen := {}
	for t in out:
		seen[t] = true
	var poly := PackedVector2Array()
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for p in pts:
		poly.append(Vector2(p) + Vector2(0.5, 0.5))
		lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
		hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var t := Vector2i(x, y)
			if not seen.has(t) and Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				seen[t] = true
				out.append(t)
	return out


## Is the outline closed (last point back near the first)?
static func is_closed(pts: Array) -> bool:
	return pts.size() >= 4 and Vector2(pts[0]).distance_to(Vector2(pts[-1])) <= 1.5
