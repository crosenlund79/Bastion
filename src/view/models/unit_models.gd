class_name UnitModels
extends RefCounted
## Procedural voxel models of the unit roster (1/16 tile voxels; 1 tile ~ 4 m,
## so one voxel ~ 25 cm). Model space: +x forward, +y up, +z right; the body
## origin is the ground centre of the footprint (air units: model centre).
## Moving parts (turret / rotor / legs) are separate grids whose origin is
## their pivot; the barrel points along +x and "muzzle" is in turret space.
## Ground vehicles are built on the z < half side and mirrored (mirror_z).

const V := 1.0 / 16.0

const A := VoxelMat.PAINT_A
const B := VoxelMat.PAINT_B
const T := VoxelMat.TEAM
const S := VoxelMat.SOLID
const M := VoxelMat.METAL
const GL := VoxelMat.GLASS
const LIT := VoxelMat.GLOW
const RED := VoxelMat.GLOW_RED

const P := Color(1, 1, 1)             # main paint shade
const PD := Color(0.84, 0.84, 0.84)  # darker panels
const PL := Color(1, 1, 1)           # hatches, markings


static func build(type: String) -> Dictionary:
	match type:
		"constructor": return _constructor()
		"harvester": return _harvester()
		"light_tank": return _light_tank()
		"heavy_tank": return _heavy_tank()
		"mech": return _mech()
		"artillery": return _artillery()
		"aa_vehicle": return _aa_vehicle()
		"survey": return _survey()
		"fighter": return _fighter()
		"gunship": return _gunship()
	push_warning("UnitModels: no model for %s" % type)
	var g := _grid(16, 8, 12)
	g.box(Vector3i(0, 0, 0), Vector3i(15, 6, 11), A, P)
	return {"body": g}


# --- helpers -------------------------------------------------------------------

## Body grid centred on the footprint; y_off shifts the origin down (air units).
static func _grid(lx: int, ly: int, lz: int, y_off: int = 0) -> VoxelGrid:
	return VoxelGrid.new(Vector3i(lx, ly, lz), V, Vector3(-lx * V * 0.5, -y_off * V, -lz * V * 0.5))


## Moving-part grid whose pivot is at voxel-space point (px, py, pz).
static func _part(lx: int, ly: int, lz: int, px: float, py: float, pz: float) -> VoxelGrid:
	return VoxelGrid.new(Vector3i(lx, ly, lz), V, Vector3(-px * V, -py * V, -pz * V))


## Body-space position of a voxel-space point of a body grid.
static func _bp(g: VoxelGrid, x: float, y: float, z: float) -> Vector3:
	return g.origin + Vector3.ONE * V + Vector3(x, y, z) * V


## Part-space position of a voxel-space point of a part grid.
static func _pp(g: VoxelGrid, x: float, y: float, z: float) -> Vector3:
	return g.origin + Vector3.ONE * V + Vector3(x, y, z) * V


static func _antenna(g: VoxelGrid, x: int, y0: int, z: int, h: int) -> void:
	g.box(Vector3i(x, y0, z), Vector3i(x, y0, z), S, VoxelArt.STEEL_D)
	g.box(Vector3i(x, y0 + 1, z), Vector3i(x, y0 + h, z), M, Color(0.25, 0.25, 0.25))


static func _smoke(g: VoxelGrid, x0: int, x1: int, y: int, z: int) -> void:
	g.box(Vector3i(x0, y, z), Vector3i(x1, y, z), M, VoxelArt.GUN)


# --- light tank: 8x8 armoured car with 40 mm turret ------------------------------

static func _light_tank() -> Dictionary:
	var g := _grid(22, 11, 14)
	VoxelArt.stack(g, 3, [
		Vector4i(2, 19, 3, 10),
		Vector4i(1, 20, 2, 11),
		Vector4i(0, 21, 1, 12),
		Vector4i(0, 21, 1, 12),
		Vector4i(0, 19, 1, 12),
		Vector4i(1, 16, 2, 11),
	], A, P)
	# Upper-glacis panel and nose plate.
	g.repaint(Vector3i(17, 7, 1), Vector3i(19, 7, 12), A, PL)
	g.repaint(Vector3i(21, 5, 1), Vector3i(21, 6, 12), A, PD)
	# Wheels (4 axles) with fenders.
	for wx in [4, 8, 13, 17]:
		VoxelArt.wheel(g, wx, 2, 0, 1, 2.0, 0)
	g.box(Vector3i(2, 5, 0), Vector3i(19, 5, 0), A, PD)
	g.box(Vector3i(1, 4, 0), Vector3i(1, 4, 0), A, PD)
	g.box(Vector3i(20, 4, 0), Vector3i(20, 4, 0), A, PD)
	# Stowage bins and side panel seams.
	g.box(Vector3i(5, 6, 0), Vector3i(10, 7, 0), B, P)
	g.box(Vector3i(5, 7, 0), Vector3i(10, 7, 0), B, PL)
	g.repaint(Vector3i(13, 5, 1), Vector3i(13, 7, 1), A, PD)
	g.box(Vector3i(14, 6, 0), Vector3i(15, 6, 0), M, VoxelArt.GUN)
	# Headlights, tow eyes, exhaust.
	g.box(Vector3i(21, 6, 2), Vector3i(21, 6, 2), LIT, PL)
	g.box(Vector3i(21, 4, 3), Vector3i(21, 4, 3), M, VoxelArt.GUN)
	g.box(Vector3i(0, 6, 2), Vector3i(0, 6, 4), S, VoxelArt.STEEL_D)
	g.box(Vector3i(0, 4, 2), Vector3i(0, 5, 4), A, PD)
	# Driver's hatch and vision blocks.
	g.box(Vector3i(14, 9, 3), Vector3i(15, 9, 4), A, PD)
	g.repaint(Vector3i(16, 8, 2), Vector3i(16, 8, 5), GL, VoxelArt.GLASS_C)
	# Engine grille on the rear deck.
	for x in [2, 4]:
		g.repaint(Vector3i(x, 8, 3), Vector3i(x, 8, 5), S, VoxelArt.STEEL_D)
	g.mirror_z()
	VoxelArt.camo(g, 11)
	# Identification chevron on the rear deck and rear door.
	g.repaint(Vector3i(5, 8, 3), Vector3i(5, 8, 10), T, PL)
	g.repaint(Vector3i(6, 8, 4), Vector3i(6, 8, 9), T, PL)
	g.repaint(Vector3i(0, 5, 6), Vector3i(0, 6, 7), A, PD)
	_antenna(g, 1, 9, 2, 6)
	var tu := _part(23, 6, 11, 6.5, 0, 5.5)
	VoxelArt.stack(tu, 0, [
		Vector4i(1, 10, 1, 9),
		Vector4i(0, 11, 0, 10),
		Vector4i(0, 11, 0, 10),
		Vector4i(1, 9, 1, 9),
	], A, P)
	tu.repaint(Vector3i(10, 1, 0), Vector3i(11, 2, 10), A, PL)
	# Mantlet and 40 mm cannon.
	tu.box(Vector3i(12, 1, 4), Vector3i(13, 3, 6), A, PD)
	tu.box(Vector3i(14, 2, 5), Vector3i(21, 2, 5), M, VoxelArt.GUN)
	tu.box(Vector3i(22, 2, 5), Vector3i(22, 2, 5), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(18, 2, 5), Vector3i(18, 2, 5), M, VoxelArt.STEEL_D)
	# Smoke dischargers and sight.
	_smoke(tu, 8, 10, 3, 0)
	tu.box(Vector3i(0, 1, 2), Vector3i(0, 2, 3), B, P)
	tu.mirror_z()
	tu.box(Vector3i(6, 4, 2), Vector3i(8, 4, 4), A, PD)
	tu.box(Vector3i(7, 5, 3), Vector3i(7, 5, 3), A, PL)
	tu.box(Vector3i(7, 4, 7), Vector3i(8, 5, 8), A, PD)
	tu.box(Vector3i(9, 5, 7), Vector3i(9, 5, 8), GL, VoxelArt.GLASS_C)
	tu.box(Vector3i(12, 2, 7), Vector3i(14, 2, 7), M, VoxelArt.STEEL_D)
	tu.repaint(Vector3i(2, 3, 1), Vector3i(3, 3, 9), T, PL)
	tu.repaint(Vector3i(2, 1, 0), Vector3i(3, 2, 0), T, PL)
	tu.repaint(Vector3i(2, 1, 10), Vector3i(3, 2, 10), T, PL)
	_antenna(tu, 1, 4, 8, 5)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 11, 9, 7),
		"muzzle": _pp(tu, 23, 2.5, 5.5),
	}


