class_name PavingView
extends Node3D
## Presents paving (Operation 002 #010): laid concrete slabs (one instance
## per terrain voxel, following the voxel heights, glowing light blue when
## fresh and cooling down), the player's committed blueprints (translucent
## cyan tiles), tiles being laid right now (a glowing slab rising with the
## constructor's progress) and the placement preview (green valid, red
## blocked). Reads the simulation; never changes it.

const SLAB_T := 0.1            ## slab thickness above the voxel top
const CAP := 4096              ## initial slab capacity (voxels); grows as needed

var world: SimWorld
var terrain: TerrainView
var player := 0
var _slabs: MultiMesh
var _plan: MultiMesh
var _active: MultiMesh
var _preview: MultiMesh
var _mat: ShaderMaterial
var _n := 0                    ## slabs placed
var _log_i := 0                ## next entry of world.paved_log to present
var _started := false          ## slabs present at the first sync do not glow
var _version := -1
var _plan_sig := -1
var _preview_sig := ""


func setup(p_world: SimWorld, p_terrain: TerrainView, p_player: int) -> void:
	world = p_world
	terrain = p_terrain
	player = p_player
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://src/view/shaders/paving.gdshader")
	_mat.set_shader_parameter("map_size", Vector2(world.map.w, world.map.h))
	_mat.set_shader_parameter("fog_tex", terrain.fog_texture)
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	box.material = _mat
	_slabs = _mm(box, CAP, false, true)
	var q := BoxMesh.new()
	q.size = Vector3(1, 1, 1)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = pm
	_plan = _mm(q, 2048, true, false)
	_preview = _mm(q, Defs.PAVE_MAX_TILES, true, false)
	_active = _mm(box, 64, false, true)


func _mm(mesh: Mesh, n: int, colors: bool, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(world.map.w + 20, 80, world.map.h + 20))
	add_child(mi)
	return mm


func sync(preview: Dictionary) -> void:
	_mat.set_shader_parameter("now", world.time)
	if world.pave_version != _version:
		_version = world.pave_version
		_add_new_slabs()
	_update_plan()
	_update_active()
	_update_preview(preview)


## Voxel top heights of a tile (2 x 2 voxels).
func _voxel_tops(t: Vector2i) -> Array:
	var out: Array = []
	for sy in TerrainView.SUB:
		for sx in TerrainView.SUB:
			var p := Vector2(t.x + (sx + 0.5) / TerrainView.SUB, t.y + (sy + 0.5) / TerrainView.SUB)
			out.append([p, terrain.height_at(p)])
	return out


func _add_new_slabs() -> void:
	var w := world.map.w
	if _log_i > world.paved_log.size():
		_log_i = 0 # log rebuilt (load): present again from scratch
		_n = 0
	var fresh := world.time if _started else -100.0
	_started = true
	while _log_i < world.paved_log.size():
		var i := world.paved_log[_log_i]
		_log_i += 1
		var t := Vector2i(i % w, i / w)
		terrain.clear_scatter(t)
		for v in _voxel_tops(t):
			if _n >= _slabs.instance_count:
				_grow()
			var p: Vector2 = v[0]
			var h: float = v[1]
			var s := 1.0 / TerrainView.SUB
			_slabs.set_instance_transform(_n, Transform3D(Basis().scaled(Vector3(s, SLAB_T + 0.05, s)), Vector3(p.x, h + (SLAB_T - 0.05) * 0.5, p.y)))
			_slabs.set_instance_custom_data(_n, Color(fresh, 0, 0, 0))
			_n += 1
	_slabs.visible_instance_count = _n


func _grow() -> void:
	var old := _slabs.buffer
	var count := _slabs.instance_count
	_slabs.instance_count = count * 2
	var buf := _slabs.buffer
	for k in old.size():
		buf[k] = old[k]
	_slabs.buffer = buf
	_slabs.visible_instance_count = _n


## The player's blueprints: translucent cyan tiles, faintly pulsing.
func _update_plan() -> void:
	var sig := world.pave_version * 31 + world.pave_jobs.size()
	for j in world.pave_jobs:
		sig = sig * 7 + (j.tiles as Array).size()
	if sig == _plan_sig:
		return
	_plan_sig = sig
	var n := 0
	for j in world.pave_jobs:
		if int(j.army) != player:
			continue
		for t in j.tiles:
			if n >= _plan.instance_count:
				_plan.instance_count = _plan.instance_count * 2
			var c := Vector2(t.x + 0.5, t.y + 0.5)
			_plan.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(0.9, 0.04, 0.9)), Vector3(c.x, _tile_top(t) + 0.06, c.y)))
			_plan.set_instance_color(n, Color(0.35, 0.8, 1.0, 0.32))
			n += 1
	_plan.visible_instance_count = n


func _tile_top(t: Vector2i) -> float:
	var h := -INF
	for v in _voxel_tops(t):
		h = maxf(h, v[1])
	return h


## Tiles being laid this moment: a glowing slab rising with the progress.
func _update_active() -> void:
	var n := 0
	for u in world.units:
		if not u.alive or u.army != player or u.orders.is_empty() or u.orders[0].t != "pave" or not u.orders[0].has("tile"):
			continue
		if n >= _active.instance_count:
			break
		var t: Vector2i = u.orders[0].tile
		var prog := clampf(float(u.orders[0].get("prog", 0.0)), 0.0, 1.0)
		if prog <= 0.01:
			continue
		var c := Vector2(t.x + 0.5, t.y + 0.5)
		var top := _tile_top(t)
		var hh := maxf(0.02, (SLAB_T + 0.05) * prog)
		_active.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(prog * 0.98, hh, 0.98)), Vector3(c.x, top - 0.05 + hh * 0.5, c.y)))
		_active.set_instance_custom_data(n, Color(world.time, 0, 0, 0))
		n += 1
	_active.visible_instance_count = n


## Placement preview: {"valid": Array[Vector2i], "blocked": Array[Vector2i]}.
func _update_preview(preview: Dictionary) -> void:
	var sig := str(preview.get("sig", ""))
	if sig == _preview_sig:
		return
	_preview_sig = sig
	var n := 0
	for k in ["valid", "blocked"]:
		var col := Color(0.4, 1.0, 0.5, 0.45) if k == "valid" else Color(1.0, 0.3, 0.25, 0.45)
		for t in preview.get(k, []):
			if n >= _preview.instance_count:
				break
			var c := Vector2(t.x + 0.5, t.y + 0.5)
			_preview.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(0.86, 0.05, 0.86)), Vector3(c.x, _tile_top(t) + 0.1, c.y)))
			_preview.set_instance_color(n, col)
			n += 1
	_preview.visible_instance_count = n
