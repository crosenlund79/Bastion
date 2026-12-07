class_name BuildingModels
extends RefCounted
## Procedural voxel models of structures (1/8 tile voxels, ~0.5 m). Model
## space origin at the footprint centre, ground level; models stay inside
## their footprint (Defs.BUILDINGS[type].size: x along +x, y along +z).
## Moving parts ("turret", "dish") are separate grids whose origin is their
## pivot. Desert-industrial palette: concrete and steel (SOLID) with army
## paint cladding (PAINT_A / PAINT_B) and TEAM markings for ownership.

const V := 1.0 / 8.0

const A := VoxelMat.PAINT_A
const B := VoxelMat.PAINT_B
const T := VoxelMat.TEAM
const S := VoxelMat.SOLID
const M := VoxelMat.METAL
const GL := VoxelMat.GLASS
const LIT := VoxelMat.GLOW
const RED := VoxelMat.GLOW_RED
const CY := VoxelMat.GLOW_CYAN

const W := Color(1, 1, 1)
const WD := Color(0.86, 0.86, 0.86)

const C := VoxelArt.CONCRETE
const CD := VoxelArt.CONCRETE_D
const CL := VoxelArt.CONCRETE_L


static func build(type: String) -> Dictionary:
	match type:
		"hq": return _hq()
		"power_plant": return _power_plant()
		"refinery": return _refinery()
		"factory": return _factory()
		"airfield": return _airfield()
		"research": return _research()
		"pylon": return _pylon()
		"node": return _node()
		"wall": return _wall()
		"gun": return _gun()
		"aa_site": return _aa_site()
		"radar": return _radar()
	push_warning("BuildingModels: no model for %s" % type)
	var g := _grid(type, 8)
	_pad(g)
	return {"body": g}


# --- helpers -------------------------------------------------------------------

static func _grid(type: String, ly: int) -> VoxelGrid:
	var s: Vector2i = Defs.BUILDINGS[type].size
	var lx := s.x * 8
	var lz := s.y * 8
	return VoxelGrid.new(Vector3i(lx, ly, lz), V, Vector3(-lx * V * 0.5, 0, -lz * V * 0.5))


static func _part(lx: int, ly: int, lz: int, px: float, py: float, pz: float) -> VoxelGrid:
	return VoxelGrid.new(Vector3i(lx, ly, lz), V, Vector3(-px * V, -py * V, -pz * V))


## Position of a voxel-space point of a grid in that grid's model space.
static func _bp(g: VoxelGrid, x: float, y: float, z: float) -> Vector3:
	return g.origin + Vector3.ONE * V + Vector3(x, y, z) * V


## Concrete foundation slab (y 0) with a darker footing rim.
static func _pad(g: VoxelGrid, inset: int = 0, col: Color = C) -> void:
	var n := g.inner()
	g.box(Vector3i(inset, 0, inset), Vector3i(n.x - 1 - inset, 0, n.z - 1 - inset), S, col)
	g.repaint(Vector3i(inset, 0, inset), Vector3i(n.x - 1 - inset, 0, inset), S, CD)
	g.repaint(Vector3i(inset, 0, n.z - 1 - inset), Vector3i(n.x - 1 - inset, 0, n.z - 1 - inset), S, CD)
	g.repaint(Vector3i(inset, 0, inset), Vector3i(inset, 0, n.z - 1 - inset), S, CD)
	g.repaint(Vector3i(n.x - 1 - inset, 0, inset), Vector3i(n.x - 1 - inset, 0, n.z - 1 - inset), S, CD)


## Clad industrial block: concrete plinth, corrugated paint cladding, flat
## roof with parapet. Returns nothing; roof top at b.y + 1 (parapet).
static func _block(g: VoxelGrid, a: Vector3i, b: Vector3i, clad_m: int, clad_c: Color, plinth: int = 2, corr_axis_x: bool = true) -> void:
	g.box(a, b, clad_m, clad_c)
	g.box(Vector3i(a.x, a.y, a.z), Vector3i(b.x, a.y + plinth - 1, b.z), S, CD)
	# Corrugation on all four walls.
	VoxelArt.corrugate(g, Vector3i(a.x, a.y + plinth, a.z), Vector3i(b.x, b.y - 1, a.z), "x", 0.9)
	VoxelArt.corrugate(g, Vector3i(a.x, a.y + plinth, b.z), Vector3i(b.x, b.y - 1, b.z), "x", 0.9)
	VoxelArt.corrugate(g, Vector3i(a.x, a.y + plinth, a.z), Vector3i(a.x, b.y - 1, b.z), "z", 0.9)
	VoxelArt.corrugate(g, Vector3i(b.x, a.y + plinth, a.z), Vector3i(b.x, b.y - 1, b.z), "z", 0.9)
	# Roof and parapet.
	g.box(Vector3i(a.x, b.y, a.z), Vector3i(b.x, b.y, b.z), S, VoxelArt.ROOF)
	g.box(Vector3i(a.x, b.y + 1, a.z), Vector3i(b.x, b.y + 1, a.z), S, CL)
	g.box(Vector3i(a.x, b.y + 1, b.z), Vector3i(b.x, b.y + 1, b.z), S, CL)
	g.box(Vector3i(a.x, b.y + 1, a.z), Vector3i(a.x, b.y + 1, b.z), S, CL)
	g.box(Vector3i(b.x, b.y + 1, a.z), Vector3i(b.x, b.y + 1, b.z), S, CL)


## Window row on a z face (z fixed), every `step` voxels.
static func _win_z(g: VoxelGrid, x0: int, x1: int, y0: int, y1: int, z: int, step: int, lit_every: int = 2, w: int = 1) -> void:
	var k := 0
	for x in range(x0, x1 + 1, step):
		var m := LIT if (k % lit_every == 0) else GL
		g.box(Vector3i(x, y0, z), Vector3i(x + w - 1, y1, z), m, W if m == LIT else VoxelArt.GLASS_C)
		k += 1


static func _win_x(g: VoxelGrid, z0: int, z1: int, y0: int, y1: int, x: int, step: int, lit_every: int = 2, w: int = 1) -> void:
	var k := 0
	for z in range(z0, z1 + 1, step):
		var m := LIT if (k % lit_every == 0) else GL
		g.box(Vector3i(x, y0, z), Vector3i(x, y1, z + w - 1), m, W if m == LIT else VoxelArt.GLASS_C)
		k += 1


## Roller door on a z face with hazard-striped jambs.
static func _door_z(g: VoxelGrid, x0: int, x1: int, y0: int, y1: int, z: int, out: int) -> void:
	for y in range(y0, y1 + 1):
		g.box(Vector3i(x0, y, z), Vector3i(x1, y, z), S, VoxelArt.STEEL_L if y % 2 == 0 else VoxelArt.STEEL)
	g.box(Vector3i(x0 - 1, y0, z + out), Vector3i(x0 - 1, y1 + 1, z + out), S, VoxelArt.HAZ_Y)
	g.box(Vector3i(x1 + 1, y0, z + out), Vector3i(x1 + 1, y1 + 1, z + out), S, VoxelArt.HAZ_Y)
	g.box(Vector3i(x0 - 1, y1 + 1, z + out), Vector3i(x1 + 1, y1 + 1, z + out), S, VoxelArt.HAZ_Y)
	VoxelArt.hazard(g, Vector3i(x0 - 1, y0, z + out), Vector3i(x1 + 1, y1 + 1, z + out), 1)


static func _door_x(g: VoxelGrid, z0: int, z1: int, y0: int, y1: int, x: int, out: int) -> void:
	for y in range(y0, y1 + 1):
		g.box(Vector3i(x, y, z0), Vector3i(x, y, z1), S, VoxelArt.STEEL_L if y % 2 == 0 else VoxelArt.STEEL)
	g.box(Vector3i(x + out, y0, z0 - 1), Vector3i(x + out, y1 + 1, z0 - 1), S, VoxelArt.HAZ_Y)
	g.box(Vector3i(x + out, y0, z1 + 1), Vector3i(x + out, y1 + 1, z1 + 1), S, VoxelArt.HAZ_Y)
	g.box(Vector3i(x + out, y1 + 1, z0 - 1), Vector3i(x + out, y1 + 1, z1 + 1), S, VoxelArt.HAZ_Y)
	VoxelArt.hazard(g, Vector3i(x + out, y0, z0 - 1), Vector3i(x + out, y1 + 1, z1 + 1), 1)


