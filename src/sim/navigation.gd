class_name Navigation
extends RefCounted
## Ground pathfinding: one AStarGrid2D per ground movement class (wheeled,
## tracked, legged) over the tile grid. Terrain passability and costs come from
## GameMap; structures (including walls) block every class while they stand.

var map: GameMap
var grids: Array = []         ## AStarGrid2D per class
var blocked := PackedByteArray()  ## 1 = a structure stands here
var queries := 0              ## statistics
var now := 0.0                ## simulation time (set by SimWorld each tick)
## Unreachable goals: (class, goal tile) -> [closest reachable tile, time].
## A search towards an unreachable tile explores everything reachable, which
## is expensive; for a few seconds later searches aim at the remembered
## closest tile instead (cheap, heuristic-guided).
var _partial := {}
const PARTIAL_TTL := 6.0


func _init(p_map: GameMap) -> void:
	map = p_map
	blocked.resize(map.w * map.h)
	for c in 3:
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, map.w, map.h)
		g.cell_size = Vector2(1, 1)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		var pas: PackedByteArray = map.passable[c]
		var cost: PackedFloat32Array = map.cost[c]
		for y in map.h:
			for x in map.w:
				var i := y * map.w + x
				if pas[i] == 0:
					g.set_point_solid(Vector2i(x, y), true)
				elif cost[i] != 1.0:
					g.set_point_weight_scale(Vector2i(x, y), cost[i])
		grids.append(g)


func set_blocked(rect: Rect2i, on: bool) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not map.in_bounds(x, y):
				continue
			var i := y * map.w + x
			if not on:
				_partial.clear() # something opened: unreachable goals may be reachable now
			blocked[i] = 1 if on else 0
			for c in 3:
				var solid: bool = on or map.passable[c][i] == 0
				grids[c].set_point_solid(Vector2i(x, y), solid)


func is_open(move_class: int, x: int, y: int) -> bool:
	if move_class == Defs.MOVE_AIR:
		return map.in_bounds(x, y)
	if not map.in_bounds(x, y):
		return false
	var i := y * map.w + x
	return blocked[i] == 0 and map.passable[move_class][i] == 1


## Nearest open tile to `t` within `max_r` (spiral by rings), or (-1, -1).
func nearest_open(move_class: int, t: Vector2i, max_r: int = 16) -> Vector2i:
	if is_open(move_class, t.x, t.y):
		return t
	for r in range(1, max_r + 1):
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var x := t.x + dx
				var y := t.y + dy
				if is_open(move_class, x, y):
					var d := float(dx * dx + dy * dy)
					if d < bd:
						bd = d
						best = Vector2i(x, y)
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Path of tile-centre waypoints from `from` to `to` (partial if unreachable).
## Collinear points are removed; the last point is `to` when it is reachable.
func find_path(move_class: int, from: Vector2, to: Vector2) -> PackedVector2Array:
	queries += 1
	var out := PackedVector2Array()
	var a := nearest_open(move_class, Vector2i(int(from.x), int(from.y)), 6)
	var b := nearest_open(move_class, Vector2i(int(to.x), int(to.y)), 20)
	if a.x < 0 or b.x < 0:
		return out
	var g: AStarGrid2D = grids[move_class]
	var key := Vector3i(move_class, b.x, b.y)
	var aim := b
	if _partial.has(key) and now - float(_partial[key][1]) < PARTIAL_TTL:
		aim = nearest_open(move_class, _partial[key][0], 4)
		if aim.x < 0:
			aim = b
	var ids := g.get_id_path(a, aim, true)
	if ids.is_empty():
		return out
	if aim == b and ids[ids.size() - 1] != b:
		_partial[key] = [ids[ids.size() - 1], now]
	var prev_dir := Vector2i.ZERO
	for i in range(1, ids.size()):
		var d: Vector2i = ids[i] - ids[i - 1]
		if d != prev_dir and i > 1:
			out.append(Vector2(ids[i - 1].x + 0.5, ids[i - 1].y + 0.5))
		prev_dir = d
	var last: Vector2i = ids[ids.size() - 1]
	if last == Vector2i(int(to.x), int(to.y)):
		out.append(to)
	else:
		out.append(Vector2(last.x + 0.5, last.y + 0.5))
	return out


## True if a ground class can reach `to` from `from` (exact tile).
func reachable(move_class: int, from: Vector2, to: Vector2) -> bool:
	var a := nearest_open(move_class, Vector2i(int(from.x), int(from.y)), 6)
	var b := Vector2i(int(to.x), int(to.y))
	if a.x < 0 or not is_open(move_class, b.x, b.y):
		return false
	var ids: Array[Vector2i] = grids[move_class].get_id_path(a, b, false)
	return not ids.is_empty()
