extends GutTest
## Defensive engagements, power interruptions and personnel losses.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world(1)
	for a in w.armies:
		a.fog.reveal_all()
		a.res.ore = 50000.0


func _attackers(n: int, type: String, at: Vector2) -> Array:
	var out: Array = []
	for i in n:
		out.append(w.spawn_unit(1, type, at + Vector2((i % 4) * 1.6, (i / 4) * 1.6)))
	return out


## A small walled gun line beats a numerically superior tank column
## that costs more than the defences.
func test_fortified_perimeter_beats_superior_attack() -> void:
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -10))
	var hc := w.hq(0).pos
	var dir := (Vector2(128, 128) - hc).normalized()
	var side := dir.orthogonal()
	var guns: Array = []
	for k in [-1, 0, 1]:
		var g := SimFixture.build_near(w, 0, "gun", hc + dir * 20.0 + side * k * 4.0)
		guns.append(g)
	for k in range(-7, 8):
		var p := hc + dir * 24.0 + side * k
		var t := Vector2i(p)
		if Commands.can_place(w, 0, "wall", t) == "":
			SimFixture.build(w, 0, "wall", t)
	PowerGrid.update(w, w.armies[0])
	var defence_cost := 3 * 450 + 15 * 25
	var tanks := _attackers(10, "light_tank", hc + dir * 46.0)
	var attack_cost := 10 * 320
	assert_gt(attack_cost, defence_cost)
	Commands.issue(w, 1, {"type": "amove", "units": tanks.map(func(u): return u.id), "pos": hc})
	SimFixture.run(w, 120.0)
	var alive := tanks.filter(func(u): return u.alive).size()
	var guns_alive := guns.filter(func(g): return g.alive).size()
	gut.p("attackers left %d/10, guns left %d/3, HQ %d%%" % [alive, guns_alive, int(w.hq(0).hp_frac() * 100)])
	assert_lte(alive, 2, "attack broken")
	assert_gte(guns_alive, 2)
	assert_gt(w.hq(0).hp_frac(), 0.95)


func test_undefended_base_suffers_same_attack() -> void:
	var hc := w.hq(0).pos
	var dir := (Vector2(128, 128) - hc).normalized()
	var tanks := _attackers(10, "light_tank", hc + dir * 46.0)
	Commands.issue(w, 1, {"type": "attack", "units": tanks.map(func(u): return u.id), "target": w.hq(0).id})
	SimFixture.run(w, 120.0)
	var hq := w.hq(0)
	assert_true(hq == null or hq.hp_frac() < 0.9, "control: without defences the HQ is hurt or lost")


## Cutting the pylon line silences the outpost's guns; rebuilding restores it.
func test_power_interruption_and_restoration() -> void:
	var a: Army = w.armies[0]
	var hc := w.hq(0).pos
	var dir := (Vector2(128, 128) - hc).normalized()
	var node := SimFixture.build_near(w, 0, "node", hc + dir * (Defs.HEARTLAND_RADIUS + 22.0))
	var gun := SimFixture.build_near(w, 0, "gun", node.pos + dir * 4.0)
	var pylons: Array = []
	var d0 := Defs.HEARTLAND_RADIUS + 6.0
	while d0 < hc.distance_to(node.pos) - 4.0:
		pylons.append(SimFixture.build_near(w, 0, "pylon", hc + dir * d0))
		d0 += 9.0
	PowerGrid.update(w, a)
	assert_gt(gun.power_eff, 0.0)
	var cut_tile: Vector2i = pylons[0].tile
	w.drain_events()
	w.kill(pylons[0], null)
	SimFixture.run(w, 1.0)
	assert_eq(gun.power_eff, 0.0, "line cut")
	var notes := w.drain_events().filter(func(e): return e.type == "notify" and e.text.contains("lost its power"))
	assert_eq(notes.size(), 1, "player is told")
	var t := w.spawn_unit(1, "light_tank", gun.pos + dir * 6.0)
	t.stance = SimUnit.STANCE_HOLD_FIRE
	SimFixture.run(w, 6.0)
	assert_almost_eq(t.hp, t.max_hp, 0.01, "silent while unpowered")
	SimFixture.build(w, 0, "pylon", cut_tile)
	SimFixture.run(w, 6.0)
	assert_gt(gun.power_eff, 0.0, "restored")
	assert_lt(t.hp, t.max_hp, "firing again")


## Artillery shelling kills crew; the reserve refills posts but veterans'
## experience is gone; recruitment slowly rebuilds numbers.
func test_personnel_losses_and_recovery() -> void:
	var a: Army = w.armies[0]
	var r := SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	for i in r.crew.size():
		r.crew[i] = 500.0
	var xp_before := r.avg_xp()
	var dir := (Vector2(128, 128) - r.pos).normalized()
	var guns := _attackers(3, "artillery", r.pos + dir * 16.0)
	for g in guns:
		Commands.issue(w, 1, {"type": "attack", "units": [g.id], "target": r.id})
	SimFixture.run(w, 40.0)
	assert_gt(a.stats.personnel_lost, 0, "casualties")
	assert_gt(a.stats.xp_lost, 0.0)
	for g in guns:
		if g.alive:
			w.kill(g, null)
	SimFixture.run(w, 3.0)
	if r.alive:
		assert_eq(r.crew.size(), r.staff_required(), "posts refilled from reserves")
		assert_lt(r.avg_xp(), xp_before, "expertise lost")
	var total := a.reserves.size() + w.crew_count(0)
	SimFixture.run(w, Defs.RECRUIT_INTERVAL * 6)
	assert_gt(a.reserves.size() + w.crew_count(0), total, "recruitment replenishes")
