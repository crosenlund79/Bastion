class_name EntityView
extends Node3D
## Visual of one unit or structure: the voxel model parts (body, turret,
## rotor, radar dish, mech legs) with army paint, plus animation state.

var type := ""
var army := 0
var body: MeshInstance3D
var turret: Node3D
var rotor: Node3D
var dish: Node3D
var legs: Node3D
var meshes: Array = []
var muzzle := Vector3.ZERO
var turret_yaw := 0.0
var shown := true
var model_h := 1.0
var facing := 0.0
var last_facing := 0.0
var bank := 0.0
var pitch := 0.0
var roll := 0.0
var highlight := 0.0
var wreck := false
var exhaust_off := Vector3.ZERO
var _recoil := 0.0
var _anim_t := 0.0
var _turret_base := Vector3.ZERO
## Near LOD drawn (Operation 002 #008); see set_detail.
var detail := false
var _parts := {}


static func make_model(p_type: String, p_army: int) -> EntityView:
	var v := EntityView.new()
	v.type = p_type
	v.army = p_army
	var p := ModelCache.parts(p_type)
	v.body = v._mesh(p.body, "body")
	v.add_child(v.body)
	if p.has("turret"):
		v.turret = Node3D.new()
		v.turret.position = p.get("turret_pivot", Vector3.ZERO)
		v.add_child(v.turret)
		v.turret.add_child(v._mesh(p.turret, "turret"))
		v.muzzle = p.get("muzzle", Vector3(0.5, 0.1, 0))
		v._turret_base = v.turret.position
	if p.has("rotor"):
		v.rotor = Node3D.new()
		v.rotor.position = p.get("rotor_pivot", Vector3.ZERO)
		v.add_child(v.rotor)
		v.rotor.add_child(v._mesh(p.rotor, "rotor"))
	if p.has("dish"):
		v.dish = Node3D.new()
		v.dish.position = p.get("dish_pivot", Vector3.ZERO)
		v.add_child(v.dish)
		v.dish.add_child(v._mesh(p.dish, "dish"))
	if p.has("legs"):
		v.legs = Node3D.new()
		v.legs.position = p.get("legs_pivot", Vector3.ZERO)
		v.add_child(v.legs)
		v.legs.add_child(v._mesh(p.legs, "legs"))
	v.exhaust_off = p.get("exhaust", Vector3.ZERO)
	v.set_param("paint_a", ViewStyle.paint_a(p_army))
	v.set_param("paint_b", ViewStyle.paint_b(p_army))
	v.set_param("team", ViewStyle.team(p_army))
	return v


func _mesh(m: Mesh, part: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.layers = 2   # models: not painted by ground decals (layer 1 = terrain)
	meshes.append(mi)
	_parts[mi] = part
	return mi


## Swap between the refined near-LOD meshes and the original ones (shared
## per type by ModelCache; no nodes are added).
func set_detail(on: bool) -> void:
	if on == detail:
		return
	var src := ModelCache.hi_parts(type) if on else ModelCache.parts(type)
	if src.is_empty():
		return   # near LOD still being built (or none for this type)
	detail = on
	for mi in meshes:
		var m = src.get(_parts[mi])
		if m is Mesh:
			mi.mesh = m


func set_param(name: String, value) -> void:
	for mi in meshes:
		mi.set_instance_shader_parameter(name, value)


## Progressive construction look on / off (Operation 002 #012).
var constructing := false


func set_constructing(on: bool) -> void:
	if on == constructing:
		return
	constructing = on
	for mi in meshes:
		mi.material_override = ModelCache.build_material() if on else null
	if not on:
		set_param("build_h", 1000.0)


## Extent of the model along its local X axis (vehicles: rear .. front).
func x_extent() -> Vector2:
	var lo := INF
	var hi := -INF
	for mi in meshes:
		var a: AABB = mi.mesh.get_aabb()
		var off := (mi.get_parent() as Node3D).position if mi.get_parent() != self else Vector3.ZERO
		lo = minf(lo, a.position.x + off.x)
		hi = maxf(hi, a.end.x + off.x)
	return Vector2(lo, hi)


func set_shadows(on: bool) -> void:
	for mi in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## World-space muzzle point (turret muzzle, else the front of the body).
func muzzle_world() -> Vector3:
	if turret != null:
		return turret.global_transform * muzzle
	return global_transform * Vector3(0.5, model_h * 0.6, 0)


func recoil() -> void:
	_recoil = 1.0


## Moving parts: rotors spin, radar dishes turn when powered, mech legs
## stride with speed, turrets kick back on firing.
func animate(dt: float, speed: float, powered: bool) -> void:
	_anim_t += dt
	if rotor != null:
		rotor.rotation.y += dt * 28.0
	if dish != null and powered:
		dish.rotation.y += dt * 1.2
	if legs != null:
		var stride := minf(speed, 3.0)
		var ph := _anim_t * (2.0 + stride * 2.2)
		legs.rotation.z = sin(ph) * 0.12 * minf(stride, 1.0)
		body.position.y = absf(sin(ph)) * 0.06 * minf(stride, 1.0)
		if turret != null:
			turret.position.y = _turret_base.y + body.position.y
	if turret != null and _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - dt * 5.0)
		var back := Vector3(-0.08 * _recoil, 0, 0).rotated(Vector3.UP, turret.rotation.y)
		turret.position = Vector3(_turret_base.x + back.x, turret.position.y, _turret_base.z + back.z)
