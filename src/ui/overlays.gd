class_name Overlays
extends RefCounted
## Map-wide intelligence overlays drawn onto the terrain (one pixel per tile).
##   geology: survey coverage and mineral signal strength (blue = surveyed and
##            barren, amber -> cyan = rising signal), known deposits outlined.
##   power:   heartland, Defence Node zones, pylon reach; grid links.


static func geology(world: SimWorld, army_i: int) -> Image:
	var map := world.map
	var a: Army = world.armies[army_i]
	var img := Image.create(map.w, map.h, false, Image.FORMAT_RGBA8)
	var cs := Army.SURVEY_CELL
	var rows := a.surveyed.size() / a.survey_w
	for cy in rows:
		for cx in a.survey_w:
			var i := cy * a.survey_w + cx
			var c: Color
			if a.surveyed[i] == 0:
				c = Color(0.05, 0.05, 0.08, 0.55)
			else:
				var s := a.survey_signal[i]
				if s < 0.08:
					c = Color(0.15, 0.3, 0.55, 0.35)
				else:
					c = Color(1.0, 0.65, 0.2).lerp(Color(0.3, 0.95, 1.0), clampf((s - 0.3) / 0.6, 0.0, 1.0))
					c.a = 0.35 + s * 0.5
			img.fill_rect(Rect2i(cx * cs, cy * cs, cs, cs), c)
	for d in map.deposits:
		if not d.is_known(army_i):
			continue
		var col := Color(0.35, 0.95, 1.0, 0.95) if d.type == "rare" else Color(1.0, 0.6, 0.25, 0.9)
		var r: float = d.radius + 1.0
		for k in 48:
			var ang := TAU * k / 48.0
			var p: Vector2 = d.center + Vector2(cos(ang), sin(ang)) * r
			if map.in_bounds(int(p.x), int(p.y)):
				img.set_pixel(int(p.x), int(p.y), col)
	return img


static func power(world: SimWorld, army_i: int) -> Image:
	var map := world.map
	var img := Image.create(map.w, map.h, false, Image.FORMAT_RGBA8)
	var hc := world.heartland_center(army_i)
	var nodes: Array = []
	var grid: Array = []
	for b in world.buildings:
		if b.alive and b.army == army_i and b.built:
			if b.type == "node":
				nodes.append(b)
			if b.type == "pylon" or b.type == "node":
				grid.append(b)
	for y in map.h:
		for x in map.w:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var dh := p.distance_to(hc)
			if dh <= Defs.HEARTLAND_RADIUS:
				c = Color(0.25, 0.55, 1.0, 0.28)
				if dh > Defs.HEARTLAND_RADIUS - 0.8:
					c = Color(0.4, 0.75, 1.0, 0.9)
			else:
				for n in nodes:
					var dn: float = p.distance_to(n.pos)
					if dn <= Defs.NODE_ZONE_RADIUS:
						var on: bool = n.connected
						c = Color(0.3, 0.9, 0.4, 0.25) if on else Color(1.0, 0.3, 0.2, 0.25)
						if dn > Defs.NODE_ZONE_RADIUS - 0.8:
							c.a = 0.9
						break
				if c.a == 0.0:
					for g in grid:
						var dg: float = p.distance_to(g.pos)
						if absf(dg - Defs.PYLON_LINK) < 0.5:
							c = Color(1.0, 0.85, 0.3, 0.35)
							break
					if c.a == 0.0 and absf(dh - Defs.HEARTLAND_RADIUS - Defs.PYLON_LINK) < 0.5:
						c = Color(1.0, 0.85, 0.3, 0.25)
			img.set_pixel(x, y, c)
	for b in world.buildings:
		if b.alive and b.army == army_i and b.built and b.consumes_power() and b.power_eff < 0.95:
			img.fill_rect(Rect2i(b.tile, b.size), Color(1.0, 0.2, 0.15, 0.85))
	return img
