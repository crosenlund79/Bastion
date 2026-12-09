class_name WorldView
extends Node3D
## Presents the simulation from one army's point of view: terrain with fog of
## war, a voxel model per known entity (interpolated between ticks, riding
## the terrain, turrets tracking targets), deposits, power lines, wrecks,
## selection markers and battle effects. Reads the simulation; never changes it.

const AIR_ALT := {"survey": 11.0, "fighter": 12.5, "gunship": 6.5}
const WRECK_TIME := 40.0
const RUBBLE_TIME := 90.0

var world: SimWorld
var player := 0
var reveal_all := false
var terrain: TerrainView
var effects: Effects
var views := {}               ## entity id -> EntityView
var ghosts := {}              ## enemy building id -> EntityView (remembered, destroyed unseen)
var selected := {}            ## id -> true (set by the player controller)
var hovered := -1
var zoom_t := 0.0
var _model_h := {}
var _wrecks: Array = []
var _deposit_nodes := {}
var _power_mm: MultiMesh
var _power_sig := 0
var _power_t := 0.0
var _ring_mm: MultiMesh
var _rally_mm: MultiMesh
var _beam_mm: MultiMesh
var paving: PavingView
var _wip := {}                ## factory id -> EntityView of the vehicle being assembled
var _heat := {}               ## entity id -> smoothed construction work heat (0..1)
var _workers := {}            ## building id -> constructors working it this tick
var pave_preview := {}        ## set by the player controller (placement preview)
var _env: WorldEnvironment
var sun: DirectionalLight3D


func setup(p_world: SimWorld, p_player: int) -> void:
	world = p_world
	player = p_player
	if DisplayServer.get_name() != "headless":
		ModelCache.prewarm_hi()   # near-LOD models, built in the background
	_env = WorldEnvironment.new()
	_env.environment = ViewStyle.make_environment()
	add_child(_env)
	sun = ViewStyle.make_sun()
	add_child(sun)
	terrain = TerrainView.new()
	add_child(terrain)
	terrain.build(world.map)
	effects = Effects.new()
	effects.ground = terrain.smooth_at
	add_child(effects)
	_power_mm = _make_mm(_cable_mesh(), 1200)
	_ring_mm = _make_mm(_ring_mesh(), 400, true)
	_rally_mm = _make_mm(_ring_mesh(), 40, true)
	_beam_mm = _make_mm(_beam_mesh(), 256, true)
	paving = PavingView.new()
	add_child(paving)
	paving.setup(world, terrain, player)
	for d in world.map.deposits:
		_update_deposit(d)


func _make_mm(mesh: Mesh, n: int, colors: bool = false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(300, 100, 300))
	add_child(mi)
	return mm


func _cable_mesh() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(1, 1, 1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.11, 0.1)
	mat.roughness = 0.6
	m.material = mat
	return m


