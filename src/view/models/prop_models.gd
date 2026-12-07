class_name PropModels
extends RefCounted
## Scenery and effect models (1/8 tile voxels): desert boulders, scrub, ore
## and rare-earth heaps, destroyed-structure rubble, crates and a small
## strip-mining rig. Origin at the ground centre. Props carry no army, so they
## use SOLID / METAL / GLOW materials only (no paint or team colours).

const V := 1.0 / 8.0

const S := VoxelMat.SOLID
const M := VoxelMat.METAL
const LIT := VoxelMat.GLOW

const ROCK := Color(0.66, 0.53, 0.4)
const ROCK_L := Color(0.76, 0.63, 0.49)
const ROCK_D := Color(0.5, 0.39, 0.3)


static func build(type: String) -> Dictionary:
	match type:
		"rock_a": return {"body": _rock_a()}
		"rock_b": return {"body": _rock_b()}
		"rock_c": return {"body": _rock_c()}
		"scrub": return {"body": _scrub()}
		"ore_pile": return {"body": _heap(16, 4, [Color(0.27, 0.25, 0.24), Color(0.34, 0.27, 0.24), Color(0.42, 0.29, 0.23), Color(0.31, 0.28, 0.27)], 0.0, 11)}
		"rare_pile": return {"body": _heap(14, 4, [Color(0.44, 0.41, 0.47), Color(0.5, 0.5, 0.32), Color(0.58, 0.52, 0.32), Color(0.4, 0.44, 0.34)], 0.05, 23)}
		"rubble": return {"body": _rubble()}
		"crate_stack": return {"body": _crates()}
		"mining_rig": return {"body": _mining_rig()}
	push_warning("PropModels: no model for %s" % type)
	var g := _grid(6, 4, 6)
	g.box(Vector3i(0, 0, 0), Vector3i(5, 3, 5), S, ROCK)
	return {"body": g}


static func _grid(lx: int, ly: int, lz: int) -> VoxelGrid:
	return VoxelGrid.new(Vector3i(lx, ly, lz), V, Vector3(-lx * V * 0.5, 0, -lz * V * 0.5))


## Sandstone colouring: horizontal strata, sun-bleached tops, darker base.
static func _rock_colour(g: VoxelGrid, s: int) -> void:
	var n := g.inner()
	for y in n.y:
		for z in n.z:
			for x in n.x:
				if g.get_m(x, y, z) == 0:
					continue
				var band := VoxelArt.noise3(x, y * 2.0, z, 5.0, s)
				var c := ROCK.lerp(ROCK_L, 0.6) if (y + int(band * 3.0)) % 3 == 0 else ROCK
				if g.get_m(x, y + 1, z) == 0:
					c = c.lerp(ROCK_L, 0.5)
				if y == 0:
					c = c.lerp(ROCK_D, 0.6)
				c = c * (0.92 + VoxelArt.hash3(x, y, z, s) * 0.12)
				g.set_v(x, y, z, S, c)


static func _rock_a() -> VoxelGrid:
	var g := _grid(12, 9, 12)
	VoxelArt.blob(g, Vector3(5.5, 2.5, 6), Vector3(4.2, 4.0, 3.8), S, ROCK, 1.4, 3, 3.0)
	VoxelArt.blob(g, Vector3(9, 1, 8.5), Vector3(2.0, 1.8, 2.0), S, ROCK, 0.6, 4, 2.0)
	VoxelArt.blob(g, Vector3(2, 0.5, 2.5), Vector3(1.4, 1.2, 1.4), S, ROCK, 0.4, 5, 2.0)
	g.carve(Vector3i(0, 7, 0), Vector3i(11, 8, 11))
	_rock_colour(g, 7)
	return g


static func _rock_b() -> VoxelGrid:
	var g := _grid(14, 6, 12)
	VoxelArt.blob(g, Vector3(5, 1.5, 5), Vector3(3.6, 2.6, 3.2), S, ROCK, 1.0, 13, 2.5)
	VoxelArt.blob(g, Vector3(10, 1, 7), Vector3(2.6, 2.0, 2.6), S, ROCK, 0.8, 14, 2.5)
	VoxelArt.blob(g, Vector3(6.5, 0.5, 9.5), Vector3(1.8, 1.4, 1.6), S, ROCK, 0.5, 15, 2.0)
	VoxelArt.blob(g, Vector3(11.5, 0.5, 2.5), Vector3(1.2, 1.0, 1.2), S, ROCK, 0.3, 16, 2.0)
	_rock_colour(g, 17)
	return g