# --- heavy tank: tracked MBT with 120 mm gun --------------------------------------

static func _heavy_tank() -> Dictionary:
	var g := _grid(30, 10, 20)
	VoxelArt.stack(g, 1, [
		Vector4i(4, 26, 5, 14),
		Vector4i(3, 27, 5, 14),
		Vector4i(2, 28, 5, 14),
		Vector4i(1, 29, 5, 14),
		Vector4i(0, 29, 5, 14),
		Vector4i(0, 28, 0, 19),
		Vector4i(1, 25, 1, 18),
		Vector4i(2, 22, 2, 17),
	], A, P)
	VoxelArt.track_run(g, 1, 28, 1, 4, 6, 1, 6)
	# Side skirts with panel seams.
	VoxelArt.stack(g, 3, [
		Vector4i(5, 25, 0, 0),
		Vector4i(3, 27, 0, 0),
		Vector4i(2, 28, 0, 0),
	], A, P)
	for x in [8, 13, 18, 23]:
		g.repaint(Vector3i(x, 3, 0), Vector3i(x, 6, 0), A, PD)
	g.repaint(Vector3i(23, 3, 0), Vector3i(28, 6, 0), B, P)
	# Glacis highlight, headlights, tow hooks.
	g.repaint(Vector3i(23, 7, 1), Vector3i(25, 7, 18), A, PL)
	g.box(Vector3i(28, 7, 2), Vector3i(28, 7, 2), LIT, PL)
	g.box(Vector3i(29, 3, 6), Vector3i(29, 3, 6), M, VoxelArt.GUN)
	# Engine deck grilles, rear exhaust, stowage bins.
	for x in [3, 5, 7]:
		g.repaint(Vector3i(x, 8, 4), Vector3i(x, 8, 8), S, VoxelArt.STEEL_D)
	g.repaint(Vector3i(0, 4, 6), Vector3i(0, 5, 9), S, VoxelArt.STEEL_D)
	g.box(Vector3i(1, 7, 1), Vector3i(4, 7, 3), B, P)
	g.box(Vector3i(14, 7, 1), Vector3i(17, 7, 1), B, PD)
	g.mirror_z()
	VoxelArt.camo(g, 23)
	g.box(Vector3i(19, 9, 9), Vector3i(20, 9, 10), A, PD)
	g.repaint(Vector3i(22, 8, 8), Vector3i(22, 8, 11), GL, VoxelArt.GLASS_C)
	g.repaint(Vector3i(10, 8, 3), Vector3i(11, 8, 16), T, PL)
	# Turret: welded box with arrowhead add-on armour.
	var tu := _part(38, 8, 15, 9.5, 0, 7.5)
	tu.box(Vector3i(2, 0, 1), Vector3i(15, 0, 13), A, PD)
	for y in range(1, 5):
		var front: int = [0, 18, 18, 17, 15][y]
		var rear: int = 0 if y < 4 else 1
		var side: int = 0 if y < 4 else 1
		for z in range(side, 15 - side):
			var xm := front - int(absf(z - 7) * 0.6)
			tu.box(Vector3i(rear, y, z), Vector3i(xm, y, z), A, P)
	tu.repaint(Vector3i(12, 1, 0), Vector3i(18, 3, 14), A, PL)
	# Bustle rack.
	tu.box(Vector3i(0, 1, 1), Vector3i(0, 3, 13), B, PD)
	for z in [2, 5, 9, 12]:
		tu.repaint(Vector3i(0, 1, z), Vector3i(0, 3, z), M, VoxelArt.GUN)
	# Mantlet, 120 mm gun, fume extractor.
	tu.box(Vector3i(17, 1, 6), Vector3i(19, 3, 8), A, PD)
	tu.box(Vector3i(20, 2, 7), Vector3i(36, 2, 7), M, VoxelArt.GUN)
	tu.cylinder("x", Vector3(0, 2, 7), 1.0, 27, 29, M, VoxelArt.GUN)
	tu.box(Vector3i(37, 2, 7), Vector3i(37, 2, 7), M, VoxelArt.STEEL_D)
	_smoke(tu, 13, 14, 4, 1)
	tu.mirror_z()
	# Sights, hatches, MG, markings (asymmetric).
	tu.box(Vector3i(4, 5, 9), Vector3i(6, 5, 11), A, PD)
	tu.box(Vector3i(6, 6, 10), Vector3i(7, 6, 11), A, P)
	tu.box(Vector3i(8, 6, 10), Vector3i(8, 6, 11), GL, VoxelArt.GLASS_C)
	tu.box(Vector3i(6, 5, 3), Vector3i(8, 5, 5), A, PD)
	tu.box(Vector3i(8, 6, 4), Vector3i(11, 6, 4), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(12, 5, 2), Vector3i(13, 5, 3), A, PD)
	tu.box(Vector3i(14, 5, 2), Vector3i(14, 5, 3), GL, VoxelArt.GLASS_C)
	tu.repaint(Vector3i(2, 4, 1), Vector3i(3, 4, 13), T, PL)
	tu.repaint(Vector3i(3, 1, 0), Vector3i(5, 3, 0), T, PL)
	tu.repaint(Vector3i(3, 1, 14), Vector3i(5, 3, 14), T, PL)
	_antenna(tu, 1, 5, 2, 6)
	_antenna(tu, 1, 5, 12, 4)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 14, 9, 10),
		"muzzle": _pp(tu, 38, 2.5, 7.5),
	}