## Ladder rungs up a wall face (offset one voxel out from the wall).
static func _ladder(g: VoxelGrid, x: int, z: int, y0: int, y1: int, along_x: bool) -> void:
	for y in range(y0, y1 + 1):
		if y % 2 == 0:
			if along_x:
				g.box(Vector3i(x, y, z), Vector3i(x + 1, y, z), M, VoxelArt.STEEL_L)
			else:
				g.box(Vector3i(x, y, z), Vector3i(x, y, z + 1), M, VoxelArt.STEEL_L)
		else:
			g.set_v(x, y, z, M, VoxelArt.STEEL)
			if along_x:
				g.set_v(x + 1, y, z, M, VoxelArt.STEEL)
			else:
				g.set_v(x, y, z + 1, M, VoxelArt.STEEL)


## Rooftop HVAC unit: steel box with a dark fan.
static func _hvac(g: VoxelGrid, x: int, y: int, z: int) -> void:
	g.box(Vector3i(x, y, z), Vector3i(x + 2, y + 1, z + 2), S, VoxelArt.STEEL_L)
	g.set_v(x + 1, y + 1, z + 1, S, VoxelArt.STEEL_D)
	g.set_v(x, y, z, S, VoxelArt.STEEL)


## Vertical cylinder tank / silo with a top cap, bands and optional cone.
static func _silo(g: VoxelGrid, cx: int, cz: int, r: float, y0: int, y1: int, col: Color, cone: bool) -> void:
	g.cylinder("y", Vector3(cx, 0, cz), r, y0, y1, S, col)
	for y in range(y0 + 3, y1, 5):
		VoxelArt.tint(g, Vector3i(cx - int(r) - 1, y, cz - int(r) - 1), Vector3i(cx + int(r) + 1, y, cz + int(r) + 1), Color(0.85, 0.85, 0.85))
	if cone:
		var rr := r - 1.0
		var y := y1 + 1
		while rr > 0.4:
			g.cylinder("y", Vector3(cx, 0, cz), rr, y, y, S, col * 0.9)
			rr -= 1.2
			y += 1
	else:
		g.cylinder("y", Vector3(cx, 0, cz), r - 1.0, y1 + 1, y1 + 1, S, col * 0.9)


## Steel lattice mast: square of side `w` from (x0, z0), X-braced.
static func _lattice(g: VoxelGrid, x0: int, z0: int, w: int, y0: int, y1: int, col: Color) -> void:
	for c in [Vector2i(x0, z0), Vector2i(x0 + w, z0), Vector2i(x0, z0 + w), Vector2i(x0 + w, z0 + w)]:
		g.box(Vector3i(c.x, y0, c.y), Vector3i(c.x, y1, c.y), S, col)
	var y := y0
	var flip := false
	while y + w <= y1:
		var y2 := y + w
		for k in w + 1:
			var a := k if not flip else w - k
			var yy := y + k
			g.set_v(x0 + a, yy, z0, S, col)
			g.set_v(x0 + a, yy, z0 + w, S, col)
			g.set_v(x0, yy, z0 + a, S, col)
			g.set_v(x0 + w, yy, z0 + a, S, col)
		y = y2
		flip = not flip


## Sandbag course: a row of bags with alternating shades.
static func _sandbags(g: VoxelGrid, a: Vector3i, b: Vector3i) -> void:
	for y in range(a.y, b.y + 1):
		for z in range(a.z, b.z + 1):
			for x in range(a.x, b.x + 1):
				var k := (x + z + (y % 2)) / 2
				var c := VoxelArt.SANDBAG * (0.9 if k % 2 == 0 else 1.0)
				g.set_v(x, y, z, S, c)


static func _weather(g: VoxelGrid, s: int, amp: float = 0.06) -> void:
	VoxelArt.grain(g, amp, s, S)


# --- HQ: industrial command complex ----------------------------------------------

static func _hq() -> Dictionary:
	var g := _grid("hq", 36)
	_pad(g)
	# Apron markings (front, +z).
	for x in range(4, 33, 6):
		g.repaint(Vector3i(x, 0, 33), Vector3i(x, 0, 44), S, VoxelArt.HAZ_Y)
	g.repaint(Vector3i(3, 0, 45), Vector3i(44, 0, 45), S, VoxelArt.HAZ_Y)
	# Main hall.
	_block(g, Vector3i(3, 1, 4), Vector3i(32, 13, 30), A, W)
	g.repaint(Vector3i(3, 11, 4), Vector3i(32, 12, 30), B, W)
	_win_z(g, 20, 31, 8, 9, 30, 2)
	_win_x(g, 6, 28, 8, 9, 3, 2)
	_win_z(g, 5, 31, 8, 9, 4, 3)
	_door_z(g, 7, 17, 1, 8, 30, 1)
	g.box(Vector3i(21, 1, 31), Vector3i(23, 4, 31), S, VoxelArt.STEEL_D)
	g.box(Vector3i(20, 5, 31), Vector3i(24, 5, 32), S, CL)
	g.set_v(22, 5, 33, LIT, W)
	g.repaint(Vector3i(3, 11, 30), Vector3i(18, 12, 30), T, W)
	# Roof: helipad, HVAC units, vents, skylights.
	g.cylinder("y", Vector3(13, 0, 17), 7.4, 13, 13, S, VoxelArt.WHITE_P)
	g.cylinder("y", Vector3(13, 0, 17), 6.2, 13, 13, S, VoxelArt.ROOF_L)
	g.box(Vector3i(10, 13, 14), Vector3i(10, 13, 20), T, W)
	g.box(Vector3i(16, 13, 14), Vector3i(16, 13, 20), T, W)
	g.box(Vector3i(11, 13, 17), Vector3i(15, 13, 17), T, W)
	for i in 3:
		_hvac(g, 24 + i * 0, 14, 8 + i * 5)
	for z in range(7, 28, 4):
		g.box(Vector3i(29, 14, z), Vector3i(30, 14, z + 1), GL, VoxelArt.GLASS_C)
	g.box(Vector3i(5, 14, 26), Vector3i(7, 15, 28), S, VoxelArt.STEEL)
	# Bridge to the tower.
	g.box(Vector3i(33, 7, 22), Vector3i(35, 11, 27), B, W)
	_win_z(g, 33, 35, 9, 9, 27, 1, 1)
	# Command tower with observation deck.
	g.box(Vector3i(35, 1, 21), Vector3i(44, 2, 36), S, CD)
	g.box(Vector3i(36, 3, 22), Vector3i(43, 19, 35), S, CL)
	g.repaint(Vector3i(36, 3, 35), Vector3i(37, 19, 35), A, W)
	g.repaint(Vector3i(42, 3, 35), Vector3i(43, 19, 35), A, W)
	g.repaint(Vector3i(36, 3, 22), Vector3i(36, 19, 23), A, W)
	for y in range(5, 19, 4):
		_win_z(g, 39, 40, y, y + 1, 35, 2, 1, 2)
		_win_x(g, 26, 31, y, y + 1, 36, 3, 2, 2)
	g.box(Vector3i(39, 1, 36), Vector3i(40, 3, 36), S, VoxelArt.STEEL_D)
	g.box(Vector3i(34, 20, 20), Vector3i(45, 20, 37), S, CD)
	g.box(Vector3i(34, 21, 20), Vector3i(45, 24, 37), GL, VoxelArt.GLASS_C)
	g.carve(Vector3i(35, 21, 21), Vector3i(44, 24, 36))
	g.box(Vector3i(36, 21, 22), Vector3i(43, 24, 35), S, VoxelArt.STEEL_D)
	for x in range(35, 45, 3):
		g.box(Vector3i(x, 21, 37), Vector3i(x, 24, 37), LIT, W)
		g.box(Vector3i(x, 21, 20), Vector3i(x, 24, 20), LIT, W)
	for z in range(21, 37, 3):
		g.box(Vector3i(34, 21, z), Vector3i(34, 24, z), LIT, W)
	for x in [34, 45]:
		for z in [20, 37]:
			g.box(Vector3i(x, 21, z), Vector3i(x, 24, z), S, CD)
	g.box(Vector3i(34, 25, 20), Vector3i(45, 25, 37), S, CD)
	g.box(Vector3i(35, 26, 21), Vector3i(44, 26, 36), S, VoxelArt.ROOF)
	g.repaint(Vector3i(34, 25, 20), Vector3i(45, 25, 20), T, W)
	g.repaint(Vector3i(34, 25, 37), Vector3i(45, 25, 37), T, W)
	g.repaint(Vector3i(34, 25, 20), Vector3i(34, 25, 37), T, W)
	g.repaint(Vector3i(45, 25, 20), Vector3i(45, 25, 37), T, W)
	g.box(Vector3i(38, 27, 27), Vector3i(41, 27, 30), M, VoxelArt.STEEL)
	g.box(Vector3i(43, 27, 22), Vector3i(43, 31, 22), M, VoxelArt.STEEL_D)
	g.set_v(43, 32, 22, RED, W)
	# Comms lattice mast (rear left corner).
	_lattice(g, 4, 1, 3, 1, 33, VoxelArt.STEEL_D)
	g.box(Vector3i(5, 34, 2), Vector3i(5, 35, 2), RED, W)
	g.box(Vector3i(4, 26, 1), Vector3i(4, 28, 0), S, VoxelArt.WHITE_P)
	# Satellite dish on the roof (static).
	g.box(Vector3i(19, 14, 7), Vector3i(19, 16, 7), M, VoxelArt.STEEL)
	VoxelArt.blob(g, Vector3(20, 18, 7), Vector3(1, 2.6, 2.6), S, VoxelArt.WHITE_P)
	g.set_v(22, 18, 7, M, VoxelArt.STEEL_D)
	# Fuel tanks (rear right) on saddles.
	for tz in [6, 13]:
		g.box(Vector3i(36, 1, tz - 2), Vector3i(37, 2, tz + 2), S, CD)
		g.box(Vector3i(44, 1, tz - 2), Vector3i(45, 2, tz + 2), S, CD)
		g.cylinder("x", Vector3(0, 5, tz), 3.0, 35, 46, S, VoxelArt.WHITE_P)
		g.repaint(Vector3i(40, 3, 0), Vector3i(41, 9, 18), T, W)
		VoxelArt.streak(g, 38, 8, tz + 3, 5, VoxelArt.RUST)
		VoxelArt.streak(g, 43, 8, tz + 3, 4, VoxelArt.RUST)
	VoxelArt.line(g, Vector3(35, 2, 9), Vector3(33, 2, 9), 0, M, VoxelArt.STEEL)
	# Hesco barrier along the front right and a guard post.
	for x in range(34, 46):
		g.box(Vector3i(x, 1, 44), Vector3i(x, 3, 45), A, WD if (x / 2) % 2 == 0 else W)
	g.box(Vector3i(26, 1, 38), Vector3i(30, 5, 42), S, CL)
	g.box(Vector3i(25, 6, 37), Vector3i(31, 6, 43), S, VoxelArt.ROOF)
	_win_z(g, 27, 29, 3, 4, 42, 2, 1)
	g.box(Vector3i(28, 7, 40), Vector3i(28, 7, 40), RED, W)
	# Weathering.
	for x in range(5, 32, 5):
		VoxelArt.streak(g, x, 12, 30, 6, VoxelArt.RUST)
	_weather(g, 101)
	# Rotating roof radar on the tower.
	var d := _part(11, 7, 11, 5.5, 0, 5.5)
	d.cylinder("y", Vector3(5, 0, 5), 1.2, 0, 1, M, VoxelArt.STEEL_D)
	d.box(Vector3i(5, 2, 5), Vector3i(6, 2, 5), M, VoxelArt.STEEL)
	for z in 11:
		var dz := absf(z - 5.0)
		var x := 7 - int(round(dz * dz / 14.0))
		d.box(Vector3i(x, 2, z), Vector3i(x, 5, z), S, VoxelArt.WHITE_P if z % 2 == 0 else VoxelArt.STEEL_L)
	d.box(Vector3i(6, 3, 5), Vector3i(9, 3, 5), M, VoxelArt.STEEL_D)
	return {"body": g, "dish": d, "dish_pivot": _bp(g, 40, 28, 29)}


