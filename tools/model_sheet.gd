extends SceneTree
## Development tool: renders every unit and structure model on a sand plate
## (art review). Needs a display (xvfb-run) and a GPU or lavapipe:
##   xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . --resolution 1600x1000 \
##     -s tools/model_sheet.gd -- --set=units --out=/tmp/units.png
## --set=units|buildings|props|<type,type,...>  --army=0|1  --angle=deg (model yaw)
## --zoom=f (>1 = closer)  --pitch=deg (camera elevation, default 42)
## --cols=n  --spacing=f (world units between models; default from model size)
## --detail=1 draws the refined near-LOD meshes (Operation 002 #008).
## Air units are lifted 0.6 above the plate. The camera frames the models'
## combined bounds automatically.

var _out := "user://model_sheet.png"
var _frames := 0
var _cam: Camera3D
var _all := AABB()
var _pitch := 42.0
var _zoom := 1.0

const PROPS := ["rock_a", "rock_b", "rock_c", "scrub", "ore_pile", "rare_pile", "rubble", "crate_stack", "mining_rig"]


func _initialize() -> void:
	var set_name := "units"
	var army := 0
	var angle := 35.0
	var zoom := 1.0
	var pitch := 42.0
	var cols := 0
	var spacing := 0.0
	var detail := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--set="):
			set_name = a.substr(6)
		elif a.begins_with("--army="):
			army = int(a.substr(7))
		elif a.begins_with("--angle="):
			angle = float(a.substr(8))
		elif a.begins_with("--zoom="):
			zoom = maxf(0.05, float(a.substr(7)))
		elif a.begins_with("--pitch="):
			pitch = clampf(float(a.substr(8)), 5.0, 89.0)
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--detail="):
			detail = a.substr(9) == "1"
		elif a.begins_with("--spacing="):
			spacing = float(a.substr(10))
	var types: Array = []
	match set_name:
		"units": types = Defs.UNITS.keys()
		"buildings": types = Defs.BUILDINGS.keys()
		"props": types = PROPS
		_: types = set_name.split(",")
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = ViewStyle.make_environment()
	root.add_child(env)
	var sun := ViewStyle.make_sun()
	root.add_child(sun)
	var plate := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	plate.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.72, 0.6, 0.42)
	plate.material_override = sm
	root.add_child(plate)
	# Build the models first to size the grid cells.
	var nodes: Array = []
	var max_extent := 0.5
	for t in types:
		var node := EntityView.make_model(t, army)
		if detail:
			ModelCache.hi_parts_now(t)
			node.set_detail(true)
		nodes.append(node)
		var bb := _bounds(node, Transform3D.IDENTITY)
		max_extent = maxf(max_extent, maxf(bb.size.x, bb.size.z))
	if cols <= 0:
		cols = ceili(sqrt(types.size()))
	if spacing <= 0.0:
		spacing = max_extent * 1.1 + 0.25
	var rows := ceili(float(types.size()) / cols)
	var all := AABB()
	var first := true
	for i in nodes.size():
		var node: EntityView = nodes[i]
		var t: String = types[i]
		var gx := i % cols
		var gz := i / cols
		node.position = Vector3(gx * spacing, 0.6 if Defs.is_air_type(t) else 0.0, gz * spacing)
		node.rotation.y = deg_to_rad(angle)
		root.add_child(node)
		var lbl := Label3D.new()
		lbl.text = t
		lbl.font_size = 48
		lbl.pixel_size = 0.0022 * spacing
		lbl.position = Vector3(node.position.x, 0.02, node.position.z + spacing * 0.44)
		lbl.rotation.x = -PI / 2
		lbl.modulate = Color(0.1, 0.1, 0.1)
		root.add_child(lbl)
		var bb := _bounds(node, node.transform)
		all = bb if first else all.merge(bb)
		first = false
	all = all.merge(AABB(Vector3(-spacing * 0.5, 0, -spacing * 0.5), Vector3((cols - 1) * spacing + spacing, 0.01, (rows - 1) * spacing + spacing)))
	_cam = Camera3D.new()
	_cam.fov = 32
	root.add_child(_cam)
	_all = all
	_pitch = pitch
	_zoom = zoom


## Fit the projected bounds to the viewport (needs the camera in the tree).
func _frame() -> void:
	var cam := _cam
	var centre := _all.get_center()
	var p := deg_to_rad(_pitch)
	var dir := Vector3(0, sin(p), cos(p))
	var dist := _all.size.length()
	var vp := Vector2(get_root().get_visible_rect().size)
	for it in 8:
		cam.look_at_from_position(centre + dir * dist, centre)
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for k in 8:
			var sp := cam.unproject_position(_all.get_endpoint(k))
			lo = lo.min(sp)
			hi = hi.max(sp)
		var f := maxf((hi.x - lo.x) / (vp.x * 0.94), (hi.y - lo.y) / (vp.y * 0.94))
		# Shift the look-at point toward the projected box centre.
		var mid := (lo + hi) * 0.5
		var hit = Plane(Vector3.UP, centre.y).intersects_ray(cam.project_ray_origin(mid), cam.project_ray_normal(mid))
		if hit != null:
			var h: Vector3 = hit
			centre += Vector3(h.x - centre.x, 0, h.z - centre.z)
		dist *= f
	dist /= _zoom
	cam.look_at_from_position(centre + dir * dist, centre)
	cam.far = dist * 4.0 + 50.0
	cam.current = true


func _bounds(node: Node3D, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	for c in node.get_children():
		var n3: Node3D = c
		var cxf := xf * n3.transform
		if n3 is MeshInstance3D:
			var mi: MeshInstance3D = n3
			if mi.mesh == null:
				continue
			var bb := cxf * mi.mesh.get_aabb()
			out = bb if first else out.merge(bb)
			first = false
		else:
			var sub := _bounds(n3, cxf)
			if sub.size != Vector3.ZERO:
				out = sub if first else out.merge(sub)
				first = false
	return out


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 3:
		_frame()
	if _frames == 10:
		var img := get_root().get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out)
		return true
	return false
