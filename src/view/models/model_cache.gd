class_name ModelCache
extends RefCounted
## Builds and caches the meshes of every unit / structure model (procedural
## voxel art from UnitModels / BuildingModels / PropModels), shared by all
## instances. Parts: "body" (required) plus optional moving parts with their
## pivots: "turret"/"turret_pivot", "rotor"/"rotor_pivot", "dish"/"dish_pivot",
## "legs" (mech), and "muzzle" (turret-space muzzle point).

const UNIT_VOXEL := 1.0 / 16.0
const BUILDING_VOXEL := 1.0 / 8.0

static var _cache := {}
static var _hi_cache := {}
static var _hi_jobs := {}
static var _material: ShaderMaterial


static var _build_material: ShaderMaterial


## Construction variant (progressive reveal, Operation 002 #012).
static func build_material() -> ShaderMaterial:
	if _build_material == null:
		_build_material = ShaderMaterial.new()
		_build_material.shader = load("res://src/view/shaders/voxel_model_build.gdshader")
	return _build_material


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://src/view/shaders/voxel_model.gdshader")
	return _material


static func parts(type: String) -> Dictionary:
	if _cache.has(type):
		return _cache[type]
	var src := _source(type)
	var out := {}
	for k in src:
		var v = src[k]
		if v is VoxelGrid:
			var g: VoxelGrid = v
			# Pivot: centre of the grid's footprint at ground level (models are
			# authored with their origin at grid min); moving parts keep their
			# own origin (authored relative to their pivot).
			out[k] = VoxelMesher.build_mesh(g, material(), src.get(k + "_origin", Vector3.ZERO))
		else:
			out[k] = v
	_cache[type] = out
	return out


## Near-LOD meshes of a unit / structure (Operation 002 #008): the model parts
## refined by VoxelRefine, keyed like parts(). They are built on worker
## threads (refining all models takes seconds); until a type is ready this
## returns {} and the far meshes stay in use. poll() installs finished ones.
static func hi_parts(type: String) -> Dictionary:
	if _hi_cache.has(type):
		return _hi_cache[type]
	request_hi(type)
	return {}


static func request_hi(type: String) -> void:
	if _hi_cache.has(type) or _hi_jobs.has(type):
		return
	if not (Defs.UNITS.has(type) or Defs.BUILDINGS.has(type)):
		_hi_cache[type] = {}
		return
	var job := {"arrays": {}}
	job.task = WorkerThreadPool.add_task(_refine_job.bind(type, job.arrays), false, "refine " + type)
	_hi_jobs[type] = job


## Queue every unit and structure type (match start).
static func prewarm_hi() -> void:
	for t in Defs.UNITS.keys() + Defs.BUILDINGS.keys():
		request_hi(t)


## Main thread, once per frame: turn finished refinements into meshes.
static func poll() -> void:
	for type in _hi_jobs.keys():
		var job: Dictionary = _hi_jobs[type]
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_hi_cache[type] = _meshes(job.arrays)
		_hi_jobs.erase(type)


## Finish background builds (before the scene tree goes away).
static func wait_jobs() -> void:
	for type in _hi_jobs:
		WorkerThreadPool.wait_for_task_completion(_hi_jobs[type].task)
	_hi_jobs.clear()


## Synchronous variant (tools and tests).
static func hi_parts_now(type: String) -> Dictionary:
	request_hi(type)
	if _hi_jobs.has(type):
		WorkerThreadPool.wait_for_task_completion(_hi_jobs[type].task)
		_hi_cache[type] = _meshes(_hi_jobs[type].arrays)
		_hi_jobs.erase(type)
	return _hi_cache[type]


## Worker thread: rebuilds the model grids (pure functions) and refines them.
static func _refine_job(type: String, out: Dictionary) -> void:
	var src := _source(type)
	var dust := 0.55 if Defs.UNITS.has(type) and not Defs.is_air_type(type) else 0.0
	var seed := type.hash() & 0xffff
	for k in src:
		var v = src[k]
		if v is VoxelGrid:
			var r := VoxelRefine.refine(v, dust, seed)
			out[k] = VoxelMesher.build_arrays(r, src.get(k + "_origin", Vector3.ZERO), 0.03, VoxelRefine.SUB)


static func _meshes(arrays: Dictionary) -> Dictionary:
	var out := {}
	for k in arrays:
		var a: Array = arrays[k]
		var mesh := ArrayMesh.new()
		if not a.is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(0, material())
		out[k] = mesh
	return out


static func _source(type: String) -> Dictionary:
	if Defs.UNITS.has(type):
		return UnitModels.build(type)
	if Defs.BUILDINGS.has(type):
		return BuildingModels.build(type)
	return PropModels.build(type)


## Distance from the camera within which the near LOD is drawn: about where a
## refined voxel still covers a pixel or more at 1080p.
static func hi_range(type: String) -> float:
	return 26.0 if Defs.UNITS.has(type) else 46.0


static func clear() -> void:
	_cache.clear()
	wait_jobs()
	_hi_cache.clear()