# --- artillery: tracked self-propelled howitzer -----------------------------------

static func _artillery() -> Dictionary:
	var g := _grid(29, 10, 18)
	VoxelArt.stack(g, 1, [
		Vector4i(4, 25, 5, 12),
		Vector4i(3, 26, 5, 12),
		Vector4i(2, 27, 5, 12),
		Vector4i(1, 28, 5, 12),
		Vector4i(0, 28, 5, 12),
		Vector4i(0, 28, 0, 17),
		Vector4i(0, 27, 1, 16),
		Vector4i(1, 24, 2, 15),
	], A, P)
	VoxelArt.track_run(g, 1, 27, 1, 4, 6, 1, 6)
	g.repaint(Vector3i(0, 6, 0), Vector3i(28, 6, 0), A, PD)
	# Engine deck at the front (grilles), driver's hatch, lights.
	for x in [18, 20, 22]:
		g.repaint(Vector3i(x, 8, 9), Vector3i(x, 8, 13), S, VoxelArt.STEEL_D)
	g.box(Vector3i(28, 7, 2), Vector3i(28, 7, 2), LIT, PL)
	g.box(Vector3i(1, 7, 1), Vector3i(5, 7, 1), B, P)
	g.box(Vector3i(24, 7, 1), Vector3i(26, 7, 2), B, P)
	g.mirror_z()
	VoxelArt.camo(g, 31)
	g.box(Vector3i(21, 9, 3), Vector3i(22, 9, 5), A, PD)
	g.repaint(Vector3i(24, 8, 3), Vector3i(24, 8, 5), GL, VoxelArt.GLASS_C)
	# Travel lock (A-frame on the glacis).
	VoxelArt.line(g, Vector3(26, 8, 7), Vector3(27, 9, 8), 0, M, VoxelArt.GUN)
	VoxelArt.line(g, Vector3(26, 8, 10), Vector3(27, 9, 9), 0, M, VoxelArt.GUN)
	g.repaint(Vector3i(0, 4, 6), Vector3i(0, 5, 11), A, PD)
	# Turret: large armoured box at the rear with long 155 mm barrel.
	var tu := _part(41, 14, 15, 7.5, 0, 7.5)
	VoxelArt.stack(tu, 0, [
		Vector4i(1, 14, 1, 13),
		Vector4i(0, 15, 0, 14),
		Vector4i(0, 15, 0, 14),
		Vector4i(0, 15, 0, 14),
		Vector4i(0, 15, 0, 14),
		Vector4i(0, 14, 0, 14),
		Vector4i(1, 13, 1, 13),
	], A, P)
	tu.repaint(Vector3i(15, 1, 0), Vector3i(15, 5, 14), A, PL)
	# Side door, ammo hatch, panel seams.
	tu.box(Vector3i(4, 1, 0), Vector3i(6, 4, 0), A, PD)
	tu.repaint(Vector3i(10, 1, 0), Vector3i(10, 5, 0), A, PD)
	tu.box(Vector3i(0, 2, 3), Vector3i(0, 4, 5), A, PD)
	tu.box(Vector3i(7, 7, 2), Vector3i(9, 7, 4), A, PD)
	tu.mirror_z()
	VoxelArt.camo(tu, 37)
	# Cradle and barrel (fixed elevation ~11 deg), muzzle brake.
	tu.box(Vector3i(14, 2, 5), Vector3i(16, 5, 9), A, PD)
	VoxelArt.line(tu, Vector3(16, 4, 7), Vector3(22, 5.2, 7), 1.0, M, VoxelArt.GUN)
	VoxelArt.line(tu, Vector3(22, 5.2, 7), Vector3(38, 8.4, 7), 0, M, VoxelArt.GUN)
	tu.box(Vector3i(38, 8, 6), Vector3i(39, 8, 8), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(38, 7, 7), Vector3i(39, 9, 7), M, VoxelArt.STEEL_D)
	# Roof: hatch, MG, team markings, antennas.
	tu.box(Vector3i(3, 7, 9), Vector3i(5, 7, 11), A, PD)
	tu.box(Vector3i(5, 8, 10), Vector3i(8, 8, 10), M, VoxelArt.STEEL_D)
	tu.repaint(Vector3i(1, 6, 1), Vector3i(2, 6, 13), T, PL)
	tu.repaint(Vector3i(11, 2, 0), Vector3i(13, 4, 0), T, PL)
	tu.repaint(Vector3i(11, 2, 14), Vector3i(13, 4, 14), T, PL)
	_antenna(tu, 1, 7, 2, 5)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 10, 9, 9),
		"muzzle": _pp(tu, 40, 8.5, 7.5),
	}


# --- mobile AA: 6x6 wheeled with twin 35 mm flak and radars -----------------------

