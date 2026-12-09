class_name TerrainView
extends Node3D
## Voxel terrain of the battlefield. Two render voxels per tile horizontally
## (0.5 world units), heights quantised to 0.25. Top faces and cliff faces are
## greedy-merged per 32 x 32 tile chunk; terrain_view.gdshader adds the
## per-voxel detail. Also scatters rocks and scrub, and owns the fog-of-war
## and overlay textures.

const SUB := 2                 ## render cells per tile
const QH := 0.25               ## height quantum (world units)
const CHUNK := 64              ## render cells per chunk side
const KIND_COLOURS := [Color(0.8, 0.66, 0.46), Color(0.84, 0.77, 0.63), Color(0.87, 0.72, 0.5), Color(0.58, 0.41, 0.3)]

var map: GameMap
var sw: int
var sh: int
var heights := PackedFloat32Array()   ## quantised render heights (sub grid)
var smooth := PackedFloat32Array()    ## unquantised (vehicles ride on this)
var material: ShaderMaterial
var fog_image: Image
var fog_texture: ImageTexture
var overlay_image: Image
var overlay_texture: ImageTexture
var _fog_version := -1
var _scatter_at := {}          ## tile index -> [[MultiMesh, instance]] (cleared by paving)


func build(p_map: GameMap) -> void:
	map = p_map
	sw = map.w * SUB
	sh = map.h * SUB
	_compute_heights()
	material = ShaderMaterial.new()
	material.shader = load("res://src/view/shaders/terrain.gdshader")
	material.set_shader_parameter("map_size", Vector2(map.w, map.h))
	material.set_shader_parameter("voxel_h", 1.0 / SUB)
	material.set_shader_parameter("voxel_v", QH)
	fog_image = Image.create(map.w / FogOfWar.CELL, map.h / FogOfWar.CELL, false, Image.FORMAT_RGBA8)
	fog_image.fill(Color(1, 1, 0, 1))
	fog_texture = ImageTexture.create_from_image(fog_image)
	material.set_shader_parameter("fog_tex", fog_texture)
	overlay_image = Image.create(map.w / Army.SURVEY_CELL, map.h / Army.SURVEY_CELL, false, Image.FORMAT_RGBA8)
	overlay_texture = ImageTexture.create_from_image(overlay_image)
	material.set_shader_parameter("overlay_tex", overlay_texture)
	for cy in range(0, sh, CHUNK):
		for cx in range(0, sw, CHUNK):
			var mi := MeshInstance3D.new()
			mi.mesh = _chunk_mesh(cx, cy)
			mi.material_override = material
			add_child(mi)
	_scatter()


# --- Heights -------------------------------------------------------------------

func _compute_heights() -> void:
	heights.resize(sw * sh)
	smooth.resize(sw * sh)
	for y in sh:
		for x in sw:
			var tx := x / SUB
			var ty := y / SUB
			var own := map.level(tx, ty)
			var fx := (x + 0.5) / SUB - 0.5
			var fy := (y + 0.5) / SUB - 0.5
			var x0 := floori(fx)
			var y0 := floori(fy)
			var ax := fx - x0
			var ay := fy - y0
			var l00 := _near(x0, y0, own)
			var l10 := _near(x0 + 1, y0, own)
			var l01 := _near(x0, y0 + 1, own)
			var l11 := _near(x0 + 1, y0 + 1, own)
			var lv := lerpf(lerpf(l00, l10, ax), lerpf(l01, l11, ax), ay)
			var wy := lv * Defs.LEVEL_H
			smooth[y * sw + x] = wy
			heights[y * sw + x] = roundf(wy / QH) * QH


func _near(tx: int, ty: int, own: float) -> float:
	var l := map.level(tx, ty)
	return l if absf(l - own) <= 0.6 else own


## Quantised ground height at a world (tile) position.
func height_at(p: Vector2) -> float:
	var x := clampi(int(p.x * SUB), 0, sw - 1)
	var y := clampi(int(p.y * SUB), 0, sh - 1)
	return heights[y * sw + x]