# --- power plant: gas-turbine hall, exhaust stacks, transformer yard -------------

static func _power_plant() -> Dictionary:
	var g := _grid("power_plant", 34)
	_pad(g)
	# Gravel transformer yard (front).
	g.repaint(Vector3i(2, 0, 19), Vector3i(20, 0, 29), S, VoxelArt.SAND_D)
	# Turbine hall with pitched roof.
	_block(g, Vector3i(2, 1, 3), Vector3i(20, 10, 16), A, W)
	VoxelArt.stack(g, 11, [
		Vector4i(2, 20, 4, 15),
		Vector4i(2, 20, 6, 13),
		Vector4i(2, 20, 8, 11),
	], S, VoxelArt.ROOF_L)
	g.box(Vector3i(4, 14, 9), Vector3i(18, 14, 10), S, VoxelArt.STEEL)
	for x in range(5, 19, 4):
		g.box(Vector3i(x, 15, 9), Vector3i(x + 1, 15, 10), S, VoxelArt.STEEL_D)
	g.repaint(Vector3i(2, 8, 16), Vector3i(20, 9, 16), B, W)
	_win_z(g, 3, 19, 8, 8, 16, 2, 3)
	_win_x(g, 5, 14, 8, 8, 2, 2, 3)
	_door_z(g, 12, 17, 1, 6, 16, 1)
	g.repaint(Vector3i(2, 10, 16), Vector3i(11, 10, 16), T, W)
	g.box(Vector3i(5, 1, 17), Vector3i(6, 4, 17), S, VoxelArt.STEEL_D)
	# Exhaust ducts and twin stacks.
	for sz in [7, 13]:
		g.box(Vector3i(21, 5, sz - 1), Vector3i(24, 8, sz + 1), S, VoxelArt.STEEL)
		g.box(Vector3i(22, 1, sz), Vector3i(22, 4, sz), S, VoxelArt.STEEL_D)
	for sz in [6, 14]:
		g.cylinder("y", Vector3(27, 0, sz), 3.0, 1, 2, S, CD)
		g.cylinder("y", Vector3(27, 0, sz), 2.6, 3, 31, S, CL)
		g.cylinder("y", Vector3(27, 0, sz), 2.6, 29, 31, S, Color(0.3, 0.29, 0.28))
		g.cylinder("y", Vector3(27, 0, sz), 1.6, 31, 31, S, Color(0.08, 0.08, 0.08))
		g.cylinder("y", Vector3(27, 0, sz), 3.0, 22, 22, M, VoxelArt.STEEL_D)
		g.cylinder("y", Vector3(27, 0, sz), 2.6, 24, 25, T, W)
		g.set_v(27, 32, sz - 2, RED, W)
		g.set_v(27, 32, sz + 2, RED, W)
		_ladder(g, 24, sz, 3, 22, false)
		VoxelArt.streak(g, 29, 28, sz + 2, 10, Color(0.35, 0.33, 0.3))
	# Transformers with insulators, fenced.
	for tx in [4, 11]:
		g.box(Vector3i(tx, 1, 21), Vector3i(tx + 4, 5, 25), S, VoxelArt.STEEL)
		VoxelArt.corrugate(g, Vector3i(tx, 1, 21), Vector3i(tx + 4, 4, 21), "x", 0.75)
		VoxelArt.corrugate(g, Vector3i(tx, 1, 25), Vector3i(tx + 4, 4, 25), "x", 0.75)
		for ix in [tx, tx + 2, tx + 4]:
			g.box(Vector3i(ix, 6, 23), Vector3i(ix, 7, 23), S, VoxelArt.WHITE_P)
			g.set_v(ix, 8, 23, M, VoxelArt.STEEL_D)
		g.box(Vector3i(tx + 1, 1, 26), Vector3i(tx + 3, 1, 26), S, VoxelArt.STEEL_D)
		g.set_v(tx + 2, 3, 26, S, VoxelArt.HAZ_Y)
	for x in range(2, 21, 2):
		g.box(Vector3i(x, 1, 29), Vector3i(x, 3, 29), M, VoxelArt.STEEL_L)
	g.box(Vector3i(2, 3, 29), Vector3i(20, 3, 29), M, VoxelArt.STEEL_L)
	for z in range(19, 30, 2):
		g.box(Vector3i(20, 1, z), Vector3i(20, 3, z), M, VoxelArt.STEEL_L)
	g.box(Vector3i(20, 3, 19), Vector3i(20, 3, 29), M, VoxelArt.STEEL_L)
	g.box(Vector3i(9, 1, 29), Vector3i(10, 2, 29), S, VoxelArt.HAZ_Y)
	# Fuel tank (front right) with team band and ladder.
	g.cylinder("y", Vector3(26, 0, 25), 4.0, 1, 9, S, VoxelArt.WHITE_P)
	g.cylinder("y", Vector3(26, 0, 25), 3.0, 10, 10, S, VoxelArt.WHITE_P * 0.92)
	g.cylinder("y", Vector3(26, 0, 25), 4.0, 6, 7, T, W)
	_ladder(g, 21, 25, 1, 10, false)
	VoxelArt.streak(g, 30, 9, 25, 7, VoxelArt.RUST)
	VoxelArt.streak(g, 26, 9, 29, 5, VoxelArt.RUST)
	# Pipe from the tank to the hall.
	g.box(Vector3i(21, 2, 20), Vector3i(25, 2, 20), M, VoxelArt.STEEL)
	g.box(Vector3i(21, 2, 17), Vector3i(21, 2, 20), M, VoxelArt.STEEL)
	for x in range(4, 19, 7):
		VoxelArt.streak(g, x, 9, 16, 5, VoxelArt.RUST)
	_weather(g, 102)
	return {"body": g}


