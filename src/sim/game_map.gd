class_name GameMap
extends RefCounted
## Terrain of the battlefield: per-tile height (in levels), surface kind,
## mineral deposits, start positions and per-movement-class passability.
## Index = y * w + x. One tile ~ 4 m.

var w: int
var h: int
var name := ""
var height := PackedFloat32Array()   ## levels (Defs.LEVEL_H world units each)
var kind := PackedByteArray()        ## Defs.T_*
var deposit_at := PackedInt32Array() ## deposit id or -1
var deposits: Array = []             ## Array[Deposit]
var starts: Array = []               ## HQ top-left tile (Vector2i) per army slot
var chokes: Array = []               ## per slot: Array of {"top": Vector2, "bottom": Vector2, "dir": Vector2}
## Static passability per movement class (0 wheeled, 1 tracked, 2 legged): 1 = passable.
var passable: Array = []
## Movement cost multiplier per class (>= 1 slows).
var cost: Array = []

const MAX_STEP := 0.55        ## wheeled / tracked: max level difference to a neighbour
const MAX_STEP_LEGGED := 1.35


func _init(p_w: int, p_h: int) -> void:
	w = p_w
	h = p_h
	var n := w * h
	height.resize(n)
	kind.resize(n)
	deposit_at.resize(n)
	deposit_at.fill(-1)


func idx(x: int, y: int) -> int:
	return y * w + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func level(x: int, y: int) -> float:
	x = clampi(x, 0, w - 1)
	y = clampi(y, 0, h - 1)
	return height[y * w + x]


## Bilinear height (levels) at a continuous tile position (tile centres at +0.5).
func level_at(p: Vector2) -> float:
	var fx := p.x - 0.5
	var fy := p.y - 0.5
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := fx - x0
	var ty := fy - y0
	var a := lerpf(level(x0, y0), level(x0 + 1, y0), tx)
	var b := lerpf(level(x0, y0 + 1), level(x0 + 1, y0 + 1), tx)
	return lerpf(a, b, ty)


## Height of the tile under p, in world units (no interpolation across cliffs).
func world_y(p: Vector2) -> float:
	return level(int(p.x), int(p.y)) * Defs.LEVEL_H


func kind_at(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return Defs.T_ROCK
	return kind[y * w + x]


func max_step(x: int, y: int) -> float:
	var c := level(x, y)
	var m := 0.0
	m = maxf(m, absf(c - level(x + 1, y)))
	m = maxf(m, absf(c - level(x - 1, y)))
	m = maxf(m, absf(c - level(x, y + 1)))
	m = maxf(m, absf(c - level(x, y - 1)))
	return m


## Recompute static passability and costs after generation.
func compute_passability() -> void:
	passable.clear()
	cost.clear()
	var n := w * h
	for c in 3:
		var p := PackedByteArray()
		p.resize(n)
		var co := PackedFloat32Array()
		co.resize(n)
		passable.append(p)
		cost.append(co)
	for y in h:
		for x in w:
			var i := y * w + x
			var k := kind[i]
			var st := max_step(x, y)
			var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
			# wheeled
			var ok := not edge and k != Defs.T_ROCK and st <= MAX_STEP
			passable[0][i] = 1 if ok else 0
			cost[0][i] = 2.2 if k == Defs.T_DUNE else (0.8 if k == Defs.T_HARDPAN else 1.0)
			# tracked
			passable[1][i] = 1 if ok else 0
			cost[1][i] = 1.35 if k == Defs.T_DUNE else 1.0
			# legged: rock and low escarpments
			var okl := not edge and st <= MAX_STEP_LEGGED
			passable[2][i] = 1 if okl else 0
			cost[2][i] = 1.5 if (k == Defs.T_ROCK or st > MAX_STEP) else 1.0


func is_passable(move_class: int, x: int, y: int) -> bool:
	if move_class == Defs.MOVE_AIR:
		return in_bounds(x, y)
	if not in_bounds(x, y):
		return false
	return passable[move_class][y * w + x] == 1


## Speed multiplier (<= 1) for a ground class on a tile.
func speed_mult(move_class: int, x: int, y: int) -> float:
	if move_class == Defs.MOVE_AIR or not in_bounds(x, y):
		return 1.0
	return 1.0 / maxf(0.5, cost[move_class][y * w + x])


func deposit(id: int) -> Deposit:
	return deposits[id]


func start_center(slot: int) -> Vector2:
	var s: Vector2i = starts[slot]
	return Vector2(s.x + 3.0, s.y + 3.0)
