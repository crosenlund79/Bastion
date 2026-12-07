extends SceneTree
## Development tool: renders the terrain alone from a few camera positions.
##   (xvfb) godot --path . -s tools/terrain_shot.gd -- --out=/tmp/t.png --cam=x,z,height,lookx,lookz

var _out := "user://terrain.png"
var _frames := 0


func _initialize() -> void:
	var cam_s := "46,250,60,46,205"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--cam="):
			cam_s = a.substr(6)
	var t0 := Time.get_ticks_msec()
	var map := MapGenerator.generate(1)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = ViewStyle.make_environment()
	root.add_child(env)
	root.add_child(ViewStyle.make_sun())
	var tv := TerrainView.new()
	root.add_child(tv)
	tv.build(map)
	print("terrain built in %d ms" % (Time.get_ticks_msec() - t0))
	var c := cam_s.split(",")
	var cam := Camera3D.new()
	cam.fov = 45
	cam.far = 1500
	root.add_child(cam)
	cam.look_at_from_position(Vector3(float(c[0]), float(c[2]), float(c[1])), Vector3(float(c[3]), 3, float(c[4])))
	cam.current = true


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 6:
		get_root().get_viewport().get_texture().get_image().save_png(_out)
		print("saved ", _out)
		return true
	return false