# --- refinery: processing hall, silos, receiving hopper and conveyor -------------

static func _refinery() -> Dictionary:
	var g := _grid("refinery", 24)
	_pad(g)
	# Processing hall.
	_block(g, Vector3i(2, 1, 3), Vector3i(19, 11, 17), A, W)
	g.repaint(Vector3i(2, 9, 17), Vector3i(19, 10, 17), B, W)
	_win_z(g, 3, 18, 7, 7, 17, 2, 3)
	_win_x(g, 5, 15, 7, 7, 2, 2, 3)
	_door_z(g, 4, 9, 1, 5, 17, 1)
	g.repaint(Vector3i(10, 11, 17), Vector3i(19, 11, 17), T, W)
	for x in [6, 12]:
		_hvac(g, x, 12, 6)
	g.cylinder("y", Vector3(16, 0, 6), 1.2, 12, 19, S, VoxelArt.STEEL)
	g.cylinder("y", Vector3(16, 0, 6), 1.2, 18, 19, S, Color(0.25, 0.24, 0.23))
	# Silos (rear right) with catwalk.
	for sx in [25, 33]:
		_silo(g, sx, 6, 3.6, 1, 17, VoxelArt.CLAD, false)
		g.box(Vector3i(sx - 1, 19, 5), Vector3i(sx, 19, 6), M, VoxelArt.STEEL)
		g.cylinder("y", Vector3(sx, 0, 6), 3.6, 11, 12, B, W)
		g.cylinder("y", Vector3(sx, 0, 6), 3.6, 15, 15, T, W)
		g.box(Vector3i(sx - 1, 1, 10), Vector3i(sx + 1, 3, 10), S, VoxelArt.STEEL_D)
		VoxelArt.streak(g, sx - 2, 16, 9, 8, VoxelArt.RUST)
		VoxelArt.streak(g, sx + 3, 14, 8, 6, VoxelArt.RUST)
	_silo(g, 38, 13, 1.6, 1, 12, VoxelArt.WHITE_P, false)
	g.box(Vector3i(28, 18, 5), Vector3i(30, 18, 6), M, VoxelArt.STEEL_L)
	_ladder(g, 28, 9, 1, 17, true)
	# Pipe rack between hall and silos.
	g.box(Vector3i(20, 8, 12), Vector3i(38, 8, 12), M, VoxelArt.STEEL)
	g.box(Vector3i(20, 9, 13), Vector3i(38, 9, 13), S, VoxelArt.RUST)
	for x in [21, 27, 33]:
		g.box(Vector3i(x, 1, 12), Vector3i(x, 7, 12), S, VoxelArt.STEEL_D)
	# Harvester unloading bay (front right) with receiving hopper.
	g.repaint(Vector3i(22, 0, 17), Vector3i(38, 0, 30), S, CD)
	VoxelArt.hazard(g, Vector3i(22, 0, 17), Vector3i(38, 0, 17), 2)
	VoxelArt.hazard(g, Vector3i(22, 0, 30), Vector3i(38, 0, 30), 2)
	for x in [24, 36]:
		for z in [20, 28]:
			g.box(Vector3i(x, 1, z), Vector3i(x, 6, z), S, VoxelArt.STEEL_D)
	VoxelArt.stack(g, 7, [
		Vector4i(27, 33, 21, 27),
		Vector4i(26, 34, 20, 28),
		Vector4i(25, 35, 19, 29),
		Vector4i(24, 36, 18, 29),
		Vector4i(23, 37, 18, 29),
	], A, WD)
	g.carve(Vector3i(24, 10, 19), Vector3i(36, 11, 28))
	for z in range(19, 29):
		for x in range(24, 37):
			if VoxelArt.hash3(x, 0, z, 7) > 0.35:
				g.set_v(x, 10, z, S, Color(0.42, 0.29, 0.23) * (0.8 + VoxelArt.hash3(x, 1, z, 8) * 0.3))
	VoxelArt.hazard(g, Vector3i(23, 11, 18), Vector3i(37, 11, 18), 2)
	g.repaint(Vector3i(23, 8, 29), Vector3i(37, 9, 29), T, W)
	# Inclined conveyor from the hopper into the hall.
	for k in 12:
		var x := 26 - k
		var y := 7 + int(k * 0.45)
		g.box(Vector3i(x, y, 23), Vector3i(x, y, 25), VoxelMat.TRACK, VoxelArt.TRACK_C * (0.8 if k % 2 == 0 else 1.0))
		g.box(Vector3i(x, y - 1, 22), Vector3i(x, y + 1, 22), M, VoxelArt.STEEL)
		g.box(Vector3i(x, y - 1, 26), Vector3i(x, y + 1, 26), M, VoxelArt.STEEL)
		g.box(Vector3i(x, y - 1, 23), Vector3i(x, y - 1, 25), S, VoxelArt.STEEL_D)
		if k % 4 == 0:
			g.box(Vector3i(x, 1, 24), Vector3i(x, y - 2, 24), S, VoxelArt.STEEL_D)
	g.box(Vector3i(14, 7, 18), Vector3i(16, 12, 27), S, VoxelArt.STEEL)
	g.box(Vector3i(14, 13, 18), Vector3i(16, 13, 27), S, VoxelArt.ROOF)
	g.carve(Vector3i(15, 1, 18), Vector3i(15, 6, 27))
	for z in [18, 27]:
		g.box(Vector3i(15, 1, z), Vector3i(15, 6, z), S, VoxelArt.STEEL_D)
	for x in range(4, 19, 5):
		VoxelArt.streak(g, x, 10, 17, 6, VoxelArt.RUST)
	_weather(g, 103)
	return {"body": g}


# --- factory: armour works with sawtooth roof, doors and gantry crane -----------

