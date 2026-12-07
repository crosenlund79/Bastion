extends SceneTree
## Development tool: renders the generated map to a PNG (height shading,
## terrain kinds, deposits, impassable tiles for tracked vehicles).
##   godot --headless --path . -s tools/map_preview.gd -- --out=/tmp/map.png

func _initialize() -> void:
	var out := "user://map_preview.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var t0 := Time.get_ticks_msec()
	var m := MapGenerator.generate(1)
	print("generated in %d ms" % (Time.get_ticks_msec() - t0))
	var img := Image.create(m.w, m.h, false, Image.FORMAT_RGB8)
	for y in m.h:
		for x in m.w:
			var i := m.idx(x, y)
			var l := m.height[i]
			var c := Color(0.85, 0.72, 0.5).darkened(0.0).lerp(Color(0.3, 0.2, 0.12), clampf((2.5 - l) / 4.0, 0, 1) * 0.6)
			match m.kind[i]:
				Defs.T_DUNE: c = c.lerp(Color(0.95, 0.85, 0.55), 0.4)
				Defs.T_HARDPAN: c = c.lerp(Color(0.9, 0.88, 0.82), 0.4)
				Defs.T_ROCK: c = c.lerp(Color(0.45, 0.3, 0.22), 0.6)
			if m.passable[1][i] == 0:
				c = c.darkened(0.45)
			if m.deposit_at[i] >= 0:
				c = Color(0.2, 0.5, 1.0) if m.deposits[m.deposit_at[i]].type == "ore" else Color(1.0, 0.2, 0.8)
			img.set_pixel(x, y, c)
	for s in m.starts:
		for dy in 6:
			for dx in 6:
				img.set_pixel(s.x + dx, s.y + dy, Color.WHITE)
	img.resize(768, 768, Image.INTERPOLATE_NEAREST)
	img.save_png(out)
	print("saved ", out)
	quit()