static func _rock_c() -> VoxelGrid:
	var g := _grid(10, 12, 10)
	# Weathered pillar with a broken slab leaning against it.
	for y in 10:
		var r := 2.8 - y * 0.12
		var cx := 4.5 + sin(y * 0.6) * 0.5
		VoxelArt.blob(g, Vector3(cx, y, 4.5), Vector3(r, 0.6, r * 0.85), S, ROCK, 0.7, 21 + y, 2.0)
	VoxelArt.blob(g, Vector3(7.5, 1.5, 7), Vector3(1.4, 2.2, 2.0), S, ROCK, 0.4, 31, 2.0)
	VoxelArt.blob(g, Vector3(1.5, 0.5, 7.5), Vector3(1.2, 0.9, 1.2), S, ROCK, 0.3, 32, 2.0)
	_rock_colour(g, 33)
	return g


static func _scrub() -> VoxelGrid:
	var g := _grid(8, 6, 8)
	var wood := Color(0.42, 0.32, 0.22)
	for k in 6:
		var ang := k * TAU / 6.0 + 0.3
		var tip := Vector3(3.5 + cos(ang) * 3.0, 3.0 + (k % 3) * 0.8, 3.5 + sin(ang) * 3.0)
		VoxelArt.line(g, Vector3(3.5, 0, 3.5), tip, 0, S, wood)
	g.box(Vector3i(3, 0, 3), Vector3i(4, 1, 4), S, wood)
	var leaf := [Color(0.5, 0.5, 0.33), Color(0.62, 0.57, 0.37), Color(0.44, 0.45, 0.3), Color(0.58, 0.5, 0.34)]
	for y in range(1, 6):
		for z in 8:
			for x in 8:
				var d := Vector2(x - 3.5, z - 3.5).length()
				var reach := 3.6 - absf(y - 3.0) * 0.6
				if d > reach:
					continue
				if VoxelArt.hash3(x, y, z, 41) > 0.42:
					continue
				var c: Color = leaf[int(VoxelArt.hash3(x, y, z, 42) * 3.99)]
				g.set_v(x, y, z, S, c)
	return g


## Heap of gravel: overlapping mounds, mixed stone colours, optional METAL glints.
static func _heap(size: int, h: int, cols: Array, glint: float, s: int) -> VoxelGrid:
	var g := _grid(size, h + 2, size)
	var mounds := [Vector3(size * 0.42, h, size * 0.48), Vector3(size * 0.7, h * 0.65, size * 0.32), Vector3(size * 0.3, h * 0.55, size * 0.74), Vector3(size * 0.72, h * 0.45, size * 0.72)]
	var rad := size * 0.36
	for z in size:
		for x in size:
			var top := -1.0
			for m in mounds:
				var mv: Vector3 = m
				var d := Vector2(x + 0.5 - mv.x, z + 0.5 - mv.z).length() / rad
				if d < 1.0:
					top = maxf(top, mv.y * (1.0 - d * d))
			top += (VoxelArt.noise3(x, 0, z, 2.5, s) - 0.5) * 1.6
			if top < 0.3:
				if VoxelArt.hash3(x, 0, z, s + 1) > 0.8 and top > -0.8:
					g.set_v(x, 0, z, S, cols[0] * 0.9)
				continue
			for y in range(0, int(top) + 1):
				# Colour patches (low-frequency), fine grain per voxel.
				var nv := VoxelArt.noise3(x, y * 1.5, z, 2.2, s + 2) * 0.8 + VoxelArt.hash3(x, y, z, s + 5) * 0.2
				var k := clampi(int(nv * cols.size()), 0, cols.size() - 1)
				var c: Color = cols[k]
				c = c * (0.86 + VoxelArt.hash3(x, y, z, s + 3) * 0.2)
				if glint > 0.0 and VoxelArt.hash3(x, y, z, s + 4) < glint:
					g.set_v(x, y, z, M, Color(0.72, 0.76, 0.62))
				else:
					g.set_v(x, y, z, S, c)
	return g


