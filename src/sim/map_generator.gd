class_name MapGenerator
extends RefCounted
## Builds the Vertical Slice battlefield "Qasr Basin": a 256 x 256 tile desert
## (~1 km square), point-symmetric so neither start is favoured.
##
## Features: two base plateaus (level 2) reachable only by two ramps each
## (natural bottlenecks); a meandering canyon along the NW-SE diagonal with
## three land bridges and two wide basins; mesas and rock formations that
## channel movement; dune fields (slow for wheeled vehicles) and hardpan flats
## (fast); spires; known ore deposits near each base and in the middle; hidden
## rare-earth deposits in the canyon basins and on each flank.

const SIZE := 256
const BASE_LEVEL := 2.0
const CANYON_FLOOR := -1.0

var map: GameMap
var _noise := FastNoiseLite.new()
var _edge_noise := FastNoiseLite.new()
var _kind_noise := FastNoiseLite.new()
var _seed: int


static func generate(p_seed: int = 1) -> GameMap:
	var g := MapGenerator.new()
	return g._build(p_seed)


## Mirror of a tile position under the map's 180 degree symmetry.
static func mirror(p: Vector2) -> Vector2:
	return Vector2(SIZE - p.x, SIZE - p.y)


func _build(p_seed: int) -> GameMap:
	_seed = p_seed
	map = GameMap.new(SIZE, SIZE)
	map.name = "Qasr Basin"
	_noise.seed = p_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.018
	_noise.fractal_octaves = 3
	_edge_noise.seed = p_seed + 7
	_edge_noise.frequency = 0.08
	_kind_noise.seed = p_seed + 13
	_kind_noise.frequency = 0.035
	_kind_noise.fractal_octaves = 2

	var bases := [Vector2(46, 210), mirror(Vector2(46, 210))]
	var ramp_dirs := [Vector2(1, 0), Vector2(0.25, -1).normalized()]
	var mesas := [
		[Vector2(92, 152), 9.0, 1.6], [Vector2(58, 142), 6.0, 1.0], [Vector2(124, 196), 8.0, 1.4],
		[Vector2(88, 238), 6.0, 1.0], [Vector2(22, 150), 7.0, 2.4], [Vector2(110, 160), 5.0, 2.2],
		[Vector2(160, 226), 7.0, 1.2], [Vector2(34, 118), 5.0, 1.2],
	]
	# Pass 1: plains, dunes, hardpan.
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var hv := _plains_height(p)
			var k := Defs.T_SAND
			var kn := _sym_noise(_kind_noise, p)
			var corner := _corner_weight(p)
			if corner > 0.35 and kn > -0.15:
				k = Defs.T_DUNE
				hv += 0.22 * (0.5 + 0.5 * sin((p.x + p.y) * 0.21 + kn * 3.0)) * corner
			elif kn < -0.38 and corner < 0.2:
				k = Defs.T_HARDPAN
				hv -= 0.05
			map.height[map.idx(x, y)] = hv
			map.kind[map.idx(x, y)] = k
	# Pass 2: canyon.
	_carve_canyon()
	# Pass 3: mesas (both halves).
	for m in mesas:
		_mesa(m[0], m[1], m[2])
		_mesa(mirror(m[0]), m[1], m[2])
	# Pass 4: base plateaus and ramps.
	for slot in 2:
		var c: Vector2 = bases[slot]
		_plateau(c, 30.0, slot)
		var chokes := []
		for d in ramp_dirs:
			var dir: Vector2 = d if slot == 0 else -d
			chokes.append(_ramp(c, dir, 30.0, slot))
		map.chokes.append(chokes)
		map.starts.append(Vector2i(int(c.x) - 3, int(c.y) - 3))
	# Pass 5: rock formations and spires.
	_rocks()
	# Pass 6: deposits.
	_deposits(bases)
	map.compute_passability()
	return map


func _sym_noise(n: FastNoiseLite, p: Vector2) -> float:
	# Average with the mirrored sample: exact 180 degree symmetry.
	var q := mirror(p)
	return 0.5 * (n.get_noise_2d(p.x, p.y) + n.get_noise_2d(q.x, q.y))


func _plains_height(p: Vector2) -> float:
	return 0.18 + 0.22 * _sym_noise(_noise, p)


## 0..1 towards the NW and SE corners (dune seas), symmetric.
func _corner_weight(p: Vector2) -> float:
	var a := 1.0 - clampf(p.distance_to(Vector2(0, 0)) / 95.0, 0.0, 1.0)
	var b := 1.0 - clampf(p.distance_to(Vector2(SIZE, SIZE)) / 95.0, 0.0, 1.0)
	return maxf(a, b)