func _beam_mesh() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(1, 1, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	return m


func _ring_mesh() -> Mesh:
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	t.rings = 32
	t.ring_segments = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	t.material = mat
	return t


# --- heights -------------------------------------------------------------------

func ground_h(p: Vector2) -> float:
	return terrain.smooth_at(p)


func entity_h(p: Vector2, air: bool, type: String = "") -> float:
	var g := terrain.smooth_at(p)
	if air:
		return maxf(g, Defs.LEVEL_H * 2.0) + float(AIR_ALT.get(type, 10.0))
	return g


func _proj_h(p: Vector2, air: bool) -> float:
	return entity_h(p, air, "fighter" if air else "")


func model_height(type: String) -> float:
	if not _model_h.has(type):
		var parts := ModelCache.parts(type)
		var h := 1.0
		if parts.body is Mesh:
			var aabb: AABB = parts.body.get_aabb()
			h = aabb.end.y
		_model_h[type] = h
	return _model_h[type]


## World position of an entity's visual (interpolated).
func visual_pos(e: SimEntity, alpha: float) -> Vector3:
	if e is SimUnit:
		var u := e as SimUnit
		var p := u.prev_pos.lerp(u.pos, alpha)
		return Vector3(p.x, entity_h(p, u.is_air(), u.type), p.y)
	return Vector3(e.pos.x, terrain.height_at(e.pos), e.pos.y)


func player_sees(e: SimEntity) -> bool:
	return reveal_all or e.army == player or world.visible_to(player, e)


# --- events ----------------------------------------------------------------------

func handle_event(ev: Dictionary, alpha: float) -> void:
	match ev.type:
		"fire":
			_on_fire(ev, alpha)
		"impact":
			var at: Vector2 = ev.pos
			if reveal_all or world.armies[player].fog.is_visible(at):
				var h := entity_h(at, ev.air, "fighter") if ev.air else ground_h(at) + 0.3
				effects.impact(Vector3(at.x, h, at.y), ev.kind, ev.splash, ev.air, ev.hit)
		"destroyed":
			_on_destroyed(ev)
		"discovered":
			if ev.army == player:
				_update_deposit(world.map.deposits[ev.deposit])
		"built":
			var e := world.get_entity(ev.id)
			if e != null and views.has(e.id):
				var v: EntityView = views[e.id]
				v.set_param("build_h", 1000.0)


func _on_fire(ev: Dictionary, alpha: float) -> void:
	var e := world.get_entity(ev.id)
	if e == null:
		return
	var to: Vector2 = ev.to
	var fog: FogOfWar = world.armies[player].fog
	if not (reveal_all or player_sees(e) or fog.is_visible(to)):
		return
	var v: EntityView = views.get(e.id)
	var from := visual_pos(e, alpha) + Vector3(0, 0.8, 0)
	if v != null:
		from = v.muzzle_world()
	var th := entity_h(to, ev.air, "fighter") if ev.air else ground_h(to) + 0.5
	var target := Vector3(to.x, th, to.y)
	var dir := (target - from).normalized()
	effects.muzzle_flash(from, dir, ev.kind)
	if v != null:
		v.recoil()
	var wd := Defs.weapon(ev.weapon)
	if float(wd.speed) <= 0.0:
		effects.tracer(from, target, ev.kind)
		effects.impact(target, "mg", 0.0, ev.air, true)


func _on_destroyed(ev: Dictionary) -> void:
	var id: int = ev.id
	var v: EntityView = views.get(id)
	if _wip.has(id):
		_wip[id].queue_free()
		_wip.erase(id)
	var seen: bool = reveal_all or ev.army == player or world.armies[player].fog.is_visible(ev.pos)
	if v == null:
		return
	views.erase(id)
	selected.erase(id)
	if not seen:
		if ev.building and world.armies[player].known_buildings.has(id):
			# Destroyed out of sight: the player still remembers it standing.
			ghosts[id] = v
			v.set_param("ghost", 0.85)
		else:
			v.queue_free()
		return
	var p: Vector3 = v.position
	if ev.building:
		var size: Vector2i = ev.size
		var s := float(maxi(size.x, size.y))
		effects.wreck_burn(p + Vector3(0, 1.0, 0), 1.2 + s * 0.5)
		for i in mini(int(s), 5):
			var off := Vector3(randf_range(-s, s) * 0.4, 0.5, randf_range(-s, s) * 0.4)
			effects.explosion(p + off, 1.0 + randf() * s * 0.3, false)
		v.queue_free()
		if ev.built and s > 1.5:
			var r := EntityView.make_model("rubble", ev.army)
			r.position = p
			r.scale = Vector3.ONE * (s / 4.0)
			r.rotation.y = randf() * TAU
			add_child(r)
			_wrecks.append({"node": r, "t": 0.0, "max": RUBBLE_TIME})
		return
	var air: bool = ev.air
	if air:
		effects.explosion(p, 1.6, true)
		v.queue_free()
		# Burning debris falls; crashes leave a wreck.
		var g := ground_h(Vector2(p.x, p.z))
		effects.wreck_burn(Vector3(p.x, g + 0.3, p.z), 1.2)
		return
	var size_u: float = Defs.unit(ev.etype).radius
	effects.wreck_burn(p + Vector3(0, 0.6, 0), 1.0 + size_u)
	v.set_param("damage", 1.0)
	v.set_param("highlight", 0.0)
	v.wreck = true
	_wrecks.append({"node": v, "t": 0.0, "max": WRECK_TIME, "smoke": true})


# --- per-frame sync --------------------------------------------------------------

func sync(alpha: float, dt: float, cam_zoom: float) -> void:
	zoom_t = cam_zoom
	# Haze follows the camera distance so the strategic view stays readable.
	var cd := lerpf(CameraRig.MIN_DIST, CameraRig.MAX_DIST, cam_zoom)
	var env := _env.environment
	env.fog_depth_begin = 60.0 + cd * 1.2
	env.fog_depth_end = 520.0 + cd * 2.0
	effects.quality = clampf(1.2 - cam_zoom, 0.25, 1.0)
	var army: Army = world.armies[player]
	terrain.update_fog(army.fog, reveal_all)
	var seen_ids := {}
	_workers.clear()
	for u in world.units:
		if u.alive and u.work_id >= 0:
			_workers[u.work_id] = int(_workers.get(u.work_id, 0)) + 1
	for e in world.units:
		if not e.alive:
			continue
		seen_ids[e.id] = true
		_sync_unit(e, alpha, dt)
	for b in world.buildings:
		if not b.alive:
			continue
		seen_ids[b.id] = true
		_sync_building(b, dt)
	# Views of entities that vanished without a destroyed event (safety).
	for id in views.keys():
		if not seen_ids.has(id):
			views[id].queue_free()
			views.erase(id)
	# Forget ghosts once the player sees the empty site.
	for id in ghosts.keys():
		if not army.known_buildings.has(id):
			ghosts[id].queue_free()
			ghosts.erase(id)
	_update_wrecks(dt)
	_power_t -= dt
	if _power_t <= 0.0:
		_power_t = 0.5
		_update_power_lines()
		for d in world.map.deposits:
			if _deposit_nodes.has(d.id):
				_scale_piles(d)
	_update_detail()
	_update_rings()
	paving.sync(pave_preview)
	_update_work_beams(dt)
	effects.update(dt, world.projectiles, alpha, Defs.TICK, _proj_h)


## Near / far LOD of the voxel models by camera distance (Operation 002 #008).
## Detail can be turned off (benchmarks, comparison screenshots).
var model_detail := true


func _exit_tree() -> void:
	ModelCache.wait_jobs()


func _update_detail() -> void:
	ModelCache.poll()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var cp := cam.global_position
	for v in views.values():
		_lod(v, cp)
	for v in _wip.values():
		_lod(v, cp)


func _lod(v: EntityView, cp: Vector3) -> void:
	if not v.visible or not model_detail:
		v.set_detail(false)
		return
	var r := ModelCache.hi_range(v.type)
	var d2 := v.global_position.distance_squared_to(cp)
	if v.detail:
		v.set_detail(d2 < r * r)
	else:
		v.set_detail(d2 < r * r * 0.85)


func _view_for(e: SimEntity) -> EntityView:
	var v: EntityView = views.get(e.id)
	if v == null:
		v = EntityView.make_model(e.type, e.army)
		add_child(v)
		views[e.id] = v
		v.model_h = model_height(e.type)
		if e is SimUnit:
			v.position = visual_pos(e, 1.0)
			v.facing = e.facing
		else:
			v.position = visual_pos(e, 1.0)
			# Buildings face the enemy side of the map for variety-free alignment.
			v.rotation.y = 0.0
	return v


func _sync_unit(u: SimUnit, alpha: float, dt: float) -> void:
	var vis := player_sees(u)
	var v: EntityView = views.get(u.id)
	if not vis:
		if v != null:
			v.visible = false
		return
	v = _view_for(u)
	v.visible = true
	var p := u.prev_pos.lerp(u.pos, alpha)
	var f := lerp_angle(u.prev_facing, u.facing, alpha)
	var pos := Vector3(p.x, entity_h(p, u.is_air(), u.type), p.y)
	var speed := v.position.distance_to(pos) / maxf(dt, 0.001)
	v.position = pos
	v.facing = f
	if u.is_air():
		var bank := clampf(angle_difference(v.last_facing, f) / maxf(dt, 0.001) * 0.25, -0.5, 0.5)
		v.bank = lerpf(v.bank, bank, 1.0 - exp(-dt * 4.0))
		v.basis = Basis(Vector3.UP, -f) * Basis(Vector3.RIGHT, v.bank)
		if u.type == "gunship" or u.type == "survey":
			v.position.y += sin(world.time * 1.3 + u.id) * 0.15
	else:
		# Tilt to the terrain slope (smoothed).
		var fw := Vector2(cos(f), sin(f))
		var sd := Vector2(-fw.y, fw.x)
		var l := 0.7
		var hf := ground_h(p + fw * l) - ground_h(p - fw * l)
		var hs := ground_h(p + sd * l) - ground_h(p - sd * l)
		var pitch := atan2(hf, 2.0 * l)
		var roll := atan2(hs, 2.0 * l)
		v.pitch = lerpf(v.pitch, pitch, 1.0 - exp(-dt * 8.0))
		v.roll = lerpf(v.roll, roll, 1.0 - exp(-dt * 8.0))
		v.basis = Basis(Vector3.UP, -f) * Basis(Vector3.BACK, v.pitch) * Basis(Vector3.RIGHT, -v.roll)
		if speed > 0.4 and zoom_t < 0.7:
			var back := pos - Vector3(fw.x, 0, fw.y) * 0.6
			effects.dust(back, speed, dt)
	v.last_facing = f
	_aim(v, u, f, dt)
	v.animate(dt, speed, true)
	var dmg := 1.0 - u.hp_frac()
	v.set_param("damage", dmg * 0.8)
	if dmg > 0.5 and zoom_t < 0.8:
		effects.smoke_from(pos + Vector3(0, 0.6, 0), dmg, dt)
	_set_highlight(v, u)


func _aim(v: EntityView, e: SimEntity, f: float, dt: float) -> void:
	if v.turret == null:
		return
	var want := 0.0
	var t := world.get_entity(e.target_id) if e.target_id >= 0 else null
	if t != null and e.has_meta("aim"):
		var a: Vector2 = e.get_meta("aim")
		var d := a - e.pos
		if d.length_squared() > 0.01:
			want = angle_difference(f, atan2(d.y, d.x))
	v.turret_yaw = rotate_toward(v.turret_yaw, want, dt * 2.5)
	v.turret.rotation.y = -v.turret_yaw


func _sync_building(b: SimBuilding, dt: float) -> void:
	var army: Army = world.armies[player]
	var vis := player_sees(b)
	var known := vis or army.known_buildings.has(b.id)
	var v: EntityView = views.get(b.id)
	if not known:
		if v != null:
			v.visible = false
		return
	v = _view_for(b)
	v.visible = true
	v.set_param("ghost", 0.0 if vis else 0.85)
	if not vis:
		return
	if not b.built:
		_sync_site(v, b, dt)
	elif v.constructing:
		v.set_constructing(false)
		_heat.erase(b.id)
	var powered := b.power_eff > 0.05 or not b.consumes_power()
	v.set_param("glow", 1.0 if powered else 0.1)
	var dmg := 1.0 - b.hp_frac()
	v.set_param("damage", dmg * 0.8 if b.built else 0.0)
	if b.built:
		_aim(v, b, 0.0, dt)
		v.animate(dt, 1.0 if (powered and b.operating) else 0.0, powered)
		if dmg > 0.45 and zoom_t < 0.85:
			effects.smoke_from(v.position + Vector3(0, v.model_h * 0.8, 0), dmg, dt)
		if powered and b.operating and (b.type == "power_plant" or b.type == "refinery" or b.type == "factory") and zoom_t < 0.8:
			effects.exhaust(v.position + Vector3(0, v.model_h + 0.2, 0) + v.exhaust_off, dt)
	_sync_wip(b, v, dt)
	_set_highlight(v, b)


# --- Progressive construction (Operation 002 #012) ----------------------------------

const ROW_B := 1.0 / 8.0     ## building voxel row
const ROW_U := 1.0 / 16.0    ## unit voxel row


## Work heat: rises while work is applied, cools (slowly) when it stops, so
## the glowing edge and the sparks follow the real progress.
func _work_heat(id: int, active: bool, dt: float) -> float:
	var h: float = _heat.get(id, 0.0)
	h = move_toward(h, 1.0 if active else 0.12, dt * (3.0 if active else 0.5))
	_heat[id] = h
	return h


## A structure under construction rises row by row from the ground.
func _sync_site(v: EntityView, b: SimBuilding, dt: float) -> void:
	v.set_constructing(true)
	var top := maxf(ROW_B, floorf(b.progress * v.model_h / ROW_B) * ROW_B) + 0.002
	var active := _workers.has(b.id)
	var heat := _work_heat(b.id, active, dt)
	v.set_param("build_origin", Vector4(v.position.x, v.position.y, v.position.z, 0.0))
	v.set_param("build_axis", Vector4(0, 1, 0, 0))
	v.set_param("build_h", top)
	v.set_param("build_cool", 0.55)
	v.set_param("work_heat", heat)
	v.set_meta("build_edge", v.position.y + top)
	if active and zoom_t < 0.8:
		# Sparks along the active edge: a random point on the footprint rim.
		var hx := float(b.size.x) * 0.48
		var hz := float(b.size.y) * 0.48
		var r := randf() * 4.0
		var off := Vector2(lerpf(-hx, hx, fmod(r, 1.0)), -hz if r < 1.0 else hz) if r < 2.0 else Vector2(-hx if r < 3.0 else hx, lerpf(-hz, hz, fmod(r, 1.0)))
		effects.weld_sparks(v.position + Vector3(off.x, top, off.y), dt, 1.4 * _workers[b.id])


## The vehicle a production building is making assembles front to back on its
## exit pad (aircraft on the roof pad), at the real production progress.
func _sync_wip(b: SimBuilding, v: EntityView, dt: float) -> void:
	var wv: EntityView = _wip.get(b.id)
	var t := ""
	if b.built and v.visible and not b.queue.is_empty() and b.prod_progress > 0.0 and zoom_t < 0.85:
		t = b.queue[0]
	if wv != null and wv.type != t:
		wv.queue_free()
		_wip.erase(b.id)
		wv = null
	if t == "":
		return
	if wv == null:
		wv = EntityView.make_model(t, b.army)
		wv.set_shadows(false)
		add_child(wv)
		wv.model_h = model_height(t)
		wv.set_constructing(true)
		_wip[b.id] = wv
	var air: bool = Defs.UNITS[t].move == Defs.MOVE_AIR
	var ep := Production.exit_point(world, b, Defs.UNITS[t].move)
	var dir := ep - b.pos
	if dir.length() < 0.1:
		dir = Vector2(0, 1)
	var f := dir.angle()
	wv.position = Vector3(ep.x, v.position.y + v.model_h + 0.05, ep.y) if air else Vector3(ep.x, ground_h(ep), ep.y)
	wv.basis = Basis(Vector3.UP, -f)
	var ext := wv.x_extent()
	var fwd := Vector3(cos(f), 0, sin(f))
	var front := wv.position + fwd * ext.y
	var length := ext.y - ext.x
	var shown := maxf(ROW_U, floorf(b.prod_progress * length / ROW_U) * ROW_U)
	var active := b.stalled == "" and b.operating
	var heat := _work_heat(-b.id, active, dt)
	wv.set_param("build_origin", Vector4(front.x, front.y, front.z, 0.0))
	wv.set_param("build_axis", Vector4(-fwd.x, 0, -fwd.z, 0))
	wv.set_param("build_h", shown)
	wv.set_param("build_cool", 0.3)
	wv.set_param("work_heat", heat)
	if active and zoom_t < 0.8:
		var side := Vector3(-fwd.z, 0, fwd.x)
		var edge := front - fwd * shown + side * randf_range(-0.35, 0.35) + Vector3(0, randf_range(0.05, wv.model_h), 0)
		effects.weld_sparks(edge, dt, 0.9 + 0.5 * b.assist_n)


func _set_highlight(v: EntityView, e: SimEntity) -> void:
	var h := 0.0
	if selected.has(e.id):
		h = 0.55
	elif hovered == e.id:
		h = 0.3
	if h != v.highlight:
		v.highlight = h
		v.set_param("highlight", h)
		var c := Color(0.35, 1.0, 0.45) if e.army == player else Color(1.0, 0.35, 0.3)
		v.set_param("hl_color", c)


func _update_wrecks(dt: float) -> void:
	var keep: Array = []
	for w in _wrecks:
		w.t += dt
		var n: Node3D = w.node
		if w.t >= w.max:
			n.queue_free()
			continue
		if w.get("smoke", false) and w.t < 12.0 and zoom_t < 0.8:
			effects.smoke_from(n.position + Vector3(0, 0.6, 0), 0.9 - w.t / 15.0, dt)
		if w.t > w.max - 6.0:
			n.position.y -= dt * 0.25
		keep.append(w)
	_wrecks = keep


# --- deposits ----------------------------------------------------------------------

func _update_deposit(d: Deposit) -> void:
	if not (d.is_known(player) or reveal_all):
		return
	if _deposit_nodes.has(d.id):
		return
	var root := Node3D.new()
	add_child(root)
	_deposit_nodes[d.id] = root
	var rng := RandomNumberGenerator.new()
	rng.seed = d.id * 977 + 13
	# The open pit: terraced benches and a haul road projected on the ground.
	var dec := Decal.new()
	dec.texture_albedo = _pit_texture(d.type)
	var span := d.radius * 2.0 + 3.0
	dec.size = Vector3(span, 6.0, span)
	dec.position = Vector3(d.center.x, terrain.height_at(d.center), d.center.y)
	dec.rotation.y = rng.randf() * TAU
	dec.upper_fade = 0.3
	dec.lower_fade = 0.3
	dec.cull_mask = 1
	root.add_child(dec)
	var kind := "rare_pile" if d.type == "rare" else "ore_pile"
	var n := int(d.radius * (2.5 if d.type == "ore" else 2.0))
	var piles: Array = []
	for i in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * d.radius * 0.9
		var p: Vector2 = d.center + Vector2(cos(a), sin(a)) * r
		var m := EntityView.make_model(kind, 0)
		m.position = Vector3(p.x, terrain.height_at(p), p.y)
		m.rotation.y = rng.randf() * TAU
		var sc := rng.randf_range(0.7, 1.3)
		m.scale = Vector3.ONE * sc
		m.set_meta("base_scale", sc)
		m.set_shadows(false)
		root.add_child(m)
		piles.append(m)
	root.set_meta("piles", piles)
	_scale_piles(d)


## Visible depletion: the ore heaps shrink as the deposit is worked down
## towards its permanent floor.
func _scale_piles(d: Deposit) -> void:
	var root: Node3D = _deposit_nodes.get(d.id)
	if root == null:
		return
	var f := (d.richness() - Defs.DEPOSIT_FLOOR) / (1.0 - Defs.DEPOSIT_FLOOR)
	var k := lerpf(0.45, 1.0, f)
	for m in root.get_meta("piles", []):
		m.scale = Vector3.ONE * float(m.get_meta("base_scale")) * k


static var _pit_tex := {}


## Procedural strip-mine texture: concentric benches stepping down to the
## pit floor, a haul road, and mineral colouring (rust ore / dark green-violet
## rare earths). Transparent outside an irregular rim.
static func _pit_texture(type: String) -> Texture2D:
	if _pit_tex.has(type):
		return _pit_tex[type]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rare := type == "rare"
	var c_top := Color(0.62, 0.36, 0.22) if not rare else Color(0.34, 0.38, 0.33)
	var c_low := Color(0.42, 0.2, 0.12) if not rare else Color(0.24, 0.2, 0.3)
	var c_vein := Color(0.75, 0.45, 0.2) if not rare else Color(0.38, 0.62, 0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if rare else 3
	var wob: Array = []
	for i in 16:
		wob.append(rng.randf_range(-0.06, 0.06))
	for y in n:
		for x in n:
			var q := Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE
			var r := q.length()
			var ang := atan2(q.y, q.x)
			var wi := int(floor((ang + PI) / TAU * 16.0)) % 16
			var rim: float = 0.92 + wob[wi]
			if r > rim:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var t := r / rim
			var bench: float = floor(t * 4.0)
			var fb: float = t * 4.0 - bench
			var c := c_low.lerp(c_top, bench / 3.0)
			# bench edge: lit lip then shadowed face
			if fb > 0.86:
				c = c.lightened(0.18)
			elif fb < 0.12:
				c = c.darkened(0.3)
			# voxel speckle and veins
			var h := fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)
			c = c.darkened(h * 0.12)
			if h > 0.93:
				c = c_vein
			# haul road spiralling out of the pit
			var road := absf(fposmod(ang + t * 1.6, TAU) - 0.6)
			if road < 0.09 and t > 0.25:
				c = Color(0.7, 0.6, 0.46)
			var a := 1.0 - smoothstep(rim - 0.08, rim, r)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * 0.92))
	var tex := ImageTexture.create_from_image(img)
	_pit_tex[type] = tex
	return tex


