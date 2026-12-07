class_name Combat
extends RefCounted
## Weapons, targeting and projectiles. Weapons have ranges, rates, target
## types (ground / air / structures) and damage kinds weighed against armour
## (Defs.ARMOUR). High ground extends range. Structures fire only when powered
## and crewed; crew experience improves their rate and accuracy modestly.
## Targets must be visible to the firing army.

const HIGH_GROUND_RANGE := 1.5


static func can_attack(e: SimEntity, t: SimEntity) -> bool:
	return (e.target_flags() & target_class(t)) != 0


static func target_class(t: SimEntity) -> int:
	if t.is_air():
		return Defs.TG_AIR
	if t is SimBuilding:
		return Defs.TG_STRUCT
	return Defs.TG_GROUND


static func weapon_can_hit(w: Dictionary, t: SimEntity) -> bool:
	return (int(w.def.targets) & target_class(t)) != 0


static func weapon_range(world: SimWorld, e: SimEntity, w: Dictionary, t: SimEntity = null) -> float:
	var r: float = w.def.range
	var army: Army = world.armies[e.army]
	if e is SimBuilding and w.id == "turret_gun" and army.has_tech("stabilised_mounts"):
		r *= 1.15
	if (w.def.kind == "flak" or w.def.kind == "aa_missile") and army.has_tech("radar_fire_control"):
		r *= 1.2
	if t != null and not t.is_air() and not e.is_air():
		var le := world.map.level(int(e.pos.x), int(e.pos.y))
		var lt := world.map.level(int(t.pos.x), int(t.pos.y))
		if le - lt >= 0.9:
			r += HIGH_GROUND_RANGE
	return r


## Range at which a unit should stop to fight `t` (its best weapon for it).
static func engage_range(world: SimWorld, e: SimEntity, t: SimEntity) -> float:
	var r := 0.0
	for w in e.weapons:
		if weapon_can_hit(w, t):
			r = maxf(r, weapon_range(world, e, w, t))
	if t is SimBuilding:
		r += 0.0
	elif not t.is_air():
		r += t.radius * 0.5
	return maxf(r, 1.0)


static func dist(e: SimEntity, t: SimEntity) -> float:
	if t is SimBuilding:
		return t.dist_to(e.pos)
	return e.pos.distance_to(t.pos)


## Best visible enemy within r of `around` that e can attack.
static func acquire(world: SimWorld, e: SimEntity, around: Vector2, r: float) -> SimEntity:
	var best: SimEntity = null
	var bs := 1e9
	var flags := e.target_flags()
	for o in world.units_near(around, r):
		if o.army == e.army or (flags & target_class(o)) == 0:
			continue
		if not world.visible_to(e.army, o):
			continue
		var s: float = o.pos.distance_to(e.pos)
		if o.has_weapons():
			s -= 4.0
		if s < bs:
			bs = s
			best = o
	if flags & Defs.TG_STRUCT:
		for b in world.buildings_near(around, r):
			if b.army == e.army or not world.visible_to(e.army, b):
				continue
			var s: float = b.dist_to(e.pos) + 3.0
			if b.has_weapons():
				s -= 2.0
			if b.type == "wall":
				s += 14.0
			elif b.type == "pylon":
				s += 2.0
			if s < bs:
				bs = s
				best = b
	return best


static func _acquire_for_weapon(world: SimWorld, e: SimEntity, w: Dictionary) -> SimEntity:
	var best: SimEntity = null
	var bs := 1e9
	var base_r: float = weapon_range(world, e, w)
	var r: float = base_r + HIGH_GROUND_RANGE
	var min_r: float = w.def.get("min_range", 0.0)
	var flags := int(w.def.targets)
	if flags & (Defs.TG_GROUND | Defs.TG_AIR):
		for o in world.units_near(e.pos, r + 1.0):
			if o.army == e.army or (flags & target_class(o)) == 0:
				continue
			var d: float = o.pos.distance_to(e.pos)
			if d < min_r:
				continue
			# The full range check (high-ground bonus) only matters beyond base range.
			if d > base_r + o.radius * 0.5 and d > weapon_range(world, e, w, o) + o.radius * 0.5:
				continue
			if not world.visible_to(e.army, o):
				continue
			var s := d
			if o.has_weapons():
				s -= 3.0
			if s < bs:
				bs = s
				best = o
	if best == null and (flags & Defs.TG_STRUCT):
		for b in world.buildings_near(e.pos, r):
			if b.army == e.army:
				continue
			var d: float = b.dist_to(e.pos)
			if d > weapon_range(world, e, w, b) or d < min_r:
				continue
			if not world.visible_to(e.army, b):
				continue
			var s := d
			if b.type == "wall":
				s += 12.0
			if b.has_weapons():
				s -= 3.0
			if s < bs:
				bs = s
				best = b
	return best


static func update(world: SimWorld, dt: float) -> void:
	for u in world.units:
		if u.alive and not u.weapons.is_empty():
			_fire_weapons(world, u, dt)
	for b in world.buildings:
		if b.alive and not b.weapons.is_empty() and b.built:
			_fire_weapons(world, b, dt)
	_projectiles(world, dt)