static func _aa_vehicle() -> Dictionary:
	var g := _grid(22, 11, 14)
	VoxelArt.stack(g, 3, [
		Vector4i(2, 19, 3, 10),
		Vector4i(1, 20, 2, 11),
		Vector4i(0, 21, 1, 12),
		Vector4i(0, 21, 1, 12),
		Vector4i(0, 20, 1, 12),
		Vector4i(1, 18, 2, 11),
	], A, P)
	g.repaint(Vector3i(18, 7, 1), Vector3i(20, 7, 12), A, PL)
	for wx in [4, 9, 16]:
		VoxelArt.wheel(g, wx, 2, 0, 1, 2.0, 0)
	g.box(Vector3i(2, 5, 0), Vector3i(19, 5, 0), A, PD)
	g.box(Vector3i(11, 6, 0), Vector3i(13, 7, 0), B, P)
	g.box(Vector3i(21, 6, 2), Vector3i(21, 6, 2), LIT, PL)
	g.box(Vector3i(0, 6, 2), Vector3i(0, 6, 4), S, VoxelArt.STEEL_D)
	g.box(Vector3i(16, 9, 3), Vector3i(17, 9, 4), A, PD)
	g.repaint(Vector3i(18, 8, 2), Vector3i(18, 8, 5), GL, VoxelArt.GLASS_C)
	for x in [2, 4]:
		g.repaint(Vector3i(x, 8, 3), Vector3i(x, 8, 5), S, VoxelArt.STEEL_D)
	g.mirror_z()
	VoxelArt.camo(g, 41)
	g.repaint(Vector3i(14, 8, 4), Vector3i(14, 8, 9), T, PL)
	_antenna(g, 1, 9, 11, 5)
	# Turret: central box with cannon pods on each side, search radar at rear.
	var tu := _part(22, 13, 17, 5.5, 0, 8.5)
	VoxelArt.stack(tu, 0, [
		Vector4i(1, 10, 4, 12),
		Vector4i(0, 11, 3, 13),
		Vector4i(0, 11, 3, 13),
		Vector4i(0, 10, 3, 13),
		Vector4i(1, 9, 4, 12),
	], A, P)
	# Cannon pod (left), barrel elevated, muzzle brake.
	tu.box(Vector3i(3, 1, 0), Vector3i(9, 4, 2), A, PD)
	tu.box(Vector3i(3, 4, 0), Vector3i(8, 4, 2), A, P)
	tu.box(Vector3i(2, 2, 2), Vector3i(2, 3, 2), M, VoxelArt.GUN)
	VoxelArt.line(tu, Vector3(10, 3, 1), Vector3(20, 6, 1), 0, M, VoxelArt.GUN)
	tu.box(Vector3i(20, 6, 1), Vector3i(21, 6, 1), M, VoxelArt.STEEL_D)
	tu.repaint(Vector3i(4, 2, 0), Vector3i(6, 3, 0), T, PL)
	tu.mirror_z()
	# Tracking radar (front) and folding search radar (rear mast).
	tu.sphere(Vector3(12, 2, 8), 1.6, S, Color(0.3, 0.31, 0.3))
	tu.box(Vector3i(12, 2, 8), Vector3i(13, 2, 8), GL, VoxelArt.GLASS_C)
	tu.box(Vector3i(2, 5, 8), Vector3i(2, 7, 8), M, VoxelArt.GUN)
	tu.box(Vector3i(1, 8, 4), Vector3i(2, 10, 12), S, Color(0.32, 0.33, 0.32))
	tu.box(Vector3i(2, 8, 5), Vector3i(2, 10, 11), S, Color(0.5, 0.51, 0.5))
	tu.box(Vector3i(7, 5, 5), Vector3i(8, 5, 6), A, PD)
	tu.repaint(Vector3i(5, 4, 9), Vector3i(8, 4, 11), T, PL)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 9, 9, 7),
		"muzzle": _pp(tu, 21, 6.5, 8.5),
	}


# --- constructor: tracked engineer vehicle with dozer blade and crane --------------

static func _constructor() -> Dictionary:
	var g := _grid(24, 13, 16)
	VoxelArt.stack(g, 1, [
		Vector4i(3, 19, 4, 11),
		Vector4i(2, 20, 4, 11),
		Vector4i(1, 21, 4, 11),
		Vector4i(1, 21, 4, 11),
		Vector4i(0, 21, 0, 15),
		Vector4i(1, 12, 1, 14),
		Vector4i(1, 12, 1, 14),
	], A, P)
	VoxelArt.track_run(g, 1, 20, 1, 3, 5, 1, 5)
	g.repaint(Vector3i(0, 5, 0), Vector3i(21, 5, 0), A, PD)
	# Dozer blade with arms, cutting edge and hazard stripes.
	for y in range(0, 6):
		var bx: int = [23, 23, 22, 22, 22, 23][y]
		g.box(Vector3i(bx, y, 0), Vector3i(bx, y, 7), A, PD)
	g.box(Vector3i(23, 0, 0), Vector3i(23, 0, 7), M, VoxelArt.STEEL)
	VoxelArt.hazard(g, Vector3i(22, 5, 0), Vector3i(23, 5, 7), 2)
	VoxelArt.line(g, Vector3(19, 3, 2), Vector3(21, 2, 2), 0, M, VoxelArt.GUN)
	# Engine deck grilles and side stowage.
	for x in [2, 4, 6]:
		g.repaint(Vector3i(x, 7, 3), Vector3i(x, 7, 7), S, VoxelArt.STEEL_D)
	g.box(Vector3i(3, 6, 0), Vector3i(8, 7, 0), B, P)
	g.mirror_z()
	VoxelArt.camo(g, 5)
	# Cab (front left) with wrap-around windows.
	g.box(Vector3i(14, 6, 1), Vector3i(20, 11, 7), A, P)
	g.box(Vector3i(15, 12, 2), Vector3i(19, 12, 6), A, PD)
	g.repaint(Vector3i(20, 8, 2), Vector3i(20, 10, 6), GL, VoxelArt.GLASS_C)
	g.repaint(Vector3i(15, 8, 1), Vector3i(19, 10, 1), GL, VoxelArt.GLASS_C)
	g.repaint(Vector3i(15, 8, 7), Vector3i(19, 10, 7), GL, VoxelArt.GLASS_C)
	g.repaint(Vector3i(17, 8, 1), Vector3i(17, 10, 1), A, P)
	g.repaint(Vector3i(15, 12, 3), Vector3i(19, 12, 5), T, PL)
	g.box(Vector3i(20, 12, 2), Vector3i(20, 12, 2), LIT, PL)
	g.box(Vector3i(20, 12, 6), Vector3i(20, 12, 6), LIT, PL)
	g.box(Vector3i(17, 13, 4), Vector3i(17, 13, 4), LIT, PL)
	# Tool rack and work lights (front right), exhaust stack.
	g.box(Vector3i(14, 6, 10), Vector3i(20, 7, 14), A, PD)
	g.box(Vector3i(15, 8, 11), Vector3i(18, 8, 13), S, Color(0.45, 0.36, 0.24))
	g.box(Vector3i(21, 6, 11), Vector3i(21, 6, 13), LIT, PL)
	g.box(Vector3i(2, 8, 13), Vector3i(2, 11, 13), M, VoxelArt.GUN)
	g.box(Vector3i(2, 12, 13), Vector3i(2, 12, 13), S, VoxelArt.STEEL_D)
	g.repaint(Vector3i(9, 7, 1), Vector3i(10, 7, 14), T, PL)
	# Crane: slewing base, boom along +x, hook.
	var tu := _part(22, 14, 9, 4.5, 0, 4.5)
	tu.cylinder("y", Vector3(4, 0, 4), 2.6, 0, 1, A, PD)
	tu.box(Vector3i(2, 2, 2), Vector3i(6, 3, 6), A, P)
	tu.box(Vector3i(2, 2, 3), Vector3i(2, 3, 5), S, VoxelArt.STEEL_D)
	tu.repaint(Vector3i(3, 3, 2), Vector3i(5, 3, 6), T, PL)
	VoxelArt.line(tu, Vector3(5, 3, 3), Vector3(19, 11, 3), 0, S, VoxelArt.HAZ_Y)
	VoxelArt.line(tu, Vector3(5, 3, 5), Vector3(19, 11, 5), 0, S, VoxelArt.HAZ_Y)
	VoxelArt.line(tu, Vector3(5, 2, 4), Vector3(19, 10, 4), 0, S, VoxelArt.HAZ_Y * 0.8)
	for k in range(7, 19, 3):
		var t := float(k - 5) / 14.0
		var yy := 3.0 + t * 8.0
		tu.box(Vector3i(k, int(round(yy)) - 1, 3), Vector3i(k, int(round(yy)), 5), S, VoxelArt.HAZ_K)
	tu.box(Vector3i(19, 10, 3), Vector3i(20, 11, 5), S, VoxelArt.HAZ_Y)
	VoxelArt.hazard(tu, Vector3i(19, 10, 3), Vector3i(20, 11, 5), 1)
	tu.box(Vector3i(20, 5, 4), Vector3i(20, 9, 4), M, VoxelArt.STEEL_D)
	tu.box(Vector3i(20, 4, 4), Vector3i(21, 4, 4), M, VoxelArt.STEEL)
	tu.box(Vector3i(21, 3, 4), Vector3i(21, 3, 4), S, VoxelArt.HAZ_Y)
	return {
		"body": g, "turret": tu, "turret_pivot": _bp(g, 6.5, 8, 8),
		"muzzle": _pp(tu, 20.5, 4, 4.5),
	}