# --- power lines ------------------------------------------------------------------

func _update_power_lines() -> void:
	var lines: Array = []
	var army: Army = world.armies[player]
	lines.append_array(army.power_links)
	if reveal_all:
		for a in world.armies:
			if a.index != player:
				lines.append_array(a.power_links)
	var sig := lines.size()
	for l in lines:
		sig = (sig * 31 + int(l[0].x * 7 + l[0].y * 13 + l[1].x * 17 + l[1].y * 19)) & 0x7fffffff
	if sig == _power_sig:
		return
	_power_sig = sig
	var n := 0
	var top := model_height("pylon") - 0.15
	for l in lines:
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var ha := terrain.height_at(a) + top
		var hb := terrain.height_at(b) + top
		var segs := 6
		for side in [-0.18, 0.18]:
			var perp: Vector2 = (b - a).normalized().orthogonal() * side
			var prev := Vector3(a.x + perp.x, ha, a.y + perp.y)
			for s in range(1, segs + 1):
				if n >= _power_mm.instance_count:
					break
				var t := float(s) / segs
				var xy: Vector2 = a.lerp(b, t) + perp
				var y := lerpf(ha, hb, t) - sin(t * PI) * (0.25 + a.distance_to(b) * 0.04)
				var cur := Vector3(xy.x, y, xy.y)
				_power_mm.set_instance_transform(n, _segment(prev, cur, 0.05))
				n += 1
				prev = cur
	_power_mm.visible_instance_count = n


