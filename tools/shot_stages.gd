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
	return SimFixture.base(w, p)
