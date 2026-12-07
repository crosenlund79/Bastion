class_name VoxelGrid
extends RefCounted
## Dense voxel volume: one material byte and one 0xRRGGBB colour per cell.
## Adapted from VoxelRacing (src/voxel/voxel_grid.gd), itself from
## SirensWentQuiet: the outermost layer of cells is always empty, so the mesher
## reads neighbours without bounds checks. Index = (y * sz + z) * sx + x.
##
## Bastion conventions: +x = forward (vehicle nose), +y = up, +z = right side.

var sx: int
var sy: int
var sz: int
var vs: float
var origin: Vector3
var mat := PackedByteArray()
var col := PackedInt32Array()


func _init(size: Vector3i, voxel_size: float, origin_inner: Vector3 = Vector3.ZERO) -> void:
	sx = size.x + 2
	sy = size.y + 2
	sz = size.z + 2
	vs = voxel_size
	origin = origin_inner - Vector3.ONE * vs
	var n := sx * sy * sz
	mat.resize(n)
	col.resize(n)


func inner() -> Vector3i:
	return Vector3i(sx - 2, sy - 2, sz - 2)


func set_v(x: int, y: int, z: int, m: int, c: Color) -> void:
	if x < 0 or y < 0 or z < 0 or x >= sx - 2 or y >= sy - 2 or z >= sz - 2:
		return
	var i := ((y + 1) * sz + z + 1) * sx + x + 1
	mat[i] = m
	col[i] = (int(clampf(c.r, 0.0, 1.0) * 255.0) << 16) | (int(clampf(c.g, 0.0, 1.0) * 255.0) << 8) | int(clampf(c.b, 0.0, 1.0) * 255.0)


func get_m(x: int, y: int, z: int) -> int:
	if x < 0 or y < 0 or z < 0 or x >= sx - 2 or y >= sy - 2 or z >= sz - 2:
		return 0
	return mat[((y + 1) * sz + z + 1) * sx + x + 1]


func clear_v(x: int, y: int, z: int) -> void:
	set_v(x, y, z, 0, Color.BLACK)


## Fill an inclusive box.
func box(a: Vector3i, b: Vector3i, m: int, c: Color) -> void:
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				set_v(x, y, z, m, c)


## Remove an inclusive box.
func carve(a: Vector3i, b: Vector3i) -> void:
	box(a, b, 0, Color.BLACK)


## Cylinder along an axis ("x", "y" or "z"), centre in voxel coordinates.
func cylinder(axis: String, c: Vector3, r: float, from: int, to: int, m: int, color: Color) -> void:
	var ri := int(ceil(r))
	for t in range(from, to + 1):
		for a in range(-ri, ri + 1):
			for b in range(-ri, ri + 1):
				if a * a + b * b > r * r + 0.3:
					continue
				match axis:
					"x": set_v(t, int(c.y) + a, int(c.z) + b, m, color)
					"y": set_v(int(c.x) + a, t, int(c.z) + b, m, color)
					"z": set_v(int(c.x) + a, int(c.y) + b, t, m, color)


## Sphere / dome.
func sphere(c: Vector3, r: float, m: int, color: Color, top_only: bool = false) -> void:
	var ri := int(ceil(r))
	for y in range(-ri, ri + 1):
		if top_only and y < 0:
			continue
		for z in range(-ri, ri + 1):
			for x in range(-ri, ri + 1):
				if x * x + y * y + z * z <= r * r + 0.3:
					set_v(int(c.x) + x, int(c.y) + y, int(c.z) + z, m, color)


## Replace the material/colour of existing voxels inside a box.
func repaint(a: Vector3i, b: Vector3i, m: int, c: Color) -> void:
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				if get_m(x, y, z) != 0:
					set_v(x, y, z, m, c)


## Mirror the z < half side onto the other side (symmetric vehicles).
func mirror_z() -> void:
	var n := sz - 2
	for y in sy - 2:
		for x in sx - 2:
			for z in n / 2:
				var i := ((y + 1) * sz + z + 1) * sx + x + 1
				var j := ((y + 1) * sz + (n - 1 - z) + 1) * sx + x + 1
				mat[j] = mat[i]
				col[j] = col[i]