# --- harvester: tracked ore hauler with digging drum and hopper ---------------------

static func _harvester() -> Dictionary:
	var g := _grid(30, 17, 20)
	VoxelArt.stack(g, 1, [
		Vector4i(3, 22, 5, 14),
		Vector4i(2, 23, 5, 14),
		Vector4i(1, 23, 5, 14),
		Vector4i(1, 23, 5, 14),
		Vector4i(0, 23, 5, 14),
		Vector4i(0, 23, 0, 19),
	], A, P)
	VoxelArt.track_run(g, 1, 22, 1, 4, 6, 1, 6)
	g.repaint(Vector3i(0, 6, 0), Vector3i(23, 6, 0), A, PD)
	# Hopper with sloped lower walls and ribs.
	VoxelArt.stack(g, 7, [
		Vector4i(3, 15, 3, 16),
		Vector4i(2, 16, 2, 17),
		Vector4i(1, 17, 1, 18),
		Vector4i(1, 17, 1, 18),
		Vector4i(1, 17, 1, 18),
		Vector4i(1, 17, 1, 18),
		Vector4i(1, 17, 1, 18),
		Vector4i(1, 17, 1, 18),
		Vector4i(0, 18, 0, 19),
	], A, P)
	g.carve(Vector3i(2, 10, 2), Vector3i(16, 15, 17))
	for x in [1, 5, 9, 13, 17]:
		g.repaint(Vector3i(x, 8, 0), Vector3i(x, 14, 1), A, PD)
	g.repaint(Vector3i(0, 15, 0), Vector3i(18, 15, 19), M, VoxelArt.STEEL)
	g.repaint(Vector3i(3, 11, 1), Vector3i(15, 12, 1), T, PL)
	# Mirror before the asymmetric cab / engine.
	g.mirror_z()
	VoxelArt.camo(g, 17, 5.0, 0.62)
	g.repaint(Vector3i(0, 15, 0), Vector3i(18, 15, 19), M, VoxelArt.STEEL)
	# Ore load (heaped).
	for z in range(2, 18):
		for x in range(2, 17):
			var hgt := 12 + int(2.4 * (1.0 - absf(z - 9.5) / 9.0) * (1.0 - absf(x - 9.0) / 9.0) * 2.0 + VoxelArt.hash3(x, 0, z, 3) * 1.2)
			for y in range(10, mini(hgt, 15) + 1):
				var c := Color(0.42, 0.29, 0.23) * (0.8 + VoxelArt.hash3(x, y, z, 9) * 0.35)
				g.set_v(x, y, z, S, c)
	# Digging drum with arms and hood at the front.
	g.cylinder("z", Vector3(27, 3, 0), 2.6, 1, 18, M, VoxelArt.GUN)
	for z in range(1, 19):
		for k in 8:
			var ang := k * TAU / 8.0 + z * 0.35
			var tx := 27 + int(round(cos(ang) * 3.2))
			var ty := 3 + int(round(sin(ang) * 3.2))
			if (z + k) % 2 == 0:
				g.set_v(tx, ty, z, M, VoxelArt.STEEL_L)
	for zz in [0, 19]:
		VoxelArt.line(g, Vector3(21, 6, zz), Vector3(27, 3, zz), 0.0, S, VoxelArt.HAZ_Y)
		g.box(Vector3i(26, 2, zz), Vector3i(28, 4, zz), M, VoxelArt.STEEL_D)
	VoxelArt.hazard(g, Vector3i(21, 3, 0), Vector3i(28, 6, 0), 1)
	VoxelArt.hazard(g, Vector3i(21, 3, 19), Vector3i(28, 6, 19), 1)
	VoxelArt.stack(g, 6, [Vector4i(24, 29, 1, 18), Vector4i(24, 28, 1, 18), Vector4i(24, 26, 2, 17)], A, PD)
	# Inclined conveyor from the drum into the hopper.
	for k in 9:
		var cx := 24 - k
		var cy := 7 + k
		g.box(Vector3i(cx, cy, 8), Vector3i(cx, cy, 11), VoxelMat.TRACK, VoxelArt.TRACK_C * (0.8 if k % 2 == 0 else 1.0))
		g.box(Vector3i(cx, cy - 1, 7), Vector3i(cx, cy, 7), M, VoxelArt.STEEL)
		g.box(Vector3i(cx, cy - 1, 12), Vector3i(cx, cy, 12), M, VoxelArt.STEEL)
	# Cab (front left).
	g.box(Vector3i(19, 7, 1), Vector3i(23, 12, 6), A, P)
	g.box(Vector3i(19, 13, 1), Vector3i(23, 13, 6), A, PD)
	g.repaint(Vector3i(23, 9, 2), Vector3i(23, 11, 5), GL, VoxelArt.GLASS_C)
	g.repaint(Vector3i(20, 9, 1), Vector3i(22, 11, 1), GL, VoxelArt.GLASS_C)
	g.repaint(Vector3i(20, 13, 2), Vector3i(22, 13, 5), T, PL)
	g.box(Vector3i(21, 14, 3), Vector3i(21, 14, 3), LIT, PL)
	g.box(Vector3i(23, 12, 1), Vector3i(23, 12, 1), LIT, PL)
	g.box(Vector3i(23, 12, 6), Vector3i(23, 12, 6), LIT, PL)
	# Ladder up the cab side.
	for y in range(7, 13, 2):
		g.box(Vector3i(18, y, 1), Vector3i(18, y, 1), M, VoxelArt.STEEL)
	# Engine housing (front right) with exhaust stacks.
	g.box(Vector3i(19, 7, 13), Vector3i(23, 10, 18), A, P)
	for x in [20, 22]:
		g.repaint(Vector3i(x, 10, 14), Vector3i(x, 10, 17), S, VoxelArt.STEEL_D)
	g.box(Vector3i(19, 11, 17), Vector3i(19, 14, 17), M, VoxelArt.GUN)
	g.box(Vector3i(19, 15, 17), Vector3i(19, 15, 17), S, VoxelArt.STEEL_D)
	# Rear lights.
	g.box(Vector3i(0, 5, 2), Vector3i(0, 5, 2), RED, PL)
	g.box(Vector3i(0, 5, 17), Vector3i(0, 5, 17), RED, PL)
	return {"body": g, "muzzle": _bp(g, 28, 3, 10)}