static func _factory() -> Dictionary:
	var g := _grid("factory", 26)
	_pad(g)
	# Front apron with guide lines.
	g.repaint(Vector3i(2, 0, 31), Vector3i(36, 0, 38), S, CL)
	for x in [10, 24]:
		g.repaint(Vector3i(x, 0, 31), Vector3i(x + 1, 0, 38), S, VoxelArt.HAZ_Y)
	# Main hall.
	_block(g, Vector3i(2, 1, 3), Vector3i(36, 15, 30), A, W)
	g.repaint(Vector3i(2, 12, 30), Vector3i(36, 13, 30), T, W)
	g.repaint(Vector3i(2, 12, 3), Vector3i(2, 13, 30), T, W)
	_win_x(g, 5, 28, 9, 9, 2, 2, 3)
	_win_z(g, 4, 35, 9, 9, 3, 2, 3)
	_door_z(g, 5, 15, 1, 9, 30, 1)
	_door_z(g, 21, 31, 1, 9, 30, 1)
	g.box(Vector3i(33, 1, 31), Vector3i(34, 3, 31), S, VoxelArt.STEEL_D)
	g.set_v(33, 5, 31, LIT, W)
	# Sawtooth roof (glazing faces -x).
	g.carve(Vector3i(3, 16, 3), Vector3i(35, 16, 30))
	for tooth in 4:
		var x0 := 3 + tooth * 8
		for i in 8:
			var x := x0 + i
			var h := 15 + int(round((7 - i) * 5.0 / 7.0))
			g.box(Vector3i(x, 15, 4), Vector3i(x, h, 29), S, VoxelArt.ROOF_L if i % 2 == 0 else VoxelArt.ROOF)
		g.box(Vector3i(x0, 16, 4), Vector3i(x0, 19, 29), GL, VoxelArt.GLASS_C)
		for z in range(6, 29, 4):
			g.box(Vector3i(x0, 16, z), Vector3i(x0, 19, z), LIT, W)
	# Chimney.
	g.cylinder("y", Vector3(34, 0, 6), 1.5, 16, 25, S, CL)
	g.cylinder("y", Vector3(34, 0, 6), 1.5, 23, 25, S, Color(0.28, 0.27, 0.26))
	g.set_v(34, 25, 6, S, Color(0.05, 0.05, 0.05))
	g.cylinder("y", Vector3(34, 0, 6), 1.5, 19, 19, T, W)
	# Office annex.
	g.box(Vector3i(37, 1, 3), Vector3i(46, 1, 20), S, CD)
	g.box(Vector3i(38, 2, 4), Vector3i(45, 10, 19), S, CL)
	g.box(Vector3i(37, 11, 3), Vector3i(46, 11, 20), S, VoxelArt.ROOF)
	for y in [3, 7]:
		_win_z(g, 39, 44, y, y + 1, 19, 2, 2)
		_win_x(g, 5, 18, y, y + 1, 45, 2, 2)
	g.box(Vector3i(41, 2, 20), Vector3i(42, 4, 20), S, VoxelArt.STEEL_D)
	_hvac(g, 39, 12, 6)
	_hvac(g, 42, 12, 13)
	g.repaint(Vector3i(37, 11, 20), Vector3i(46, 11, 20), T, W)
	# Gantry crane over the yard.
	for z in [23, 37]:
		VoxelArt.line(g, Vector3(38, 1, z), Vector3(40, 14, z), 0, S, VoxelArt.HAZ_Y)
		VoxelArt.line(g, Vector3(45, 1, z), Vector3(43, 14, z), 0, S, VoxelArt.HAZ_Y)
		g.box(Vector3i(37, 0, z), Vector3i(46, 0, z), M, VoxelArt.STEEL_D)
	g.box(Vector3i(40, 15, 22), Vector3i(43, 16, 38), S, VoxelArt.HAZ_Y)
	VoxelArt.hazard(g, Vector3i(40, 15, 22), Vector3i(43, 16, 38), 2)
	g.box(Vector3i(40, 17, 28), Vector3i(43, 18, 31), S, VoxelArt.STEEL)
	g.box(Vector3i(41, 8, 30), Vector3i(41, 14, 30), M, VoxelArt.STEEL_D)
	g.box(Vector3i(40, 7, 29), Vector3i(42, 7, 31), S, VoxelArt.HAZ_Y)
	# Steel plates stacked in the yard.
	g.box(Vector3i(39, 1, 33), Vector3i(44, 2, 35), M, VoxelArt.STEEL)
	g.box(Vector3i(40, 3, 33), Vector3i(43, 3, 35), M, VoxelArt.STEEL_L)
	for x in range(5, 36, 6):
		VoxelArt.streak(g, x, 14, 30, 6, VoxelArt.RUST)
	_weather(g, 104)
	return {"body": g}


# --- airfield: aircraft plant hangar, apron, control tower ------------------------

static func _airfield() -> Dictionary:
	var g := _grid("airfield", 22)
	_pad(g, 0, VoxelArt.ASPHALT)
	# Apron markings: taxi line, pad circle, edge lights.
	g.repaint(Vector3i(13, 0, 28), Vector3i(14, 0, 46), S, VoxelArt.HAZ_Y)
	g.repaint(Vector3i(13, 0, 37), Vector3i(29, 0, 38), S, VoxelArt.HAZ_Y)
	g.cylinder("y", Vector3(37, 0, 36), 8.0, 0, 0, S, VoxelArt.WHITE_P)
	g.cylinder("y", Vector3(37, 0, 36), 7.0, 0, 0, S, VoxelArt.ASPHALT * 1.1)
	g.box(Vector3i(34, 0, 33), Vector3i(34, 0, 39), T, W)
	g.box(Vector3i(40, 0, 33), Vector3i(40, 0, 39), T, W)
	g.box(Vector3i(35, 0, 36), Vector3i(39, 0, 36), T, W)
	for k in 8:
		var ang := k * TAU / 8.0 + 0.4
		g.set_v(37 + int(round(cos(ang) * 9.0)), 1, 36 + int(round(sin(ang) * 9.0)), LIT, W)
	for x in range(4, 47, 8):
		g.set_v(x, 1, 47, LIT, W)
	# Barrel-vault hangar along z, open door on +z.
	var hx := 14
	for z in range(2, 27):
		for x in range(1, 28):
			var dx := absf(x - hx)
			if dx > 13.0:
				continue
			var top := 4 + int(sqrt(maxf(0.0, 13.5 * 13.5 - dx * dx)) * 0.85)
			var rib := z % 4 == 0
			g.box(Vector3i(x, 1, z), Vector3i(x, top, z), A, Color(0.86, 0.86, 0.86) if rib else W)
	VoxelArt.corrugate(g, Vector3i(0, 1, 2), Vector3i(27, 18, 26), "x", 0.92)
	g.box(Vector3i(1, 1, 2), Vector3i(27, 2, 26), S, CD)
	# Hollow interior and open door with half-open leaves.
	for x in range(3, 26):
		var dx := absf(x - hx)
		var top := 3 + int(sqrt(maxf(0.0, 12.0 * 12.0 - dx * dx)) * 0.85)
		g.carve(Vector3i(x, 1, 4), Vector3i(x, top, 26))
	g.box(Vector3i(3, 0, 4), Vector3i(25, 0, 26), S, CD)
	g.box(Vector3i(1, 1, 27), Vector3i(5, 12, 27), S, VoxelArt.STEEL)
	g.box(Vector3i(23, 1, 27), Vector3i(27, 12, 27), S, VoxelArt.STEEL)
	VoxelArt.corrugate(g, Vector3i(1, 1, 27), Vector3i(27, 12, 27), "x", 0.85)
	g.box(Vector3i(1, 13, 26), Vector3i(27, 14, 26), A, WD)
	g.repaint(Vector3i(6, 13, 26), Vector3i(22, 14, 26), T, W)
	VoxelArt.hazard(g, Vector3i(1, 1, 27), Vector3i(27, 2, 27), 2)
	for x in range(6, 23, 4):
		g.set_v(x, 15, 26, LIT, W)
	# Aircraft fuselage visible inside the hangar.
	g.box(Vector3i(13, 1, 10), Vector3i(15, 3, 22), B, W)
	g.box(Vector3i(8, 2, 14), Vector3i(20, 2, 16), B, WD)
	g.box(Vector3i(14, 4, 10), Vector3i(14, 5, 12), B, WD)
	# Roof team marking and skylight strip.
	for z in range(4, 25):
		g.repaint(Vector3i(hx - 1, 15, z), Vector3i(hx + 1, 16, z), T, W)
	for z in range(5, 25, 4):
		g.repaint(Vector3i(hx - 5, 13, z), Vector3i(hx - 4, 14, z), GL, VoxelArt.GLASS_C)
		g.repaint(Vector3i(hx + 4, 13, z), Vector3i(hx + 5, 14, z), GL, VoxelArt.GLASS_C)
	# Control tower.
	g.box(Vector3i(33, 1, 4), Vector3i(41, 1, 12), S, CD)
	g.box(Vector3i(34, 2, 5), Vector3i(40, 12, 11), S, CL)
	g.repaint(Vector3i(34, 2, 11), Vector3i(40, 3, 11), B, W)
	g.box(Vector3i(37, 2, 12), Vector3i(37, 4, 12), S, VoxelArt.STEEL_D)
	for y in [6, 9]:
		_win_z(g, 35, 39, y, y, 11, 2, 2)
	g.box(Vector3i(33, 13, 4), Vector3i(41, 13, 12), S, CD)
	g.box(Vector3i(33, 14, 4), Vector3i(41, 16, 12), GL, VoxelArt.GLASS_C)
	for x in [33, 37, 41]:
		g.box(Vector3i(x, 14, 12), Vector3i(x, 16, 12), LIT, W)
		g.box(Vector3i(x, 14, 4), Vector3i(x, 16, 4), S, CD)
	g.box(Vector3i(32, 17, 3), Vector3i(42, 17, 13), S, VoxelArt.ROOF)
	g.repaint(Vector3i(32, 17, 13), Vector3i(42, 17, 13), T, W)
	g.box(Vector3i(37, 18, 8), Vector3i(37, 20, 8), M, VoxelArt.STEEL_D)
	g.set_v(37, 21, 8, RED, W)
	# Windsock and fuel bowser.
	g.box(Vector3i(45, 1, 3), Vector3i(45, 9, 3), M, VoxelArt.STEEL_L)
	g.box(Vector3i(44, 9, 3), Vector3i(44, 9, 4), S, Color(0.9, 0.45, 0.15))
	g.box(Vector3i(43, 8, 4), Vector3i(43, 8, 5), S, VoxelArt.WHITE_P)
	g.cylinder("x", Vector3(0, 3, 18), 2.0, 34, 43, S, VoxelArt.WHITE_P)
	g.box(Vector3i(44, 1, 16), Vector3i(46, 4, 20), A, W)
	g.box(Vector3i(46, 3, 17), Vector3i(46, 3, 19), GL, VoxelArt.GLASS_C)
	g.box(Vector3i(36, 0, 16), Vector3i(36, 1, 20), VoxelMat.TRACK, VoxelArt.TYRE)
	g.box(Vector3i(44, 0, 16), Vector3i(44, 0, 20), VoxelMat.TRACK, VoxelArt.TYRE)
	g.repaint(Vector3i(38, 4, 16), Vector3i(39, 5, 20), T, W)
	_weather(g, 105, 0.05)
	return {"body": g}


