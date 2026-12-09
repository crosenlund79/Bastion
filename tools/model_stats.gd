extends SceneTree
## Development tool (Operation 002 #008): triangle counts and build times of the
## far (original) and near (refined) LOD meshes of every unit and structure.
##   godot --headless --path . -s tools/model_stats.gd


func _initialize() -> void:
	var types: Array = Defs.UNITS.keys() + Defs.BUILDINGS.keys()
	print("type                 far tris   near tris   ratio   far ms   near ms")
	var tot_lo := 0
	var tot_hi := 0
	var ms_lo := 0.0
	var ms_hi := 0.0
	for t in types:
		var t0 := Time.get_ticks_usec()
		var lo := ModelCache.parts(t)
		var t1 := Time.get_ticks_usec()
		var hi := ModelCache.hi_parts_now(t)
		var t2 := Time.get_ticks_usec()
		var a := _tris(lo)
		var b := _tris(hi)
		tot_lo += a
		tot_hi += b
		ms_lo += (t1 - t0) / 1000.0
		ms_hi += (t2 - t1) / 1000.0
		print("%-20s %9d %11d %7.2f %8.1f %9.1f" % [t, a, b, float(b) / maxf(a, 1), (t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
	print("%-20s %9d %11d %7.2f %8.1f %9.1f" % ["TOTAL", tot_lo, tot_hi, float(tot_hi) / tot_lo, ms_lo, ms_hi])
	quit()


func _tris(p: Dictionary) -> int:
	var n := 0
	for k in p:
		var m = p[k]
		if m is ArrayMesh and m.get_surface_count() > 0:
			n += (m as ArrayMesh).surface_get_array_index_len(0) / 3
	return n