# --- mech: bipedal walker; pelvis body, legs part, torso turret ----------------------

static func _mech() -> Dictionary:
	var legs := _part(18, 15, 18, 9, 0, 9)
	# Left leg (z small); mirrored afterwards.
	legs.cylinder("z", Vector3(9, 12, 0), 1.8, 2, 4, M, VoxelArt.GUN)
	VoxelArt.line(legs, Vector3(9, 12, 3), Vector3(12, 7, 3), 1.4, A, P)
	legs.box(Vector3i(10, 8, 1), Vector3i(12, 11, 1), A, PD)
	legs.cylinder("z", Vector3(12, 7, 0), 1.4, 1, 5, M, VoxelArt.GUN)
	VoxelArt.line(legs, Vector3(12, 7, 3), Vector3(7, 3, 3), 1.2, A, P)
	legs.box(Vector3i(9, 4, 2), Vector3i(12, 6, 2), B, P)
	legs.cylinder("z", Vector3(7, 3, 0), 1.2, 1, 5, M, VoxelArt.GUN)
	# Hydraulic pistons on the inner side.
	VoxelArt.line(legs, Vector3(8, 10, 5), Vector3(10, 5, 5), 0, M, VoxelArt.STEEL_L)
	VoxelArt.line(legs, Vector3(13, 9, 1), Vector3(13, 6, 1), 0, M, VoxelArt.STEEL_L)
	# Foot: splayed toes and heel spur.
	legs.box(Vector3i(5, 0, 1), Vector3i(10, 1, 5), S, VoxelArt.STEEL_D)
	legs.box(Vector3i(11, 0, 1), Vector3i(13, 0, 2), S, VoxelArt.STEEL_D)
	legs.box(Vector3i(11, 0, 4), Vector3i(13, 0, 5), S, VoxelArt.STEEL_D)
	legs.box(Vector3i(3, 0, 2), Vector3i(4, 0, 4), S, VoxelArt.STEEL_D)
	legs.box(Vector3i(6, 2, 2), Vector3i(9, 2, 4), A, PD)
	legs.mirror_z()
	# Pelvis (body).
	var g := _part(18, 17, 18, 9, 0, 9)
	VoxelArt.bevel_box(g, Vector3i(5, 11, 5), Vector3i(12, 15, 12), A, PD, 1, 1)
	g.cylinder("y", Vector3(9, 0, 9), 2.0, 16, 16, M, VoxelArt.GUN)
	g.box(Vector3i(13, 12, 7), Vector3i(13, 13, 10), S, VoxelArt.STEEL_D)
	g.box(Vector3i(4, 12, 7), Vector3i(4, 14, 10), B, P)
	# Torso: cockpit, arm cannons, shoulder rocket pods.
	var tu := _part(24, 11, 19, 6.5, 0, 9.5)
	VoxelArt.stack(tu, 0, [
		Vector4i(3, 10, 6, 12),
		Vector4i(2, 11, 5, 13),
		Vector4i(2, 11, 5, 13),
		Vector4i(2, 11, 5, 13),
		Vector4i(2, 11, 5, 13),
		Vector4i(2, 10, 5, 13),
		Vector4i(3, 9, 6, 12),
	], A, P)
	tu.repaint(Vector3i(11, 1, 5), Vector3i(11, 2, 13), A, PD)
	tu.repaint(Vector3i(11, 3, 7), Vector3i(11, 4, 11), GL, VoxelArt.GLASS_C)
	tu.repaint(Vector3i(10, 5, 8), Vector3i(10, 5, 10), GL, VoxelArt.GLASS_C)
	# Shoulder joint and arm with cannon (left).
	tu.cylinder("z", Vector3(6, 3, 0), 1.5, 4, 4, M, VoxelArt.GUN)
	tu.box(Vector3i(4, 0, 2), Vector3i(8, 3, 3), A, PD)
	tu.box(Vector3i(8, 0, 2), Vector3i(13, 2, 3), B, P)
	tu.box(Vector3i(9, 2, 2), Vector3i(12, 2, 3), B, PL)
	tu.box(Vector3i(14, 1, 3), Vector3i(21, 1, 3), M, VoxelArt.GUN)
	tu.box(Vector3i(14, 0, 3), Vector3i(15, 2, 3), M, VoxelArt.GUN)
	tu.box(Vector3i(22, 1, 3), Vector3i(22, 1, 3), M, VoxelArt.STEEL_D)
	# Rocket pod on the shoulder: launch tubes on the front face.
	tu.box(Vector3i(3, 4, 1), Vector3i(9, 7, 4), A, P)
	tu.box(Vector3i(4, 8, 2), Vector3i(8, 8, 3), A, PD)
	for y in [5, 6, 7]:
		for z in [2, 4]:
			tu.set_v(9, y, z - (1 if y == 6 else 0), S, Color(0.1, 0.1, 0.1))
	tu.repaint(Vector3i(4, 5, 1), Vector3i(7, 6, 1), T, PL)
	# Back pack with exhaust.
	tu.box(Vector3i(0, 1, 6), Vector3i(1, 5, 12), A, PD)
	tu.box(Vector3i(0, 6, 7), Vector3i(0, 7, 7), M, VoxelArt.GUN)
	tu.mirror_z()
	VoxelArt.camo(tu, 51)
	tu.repaint(Vector3i(4, 6, 7), Vector3i(7, 6, 11), T, PL)
	_antenna(tu, 3, 7, 12, 3)
	tu.box(Vector3i(10, 6, 9), Vector3i(10, 6, 9), RED, PL)
	return {
		"body": g, "legs": legs, "legs_pivot": Vector3.ZERO,
		"turret": tu, "turret_pivot": Vector3(0, 17 * V, 0),
		"muzzle": _pp(tu, 23, 1.5, 3.5),
	}


# --- survey: high-wing twin-turboprop survey aircraft --------------------------------

