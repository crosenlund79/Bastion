class_name VoxelRefine
extends RefCounted
## Close-range detail for the voxel models (Operation 002 #008). Doubles a
## model grid's resolution (every voxel becomes 2x2x2) and adds detail at that
## scale:
## - bevelled convex edges on thick bodies (thin plates, rails and lights stay
##   intact), which also softens the stepped hull slopes;
## - track and tyre treads, and link shading on track sides;
## - panel seams on large painted and clad surfaces;
## - fine material variation and dust on the lower hull of vehicles.
## The original voxels keep their colours and positions, so silhouettes and the
## voxel identity are unchanged; the refined mesh is the near LOD of the model
## (ModelCache.hi_parts) and the original mesh stays the far LOD.

const SUB := 2
const SEAM := 4          ## panel seam spacing, in original voxels
const NO_BEVEL := [VoxelMat.GLASS, VoxelMat.GLOW, VoxelMat.GLOW_RED, VoxelMat.GLOW_CYAN]
## Fine shade variation per material id (0..10).
const VARIATION := [0.0, 0.09, 0.06, 0.06, 0.04, 0.02, 0.08, 0.0, 0.0, 0.1, 0.0]
const SEAMED := [VoxelMat.SOLID, VoxelMat.PAINT_A, VoxelMat.PAINT_B]


## The refined copy of `g`. `dust` (0..1) tints the lower hull towards sand
## (vehicles); `seed` varies the fine noise between models.
static func refine(g: VoxelGrid, dust: float = 0.0, seed: int = 0) -> VoxelGrid:
	var n := g.inner()
	var r := VoxelGrid.new(n * SUB, g.vs / SUB, g.origin + Vector3.ONE * g.vs)
	var gm := g.mat
	var gc := g.col
	var sx := g.sx
	var sz := g.sz
	var dz := sx
	var dy := sx * sz
	var rm := r.mat
	var rc := r.col
	var rsx := r.sx
	var rsz := r.sz
	var dust_h := maxf(2.0, n.y * 0.35)
	for y in range(1, g.sy - 1):
		for z in range(1, sz - 1):
			for x in range(1, sx - 1):
				var i := (y * sz + z) * sx + x
				var m := gm[i]
				if m == 0:
					continue
				var c0 := Color.hex((gc[i] << 8) | 0xff)
				var can_bevel := not NO_BEVEL.has(m)
				var seamed := SEAMED.has(m)
				var var_amt: float = VARIATION[m] if m < VARIATION.size() else 0.0
				# Dust on the lower hull (vehicles only).
				if dust > 0.0 and (m == VoxelMat.PAINT_A or m == VoxelMat.PAINT_B or m == VoxelMat.TRACK):
					var k := dust * (1.0 - clampf((y - 1) / dust_h, 0.0, 1.0))
					c0 = c0.lerp(Color(c0.r * 1.06, c0.g * 0.96, c0.b * 0.8), k)
				for o in 8:
					var ox := o & 1
					var oy := (o >> 1) & 1
					var oz := (o >> 2) & 1
					var tx := 1 if ox == 1 else -1
					var ty := dy if oy == 1 else -dy
					var tz := dz if oz == 1 else -dz
					var ex := gm[i + tx] == 0
					var ey := gm[i + ty] == 0
					var ez := gm[i + tz] == 0
					if can_bevel:
						var bx := gm[i - tx] != 0
						var by := gm[i - ty] != 0
						var bz := gm[i - tz] != 0
						# Convex edge of a body at least two voxels thick across it.
						# Bottom edges stay square so models sit on the ground.
						if oy == 1 and ex and ey and bx and by and gm[i + tx + ty] == 0:
							continue
						if oy == 1 and ez and ey and bz and by and gm[i + tz + ty] == 0:
							continue
						if ex and ez and bx and bz and gm[i + tx + tz] == 0:
							continue
					var fx := (x - 1) * SUB + ox
					var fy := (y - 1) * SUB + oy
					var fz := (z - 1) * SUB + oz
					var f := 1.0
					if m == VoxelMat.TRACK:
						# Treads on the running surfaces, link shading on the sides.
						if ey and fx % 2 == 1 and (gm[i + 1] != 0 or gm[i - 1] != 0):
							continue
						if ez and fx % 2 == 0:
							f *= 0.8
					if seamed and (ex or ey or ez) and _seam(gm, i, x, y, z, ox, oy, oz, ex, ey, ez, dy, dz):
						f *= 0.84
					if var_amt > 0.0:
						f *= 1.0 + (VoxelArt.hash3(fx, fy, fz, seed) - 0.5) * var_amt
					var c := Color(c0.r * f, c0.g * f, c0.b * f)
					var ri := ((fy + 1) * rsz + fz + 1) * rsx + fx + 1
					rm[ri] = m
					rc[ri] = (int(clampf(c.r, 0.0, 1.0) * 255.0) << 16) | (int(clampf(c.g, 0.0, 1.0) * 255.0) << 8) | int(clampf(c.b, 0.0, 1.0) * 255.0)
	r.mat = rm
	r.col = rc
	return r


## A sub-voxel on the low side of every SEAM-th voxel line of a flat exposed
## face, where the face continues across the line.
static func _seam(gm: PackedByteArray, i: int, x: int, y: int, z: int, ox: int, oy: int, oz: int,
		ex: bool, ey: bool, ez: bool, dy: int, dz: int) -> bool:
	if ex or ez:
		# Walls and hull sides: horizontal seams, plus vertical ones along the face.
		if oy == 0 and (y - 1) % SEAM == 0 and gm[i - dy] != 0:
			return true
		if ez and not ex and ox == 0 and (x - 1) % SEAM == 0 and gm[i - 1] != 0:
			return true
		if ex and not ez and oz == 0 and (z - 1) % SEAM == 0 and gm[i - dz] != 0:
			return true
	elif ey:
		if ox == 0 and (x - 1) % SEAM == 0 and gm[i - 1] != 0:
			return true
		if oz == 0 and (z - 1) % SEAM == 0 and gm[i - dz] != 0:
			return true
	return false