# --- research institute: lab block with glass bands and observatory dome -------

static func _research() -> Dictionary:
	var g := _grid("research", 28)
	_pad(g, 0, CL)
	# Lab block (white concrete, glass bands).
	g.box(Vector3i(2, 1, 4), Vector3i(19, 1, 28), S, CD)
	g.box(Vector3i(2, 2, 4), Vector3i(19, 12, 28), S, VoxelArt.WHITE_P)
	for y in [4, 8]:
		g.box(Vector3i(2, y, 4), Vector3i(19, y + 1, 28), GL, VoxelArt.GLASS_C)
		g.carve(Vector3i(3, y, 5), Vector3i(18, y + 1, 27))
		g.box(Vector3i(4, y, 6), Vector3i(17, y + 1, 26), S, Color(0.3, 0.3, 0.32))
		for x in range(3, 19, 4):
			g.box(Vector3i(x, y, 28), Vector3i(x, y + 1, 28), CY if (x + y) % 3 == 0 else LIT, W)
		for z in range(6, 27, 4):
			g.box(Vector3i(2, y, z), Vector3i(2, y + 1, z), LIT if z % 8 == 2 else CY, W)
	for x in range(2, 20, 3):
		g.box(Vector3i(x, 2, 28), Vector3i(x, 11, 28), S, CL)
	g.box(Vector3i(8, 2, 29), Vector3i(12, 2, 30), S, CL)
	g.box(Vector3i(9, 2, 28), Vector3i(11, 4, 28), GL, VoxelArt.GLASS_C)
	g.box(Vector3i(7, 6, 29), Vector3i(13, 6, 30), A, W)
	g.box(Vector3i(2, 12, 4), Vector3i(19, 12, 28), S, VoxelArt.ROOF_L)
	g.box(Vector3i(2, 13, 4), Vector3i(19, 13, 4), A, W)
	g.box(Vector3i(2, 13, 28), Vector3i(19, 13, 28), A, W)
	g.box(Vector3i(2, 13, 4), Vector3i(2, 13, 28), A, W)
	g.box(Vector3i(19, 13, 4), Vector3i(19, 13, 28), A, W)
	g.repaint(Vector3i(2, 10, 28), Vector3i(19, 11, 28), T, W)
	g.repaint(Vector3i(2, 10, 4), Vector3i(2, 11, 28), T, W)
	# Solar panel rows on the roof.
	for z in range(6, 26, 4):
		g.box(Vector3i(4, 13, z), Vector3i(11, 13, z + 1), GL, Color(0.16, 0.22, 0.38))
		g.box(Vector3i(4, 14, z + 1), Vector3i(11, 14, z + 1), GL, Color(0.16, 0.22, 0.38))
	_hvac(g, 14, 13, 7)
	_hvac(g, 14, 13, 13)
	# Observatory / test dome on a drum.
	g.cylinder("y", Vector3(25, 0, 12), 6.5, 1, 2, S, CD)
	g.cylinder("y", Vector3(25, 0, 12), 6.0, 3, 8, S, CL)
	g.cylinder("y", Vector3(25, 0, 12), 6.0, 7, 7, T, W)
	g.sphere(Vector3(25, 8, 12), 6.0, M, Color(0.82, 0.82, 0.8), true)
	g.box(Vector3i(24, 9, 12), Vector3i(25, 14, 12), S, Color(0.12, 0.12, 0.14))
	g.box(Vector3i(26, 9, 12), Vector3i(30, 13, 12), S, Color(0.12, 0.12, 0.14))
	for z in range(7, 18, 2):
		g.set_v(31, 4, z, CY, W)
	# Glass link corridor.
	g.box(Vector3i(20, 1, 16), Vector3i(21, 4, 19), GL, VoxelArt.GLASS_C)
	g.box(Vector3i(20, 5, 16), Vector3i(21, 5, 19), S, VoxelArt.ROOF_L)
	# Cryogenic tanks and antenna mast (front right).
	for c in [Vector2i(24, 22), Vector2i(28, 22), Vector2i(24, 27)]:
		g.cylinder("y", Vector3(c.x, 0, c.y), 1.6, 1, 7, S, VoxelArt.WHITE_P)
		g.cylinder("y", Vector3(c.x, 0, c.y), 1.0, 8, 8, S, VoxelArt.STEEL_L)
		g.set_v(c.x, 5, c.y + 2, CY, W)
	_lattice(g, 27, 26, 2, 1, 25, VoxelArt.STEEL_L)
	g.box(Vector3i(28, 26, 27), Vector3i(28, 27, 27), RED, W)
	g.box(Vector3i(26, 20, 27), Vector3i(26, 22, 27), S, VoxelArt.WHITE_P)
	_weather(g, 106, 0.04)
	return {"body": g}


# --- pylon: steel lattice transmission tower ---------------------------------------