static func _survey() -> Dictionary:
	var g := _grid(27, 14, 33, 7)
	# Fuselage along x (centre y 6, z 16).
	g.cylinder("x", Vector3(0, 6, 16), 2.2, 6, 21, A, P)
	g.cylinder("x", Vector3(0, 6, 16), 1.6, 22, 23, A, P)
	g.cylinder("x", Vector3(0, 6, 16), 1.0, 24, 24, A, P)
	g.set_v(25, 6, 16, A, PD)
	VoxelArt.line(g, Vector3(6, 6, 16), Vector3(2, 8, 16), 1.2, A, P)
	VoxelArt.line(g, Vector3(2, 8, 16), Vector3(0, 8, 16), 0, M, VoxelArt.STEEL)
	g.repaint(Vector3i(5, 3, 14), Vector3i(20, 4, 18), A, PL)
	# Cockpit glazing and cabin windows.
	g.repaint(Vector3i(21, 7, 14), Vector3i(23, 8, 18), GL, VoxelArt.GLASS_C)
	for x in [12, 14, 16, 18]:
		g.repaint(Vector3i(x, 7, 14), Vector3i(x, 7, 14), GL, VoxelArt.GLASS_C)
		g.repaint(Vector3i(x, 7, 18), Vector3i(x, 7, 18), GL, VoxelArt.GLASS_C)
	g.set_v(25, 5, 16, LIT, PL)
	# Fin and tailplane.
	VoxelArt.stack(g, 9, [Vector4i(1, 5, 16, 16), Vector4i(1, 4, 16, 16), Vector4i(1, 4, 16, 16), Vector4i(1, 3, 16, 16), Vector4i(1, 2, 16, 16)], A, P)
	g.box(Vector3i(1, 8, 10), Vector3i(3, 8, 22), A, P)
	g.repaint(Vector3i(1, 11, 16), Vector3i(4, 13, 16), T, PL)
	g.set_v(1, 14, 16, RED, PL)
	# High wing (tapered) on the fuselage roof.
	for z in 33:
		var dz := absi(z - 16)
		var x0 := 12 if dz < 10 else 13
		var x1 := 16 if dz < 10 else 15
		g.box(Vector3i(x0, 9, z), Vector3i(x1, 9, z), A, P)
	g.repaint(Vector3i(12, 9, 0), Vector3i(16, 9, 2), T, PL)
	g.repaint(Vector3i(12, 9, 30), Vector3i(16, 9, 32), T, PL)
	g.set_v(14, 9, 0, RED, PL)
	g.set_v(14, 9, 32, LIT, PL)
	g.repaint(Vector3i(12, 9, 13), Vector3i(16, 9, 19), A, PD)
	# Wing struts.
	VoxelArt.line(g, Vector3(14, 4, 14), Vector3(14, 8, 8), 0, M, VoxelArt.STEEL)
	VoxelArt.line(g, Vector3(14, 4, 18), Vector3(14, 8, 24), 0, M, VoxelArt.STEEL)
	# Engine nacelles and propellers.
	for nz in [9, 23]:
		g.cylinder("x", Vector3(0, 8, nz), 1.3, 9, 19, A, PD)
		g.box(Vector3i(8, 8, nz), Vector3i(8, 8, nz), M, VoxelArt.GUN)
		g.box(Vector3i(20, 8, nz), Vector3i(20, 8, nz), M, VoxelArt.STEEL_L)
		g.box(Vector3i(21, 5, nz), Vector3i(21, 11, nz), S, Color(0.15, 0.15, 0.15))
		g.box(Vector3i(21, 8, nz - 3), Vector3i(21, 8, nz + 3), S, Color(0.15, 0.15, 0.15))
		g.set_v(21, 5, nz, S, VoxelArt.HAZ_Y)
		g.set_v(21, 11, nz, S, VoxelArt.HAZ_Y)
		g.set_v(21, 8, nz - 3, S, VoxelArt.HAZ_Y)
		g.set_v(21, 8, nz + 3, S, VoxelArt.HAZ_Y)
	# Sensor pod under the belly, team stripe round the fuselage.
	g.box(Vector3i(10, 2, 15), Vector3i(15, 3, 17), S, Color(0.32, 0.33, 0.33))
	g.box(Vector3i(16, 2, 16), Vector3i(16, 3, 16), GL, VoxelArt.GLASS_C)
	g.set_v(13, 1, 16, VoxelMat.GLOW_CYAN, PL)
	g.repaint(Vector3i(8, 3, 13), Vector3i(9, 9, 19), T, PL)
	return {"body": g}


# --- fighter: delta-wing jet -----------------------------------------------------------

static func _fighter() -> Dictionary:
	var g := _grid(25, 9, 19, 3)
	var cz := 9
	# Fuselage sections.
	g.box(Vector3i(1, 2, cz - 2), Vector3i(12, 4, cz + 2), A, P)
	g.box(Vector3i(13, 2, cz - 1), Vector3i(19, 4, cz + 1), A, P)
	g.box(Vector3i(13, 5, cz), Vector3i(17, 5, cz), A, P)
	g.cylinder("x", Vector3(0, 3, cz), 1.0, 20, 22, A, P)
	g.set_v(23, 3, cz, A, PD)
	g.set_v(24, 3, cz, M, VoxelArt.STEEL)
	g.box(Vector3i(3, 5, cz - 1), Vector3i(12, 5, cz + 1), A, P)
	# Canopy.
	g.box(Vector3i(15, 5, cz - 1), Vector3i(18, 5, cz + 1), GL, VoxelArt.GLASS_C)
	g.box(Vector3i(16, 6, cz), Vector3i(17, 6, cz), GL, VoxelArt.GLASS_C)
	# Intakes.
	g.box(Vector3i(8, 2, cz - 3), Vector3i(13, 3, cz - 3), A, PD)
	g.box(Vector3i(8, 2, cz + 3), Vector3i(13, 3, cz + 3), A, PD)
	g.box(Vector3i(13, 2, cz - 3), Vector3i(13, 3, cz - 3), S, Color(0.08, 0.08, 0.08))
	g.box(Vector3i(13, 2, cz + 3), Vector3i(13, 3, cz + 3), S, Color(0.08, 0.08, 0.08))
	# Engine nozzle with afterburner glow.
	g.box(Vector3i(0, 2, cz - 1), Vector3i(0, 4, cz + 1), M, VoxelArt.GUN)
	g.set_v(0, 3, cz, LIT, PL)
	# Delta wing (y 3), swept leading edge.
	for x in range(2, 14):
		var hs := 2 + int(round((13 - x) * 7.0 / 11.0))
		g.box(Vector3i(x, 3, cz - hs), Vector3i(x, 3, cz + hs), A, P)
	# Canards.
	g.box(Vector3i(15, 4, cz - 4), Vector3i(15, 4, cz + 4), A, PD)
	g.box(Vector3i(16, 4, cz - 3), Vector3i(16, 4, cz + 3), A, PD)
	# Fin.
	VoxelArt.stack(g, 6, [Vector4i(1, 6, cz, cz), Vector4i(1, 4, cz, cz), Vector4i(0, 2, cz, cz)], A, P)
	g.repaint(Vector3i(3, 5, cz - 1), Vector3i(12, 5, cz + 1), B, P)
	g.repaint(Vector3i(13, 3, 0), Vector3i(13, 3, 18), B, P)
	for x in range(3, 13):
		var hs := 2 + int(round((13 - x) * 7.0 / 11.0))
		g.repaint(Vector3i(x, 3, cz - hs), Vector3i(x, 3, cz - hs), B, P)
		g.repaint(Vector3i(x, 3, cz + hs), Vector3i(x, 3, cz + hs), B, P)
	g.repaint(Vector3i(0, 7, cz), Vector3i(3, 8, cz), T, PL)
	# Wing roundels / tip markings, missiles, lights.
	g.repaint(Vector3i(5, 3, 3), Vector3i(6, 3, 4), T, PL)
	g.repaint(Vector3i(5, 3, 14), Vector3i(6, 3, 15), T, PL)
	for mz in [4, 14]:
		g.box(Vector3i(4, 2, mz), Vector3i(9, 2, mz), S, VoxelArt.WHITE_P)
		g.set_v(10, 2, mz, S, VoxelArt.STEEL_D)
	g.box(Vector3i(2, 3, 0), Vector3i(5, 3, 0), S, VoxelArt.WHITE_P)
	g.box(Vector3i(2, 3, 18), Vector3i(5, 3, 18), S, VoxelArt.WHITE_P)
	g.set_v(2, 3, 1, RED, PL)
	g.set_v(2, 3, 17, LIT, PL)
	return {"body": g}


