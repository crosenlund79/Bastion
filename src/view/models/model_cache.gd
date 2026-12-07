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
static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://src/view/shaders/voxel_model.gdshader")
	return _material


static func parts(type: String) -> Dictionary:
	if _cache.has(type):
		return _cache[type]
	var src: Dictionary
	if Defs.UNITS.has(type):
		src = UnitModels.build(type)
	elif Defs.BUILDINGS.has(type):
		src = BuildingModels.build(type)
	else:
		src = PropModels.build(type)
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


static func clear() -> void:
	_cache.clear()
