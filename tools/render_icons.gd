extends SceneTree
## Renders the template_ icons used by the interface from the voxel models:
##   godot --path . -s tools/render_icons.gd   (needs a rendering driver)
## Writes res://assets/graphics/icons/template_<type>.png (96x96, transparent).
## Users can replace any icon with custom/graphics/icons/<type>.png.

const SIZE := 96
var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D
var _types: Array = []
var _i := 0
var _wait := 0


func _initialize() -> void:
	_types = Defs.UNITS.keys() + Defs.BUILDINGS.keys()
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE * 2, SIZE * 2)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -140, 0)
	sun.light_energy = 1.3
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 30
	_vp.add_child(_cam)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	_next()


func _next() -> void:
	for c in _holder.get_children():
		c.free()
	if _i >= _types.size():
		quit()
		return
	var t: String = _types[_i]
	var v := EntityView.make_model(t, 0)
	_holder.add_child(v)
	if v.rotor != null:
		v.rotor.rotation.y = 0.4
	var aabb := AABB()
	var first := true
	for mi in v.meshes:
		var m: MeshInstance3D = mi
		var bb: AABB = m.get_aabb()
		bb = m.get_parent().transform * (m.transform * bb) if m.get_parent() != v else m.transform * bb
		aabb = bb if first else aabb.merge(bb)
		first = false
	var c := aabb.get_center()
	var r := aabb.size.length() * 0.5
	var dir := Vector3(1.0, 0.85, 1.25).normalized()
	var d := r / sin(deg_to_rad(_cam.fov * 0.5)) * 1.02
	_cam.look_at_from_position(c + dir * d, c, Vector3.UP)
	_wait = 4


func _process(_dt: float) -> bool:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var img := _vp.get_texture().get_image()
			img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			var t: String = _types[_i]
			var path := "res://assets/graphics/icons/template_%s.png" % t
			img.save_png(ProjectSettings.globalize_path(path))
			print("icon ", path)
			_i += 1
			_next()
	return false
