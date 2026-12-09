extends RefCounted
## Development tool: staged scenes for tools/game_shot.gd (--stage=name).
## Each stage sets up a situation with the Commands API on the player's army
## and returns the point the camera should look at (used when --cam x < 0).


static func run(m: Match, name: String) -> Vector2:
	var w := m.world
	var p := m.player
	w.armies[p].res.ore = 50000.0
	w.armies[p].res.rare = 2000.0
	SimFixture.give_all_techs(w, p)
	match name:
		"assist":
			SimFixture.build_near(w, p, "power_plant", SimFixture.toward_centre(w, p, -9))
			SimFixture.build_near(w, p, "power_plant", SimFixture.toward_centre(w, p, -14))
			var f := SimFixture.build_near(w, p, "factory", SimFixture.toward_centre(w, p, 13))
			var ids: Array = []
			for u in w.army_units(p, "constructor"):
				ids.append(u.id)
			for i in 2:
				ids.append(w.spawn_unit(p, "constructor", Production.exit_point(w, f, Defs.MOVE_WHEELED) + Vector2(i, 1)).id)
			Commands.issue(w, p, {"type": "assist", "units": ids, "target": f.id})
			Commands.issue(w, p, {"type": "produce", "building": f.id, "unit": "heavy_tank", "count": 5})
			m.controller.set_selection([f.id])
			return f.pos
		"formation":
			var c := SimFixture.toward_centre(w, p, 30)
			var t := w.nav.nearest_open(Defs.MOVE_TRACKED, Vector2i(int(c.x), int(c.y)), 20)
			c = Vector2(t.x + 0.5, t.y + 0.5)
			var a_ids: Array = []
			var types := ["heavy_tank", "heavy_tank", "mech", "light_tank", "light_tank", "light_tank", "light_tank", "aa_vehicle", "artillery", "artillery"]
			for i in types.size():
				a_ids.append(w.spawn_unit(p, types[i], SimFixture.toward_centre(w, p, 14) + Vector2((i % 5) * 1.8, (i / 5) * 1.8)).id)
			Commands.issue(w, p, {"type": "move", "units": a_ids, "pos": c + Vector2(-9, -4),
				"formation": {"shape": "wedge", "facing": (c - SimFixture.base(w, p)).normalized(), "width": 9.0}})
			var b_ids: Array = []
			for i in 12:
				b_ids.append(w.spawn_unit(p, "light_tank" if i < 8 else "heavy_tank", c + Vector2(6 + (i % 4) * 1.8, 6 + (i / 4) * 1.8)).id)
			m.controller.set_selection(b_ids)
			var units: Array = m.controller.selected_units()
			var fa := c + Vector2(-1, -10)
			var fb := c + Vector2(13, -14)
			m.controller.form_drag = true
			m.controller.form_a = fa
			m.controller.form_b = fb
			m.controller.formation_shape = "line"
			m.controller.form_preview = Formation.shaped_slots(w, units, (fa + fb) * 0.5, Formation.drag_facing(units, fa, fb), fa.distance_to(fb), "line")
			return c
		"rare_guide":
			w.armies[p].res.rare = 0.0
			w.armies[p].techs.clear()
			SimFixture.build_near(w, p, "power_plant", SimFixture.toward_centre(w, p, -9))
			SimFixture.build_near(w, p, "research", SimFixture.toward_centre(w, p, 10))
			Commands.issue(w, p, {"type": "research", "tech": "aviation"})
			m.hud.toggle_rare_guide()
			return SimFixture.base(w, p)
		"assembly":
			var pos := run(m, "construction")
			var f2: SimBuilding = w.army_buildings(p, "factory")[0]
			return Production.exit_point(w, f2, Defs.MOVE_TRACKED)
		"construction":
			SimFixture.build_near(w, p, "power_plant", SimFixture.toward_centre(w, p, -9))
			SimFixture.build_near(w, p, "power_plant", SimFixture.toward_centre(w, p, -14))
			var f := SimFixture.build_near(w, p, "factory", SimFixture.toward_centre(w, p, 12))
			var cs: Array = w.army_units(p, "constructor")
			for c in cs:
				c.auto_assist = false
			var site_t := SimFixture.spot(w, p, "research", f.pos + Vector2(-9, 1))
			Commands.issue(w, p, {"type": "build", "units": cs.map(func(u): return u.id), "building": "research", "tile": site_t})
			var helper := w.spawn_unit(p, "constructor", Production.exit_point(w, f, Defs.MOVE_WHEELED) + Vector2(1.5, 0.5))
			helper.auto_assist = false
			Commands.issue(w, p, {"type": "assist", "units": [helper.id], "target": f.id})
			Commands.issue(w, p, {"type": "produce", "building": f.id, "unit": "heavy_tank"})
			return f.pos + Vector2(-4, 1)
		"paving":
			SimFixture.run(w, 1.0)
			w.armies[p].fog.explored.fill(1)
			var c := SimFixture.toward_centre(w, p, 16)
			var ct := Vector2i(int(c.x), int(c.y))
			# A finished courtyard, a road leading out, and a blueprint in progress.
			for t in Paving.valid_tiles(w, p, Paving.rect_tiles(ct + Vector2i(-6, -5), ct + Vector2i(5, 4))):
				Paving.pave_tile(w, p, t)
			for t in Paving.valid_tiles(w, p, Paving.corridor_tiles([ct + Vector2i(-6, 3), ct + Vector2i(-12, 10), ct + Vector2i(-12, 22)], 3)):
				Paving.pave_tile(w, p, t)
			var ids: Array = w.army_units(p, "constructor").map(func(u): return u.id)
			for i in 2:
				ids.append(w.spawn_unit(p, "constructor", c + Vector2(-8, -8 + i)).id)
			Commands.issue(w, p, {"type": "pave", "units": ids, "tiles": Paving.rect_tiles(ct + Vector2i(-6, 5), ct + Vector2i(5, 11))})
			SimFixture.build_near(w, p, "power_plant", c + Vector2(-2, -1))
			SimFixture.build_near(w, p, "factory", c + Vector2(4, 1))
			m.controller.set_selection(ids)
			m.controller.begin_pave()
			m.controller.pave_tool = "area"
			# Preview: a drag in progress from here to the pointer (--mouse=).
			m.controller._pressing = true
			m.controller._pave_start = ct + Vector2i(-16, 4)
			return c + Vector2(2, -2)
		"detail":
			# Voxel detail showcase (Operation 002 #008): structures behind a row of units.
			SimFixture.run(w, 1.0)
			w.armies[p].fog.explored.fill(1)
			var c := SimFixture.toward_centre(w, p, 18)
			SimFixture.build_near(w, p, "power_plant", c + Vector2(-5, -6))
			SimFixture.build_near(w, p, "factory", c + Vector2(3, -6))
			SimFixture.build_near(w, p, "gun", c + Vector2(9, -1))
			var row := ["heavy_tank", "light_tank", "artillery", "mech", "aa_vehicle", "harvester", "constructor"]
			for i in row.size():
				var u := w.spawn_unit(p, row[i], c + Vector2(-6 + i * 2.0, 1.5))
				u.facing = PI * 0.5
				u.prev_facing = u.facing
			w.spawn_unit(p, "gunship", c + Vector2(4, 3))
			return c + Vector2(0, -1)
	return SimFixture.base(w, p)