# --- gunship: tandem-seat attack helicopter ------------------------------------------

static func _gunship() -> Dictionary:
	var g := _grid(27, 13, 15, 6)
	var cz := 7
	# Nose sensor turret and front cockpit.
	g.box(Vector3i(19, 3, cz - 1), Vector3i(23, 6, cz + 1), A, P)
	g.box(Vector3i(24, 4, cz - 1), Vector3i(24, 5, cz + 1), A, P)
	g.sphere(Vector3(25, 4, cz), 1.2, S, Color(0.25, 0.26, 0.26))
	g.set_v(26, 4, cz, GL, VoxelArt.GLASS_C)
	g.box(Vector3i(19, 7, cz - 1), Vector3i(22, 7, cz + 1), GL, VoxelArt.GLASS_C)
	# Rear (pilot) cockpit, stepped higher.
	g.box(Vector3i(14, 3, cz - 1), Vector3i(18, 7, cz + 1), A, P)
	g.box(Vector3i(15, 8, cz - 1), Vector3i(18, 8, cz + 1), GL, VoxelArt.GLASS_C)
	g.box(Vector3i(14, 8, cz - 1), Vector3i(14, 8, cz + 1), A, PD)
	# Main body with engine nacelles.
	g.box(Vector3i(8, 3, cz - 2), Vector3i(13, 8, cz + 2), A, P)
	g.box(Vector3i(9, 9, cz - 1), Vector3i(13, 9, cz + 1), A, PD)
	for nz in [cz - 3, cz + 3]:
		g.cylinder("x", Vector3(0, 8, nz), 1.2, 7, 13, A, PD)
		g.box(Vector3i(6, 8, nz), Vector3i(6, 8, nz), M, VoxelArt.GUN)
		g.box(Vector3i(14, 8, nz), Vector3i(14, 8, nz), S, Color(0.1, 0.1, 0.1))
	# Rotor mast.
	g.box(Vector3i(11, 10, cz), Vector3i(11, 11, cz), M, VoxelArt.GUN)
	# Tail boom, fin, tailplane, tail rotor.
	VoxelArt.line(g, Vector3(8, 6, cz), Vector3(1, 7, cz), 0.0, A, P)
	VoxelArt.line(g, Vector3(8, 5, cz), Vector3(2, 6, cz), 0.0, A, P)
	g.box(Vector3i(7, 4, cz - 1), Vector3i(8, 7, cz + 1), A, P)
	VoxelArt.stack(g, 8, [Vector4i(0, 2, cz, cz), Vector4i(0, 2, cz, cz), Vector4i(0, 1, cz, cz), Vector4i(0, 1, cz, cz)], A, P)
	g.box(Vector3i(1, 6, cz - 4), Vector3i(2, 6, cz + 4), A, PD)
	g.box(Vector3i(1, 7, cz + 1), Vector3i(1, 11, cz + 1), S, Color(0.15, 0.15, 0.15))
	g.box(Vector3i(0, 9, cz + 1), Vector3i(2, 9, cz + 1), S, Color(0.15, 0.15, 0.15))
	# Stub wings with rocket pods and missile rails.
	g.box(Vector3i(10, 5, 0), Vector3i(13, 5, 14), A, PD)
	for pz in [2, 12]:
		g.cylinder("x", Vector3(0, 3, pz), 1.0, 9, 14, B, P)
		g.set_v(14, 3, pz, S, Color(0.08, 0.08, 0.08))
		g.box(Vector3i(12, 4, pz), Vector3i(12, 4, pz), M, VoxelArt.GUN)
	for mz in [0, 14]:
		g.box(Vector3i(9, 4, mz), Vector3i(14, 4, mz), S, VoxelArt.WHITE_P)
	# Chin gun.
	g.box(Vector3i(20, 2, cz), Vector3i(21, 2, cz), M, VoxelArt.GUN)
	g.box(Vector3i(22, 1, cz), Vector3i(24, 1, cz), M, VoxelArt.GUN)
	# Landing gear.
	g.box(Vector3i(17, 1, cz - 2), Vector3i(17, 2, cz - 2), VoxelMat.TRACK, VoxelArt.TYRE)
	g.box(Vector3i(17, 1, cz + 2), Vector3i(17, 2, cz + 2), VoxelMat.TRACK, VoxelArt.TYRE)
	g.box(Vector3i(2, 4, cz), Vector3i(2, 5, cz), VoxelMat.TRACK, VoxelArt.TYRE)
	VoxelArt.camo(g, 71, 3.0, 0.6)
	g.repaint(Vector3i(0, 9, cz), Vector3i(2, 11, cz), T, PL)
	g.repaint(Vector3i(9, 9, cz - 1), Vector3i(10, 9, cz + 1), T, PL)
	g.repaint(Vector3i(4, 6, cz), Vector3i(5, 7, cz), T, PL)
	g.set_v(0, 11, cz, RED, PL)
	g.set_v(13, 5, 0, RED, PL)
	g.set_v(13, 5, 14, LIT, PL)
	# Main rotor: four thin blades, 2.0 tile diameter.
	var ro := _part(33, 2, 33, 16.5, 0, 16.5)
	var bc := Color(0.18, 0.18, 0.18)
	ro.box(Vector3i(0, 1, 16), Vector3i(32, 1, 16), S, bc)
	ro.box(Vector3i(16, 1, 0), Vector3i(16, 1, 32), S, bc)
	for e in [0, 32]:
		ro.set_v(e, 1, 16, S, VoxelArt.HAZ_Y)
		ro.set_v(16, 1, e, S, VoxelArt.HAZ_Y)
	ro.box(Vector3i(15, 0, 15), Vector3i(17, 1, 17), M, VoxelArt.GUN)
	return {
		"body": g, "rotor": ro, "rotor_pivot": _bp(g, 11.5, 12, 7.5),
		"muzzle": _bp(g, 24.5, 1.5, 7.5),
	}
