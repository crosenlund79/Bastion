class_name VoxelArt
extends RefCounted
## Shared drawing helpers for the procedural voxel models (UnitModels,
## BuildingModels, PropModels): stacked hull slabs, lines, wheels, tracks,
## camouflage, hazard stripes, weathering. All coordinates are voxel indices
## of the given VoxelGrid (+x forward, +y up, +z right).

const WHITE := Color(1, 1, 1)

# Shared palette (SOLID colours; PAINT_*/TEAM colours are shade multipliers).
const CONCRETE := Color(0.7, 0.65, 0.57)
const CONCRETE_D := Color(0.53, 0.49, 0.43)
const CONCRETE_L := Color(0.79, 0.75, 0.67)
const STEEL := Color(0.46, 0.47, 0.48)
const STEEL_D := Color(0.28, 0.29, 0.3)
const STEEL_L := Color(0.62, 0.63, 0.63)
const RUST := Color(0.52, 0.31, 0.18)
const RUST_D := Color(0.36, 0.22, 0.14)
const CLAD := Color(0.74, 0.7, 0.6)
const CLAD_D := Color(0.6, 0.57, 0.5)
const ROOF := Color(0.36, 0.36, 0.35)
const ROOF_L := Color(0.45, 0.45, 0.43)
const ASPHALT := Color(0.27, 0.27, 0.28)
const HAZ_Y := Color(0.92, 0.72, 0.1)
const HAZ_K := Color(0.12, 0.12, 0.12)
const WHITE_P := Color(0.88, 0.87, 0.82)
const SAND := Color(0.76, 0.64, 0.45)
const SAND_D := Color(0.64, 0.53, 0.37)
const SANDBAG := Color(0.68, 0.6, 0.44)
const TYRE := Color(0.2, 0.2, 0.2)
const TRACK_C := Color(0.26, 0.25, 0.24)
const GUN := Color(0.34, 0.35, 0.36)
const GLASS_C := Color(0.2, 0.26, 0.32)
const WOOD := Color(0.55, 0.42, 0.26)


static func shade(f: float) -> Color:
	return Color(f, f, f)


static func hash3(x: int, y: int, z: int, s: int = 0) -> float:
	var h := (x * 374761393 + y * 668265263 + z * 1274126177 + s * 958282711) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1103515245) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0


## Smooth 3D value noise (0..1), cell size `cell` voxels.
static func noise3(x: float, y: float, z: float, cell: float, s: int = 0) -> float:
	var fx := x / cell
	var fy := y / cell
	var fz := z / cell
	var ix := int(floor(fx))
	var iy := int(floor(fy))
	var iz := int(floor(fz))
	var tx := fx - ix
	var ty := fy - iy
	var tz := fz - iz
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	tz = tz * tz * (3.0 - 2.0 * tz)
	var c000 := hash3(ix, iy, iz, s)
	var c100 := hash3(ix + 1, iy, iz, s)
	var c010 := hash3(ix, iy + 1, iz, s)
	var c110 := hash3(ix + 1, iy + 1, iz, s)
	var c001 := hash3(ix, iy, iz + 1, s)
	var c101 := hash3(ix + 1, iy, iz + 1, s)
	var c011 := hash3(ix, iy + 1, iz + 1, s)
	var c111 := hash3(ix + 1, iy + 1, iz + 1, s)
	var a := lerpf(lerpf(c000, c100, tx), lerpf(c010, c110, tx), ty)
	var b := lerpf(lerpf(c001, c101, tx), lerpf(c011, c111, tx), ty)
	return lerpf(a, b, tz)


static func _idx(g: VoxelGrid, x: int, y: int, z: int) -> int:
	return ((y + 1) * g.sz + z + 1) * g.sx + x + 1


