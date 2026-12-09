extends SceneTree
## Development tool: screenshots of the real game scene. Fast-forwards a
## match (both sides AI-controlled with --ai-vs-ai) then renders.
##   godot --path . -s tools/game_shot.gd -- --sim=600 --cam=60,200,40,-35 --out=shot.png
## --cam=x,z,dist,yaw_deg   --reveal   --select=type (select player units of a type)
## --overlay=geology|power|personnel   --frames=N (frames to render before capture)
## --help-panel (open the in-game help)
## --keyboard (keyboard-only test mode, not saved)   --focus=N (focus command card button N)
## --detail=0 (far-LOD models only, as before Operation 002 #008)   --stats (print
## primitives / draw calls / mean frame time over the captured frames)
## --stage=name (tools/shot_stages.gd; implies --human; --cam=-1,-1,dist,yaw looks at the stage)

var _m: Match
var _out := "user://shot.png"
var _frames := 40
var _n := 0
var _cam := []
var _select := ""
var _help := false
var _focus := -1
var _stage := ""
var _mouse := Vector2(-1, -1)
var _detail := true
var _stats := false
var _ft: Array = []


func _initialize() -> void:
	var sim := 0.0
	var seed := 1
	var opts := {"ai_vs_ai": true}
	var overlay := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sim="):
			sim = float(a.substr(6))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--cam="):
			_cam = Array(a.substr(6).split(",")).map(func(x): return float(x))
		elif a == "--reveal":
			opts["reveal"] = true
		elif a == "--human":
			opts.erase("ai_vs_ai")
		elif a.begins_with("--select="):
			_select = a.substr(9)
		elif a.begins_with("--overlay="):
			overlay = a.substr(10)
		elif a.begins_with("--frames="):
			_frames = int(a.substr(9))
		elif a == "--help-panel":
			_help = true
		elif a == "--keyboard":
			KeyboardMode.enabled = true
		elif a.begins_with("--focus="):
			_focus = int(a.substr(8))
		elif a.begins_with("--mouse="):
			var mp: Array = Array(a.substr(8).split(",")).map(func(x): return float(x))
			_mouse = Vector2(mp[0], mp[1])
		elif a == "--detail=0":
			_detail = false
		elif a == "--stats":
			_stats = true
		elif a.begins_with("--stage="):
			_stage = a.substr(8)
			opts.erase("ai_vs_ai")
	_m = Match.new()
	root.add_child(_m)
	_m.start(seed, opts)
	_m.view.model_detail = _detail
	var focus := Vector2(-1, -1)
	if _stage != "":
		focus = load("res://tools/shot_stages.gd").run(_m, _stage)
	var t0 := Time.get_ticks_msec()
	var ticks := int(sim / Defs.TICK)
	for i in ticks:
		_m._tick()
		# Keep the effect queues from growing while fast-forwarding.
		if i % 50 == 0:
			_m.view.effects._streaks.clear()
	print("fast-forward %.0fs in %d ms (units %d, buildings %d)" % [sim, Time.get_ticks_msec() - t0, _m.world.units.size(), _m.world.buildings.size()])
	if _cam.size() >= 3:
		_m.cam.snap(focus if _cam[0] < 0 else Vector2(_cam[0], _cam[1]), _cam[2])
		if _cam.size() >= 4:
			_m.cam.yaw = deg_to_rad(_cam[3])
	if overlay != "":
		_m.hud.set_overlay(overlay)
	if _help:
		_m.hud.toggle_help()
	if _select != "":
		var ids: Array = []
		for u in _m.world.army_units(0):
			if u.type == _select or _select == "all":
				ids.append(u.id)
		for b in _m.world.army_buildings(0):
			if b.type == _select:
				ids.append(b.id)
		_m.controller.set_selection(ids)


func _process(dt: float) -> bool:
	# Let the background near-LOD builds finish so captures are comparable.
	if _detail and not ModelCache._hi_jobs.is_empty():
		ModelCache.poll()
		return false
	_n += 1
	if _n > _frames - 20:
		_ft.append(dt)
	if _mouse.x >= 0:
		root.warp_mouse(_mouse)
	if _n == 3 and _focus >= 0:
		_m.hud._refresh_commands()
		var b: Control = _m.hud._cmd_grid.get_child(mini(_focus, _m.hud._cmd_grid.get_child_count() - 1))
		b.grab_focus()
	if _n == _frames:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out)
		if _stats:
			var mean := 0.0
			for f in _ft:
				mean += f
			mean /= maxf(1, _ft.size())
			print("STATS detail=%s primitives=%d draw_calls=%d objects=%d frame_ms=%.1f" % [_detail,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), mean * 1000.0])
		return true
	return false