static func _pylon() -> Dictionary:
	var g := _grid("pylon", 22)
	var st := VoxelArt.STEEL_D
	for c in [Vector2i(1, 1), Vector2i(6, 1), Vector2i(1, 6), Vector2i(6, 6)]:
		g.box(Vector3i(c.x, 0, c.y), Vector3i(c.x, 0, c.y), S, CD)
	var legs := [Vector2i(1, 1), Vector2i(6, 1), Vector2i(1, 6), Vector2i(6, 6)]
	var tops := [Vector2i(3, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]
	for i in 4:
		var l: Vector2i = legs[i]
		var t: Vector2i = tops[i]
		VoxelArt.line(g, Vector3(l.x, 1, l.y), Vector3(t.x, 15, t.y), 0, S, st)
	# Bracing: horizontal rings and X braces per face.
	for y in [4, 9]:
		var ins := int(round(float(y - 1) / 14.0 * 2.0))
		var a := 1 + ins
		var b := 6 - ins
		g.box(Vector3i(a, y, a), Vector3i(b, y, a), S, st)
		g.box(Vector3i(a, y, b), Vector3i(b, y, b), S, st)
		g.box(Vector3i(a, y, a), Vector3i(a, y, b), S, st)
		g.box(Vector3i(b, y, a), Vector3i(b, y, b), S, st)
	VoxelArt.line(g, Vector3(1, 1, 1), Vector3(5, 4, 1), 0, S, st)
	VoxelArt.line(g, Vector3(6, 1, 1), Vector3(2, 4, 1), 0, S, st)
	VoxelArt.line(g, Vector3(1, 1, 6), Vector3(5, 4, 6), 0, S, st)
	VoxelArt.line(g, Vector3(6, 1, 6), Vector3(2, 4, 6), 0, S, st)
	VoxelArt.line(g, Vector3(1, 1, 1), Vector3(1, 4, 5), 0, S, st)
	VoxelArt.line(g, Vector3(6, 1, 1), Vector3(6, 4, 5), 0, S, st)
	# Peak and cross arms (along z), insulator strings.
	g.box(Vector3i(3, 16, 3), Vector3i(4, 19, 4), S, st)
	g.box(Vector3i(3, 15, 0), Vector3i(4, 15, 7), S, st)
	g.box(Vector3i(3, 12, 1), Vector3i(4, 12, 6), S, st)
	VoxelArt.line(g, Vector3(3, 18, 3), Vector3(3, 15, 0), 0, S, st)
	VoxelArt.line(g, Vector3(3, 18, 4), Vector3(3, 15, 7), 0, S, st)
	for z in [0, 7]:
		g.box(Vector3i(3, 13, z), Vector3i(3, 14, z), S, VoxelArt.WHITE_P)
		g.set_v(3, 12, z, M, VoxelArt.STEEL)
	for z in [1, 6]:
		g.box(Vector3i(4, 10, z), Vector3i(4, 11, z), S, VoxelArt.WHITE_P)
	g.set_v(3, 20, 3, RED, W)
	g.box(Vector3i(4, 6, 0), Vector3i(5, 7, 0), T, W)
	g.set_v(2, 5, 0, S, VoxelArt.HAZ_Y)
	return {"body": g}


# --- defence node: fortified bunker with antenna and comms dish -------------------

static func _node() -> Dictionary:
	var g := _grid("node", 24)
	_pad(g, 0, VoxelArt.SAND_D)
	# Bunker with sloped walls.
	VoxelArt.bevel_box(g, Vector3i(4, 1, 4), Vector3i(19, 8, 19), S, C, 3, 0)
	g.box(Vector3i(4, 1, 4), Vector3i(19, 1, 19), S, CD)
	g.repaint(Vector3i(7, 8, 7), Vector3i(16, 8, 16), S, VoxelArt.ROOF)
	g.repaint(Vector3i(9, 8, 9), Vector3i(14, 8, 14), T, W)
	g.repaint(Vector3i(4, 4, 4), Vector3i(19, 4, 19), A, W)
	# Firing slits.
	for k in [6, 15]:
		g.box(Vector3i(k, 3, 19), Vector3i(k + 2, 3, 19), S, Color(0.06, 0.06, 0.06))
		g.box(Vector3i(4, 3, k), Vector3i(4, 3, k + 2), S, Color(0.06, 0.06, 0.06))
		g.box(Vector3i(19, 3, k), Vector3i(19, 3, k + 2), S, Color(0.06, 0.06, 0.06))
		g.box(Vector3i(k, 3, 4), Vector3i(k + 2, 3, 4), S, Color(0.06, 0.06, 0.06))
	# Entrance with blast wall.
	g.box(Vector3i(10, 1, 19), Vector3i(13, 4, 19), S, VoxelArt.STEEL_D)
	g.box(Vector3i(9, 5, 20), Vector3i(14, 5, 20), S, CD)
	g.set_v(11, 4, 20, LIT, W)
	_sandbags(g, Vector3i(8, 1, 22), Vector3i(15, 3, 22))
	# Sandbag walls along the edges (with gaps).
	_sandbags(g, Vector3i(1, 1, 1), Vector3i(9, 2, 1))
	_sandbags(g, Vector3i(14, 1, 1), Vector3i(22, 2, 1))
	_sandbags(g, Vector3i(1, 1, 2), Vector3i(1, 2, 9))
	_sandbags(g, Vector3i(1, 1, 14), Vector3i(1, 2, 22))
	_sandbags(g, Vector3i(22, 1, 2), Vector3i(22, 2, 22))
	# Generator with exhaust, jerry cans.
	g.box(Vector3i(17, 1, 20), Vector3i(20, 3, 22), A, WD)
	g.box(Vector3i(17, 3, 21), Vector3i(18, 3, 21), S, VoxelArt.STEEL_D)
	g.box(Vector3i(20, 4, 22), Vector3i(20, 5, 22), M, VoxelArt.STEEL_D)
	g.box(Vector3i(2, 1, 19), Vector3i(3, 2, 19), B, W)
	g.box(Vector3i(2, 1, 17), Vector3i(3, 2, 17), B, WD)
	# Roof periscopes and vents.
	g.box(Vector3i(8, 9, 12), Vector3i(8, 9, 13), S, VoxelArt.STEEL_D)
	g.box(Vector3i(12, 9, 7), Vector3i(13, 9, 7), S, VoxelArt.STEEL_D)
	g.box(Vector3i(7, 8, 15), Vector3i(8, 9, 16), S, VoxelArt.STEEL)
	# Antenna masts.
	g.box(Vector3i(16, 9, 6), Vector3i(16, 22, 6), M, Color(0.3, 0.3, 0.3))
	g.set_v(16, 23, 6, RED, W)
	g.box(Vector3i(6, 9, 16), Vector3i(6, 15, 16), M, Color(0.3, 0.3, 0.3))
	_weather(g, 107)
	# Comms dish on the roof.
	var d := _part(7, 8, 7, 3.5, 0, 3.5)
	d.box(Vector3i(3, 0, 3), Vector3i(3, 2, 3), M, VoxelArt.STEEL)
	d.cylinder("x", Vector3(0, 4, 3), 2.6, 4, 4, S, VoxelArt.WHITE_P)
	d.cylinder("x", Vector3(0, 4, 3), 1.6, 5, 5, S, VoxelArt.WHITE_P * 0.92)
	d.cylinder("x", Vector3(0, 4, 3), 1.0, 3, 3, S, VoxelArt.STEEL_L)
	d.box(Vector3i(6, 4, 3), Vector3i(6, 4, 3), M, VoxelArt.STEEL_D)
	return {"body": g, "dish": d, "dish_pivot": _bp(g, 15, 9, 15)}


# --- wall: Hesco bastion segment (tiles seamlessly) --------------------------------

static func _wall() -> Dictionary:
	var g := _grid("wall", 9)
	g.box(Vector3i(0, 0, 0), Vector3i(7, 7, 7), A, W)
	# Geotextile bulging per 4-voxel cell, light wire mesh (lines repeat
	# every 4 voxels so neighbouring segments line up).
	for y in range(0, 8):
		for z in 8:
			for x in 8:
				if g.get_m(x, y, z) == 0:
					continue
				if not (x == 0 or x == 7 or z == 0 or z == 7):
					continue
				var u := x if (z == 0 or z == 7) else z
				if u % 4 == 0 or y == 7:
					g.set_v(x, y, z, M, Color(0.56, 0.56, 0.53))
				else:
					var cu := absf((u % 4) - 2.0) / 2.0
					var f := 0.97 - cu * 0.1 + VoxelArt.hash3(x, y, z, 31) * 0.04 - (0.05 if y < 2 else 0.0)
					g.set_v(x, y, z, A, Color(f, f, f))
	g.repaint(Vector3i(0, 0, 0), Vector3i(7, 0, 7), S, VoxelArt.SAND_D)
	# Sand fill on top, slightly heaped.
	g.box(Vector3i(1, 7, 1), Vector3i(6, 7, 6), S, VoxelArt.SAND)
	for z in range(1, 7):
		for x in range(1, 7):
			if VoxelArt.hash3(x, 9, z, 33) > 0.84:
				g.set_v(x, 8, z, S, VoxelArt.SAND * (0.92 + VoxelArt.hash3(x, 2, z, 34) * 0.1))
	# Team tags on the mesh (one per face).
	g.repaint(Vector3i(1, 5, 0), Vector3i(3, 5, 0), T, W)
	g.repaint(Vector3i(5, 5, 7), Vector3i(7, 5, 7), T, W)
	g.repaint(Vector3i(0, 5, 1), Vector3i(0, 5, 3), T, W)
	g.repaint(Vector3i(7, 5, 5), Vector3i(7, 5, 7), T, W)
	return {"body": g}


# --- gun emplacement: concrete ring + armoured gun turret -------------------------

static func _gun() -> Dictionary:
	var g := _grid("gun", 8)
	g.cylinder("y", Vector3(8, 0, 8), 7.4, 0, 0, S, CD)
	g.cylinder("y", Vector3(8, 0, 8), 7.0, 1, 2, S, C)
	g.cylinder("y", Vector3(8, 0, 8), 5.2, 1, 2, S, CD)
	g.carve(Vector3i(5, 2, 5), Vector3i(11, 2, 11))
	g.cylinder("y", Vector3(8, 0, 8), 4.0, 2, 2, S, CD)
	# Sandbag crown on the ring.
	for k in 28:
		var ang := k * TAU / 28.0
		var x := 8 + int(round(cos(ang) * 6.6))
		var z := 8 + int(round(sin(ang) * 6.6))
		g.set_v(x, 3, z, S, VoxelArt.SANDBAG * (0.9 if k % 2 == 0 else 1.0))
	g.repaint(Vector3i(0, 2, 7), Vector3i(15, 2, 9), A, W)
	# Ammo boxes and a team marker post.
	g.box(Vector3i(1, 1, 13), Vector3i(3, 2, 14), B, W)
	g.box(Vector3i(13, 1, 1), Vector3i(14, 1, 3), B, WD)
	g.box(Vector3i(14, 1, 13), Vector3i(14, 5, 13), M, VoxelArt.STEEL)
	g.box(Vector3i(14, 5, 12), Vector3i(14, 6, 12), T, W)
	_weather(g, 108)
	# Turret: sloped armour box, long barrel.
	var tu := _part(22, 7, 11, 5.5, 0, 5.5)
	tu.cylinder("y", Vector3(5, 0, 5), 4.0, 0, 0, M, VoxelArt.STEEL_D)
	VoxelArt.stack(tu, 1, [
		Vector4i(0, 10, 1, 9),
		Vector4i(0, 10, 1, 9),
		Vector4i(0, 9, 1, 9),
		Vector4i(1, 7, 2, 8),
	], A, W)
	tu.repaint(Vector3i(9, 1, 1), Vector3i(10, 3, 9), A, WD)
	tu.box(Vector3i(10, 2, 4), Vector3i(11, 3, 6), A, WD)
	tu.box(Vector3i(12, 3, 5), Vector3i(20, 3, 5), M, VoxelArt.GUN)
	tu.box(Vector3i(21, 3, 4), Vector3i(21, 3, 6), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(21, 2, 5), Vector3i(21, 4, 5), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(3, 5, 6), Vector3i(4, 5, 7), A, WD)
	tu.set_v(5, 5, 6, GL, VoxelArt.GLASS_C)
	tu.repaint(Vector3i(1, 4, 2), Vector3i(2, 4, 8), T, W)
	tu.repaint(Vector3i(2, 1, 1), Vector3i(4, 2, 1), T, W)
	tu.repaint(Vector3i(2, 1, 9), Vector3i(4, 2, 9), T, W)
	tu.box(Vector3i(0, 2, 3), Vector3i(0, 3, 7), B, W)
	VoxelArt.camo(tu, 81, 3.0, 0.62)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 8, 3, 8),
		"muzzle": _bp(tu, 22, 3.5, 5.5),
	}


