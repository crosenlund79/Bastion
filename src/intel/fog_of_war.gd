class_name FogOfWar
extends RefCounted
## Per-army visibility on a coarse grid (CELL tiles per cell). "visible" is
## recomputed from the army's own units and buildings; "explored" remembers
## every cell ever seen.

const CELL := 2

var cw: int
var ch: int
var visible := PackedByteArray()
var explored := PackedByteArray()
var version := 0              ## increments on every update (view refresh)
static var _discs := {}


func _init(map_w: int, map_h: int) -> void:
	cw = map_w / CELL
	ch = map_h / CELL
	visible.resize(cw * ch)
	explored.resize(cw * ch)


static func _disc(r: int) -> PackedInt32Array:
	if _discs.has(r):
		return _discs[r]
	var out := PackedInt32Array()
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r + r:
				out.append(dx)
				out.append(dy)
	_discs[r] = out
	return out


func begin() -> void:
	visible.fill(0)


## Reveal a disc of `radius` tiles around tile position p.
func stamp(p: Vector2, radius: float) -> void:
	var cx := int(p.x) / CELL
	var cy := int(p.y) / CELL
	var d := _disc(maxi(1, int(round(radius / CELL))))
	var n := d.size()
	var i := 0
	while i < n:
		var x := cx + d[i]
		var y := cy + d[i + 1]
		i += 2
		if x < 0 or y < 0 or x >= cw or y >= ch:
			continue
		var k := y * cw + x
		visible[k] = 1
		explored[k] = 1


func finish() -> void:
	version += 1


func is_visible(p: Vector2) -> bool:
	var x := int(p.x) / CELL
	var y := int(p.y) / CELL
	if x < 0 or y < 0 or x >= cw or y >= ch:
		return false
	return visible[y * cw + x] == 1


func is_explored(p: Vector2) -> bool:
	var x := int(p.x) / CELL
	var y := int(p.y) / CELL
	if x < 0 or y < 0 or x >= cw or y >= ch:
		return false
	return explored[y * cw + x] == 1


## Reveal everything (debug / observer).
func reveal_all() -> void:
	visible.fill(1)
	explored.fill(1)
	version += 1
