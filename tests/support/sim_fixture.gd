class_name SimFixture
extends RefCounted
## Shared helpers for simulation tests: worlds, instant structures, running
## time forward and finding legal building spots.


## A skirmish world with both standard starts (Industrial Command + 2 constructors).
static func world(seed: int = 1, start: bool = true) -> SimWorld:
	var w := SimWorld.create(seed)
	if start:
		w.setup_start(0)
		w.setup_start(1)
	return w


static func run(w: SimWorld, seconds: float, ais: Array = []) -> void:
	for i in int(round(seconds / Defs.TICK)):
		for ai in ais:
			ai.update(Defs.TICK)
		w.tick()


## Instantly complete a structure (staffed, powered) at a tile.
static func build(w: SimWorld, army: int, type: String, tile: Vector2i) -> SimBuilding:
	var b := w.place_building(army, type, tile, false)
	w.complete_building(b)
	return b


## First tile near `near` where `type` may legally be placed.
static func spot(w: SimWorld, army: int, type: String, near: Vector2, max_r: int = 30) -> Vector2i:
	var c := Vector2i(int(near.x), int(near.y))
	for r in max_r:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var t := c + Vector2i(dx, dy)
				if Commands.can_place(w, army, type, t) == "":
					return t
	return Vector2i(-1, -1)


## Build a structure at the first legal spot near a point.
static func build_near(w: SimWorld, army: int, type: String, near: Vector2) -> SimBuilding:
	var t := spot(w, army, type, near)
	if t.x < 0:
		return null
	return build(w, army, type, t)


static func base(w: SimWorld, army: int) -> Vector2:
	return w.hq(army).pos


## Point from the army's HQ towards the map centre, `d` tiles away.
static func toward_centre(w: SimWorld, army: int, d: float) -> Vector2:
	var c := base(w, army)
	return c + (Vector2(128, 128) - c).normalized() * d


static func give_all_techs(w: SimWorld, army: int) -> void:
	for t in Defs.TECHS:
		w.armies[army].techs[t] = true


static func count_events(w: SimWorld, type: String) -> int:
	var n := 0
	for e in w.events:
		if e.type == type:
			n += 1
	return n