## Irregular radius multiplier for a feature edge, symmetric with its mirror.
func _edge(c: Vector2, ang: float, amount: float) -> float:
	var s := absf(c.x + c.y) * 0.013
	return 1.0 + amount * (0.6 * sin(3.0 * ang + s) + 0.4 * sin(7.0 * ang + s * 2.3))


func _canyon_point(t: float) -> Vector2:
	var base := Vector2(-6, -6).lerp(Vector2(SIZE + 6, SIZE + 6), t)
	var perp := Vector2(1, -1).normalized()
	# offset(1-t) == -offset(t): the canyon maps onto itself under the mirror.
	var off := 22.0 * sin(TAU * 2.0 * t) + 6.0 * sin(TAU * 3.0 * t + PI)
	return base + perp * off


func _canyon_half(t: float) -> float:
	var half := 4.0
	for b in [0.17, 0.83]:
		half += 7.0 * clampf(1.0 - absf(t - b) / 0.045, 0.0, 1.0)
	return half


func _carve_canyon() -> void:
	var samples := 600
	var n := SIZE * SIZE
	var best_d := PackedFloat32Array()
	best_d.resize(n)
	best_d.fill(1e9)
	var best_t := PackedFloat32Array()
	best_t.resize(n)
	for s in samples + 1:
		var t := float(s) / samples
		var c := _canyon_point(t)
		var rr := int(_canyon_half(t) * 1.15) + 2
		for y in range(int(c.y) - rr, int(c.y) + rr + 1):
			for x in range(int(c.x) - rr, int(c.x) + rr + 1):
				if not map.in_bounds(x, y):
					continue
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var i := map.idx(x, y)
				if d < best_d[i]:
					best_d[i] = d
					best_t[i] = t
	var bridges := [0.27, 0.5, 0.73]
	for y in SIZE:
		for x in SIZE:
			var i := map.idx(x, y)
			if best_d[i] > 1e8:
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var bt := best_t[i]
			var half := _canyon_half(bt) * (1.0 + 0.12 * _sym_noise(_edge_noise, p))
			if best_d[i] > half:
				continue
			var depth := 1.0
			for b in bridges:
				if absf(bt - b) < 0.022:
					depth = 0.0
			# ends rise gently so the canyon floor can be entered from the corners
			depth *= clampf(minf(bt, 1.0 - bt) / 0.08, 0.0, 1.0)
			if depth <= 0.0:
				continue
			var floor_h := CANYON_FLOOR + 0.12 * _sym_noise(_noise, p * 2.0)
			map.height[i] = lerpf(map.height[i], floor_h, depth)
			if map.kind[i] == Defs.T_DUNE:
				map.kind[i] = Defs.T_SAND


func _mesa(c: Vector2, r: float, lvl: float) -> void:
	var rr := int(r * 1.6) + 4
	for y in range(int(c.y) - rr, int(c.y) + rr + 1):
		for x in range(int(c.x) - rr, int(c.x) + rr + 1):
			if not map.in_bounds(x, y):
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p - c
			var ang := atan2(d.y, d.x)
			var er := r * _edge(c, ang, 0.18)
			var dist := d.length()
			var i := map.idx(x, y)
			if dist <= er:
				map.height[i] = maxf(map.height[i], lvl + 0.08 * _sym_noise(_noise, p * 3.0))
				map.kind[i] = Defs.T_ROCK if dist > er - 1.2 else Defs.T_SAND
			elif dist <= er + 2.2:
				# talus: rough rock at the foot of the mesa
				map.kind[i] = Defs.T_ROCK


func _plateau(c: Vector2, r: float, _slot: int) -> void:
	var rr := int(r * 1.4) + 2
	for y in range(int(c.y) - rr, int(c.y) + rr + 1):
		for x in range(int(c.x) - rr, int(c.x) + rr + 1):
			if not map.in_bounds(x, y):
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p - c
			var ang := atan2(d.y, d.x)
			var er := r * _edge(c, ang, 0.1)
			var dist := d.length()
			var i := map.idx(x, y)
			if dist <= er:
				map.height[i] = BASE_LEVEL + 0.04 * _sym_noise(_noise, p * 2.0)
				map.kind[i] = Defs.T_SAND if dist < er - 1.0 else Defs.T_ROCK
				if map.kind[i] == Defs.T_DUNE:
					map.kind[i] = Defs.T_SAND
			elif dist <= er + 2.0 and map.height[i] < BASE_LEVEL - 0.6:
				map.kind[i] = Defs.T_ROCK