static func _rubble() -> VoxelGrid:
	var g := _grid(16, 7, 16)
	var conc := [VoxelArt.CONCRETE, VoxelArt.CONCRETE_D, VoxelArt.CONCRETE_L, Color(0.6, 0.55, 0.48)]
	# Debris bed.
	for z in 16:
		for x in 16:
			var d := Vector2(x - 7.5, z - 7.5).length() / 8.0
			var top := (1.0 - d) * 2.6 + (VoxelArt.noise3(x, 0, z, 2.5, 51) - 0.5) * 2.0
			if top < 0.2:
				if VoxelArt.hash3(x, 0, z, 52) > 0.7 and d < 1.05:
					g.set_v(x, 0, z, S, conc[1])
				continue
			for y in range(0, int(top) + 1):
				var c: Color = conc[int(VoxelArt.hash3(x, y, z, 53) * 3.99)]
				g.set_v(x, y, z, S, c * (0.88 + VoxelArt.hash3(x, y, z, 54) * 0.2))
	# Broken slabs (tilted).
	for k in 5:
		var cx := 3.0 + VoxelArt.hash3(k, 1, 0, 55) * 10.0
		var cz := 3.0 + VoxelArt.hash3(k, 2, 0, 55) * 10.0
		var w := 2 + int(VoxelArt.hash3(k, 3, 0, 55) * 2.5)
		var tilt := 0.3 + VoxelArt.hash3(k, 4, 0, 55) * 0.6
		for i in range(-w, w + 1):
			for j in range(-1, 2):
				var y := 1 + int(round((i + w) * tilt))
				g.set_v(int(cx) + i, y, int(cz) + j, S, VoxelArt.CONCRETE_L * 0.95)
				g.set_v(int(cx) + i, y - 1, int(cz) + j, S, VoxelArt.CONCRETE_D)
	# Twisted steel: an I-beam and rebar.
	VoxelArt.line(g, Vector3(2, 1, 11), Vector3(11, 4, 13), 0, M, VoxelArt.STEEL_D)
	VoxelArt.line(g, Vector3(2, 2, 11), Vector3(11, 5, 13), 0, S, VoxelArt.RUST_D)
	for k in 6:
		var b := Vector3(3 + k * 2, 1, 4 + (k % 3) * 3)
		var t := b + Vector3(VoxelArt.hash3(k, 0, 1, 56) * 3.0 - 1.5, 2.5 + VoxelArt.hash3(k, 0, 2, 56) * 2.0, VoxelArt.hash3(k, 0, 3, 56) * 3.0 - 1.5)
		VoxelArt.line(g, b, t, 0, S, VoxelArt.RUST if k % 2 == 0 else VoxelArt.STEEL_D)
	# Scorching.
	var n := g.inner()
	for y in n.y:
		for z in n.z:
			for x in n.x:
				if g.get_m(x, y, z) == 0:
					continue
				var sc := VoxelArt.noise3(x, y, z, 3.0, 57)
				if sc > 0.55:
					VoxelArt.tint(g, Vector3i(x, y, z), Vector3i(x, y, z), VoxelArt.shade(lerpf(0.9, 0.3, (sc - 0.55) / 0.45)))
	return g


static func _crates() -> VoxelGrid:
	var g := _grid(10, 7, 10)
	var olive := Color(0.42, 0.44, 0.32)
	# Pallet.
	g.box(Vector3i(0, 0, 0), Vector3i(5, 0, 5), S, VoxelArt.WOOD * 0.8)
	# Wooden crates.
	_crate(g, Vector3i(0, 1, 0), Vector3i(2, 3, 2), VoxelArt.WOOD)
	_crate(g, Vector3i(3, 1, 0), Vector3i(5, 3, 2), VoxelArt.WOOD * 0.92)
	_crate(g, Vector3i(0, 1, 3), Vector3i(2, 3, 5), VoxelArt.WOOD * 0.96)
	_crate(g, Vector3i(1, 4, 1), Vector3i(3, 5, 3), VoxelArt.WOOD)
	# Military ammo boxes.
	g.box(Vector3i(3, 1, 3), Vector3i(5, 2, 4), S, olive)
	g.box(Vector3i(3, 2, 3), Vector3i(5, 2, 3), S, olive * 0.85)
	g.set_v(4, 2, 5, S, VoxelArt.HAZ_Y)
	# Oil drums.
	for d in [Vector3i(7, 0, 7), Vector3i(7, 0, 3), Vector3i(3, 0, 7)]:
		var red: bool = d.x == d.z
		var dc := Color(0.5, 0.2, 0.13) if red else Color(0.27, 0.33, 0.38)
		g.box(d, d + Vector3i(1, 2, 1), S, dc)
		g.box(d + Vector3i(0, 1, 0), d + Vector3i(1, 1, 1), S, dc * 0.8)
		g.set_v(d.x, 2, d.z, M, VoxelArt.STEEL)
	g.box(Vector3i(5, 0, 8), Vector3i(6, 0, 9), S, Color(0.5, 0.2, 0.13))
	VoxelArt.grain(g, 0.06, 61)
	return g