## Smooth ground height (vehicle suspension).
func smooth_at(p: Vector2) -> float:
	var fx := p.x * SUB - 0.5
	var fy := p.y * SUB - 0.5
	var x0 := clampi(floori(fx), 0, sw - 2)
	var y0 := clampi(floori(fy), 0, sh - 2)
	var ax := clampf(fx - x0, 0.0, 1.0)
	var ay := clampf(fy - y0, 0.0, 1.0)
	var a := lerpf(smooth[y0 * sw + x0], smooth[y0 * sw + x0 + 1], ax)
	var b := lerpf(smooth[(y0 + 1) * sw + x0], smooth[(y0 + 1) * sw + x0 + 1], ax)
	return maxf(lerpf(a, b, ay), height_at(p) - 0.1)


func _hq(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= sw or y >= sh:
		return -3.0
	return heights[y * sw + x]


# --- Meshing -------------------------------------------------------------------

func _chunk_mesh(cx: int, cy: int) -> ArrayMesh:
	var st := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var s := 1.0 / SUB
	var w := mini(CHUNK, sw - cx)
	var h := mini(CHUNK, sh - cy)
	# Greedy top faces keyed by (height, kind).
	var done := PackedByteArray()
	done.resize(w * h)
	for y in h:
		for x in w:
			if done[y * w + x]:
				continue
			var gx := cx + x
			var gy := cy + y
			var hv := heights[gy * sw + gx]
			var k := map.kind_at(gx / SUB, gy / SUB)
			var rw := 1
			while x + rw < w and not done[y * w + x + rw] and heights[gy * sw + gx + rw] == hv and map.kind_at((gx + rw) / SUB, gy / SUB) == k:
				rw += 1
			var rh := 1
			var ok := true
			while y + rh < h and ok:
				for i in rw:
					var j := (y + rh) * w + x + i
					if done[j] or heights[(gy + rh) * sw + gx + i] != hv or map.kind_at((gx + i) / SUB, (gy + rh) / SUB) != k:
						ok = false
						break
				if ok:
					rh += 1
			for yy in rh:
				for xx in rw:
					done[(y + yy) * w + x + xx] = 1
			var col: Color = KIND_COLOURS[k]
			_quad(st, Vector3(gx * s, hv, gy * s), Vector3((gx + rw) * s, hv, gy * s),
				Vector3((gx + rw) * s, hv, (gy + rh) * s), Vector3(gx * s, hv, (gy + rh) * s), Vector3.UP, col)
	# Side faces, merged along rows.
	for dir in 4:
		var dx: int = [1, -1, 0, 0][dir]
		var dz: int = [0, 0, 1, -1][dir]
		var nrm := Vector3(dx, 0, dz)
		# x-facing faces run along z; z-facing faces run along x
		if dx != 0:
			for x in w:
				var y := 0
				while y < h:
					var gx := cx + x
					var gy := cy + y
					var top := heights[gy * sw + gx]
					var bot := _hq(gx + dx, gy)
					if bot >= top:
						y += 1
						continue
					var run := 1
					while y + run < h and heights[(gy + run) * sw + gx] == top and _hq(gx + dx, gy + run) == bot:
						run += 1
					var xe := (gx + (1 if dx > 0 else 0)) * s
					var col: Color = KIND_COLOURS[map.kind_at(gx / SUB, gy / SUB)]
					if dx > 0:
						_quad(st, Vector3(xe, top, gy * s), Vector3(xe, top, (gy + run) * s), Vector3(xe, bot, (gy + run) * s), Vector3(xe, bot, gy * s), nrm, col)
					else:
						_quad(st, Vector3(xe, top, (gy + run) * s), Vector3(xe, top, gy * s), Vector3(xe, bot, gy * s), Vector3(xe, bot, (gy + run) * s), nrm, col)
					y += run
		else:
			for y in h:
				var x := 0
				while x < w:
					var gx := cx + x
					var gy := cy + y
					var top := heights[gy * sw + gx]
					var bot := _hq(gx, gy + dz)
					if bot >= top:
						x += 1
						continue
					var run := 1
					while x + run < w and heights[gy * sw + gx + run] == top and _hq(gx + run, gy + dz) == bot:
						run += 1
					var ze := (gy + (1 if dz > 0 else 0)) * s
					var col: Color = KIND_COLOURS[map.kind_at(gx / SUB, gy / SUB)]
					if dz > 0:
						_quad(st, Vector3((gx + run) * s, top, ze), Vector3(gx * s, top, ze), Vector3(gx * s, bot, ze), Vector3((gx + run) * s, bot, ze), nrm, col)
					else:
						_quad(st, Vector3(gx * s, top, ze), Vector3((gx + run) * s, top, ze), Vector3((gx + run) * s, bot, ze), Vector3(gx * s, bot, ze), nrm, col)
					x += run
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = st.v
	arrays[Mesh.ARRAY_NORMAL] = st.n
	arrays[Mesh.ARRAY_COLOR] = st.c
	arrays[Mesh.ARRAY_INDEX] = st.i
	var mesh := ArrayMesh.new()
	if not st.v.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Quad a-b-c-d (counter-clockwise seen from the outside along `n`).
func _quad(st: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	var base: int = st.v.size()
	st.v.append_array([a, b, c, d])
	for i in 4:
		st.n.append(n)
		st.c.append(col)
	# Godot front faces wind clockwise as seen from the outside.
	if (b - a).cross(c - a).dot(n) > 0.0:
		st.i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	else:
		st.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


# --- Scatter -------------------------------------------------------------------

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var groups := {"rock_a": [], "rock_b": [], "rock_c": [], "scrub": []}
	var bases: Array = []
	for i in map.starts.size():
		bases.append(map.start_center(i))
	for n in 2600:
		var p := Vector2(rng.randf_range(2, map.w - 2), rng.randf_range(2, map.h - 2))
		var tx := int(p.x)
		var ty := int(p.y)
		var k := map.kind_at(tx, ty)
		if map.deposit_at[map.idx(tx, ty)] >= 0:
			continue
		var near_base := false
		for b in bases:
			if p.distance_to(b) < 26.0:
				near_base = true
		if near_base:
			continue
		var type := "scrub"
		var roll := rng.randf()
		if k == Defs.T_ROCK:
			type = ["rock_a", "rock_b", "rock_c"][rng.randi() % 3]
		elif map.passable[1][map.idx(tx, ty)] == 0:
			continue
		elif roll < 0.18:
			type = ["rock_a", "rock_b", "rock_c"][rng.randi() % 3]
		elif k == Defs.T_DUNE or roll > 0.55:
			continue
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), Vector3(p.x, height_at(p), p.y))
		groups[type].append([t, map.idx(tx, ty)])
	for type in groups:
		var arr: Array = groups[type]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ModelCache.parts(type).body
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i][0])
			var ti: int = arr[i][1]
			if not _scatter_at.has(ti):
				_scatter_at[ti] = []
			_scatter_at[ti].append([mm, i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.set_instance_shader_parameter("ghost", 0.0)
		add_child(mmi)


## Paving clears loose rocks and scrub from a tile.
func clear_scatter(t: Vector2i) -> void:
	var i := map.idx(t.x, t.y)
	for e in _scatter_at.get(i, []):
		(e[0] as MultiMesh).set_instance_transform(e[1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_scatter_at.erase(i)


# --- Fog and overlays ----------------------------------------------------------

func update_fog(fog: FogOfWar, reveal_all: bool = false) -> void:
	if fog.version == _fog_version and not reveal_all:
		return
	_fog_version = fog.version
	var data := PackedByteArray()
	data.resize(fog.cw * fog.ch * 4)
	for i in fog.cw * fog.ch:
		var v := 255 if (reveal_all or fog.visible[i] == 1) else 0
		var e := 255 if (reveal_all or fog.explored[i] == 1) else 0
		data[i * 4] = v
		data[i * 4 + 1] = e
		data[i * 4 + 3] = 255
	fog_image.set_data(fog.cw, fog.ch, false, Image.FORMAT_RGBA8, data)
	fog_texture.update(fog_image)


func set_overlay(img: Image, alpha: float) -> void:
	if img != null:
		overlay_image = img
		overlay_texture = ImageTexture.create_from_image(img)
		material.set_shader_parameter("overlay_tex", overlay_texture)
	material.set_shader_parameter("overlay_alpha", alpha)


func set_grid(alpha: float) -> void:
	material.set_shader_parameter("grid_alpha", alpha)