static func _segment(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var d := b - a
	var l := d.length()
	var z := d / maxf(l, 0.0001)
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	return Transform3D(Basis(x * w, y * w, z * l), (a + b) * 0.5)


# --- selection rings ----------------------------------------------------------------

func _update_rings() -> void:
	var n := 0
	var nr := 0
	for id in selected:
		var e := world.get_entity(id)
		var v: EntityView = views.get(id)
		if e == null or v == null or not v.visible or n >= _ring_mm.instance_count:
			continue
		var r := 0.9
		var p := v.position
		if e is SimBuilding:
			r = maxf(e.size.x, e.size.y) * 0.72
		else:
			r = maxf(0.6, float(e.def.radius) * 1.5)
			if e.is_air():
				p.y = ground_h(Vector2(p.x, p.z))
		var c := Color(0.35, 1.0, 0.45, 0.8) if e.army == player else Color(1.0, 0.35, 0.3, 0.8)
		_ring_mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(r, 0.12, r)), p + Vector3(0, 0.06, 0)))
		_ring_mm.set_instance_color(n, c)
		n += 1
		if e is SimBuilding and e.army == player and e.rally != Vector2.INF and nr < _rally_mm.instance_count:
			var rp: Vector2 = e.rally
			_rally_mm.set_instance_transform(nr, Transform3D(Basis().scaled(Vector3(0.6, 0.4, 0.6)), Vector3(rp.x, ground_h(rp) + 0.1, rp.y)))
			_rally_mm.set_instance_color(nr, Color(1.0, 0.85, 0.3, 0.9))
			nr += 1
	_ring_mm.visible_instance_count = n
	_rally_mm.visible_instance_count = nr