static func get_c(g: VoxelGrid, x: int, y: int, z: int) -> Color:
	if x < 0 or y < 0 or z < 0 or x >= g.sx - 2 or y >= g.sy - 2 or z >= g.sz - 2:
		return Color.BLACK
	var v := g.col[_idx(g, x, y, z)]
	return Color8((v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff)


## Stacked slabs: specs[i] = Vector4i(x0, x1, z0, z1) for layer y0 + i.
static func stack(g: VoxelGrid, y0: int, specs: Array, m: int, c: Color) -> void:
	for i in specs.size():
		var s: Vector4i = specs[i]
		g.box(Vector3i(s.x, y0 + i, s.z), Vector3i(s.y, y0 + i, s.w), m, c)


## Box whose top `top` layers (and bottom `bottom` layers) step in by one voxel
## per layer on the x and/or z sides (chamfered edges).
static func bevel_box(g: VoxelGrid, a: Vector3i, b: Vector3i, m: int, c: Color, top: int = 1, bottom: int = 0, on_x: bool = true, on_z: bool = true) -> void:
	for y in range(a.y, b.y + 1):
		var ins := maxi(0, y - (b.y - top))
		ins = maxi(ins, (a.y + bottom) - y)
		var ix := ins if on_x else 0
		var iz := ins if on_z else 0
		g.box(Vector3i(a.x + ix, y, a.z + iz), Vector3i(b.x - ix, y, b.z - iz), m, c)


## Thick line between voxel-space points (r = 0: single voxels).
static func line(g: VoxelGrid, a: Vector3, b: Vector3, r: float, m: int, c: Color) -> void:
	var n := int(ceil(a.distance_to(b) * 2.0)) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		if r <= 0.01:
			g.set_v(int(round(p.x)), int(round(p.y)), int(round(p.z)), m, c)
		else:
			_ball(g, p, r, m, c)


static func _ball(g: VoxelGrid, p: Vector3, r: float, m: int, c: Color) -> void:
	var ri := int(ceil(r))
	var cx := int(round(p.x))
	var cy := int(round(p.y))
	var cz := int(round(p.z))
	for y in range(-ri, ri + 1):
		for z in range(-ri, ri + 1):
			for x in range(-ri, ri + 1):
				var d := Vector3(cx + x, cy + y, cz + z) - p
				if d.length_squared() <= r * r + 0.25:
					g.set_v(cx + x, cy + y, cz + z, m, c)


## Ellipsoid (filled), optional noise deformation amplitude (voxels).
static func blob(g: VoxelGrid, c: Vector3, r: Vector3, m: int, col: Color, amp: float = 0.0, s: int = 0, cell: float = 3.0) -> void:
	var ex := int(ceil(r.x + amp)) + 1
	var ey := int(ceil(r.y + amp)) + 1
	var ez := int(ceil(r.z + amp)) + 1
	for y in range(-ey, ey + 1):
		for z in range(-ez, ez + 1):
			for x in range(-ex, ex + 1):
				var px := int(round(c.x)) + x
				var py := int(round(c.y)) + y
				var pz := int(round(c.z)) + z
				var d := Vector3((px - c.x) / r.x, (py - c.y) / r.y, (pz - c.z) / r.z)
				var lim := 1.0
				if amp > 0.0:
					lim += (noise3(px, py, pz, cell, s) - 0.5) * 2.0 * amp / maxf(1.0, (r.x + r.y + r.z) / 3.0)
				if d.length_squared() <= lim * lim:
					g.set_v(px, py, pz, m, col)


## Tyre along z: TRACK tyre of radius r, METAL hub on the outer face.
static func wheel(g: VoxelGrid, cx: int, cy: int, z0: int, z1: int, r: float, outer_z: int) -> void:
	g.cylinder("z", Vector3(cx, cy, 0), r, z0, z1, VoxelMat.TRACK, TYRE)
	g.cylinder("z", Vector3(cx, cy, 0), maxf(0.6, r * 0.45), outer_z, outer_z, VoxelMat.METAL, STEEL)
	g.set_v(cx, cy, outer_z, VoxelMat.SOLID, STEEL_D)


## Track run (belt) in the x-y plane extruded over z0..z1, height h (y 0..h-1),
## with rounded ends, link pattern and road wheels on the outer face.
static func track_run(g: VoxelGrid, x0: int, x1: int, z0: int, z1: int, h: int, outer_z: int, wheels: int) -> void:
	for y in h:
		var ins := 0
		if y == 0:
			ins = 2
		elif y == 1:
			ins = 1
		elif y == h - 1:
			ins = 1
		var xa := x0 + ins
		var xb := x1 - ins
		if y == h - 1:
			xb = x1 - 1
			xa = x0 + 1
		for x in range(xa, xb + 1):
			var link := (x + y) % 2 == 0
			g.box(Vector3i(x, y, z0), Vector3i(x, y, z1), VoxelMat.TRACK, TRACK_C if link else TRACK_C * 0.75)
	# Road wheels (outer face), drive sprocket and idler.
	var span := float(x1 - x0 - 4)
	var wr := maxf(1.0, (h - 2) * 0.5)
	var wy := int(round(wr)) + 0
	for i in wheels:
		var wx := x0 + 2 + int(round(span * (i + 0.5) / wheels))
		g.cylinder("z", Vector3(wx, wy, 0), wr, outer_z, outer_z, VoxelMat.SOLID, Color(0.3, 0.3, 0.29))
		g.set_v(wx, wy, outer_z, VoxelMat.METAL, STEEL)
	g.cylinder("z", Vector3(x1 - 1, h - 2, 0), 1.0, outer_z, outer_z, VoxelMat.METAL, GUN)
	g.cylinder("z", Vector3(x0 + 1, h - 2, 0), 1.0, outer_z, outer_z, VoxelMat.METAL, GUN)


## Camouflage: repaint PAINT_A voxels to PAINT_B where low-frequency noise is high.
static func camo(g: VoxelGrid, s: int, cell: float = 4.5, threshold: float = 0.64) -> void:
	var n := g.inner()
	for y in n.y:
		for z in n.z:
			for x in n.x:
				var i := _idx(g, x, y, z)
				if g.mat[i] != VoxelMat.PAINT_A:
					continue
				if noise3(x, y * 1.5, z, cell, s) > threshold:
					g.mat[i] = VoxelMat.PAINT_B


## Yellow/black diagonal hazard stripes on existing voxels in a box.
static func hazard(g: VoxelGrid, a: Vector3i, b: Vector3i, width: int = 2) -> void:
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				if g.get_m(x, y, z) == 0:
					continue
				var k := ((x + y + z) / width) % 2
				g.set_v(x, y, z, VoxelMat.SOLID, HAZ_Y if k == 0 else HAZ_K)


## Multiply the stored colour of existing voxels in a box by `f` (optionally
## only voxels of material `only`).
static func tint(g: VoxelGrid, a: Vector3i, b: Vector3i, f: Color, only: int = -1) -> void:
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				var m := g.get_m(x, y, z)
				if m == 0 or (only >= 0 and m != only):
					continue
				var c := get_c(g, x, y, z)
				g.set_v(x, y, z, m, Color(c.r * f.r, c.g * f.g, c.b * f.b))


## Per-voxel brightness variation of SOLID voxels (weathering grain).
static func grain(g: VoxelGrid, amp: float, s: int = 0, only: int = VoxelMat.SOLID) -> void:
	var n := g.inner()
	for y in n.y:
		for z in n.z:
			for x in n.x:
				var i := _idx(g, x, y, z)
				if g.mat[i] != only:
					continue
				var f := 1.0 + (hash3(x, y, z, s) - 0.5) * 2.0 * amp
				var v := g.col[i]
				var r := clampi(int(((v >> 16) & 0xff) * f), 0, 255)
				var gg := clampi(int(((v >> 8) & 0xff) * f), 0, 255)
				var b := clampi(int((v & 0xff) * f), 0, 255)
				g.col[i] = (r << 16) | (gg << 8) | b


## Rust/dirt streaks running down the surface below (x, y_top, z) along -y on
## existing voxels (column x,z), fading with length.
static func streak(g: VoxelGrid, x: int, y_top: int, z: int, length: int, f: Color) -> void:
	for k in length:
		var y := y_top - k
		if g.get_m(x, y, z) == 0:
			continue
		var t := 1.0 - float(k) / float(length)
		tint(g, Vector3i(x, y, z), Vector3i(x, y, z), Color.WHITE.lerp(f, 0.4 + 0.6 * t))


## Corrugated cladding: alternate shade every voxel along `axis` ("x"/"z") for
## existing voxels of material m in the box.
static func corrugate(g: VoxelGrid, a: Vector3i, b: Vector3i, axis: String, f: float = 0.86) -> void:
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				var k := x if axis == "x" else z
				if k % 2 == 0:
					tint(g, Vector3i(x, y, z), Vector3i(x, y, z), shade(f))


## Copy the voxels of a box to a translated position.
static func copy_box(g: VoxelGrid, a: Vector3i, b: Vector3i, offset: Vector3i) -> void:
	var cells := []
	for y in range(a.y, b.y + 1):
		for z in range(a.z, b.z + 1):
			for x in range(a.x, b.x + 1):
				var m := g.get_m(x, y, z)
				if m != 0:
					cells.append([x, y, z, m, get_c(g, x, y, z)])
	for e in cells:
		var cc: Color = e[4]
		g.set_v(int(e[0]) + offset.x, int(e[1]) + offset.y, int(e[2]) + offset.z, int(e[3]), cc)


## Count solid voxels (diagnostics).
static func count(g: VoxelGrid) -> int:
	var n := 0
	for m in g.mat:
		if m != 0:
			n += 1
	return n