static func _crate(g: VoxelGrid, a: Vector3i, b: Vector3i, c: Color) -> void:
	g.box(a, b, S, c)
	for y in [a.y, b.y]:
		g.repaint(Vector3i(a.x, y, a.z), Vector3i(b.x, y, b.z), S, c * 0.78)
	g.repaint(Vector3i(a.x, a.y, a.z), Vector3i(a.x, b.y, a.z), S, c * 0.78)
	g.repaint(Vector3i(b.x, a.y, b.z), Vector3i(b.x, b.y, b.z), S, c * 0.78)


static func _mining_rig() -> VoxelGrid:
	var g := _grid(16, 13, 16)
	var yel := Color(0.86, 0.64, 0.16)
	var yel_d := Color(0.7, 0.5, 0.12)
	# Skid frame on the deposit.
	g.box(Vector3i(1, 0, 3), Vector3i(14, 0, 4), M, VoxelArt.STEEL_D)
	g.box(Vector3i(1, 0, 11), Vector3i(14, 0, 12), M, VoxelArt.STEEL_D)
	g.box(Vector3i(2, 1, 3), Vector3i(13, 1, 12), S, VoxelArt.STEEL)
	# Engine house with exhaust and lamp.
	g.box(Vector3i(2, 2, 8), Vector3i(6, 5, 12), S, yel)
	g.box(Vector3i(2, 6, 8), Vector3i(6, 6, 12), S, yel_d)
	for z in [9, 11]:
		g.repaint(Vector3i(2, 3, z), Vector3i(2, 4, z), S, VoxelArt.STEEL_D)
	g.box(Vector3i(3, 7, 11), Vector3i(3, 9, 11), M, VoxelArt.GUN)
	g.set_v(6, 5, 13, LIT, Color(1, 1, 1))
	# Receiving hopper.
	VoxelArt.stack(g, 2, [Vector4i(9, 11, 9, 11), Vector4i(8, 12, 8, 12), Vector4i(7, 13, 7, 13), Vector4i(7, 13, 7, 13)], S, yel)
	g.carve(Vector3i(8, 5, 8), Vector3i(12, 5, 12))
	g.box(Vector3i(8, 4, 8), Vector3i(12, 4, 12), S, Color(0.42, 0.29, 0.23))
	VoxelArt.hazard(g, Vector3i(7, 5, 7), Vector3i(13, 5, 13), 1)
	# Inclined conveyor rising to a discharge head.
	for k in 10:
		var x := 2 + k
		var y := 2 + int(k * 0.8)
		g.box(Vector3i(x, y, 5), Vector3i(x, y, 6), VoxelMat.TRACK, VoxelArt.TRACK_C * (0.8 if k % 2 == 0 else 1.0))
		g.set_v(x, y - 1, 4, M, VoxelArt.STEEL)
		g.set_v(x, y - 1, 7, M, VoxelArt.STEEL)
		if k % 3 == 0:
			g.box(Vector3i(x, 1, 4), Vector3i(x, y - 1, 4), S, VoxelArt.STEEL_D)
	g.box(Vector3i(12, 9, 4), Vector3i(13, 10, 7), S, yel)
	# Excavator arm with bucket reaching into the ground.
	g.cylinder("y", Vector3(11, 0, 3), 1.5, 2, 2, S, VoxelArt.STEEL_D)
	g.box(Vector3i(10, 3, 2), Vector3i(12, 4, 4), S, yel)
	VoxelArt.line(g, Vector3(11, 4, 3), Vector3(14, 9, 3), 0.6, S, yel_d)
	VoxelArt.line(g, Vector3(14, 9, 3), Vector3(15, 3, 1), 0.6, S, yel_d)
	g.box(Vector3i(14, 0, 0), Vector3i(15, 2, 2), M, VoxelArt.STEEL)
	VoxelArt.line(g, Vector3(12, 5, 2), Vector3(14, 8, 2), 0, M, VoxelArt.STEEL_L)
	g.set_v(11, 5, 3, VoxelMat.GLOW_RED, Color(1, 1, 1))
	VoxelArt.grain(g, 0.05, 71)
	return g