## A ramp from the plateau top down to the plains; returns its choke record.
func _ramp(c: Vector2, dir: Vector2, r: float, _slot: int) -> Dictionary:
	var ang := atan2(dir.y, dir.x)
	var er := r * _edge(c, ang, 0.1)
	var a := c + dir * (er - 3.0)
	var b := c + dir * (er + 10.0)
	var half_w := 3.6
	var bottom_h := _plains_height(b)
	var seg := b - a
	var seg_len := seg.length()
	for y in range(int(minf(a.y, b.y)) - 6, int(maxf(a.y, b.y)) + 7):
		for x in range(int(minf(a.x, b.x)) - 6, int(maxf(a.x, b.x)) + 7):
			if not map.in_bounds(x, y):
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(seg) / (seg_len * seg_len), 0.0, 1.0)
			var proj := a + seg * t
			var side := p.distance_to(proj)
			var i := map.idx(x, y)
			if side <= half_w:
				map.height[i] = lerpf(BASE_LEVEL, bottom_h, smoothstep(0.0, 1.0, t))
				map.kind[i] = Defs.T_SAND
			elif side <= half_w + 1.5 and t > 0.05 and t < 0.98:
				map.kind[i] = Defs.T_ROCK if map.height[i] < BASE_LEVEL - 0.5 else map.kind[i]
	return {"top": c + dir * (er - 5.0), "bottom": b + dir * 3.0, "dir": dir}


func _rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 31 + 5
	var spots := []
	for n in 26:
		var p := Vector2(rng.randf_range(12, SIZE - 12), rng.randf_range(12, SIZE - 12))
		if p.y < p.x:
			p = mirror(p)
		spots.append(p)
	for p in spots:
		for q in [p, mirror(p)]:
			if _protected(q):
				continue
			var r := rng.randf_range(1.2, 3.2)
			var tall := rng.randf() < 0.45
			var rr := int(r) + 3
			for y in range(int(q.y) - rr, int(q.y) + rr + 1):
				for x in range(int(q.x) - rr, int(q.x) + rr + 1):
					if not map.in_bounds(x, y):
						continue
					var d := Vector2(x + 0.5, y + 0.5).distance_to(q)
					var i := map.idx(x, y)
					if d <= r:
						map.kind[i] = Defs.T_ROCK
						if tall:
							map.height[i] = maxf(map.height[i], map.height[i] + 1.4 + 1.2 * (1.0 - d / r))
					elif d <= r + 1.5:
						map.kind[i] = Defs.T_ROCK


func _protected(p: Vector2) -> bool:
	for b in [Vector2(46, 210), mirror(Vector2(46, 210))]:
		if p.distance_to(b) < 48.0:
			return true
	for t in [0.17, 0.27, 0.5, 0.73, 0.83]:
		if p.distance_to(_canyon_point(t)) < 18.0:
			return true
	for d in _deposit_specs():
		if p.distance_to(d[1]) < 12.0 or p.distance_to(mirror(d[1])) < 12.0:
			return true
	return false


## [type, centre (SW half), radius, hidden, yield]
func _deposit_specs() -> Array:
	return [
		["ore", Vector2(62, 200), 3.5, false, 1.0],
		["ore", Vector2(34, 224), 3.5, false, 1.0],
		["ore", Vector2(96, 220), 4.0, false, 1.1],
		["ore", Vector2(100, 128), 4.5, false, 1.3],
		["ore", Vector2(52, 172), 3.5, false, 1.0],
		["rare", _canyon_point(0.17), 3.5, true, 1.0],
		["rare", Vector2(26, 92), 3.5, true, 1.0],
	]


func _deposits(_bases: Array) -> void:
	var specs := _deposit_specs()
	var placed := []
	for s in specs:
		placed.append(s)
		var m: Array = s.duplicate()
		m[1] = mirror(s[1])
		placed.append(m)
	for s in placed:
		var dep := Deposit.new(map.deposits.size(), s[0], s[1], s[2], s[3], s[4])
		map.deposits.append(dep)
		var c: Vector2 = s[1]
		var r: float = s[2]
		# flatten to the mean height of the area and mark the tiles
		var sum := 0.0
		var cnt := 0
		var rr := int(r) + 3
		for y in range(int(c.y) - rr, int(c.y) + rr + 1):
			for x in range(int(c.x) - rr, int(c.x) + rr + 1):
				if map.in_bounds(x, y) and Vector2(x + 0.5, y + 0.5).distance_to(c) <= r + 1.5:
					sum += map.height[map.idx(x, y)]
					cnt += 1
		var mean := sum / maxf(1.0, cnt)
		for y in range(int(c.y) - rr, int(c.y) + rr + 1):
			for x in range(int(c.x) - rr, int(c.x) + rr + 1):
				if not map.in_bounds(x, y):
					continue
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var i := map.idx(x, y)
				if d <= r + 1.5:
					map.height[i] = mean
					if map.kind[i] != Defs.T_HARDPAN:
						map.kind[i] = Defs.T_SAND
				if d <= r:
					map.deposit_at[i] = dep.id
		if not dep.hidden:
			dep.known[0] = true
			dep.known[1] = true