static func _fire_weapons(world: SimWorld, e: SimEntity, dt: float) -> void:
	var rate := 1.0
	var acc_bonus := 0.0
	var dmg_bonus := 1.0
	var hold_fire := false
	var army: Army = world.armies[e.army]
	if e is SimBuilding:
		var b := e as SimBuilding
		var eff := b.power_eff * b.staff_eff()
		if eff <= 0.05:
			return # offline: no power or no crew
		rate = clampf(eff, 0.25, 1.0) * (1.0 + b.xp_bonus())
		acc_bonus = b.xp_bonus() * 0.6
		if b.type == "gun" and army.has_tech("stabilised_mounts"):
			dmg_bonus = 1.15
	else:
		hold_fire = e.stance == SimUnit.STANCE_HOLD_FIRE
	for w in e.weapons:
		w.cd = maxf(-1.0, w.cd - dt * rate)
		var t: SimEntity = null
		var min_r: float = w.def.get("min_range", 0.0)
		var pt := world.get_entity(e.target_id) if e.target_id >= 0 else null
		if pt != null and pt.army != e.army and weapon_can_hit(w, pt) and _in_range(world, e, w, pt, min_r) and world.visible_to(e.army, pt):
			t = pt
		else:
			var wt := world.get_entity(w.tgt) if w.tgt >= 0 else null
			if wt != null and weapon_can_hit(w, wt) and _in_range(world, e, w, wt, min_r) and world.visible_to(e.army, wt):
				t = wt
			elif not hold_fire:
				w.scan -= dt
				if w.scan <= 0.0:
					w.scan = 0.4 + world.rng.randf() * 0.3
					wt = _acquire_for_weapon(world, e, w)
					w.tgt = wt.id if wt != null else -1
					t = wt
		if t == null:
			continue
		e.set_meta("aim", t.pos)
		if w.cd > 0.0:
			continue
		if w.def.get("ballistic", false) and e is SimUnit and e.moving:
			continue
		_fire(world, e, w, t, acc_bonus, dmg_bonus)
		w.cd = float(w.def.cooldown) * (0.9 + world.rng.randf() * 0.2)


static func _in_range(world: SimWorld, e: SimEntity, w: Dictionary, t: SimEntity, min_r: float) -> bool:
	var d := dist(e, t)
	if d < min_r:
		return false
	var extra: float = 0.0 if t is SimBuilding or t.is_air() else t.radius * 0.5
	return d <= weapon_range(world, e, w, t) + extra


static func _fire(world: SimWorld, e: SimEntity, w: Dictionary, t: SimEntity, acc_bonus: float, dmg_bonus: float) -> void:
	var d: Dictionary = w.def
	var army: Army = world.armies[e.army]
	var dmg: float = d.damage * Defs.armour_mult(d.kind, t.armour) * dmg_bonus
	if t.is_air() and d.has("vs_air"):
		dmg *= d.vs_air
	if (d.kind == "flak" or d.kind == "aa_missile") and army.has_tech("radar_fire_control"):
		dmg *= 1.2
	var acc: float = d.accuracy + acc_bonus
	if d.get("ballistic", false) and t is SimUnit and t.moving:
		acc -= 0.25
	var hit := world.rng.randf() < acc
	e.last_fire_time = world.time
	if e is SimBuilding:
		e.fire_active_t = world.time
		e.operating = true
	var aim := t.pos
	if not hit:
		var spread := 1.2 + dist(e, t) * 0.08
		aim += Vector2(world.rng.randf_range(-spread, spread), world.rng.randf_range(-spread, spread))
	world.emit("fire", {"id": e.id, "weapon": w.id, "kind": d.kind, "target": t.id, "to": aim, "air": t.is_air()})
	if float(d.speed) <= 0.0:
		if hit:
			world.damage(t, dmg, e)
		return
	var src := e.pos
	var travel := src.distance_to(aim) / float(d.speed)
	if d.get("ballistic", false):
		travel = maxf(travel, 1.2)
	world.projectiles.append({
		"from": src, "to": aim, "t": 0.0, "dur": maxf(travel, 0.05), "target": t.id if hit else -1,
		"dmg": dmg, "splash": float(d.splash), "kind": d.kind, "army": e.army, "src": e.id,
		"air": t.is_air(), "ballistic": d.get("ballistic", false), "weapon": w.id,
		"src_air": e.is_air(),
	})


static func _projectiles(world: SimWorld, dt: float) -> void:
	var keep: Array = []
	for p in world.projectiles:
		p.t += dt
		if p.t < p.dur:
			keep.append(p)
			continue
		var target := world.get_entity(p.target)
		var src := world.get_entity(p.src)
		var at: Vector2 = p.to
		if target != null:
			at = target.pos
			world.damage(target, p.dmg, src)
		if p.splash > 0.0:
			_splash(world, p, at, target)
		world.emit("impact", {"pos": at, "kind": p.kind, "splash": p.splash, "air": p.air, "hit": target != null, "weapon": p.weapon})
	world.projectiles = keep


static func _splash(world: SimWorld, p: Dictionary, at: Vector2, primary: SimEntity) -> void:
	var r: float = p.splash
	var src := world.get_entity(p.src)
	for o in world.units_near(at, r + 0.5):
		if o == primary or o.army == p.army or o.is_air() != p.air:
			continue
		var f := 1.0 - clampf(o.pos.distance_to(at) / (r + 0.5), 0.0, 1.0)
		world.damage(o, p.dmg * 0.5 * f, src)
	if not p.air:
		for b in world.buildings_near(at, r):
			if b == primary or b.army == p.army:
				continue
			var f := 1.0 - clampf(b.dist_to(at) / (r + 0.5), 0.0, 1.0)
			world.damage(b, p.dmg * 0.5 * f, src)