# --- AA battery: sandbagged revetment + twin flak cannon --------------------------

static func _aa_site() -> Dictionary:
	var g := _grid("aa_site", 8)
	g.box(Vector3i(0, 0, 0), Vector3i(15, 0, 15), S, VoxelArt.SAND_D)
	# Octagonal sandbag revetment with an entrance gap.
	for k in 36:
		var ang := k * TAU / 36.0
		var x := 8 + int(round(cos(ang) * 6.5))
		var z := 8 + int(round(sin(ang) * 6.5))
		if k >= 7 and k <= 10:
			continue
		_sandbags(g, Vector3i(x, 1, z), Vector3i(x, 2, z))
	g.cylinder("y", Vector3(8, 0, 8), 4.5, 0, 0, S, C)
	g.cylinder("y", Vector3(8, 0, 8), 3.2, 1, 1, S, CD)
	# Ammo crates, fire-control radar box.
	g.box(Vector3i(2, 1, 2), Vector3i(4, 2, 3), B, W)
	g.box(Vector3i(2, 3, 2), Vector3i(3, 3, 3), B, WD)
	g.box(Vector3i(12, 1, 1), Vector3i(14, 3, 3), A, W)
	g.box(Vector3i(13, 4, 2), Vector3i(13, 5, 2), M, VoxelArt.STEEL)
	g.box(Vector3i(12, 6, 1), Vector3i(14, 6, 3), S, VoxelArt.STEEL_L)
	g.repaint(Vector3i(12, 3, 1), Vector3i(14, 3, 3), T, W)
	_weather(g, 109)
	# Turret: traversing platform, gunner shield, twin barrels elevated.
	var tu := _part(16, 13, 11, 4.5, 0, 5.5)
	tu.cylinder("y", Vector3(4, 0, 5), 3.6, 0, 0, M, VoxelArt.STEEL_D)
	tu.box(Vector3i(2, 1, 3), Vector3i(7, 4, 7), A, W)
	tu.box(Vector3i(1, 1, 2), Vector3i(1, 3, 8), A, WD)
	tu.repaint(Vector3i(2, 4, 3), Vector3i(7, 4, 7), T, W)
	for bz in [2, 8]:
		tu.box(Vector3i(4, 2, bz), Vector3i(7, 5, bz), B, W)
		VoxelArt.line(tu, Vector3(7, 5, bz), Vector3(14, 11, bz), 0, M, VoxelArt.GUN)
		tu.box(Vector3i(14, 11, bz), Vector3i(15, 12, bz), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(3, 5, 4), Vector3i(4, 6, 6), A, WD)
	tu.set_v(5, 6, 5, GL, VoxelArt.GLASS_C)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 8, 2, 8),
		"muzzle": _bp(tu, 15.5, 12.5, 5.5),
	}


# --- radar station: lattice mast with rotating antenna ----------------------------

static func _radar() -> Dictionary:
	var g := _grid("radar", 20)
	_pad(g)
	# Equipment shelter.
	g.box(Vector3i(1, 1, 9), Vector3i(6, 5, 14), A, W)
	g.box(Vector3i(1, 6, 9), Vector3i(6, 6, 14), S, VoxelArt.ROOF)
	g.box(Vector3i(3, 1, 14), Vector3i(4, 4, 14), S, VoxelArt.STEEL_D)
	g.set_v(2, 5, 15, LIT, W)
	g.box(Vector3i(7, 2, 10), Vector3i(7, 3, 12), S, VoxelArt.STEEL_L)
	g.repaint(Vector3i(1, 5, 9), Vector3i(6, 5, 9), T, W)
	g.repaint(Vector3i(1, 5, 14), Vector3i(6, 5, 14), T, W)
	# Generator.
	g.box(Vector3i(11, 1, 11), Vector3i(14, 3, 14), B, W)
	g.box(Vector3i(14, 4, 14), Vector3i(14, 5, 14), M, VoxelArt.STEEL_D)
	# Lattice mast with platform.
	_lattice(g, 6, 6, 3, 1, 15, VoxelArt.STEEL_D)
	g.box(Vector3i(5, 16, 5), Vector3i(10, 16, 10), M, VoxelArt.STEEL)
	g.box(Vector3i(7, 17, 7), Vector3i(8, 17, 8), M, VoxelArt.STEEL_D)
	g.set_v(5, 17, 5, RED, W)
	VoxelArt.hazard(g, Vector3i(5, 16, 5), Vector3i(10, 16, 5), 1)
	_weather(g, 110)
	# Rotating antenna: curved reflector facing +x, tilted up, with feed.
	var d := _part(9, 9, 17, 3.5, 0, 8.5)
	d.cylinder("y", Vector3(3, 0, 8), 1.6, 0, 1, M, VoxelArt.STEEL_D)
	d.box(Vector3i(3, 2, 8), Vector3i(3, 3, 8), M, VoxelArt.STEEL)
	for z in 17:
		var dz := absf(z - 8.0) / 8.0
		var curve := int(round(dz * dz * 2.0))
		for y in range(3, 8):
			var x := 3 + curve - (y - 3) / 3
			d.set_v(x, y, z, S, VoxelArt.STEEL_L if (z + y) % 2 == 0 else VoxelArt.WHITE_P)
	d.repaint(Vector3i(0, 7, 0), Vector3i(8, 7, 16), T, W)
	VoxelArt.line(d, Vector3(4, 4, 8), Vector3(7, 5, 8), 0, M, VoxelArt.STEEL_D)
	VoxelArt.line(d, Vector3(4, 6, 8), Vector3(7, 5, 8), 0, M, VoxelArt.STEEL_D)
	d.set_v(8, 5, 8, S, VoxelArt.STEEL_D)
	return {"body": g, "dish": d, "dish_pivot": _bp(g, 8, 18, 8)}