## Constructor work (build, repair, factory assistance): a flickering welding
## beam from the constructor's arm to a wandering point on the target, with
## sparks where it lands. Driven by SimUnit.work_id, so it stops with the work.
func _update_work_beams(dt: float) -> void:
	var n := 0
	if zoom_t < 0.85:
		for u in world.units:
			if not u.alive or n >= _beam_mm.instance_count:
				continue
			if u.work_tile.x >= 0 and views.has(u.id) and views[u.id].visible:
				var uv: EntityView = views[u.id]
				var wt: Vector2i = u.work_tile
				var tp := Vector3(wt.x + 0.5 + sin(world.time * 3.0 + u.id) * 0.3, terrain.height_at(Vector2(wt.x + 0.5, wt.y + 0.5)) + 0.12, wt.y + 0.5 + cos(world.time * 2.3 + u.id) * 0.3)
				var sp := uv.position + Vector3(0, 0.75, 0)
				var fl: float = 0.55 + 0.45 * absf(sin(world.time * 23.0 + u.id))
				_beam_mm.set_instance_transform(n, _segment(sp, tp, 0.035 + 0.02 * fl))
				_beam_mm.set_instance_color(n, Color(0.45, 0.85, 1.0, 0.75 * fl))
				n += 1
				effects.weld_sparks(tp, dt, 0.7)
				continue
			if u.work_id < 0:
				continue
			var v: EntityView = views.get(u.id)
			var b := world.get_entity(u.work_id) as SimBuilding
			if v == null or not v.visible or b == null:
				continue
			var bv: EntityView = views.get(b.id)
			if bv == null or not bv.visible:
				continue
			var t: float = world.time * 0.7 + u.id * 1.7
			var hx := float(b.size.x) * 0.42
			var hz := float(b.size.y) * 0.42
			var top := bv.model_h * (b.progress if not b.built else 0.55)
			var tgt := bv.position + Vector3(sin(t * 1.3) * hx, maxf(0.15, top + sin(t * 2.1) * 0.12), cos(t * 0.9) * hz)
			if not b.built:
				var edge: Variant = bv.get_meta("build_edge", null)
				if edge != null:
					tgt.y = float(edge)
			var src := v.position + Vector3(0, 0.75, 0) + v.basis.z * -0.2
			var flick: float = 0.55 + 0.45 * absf(sin(world.time * 23.0 + u.id))
			_beam_mm.set_instance_transform(n, _segment(src, tgt, 0.035 + 0.02 * flick))
			_beam_mm.set_instance_color(n, Color(0.45, 0.85, 1.0, 0.75 * flick))
			n += 1
			effects.weld_sparks(tgt, dt, 1.0)
	_beam_mm.visible_instance_count = n


## The entity whose visual is under a screen point (nearest to the ray), or null.
func pick(cam: Camera3D, screen: Vector2, max_px: float = 18.0) -> SimEntity:
	var best: SimEntity = null
	var best_d := max_px
	for id in views:
		var v: EntityView = views[id]
		if not v.visible:
			continue
		var e := world.get_entity(id)
		if e == null:
			continue
		var c := v.position + Vector3(0, v.model_h * 0.4, 0)
		if cam.is_position_behind(c):
			continue
		var sp := cam.unproject_position(c)
		var rad := 0.0
		if e is SimBuilding:
			# Buildings: pick anywhere over the footprint.
			var corner := cam.unproject_position(v.position + Vector3(e.size.x * 0.5, 0, 0))
			rad = sp.distance_to(corner) * 0.9
		var d := sp.distance_to(screen) - rad
		if d < best_d:
			best_d = d
			best = e
	return best
