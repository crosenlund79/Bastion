class_name Effects
extends Node3D
## Battlefield effects drawn from pooled MultiMeshes: smoke, dust, fire and
## flashes as billboard particles; shells and tracers as glowing streaks;
## short-lived lights for explosions and scorch decals left on the ground.
## Everything is purely visual and fed by WorldView from simulation events.

const MAX_PARTICLES := 3000
const MAX_STREAKS := 600
const MAX_LIGHTS := 8
const MAX_SCORCH := 90

var ground: Callable      ## func(Vector2) -> float terrain height
var quality := 1.0        ## lowers particle counts when zoomed out

# particle state (structure of arrays)
var _n := 0
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _life := PackedFloat32Array()
var _max := PackedFloat32Array()
var _s0 := PackedFloat32Array()
var _s1 := PackedFloat32Array()
var _col := PackedColorArray()
var _add := PackedByteArray()
var _drag := PackedFloat32Array()
var _rise := PackedFloat32Array()
var _seed := PackedFloat32Array()

var _mm_alpha: MultiMesh
var _mm_add: MultiMesh
var _mm_streak: MultiMesh
var _streaks: Array = []      ## transient tracers {a, b, life, max, col, w}
var _lights: Array = []
var _light_t := PackedFloat32Array()
var _scorch: Array = []
var _scorch_i := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 7
	for arr in [_pos, _vel]:
		arr.resize(MAX_PARTICLES)
	for arr in [_life, _max, _s0, _s1, _drag, _rise, _seed]:
		arr.resize(MAX_PARTICLES)
	_col.resize(MAX_PARTICLES)
	_add.resize(MAX_PARTICLES)
	_mm_alpha = _make_particle_mm(false)
	_mm_add = _make_particle_mm(true)
	var sm := BoxMesh.new()
	sm.size = Vector3(1, 1, 1)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://src/view/shaders/tracer.gdshader")
	sm.material = smat
	_mm_streak = MultiMesh.new()
	_mm_streak.transform_format = MultiMesh.TRANSFORM_3D
	_mm_streak.use_colors = true
	_mm_streak.mesh = sm
	_mm_streak.instance_count = MAX_STREAKS
	_mm_streak.visible_instance_count = 0
	var smi := MultiMeshInstance3D.new()
	smi.multimesh = _mm_streak
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smi.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(400, 200, 400))
	add_child(smi)
	for i in MAX_LIGHTS:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.light_color = Color(1.0, 0.7, 0.35)
		add_child(l)
		_lights.append(l)
		_light_t.append(0.0)
	var tex := _scorch_texture()
	for i in MAX_SCORCH:
		var d := Decal.new()
		d.texture_albedo = tex
		d.size = Vector3(3, 3, 3)
		d.visible = false
		d.upper_fade = 0.5
		d.lower_fade = 0.5
		d.modulate = Color(1, 1, 1, 0.85)
		d.cull_mask = 1
		add_child(d)
		_scorch.append(d)


func _make_particle_mm(additive: bool) -> MultiMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/view/shaders/particle.gdshader")
	mat.set_shader_parameter("additive", 1.0 if additive else 0.0)
	if additive:
		mat.render_priority = 1
	q.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = MAX_PARTICLES
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(400, 200, 400))
	add_child(mi)
	return mm


func _scorch_texture() -> ImageTexture:
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for y in s:
		for x in s:
			var px := int(x / 2) * 2
			var py := int(y / 2) * 2
			var d := Vector2(px - s / 2.0, py - s / 2.0).length() / (s / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (0.6 + r.randf() * 0.4)
			img.set_pixel(x, y, Color(0.08, 0.06, 0.05, a * 0.85))
	return ImageTexture.create_from_image(img)


# --- spawning ----------------------------------------------------------------

func _spawn(p: Vector3, v: Vector3, life: float, s0: float, s1: float, c: Color, additive: bool,
		drag: float = 1.5, rise: float = 0.0) -> void:
	var i := _n
	if i >= MAX_PARTICLES:
		# Overwrite a random old particle rather than drop the new one.
		i = _rng.randi_range(0, MAX_PARTICLES - 1)
	else:
		_n += 1
	_pos[i] = p
	_vel[i] = v
	_life[i] = 0.0
	_max[i] = life
	_s0[i] = s0
	_s1[i] = s1
	_col[i] = c
	_add[i] = 1 if additive else 0
	_drag[i] = drag
	_rise[i] = rise
	_seed[i] = _rng.randf()


func _rv(m: float) -> Vector3:
	return Vector3(_rng.randf_range(-m, m), _rng.randf_range(-m, m), _rng.randf_range(-m, m))


func muzzle_flash(p: Vector3, dir: Vector3, kind: String) -> void:
	var big := kind == "he" or kind == "cannon"
	var s := 1.4 if big else 0.6
	if kind == "he":
		s = 2.2
	_spawn(p, dir * 2.0, 0.09, s, s * 0.6, Color(1.0, 0.8, 0.4, 1.0), true, 0.0)
	if big:
		for i in 3:
			_spawn(p + dir * 0.3, dir * _rng.randf_range(1.0, 3.5) + _rv(0.6) + Vector3(0, 0.4, 0), 1.2, 0.5, 2.0,
				Color(0.62, 0.58, 0.52, 0.45), false, 1.8, 0.4)
		if kind == "he":
			_flash(p, 0.5, 5.0)
	elif kind == "aa_missile" or kind == "rocket":
		_spawn(p, -dir * 2.0 + _rv(0.4), 0.8, 0.5, 1.6, Color(0.75, 0.72, 0.68, 0.4), false, 1.0, 0.3)


func tracer(a: Vector3, b: Vector3, kind: String) -> void:
	var c := Color(1.0, 0.85, 0.45)
	var w := 0.06
	if kind == "flak":
		c = Color(1.0, 0.6, 0.3)
		w = 0.08
	_streaks.append({"a": a, "b": b, "life": 0.0, "max": 0.07, "col": c, "w": w})


func impact(p: Vector3, kind: String, splash: float, air: bool, hit: bool) -> void:
	var q := quality
	match kind:
		"mg":
			for i in 3:
				_spawn(p + _rv(0.2), _rv(2.0) + Vector3(0, 2, 0), 0.25, 0.15, 0.05, Color(1.0, 0.8, 0.5, 1.0), true, 0.5)
			if not air:
				_spawn(p, Vector3(0, 0.6, 0), 0.8, 0.4, 1.0, Color(0.72, 0.62, 0.48, 0.5), false, 1.0, 0.2)
		"flak":
			_spawn(p, Vector3.ZERO, 0.12, 1.4, 2.0, Color(1.0, 0.75, 0.4, 1.0), true, 0.0)
			for i in 2:
				_spawn(p + _rv(0.5), _rv(0.6), 1.6, 0.8, 2.2, Color(0.25, 0.24, 0.23, 0.6), false, 2.0, 0.1)
		_:
			var size := 1.0 + splash * 0.8
			if kind == "he":
				size += 0.8
			explosion(p, size * (1.0 if hit else 0.8), air, q)


func explosion(p: Vector3, size: float, air: bool, q: float = 1.0) -> void:
	_spawn(p + Vector3(0, 0.3, 0), Vector3.ZERO, 0.16, size * 1.6, size * 2.6, Color(1.0, 0.85, 0.55, 1.0), true, 0.0)
	var nf := int(clampf(size * 4.0 * q, 3, 14))
	for i in nf:
		var v := _rv(size * 1.4) + Vector3(0, size * 1.6, 0)
		_spawn(p + _rv(size * 0.3), v, _rng.randf_range(0.35, 0.6), size * 0.7, size * 0.3,
			Color(1.0, _rng.randf_range(0.45, 0.7), 0.2, 1.0), true, 3.0)
	var ns := int(clampf(size * 3.0 * q, 2, 10))
	for i in ns:
		var v := _rv(size * 0.6) + Vector3(0, size * _rng.randf_range(0.5, 1.4), 0)
		var g := _rng.randf_range(0.12, 0.25)
		_spawn(p + _rv(size * 0.4), v, _rng.randf_range(2.0, 3.6), size * 0.8, size * 2.6,
			Color(g, g * 0.95, g * 0.9, 0.7), false, 1.6, 0.6)
	if not air:
		# debris and dust thrown up
		for i in int(clampf(size * 3.0 * q, 2, 10)):
			var v := _rv(size * 2.0) + Vector3(0, size * _rng.randf_range(2.0, 4.0), 0)
			_spawn(p, v, 0.9, 0.18, 0.15, Color(0.3, 0.26, 0.2, 1.0), false, 0.3, -9.0)
		_spawn(p, Vector3(0, 0.3, 0), 2.5, size * 1.2, size * 3.4, Color(0.78, 0.66, 0.5, 0.45), false, 1.0, 0.1)
		if size > 1.3:
			scorch(p, size * 1.6)
	_flash(p + Vector3(0, 1.0, 0), 0.25 + size * 0.05, 6.0 + size * 3.0)


func wreck_burn(p: Vector3, size: float) -> void:
	explosion(p, size, false)
	for i in 4:
		_spawn(p + _rv(size * 0.5), Vector3(0, 1.5, 0) + _rv(0.4), _rng.randf_range(3.5, 6.0), size * 0.6, size * 3.0,
			Color(0.1, 0.1, 0.1, 0.65), false, 0.6, 0.6)


## Continuous smoke from a damaged object (called each frame with a rate).
func smoke_from(p: Vector3, amount: float, dt: float) -> void:
	if _rng.randf() < amount * dt * 6.0 * quality:
		var g := _rng.randf_range(0.1, 0.22)
		_spawn(p + _rv(0.3), Vector3(0.4, 1.4, 0.2) + _rv(0.3), _rng.randf_range(2.0, 3.2), 0.5, 2.4,
			Color(g, g, g, 0.55), false, 0.4, 0.3)
		if amount > 0.6 and _rng.randf() < 0.5:
			_spawn(p + _rv(0.3), Vector3(0, 1.2, 0) + _rv(0.3), 0.4, 0.6, 0.2, Color(1.0, 0.55, 0.2, 1.0), true, 1.0)


## Dust kicked up by moving ground vehicles.
func dust(p: Vector3, speed: float, dt: float) -> void:
	if _rng.randf() < speed * dt * 1.2 * quality:
		_spawn(p + _rv(0.3) + Vector3(0, 0.15, 0), Vector3(0, 0.5, 0) + _rv(0.4), _rng.randf_range(1.2, 2.0), 0.4, 1.6,
			Color(0.8, 0.69, 0.52, 0.32), false, 1.2, 0.1)


## Welding sparks: short-lived bright points that spray out and fall
## (construction, repair, factory assistance, progressive assembly).
func weld_sparks(p: Vector3, dt: float, rate: float = 1.0) -> void:
	var n := _rng.randf() < dt * 14.0 * rate * quality
	if not n:
		return
	var hot := Color(1.0, 0.85, 0.55, 1.0) if _rng.randf() < 0.6 else Color(0.6, 0.9, 1.0, 1.0)
	for i in 2:
		_spawn(p + _rv(0.08), Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(0.6, 2.2), _rng.randf_range(-1.6, 1.6)),
			_rng.randf_range(0.25, 0.55), 0.09, 0.03, hot, true, 0.6, -9.0)
	if _rng.randf() < 0.3:
		_spawn(p, Vector3.ZERO, 0.08, 0.5, 0.2, Color(0.55, 0.85, 1.0, 0.9), true, 1.0)


func exhaust(p: Vector3, dt: float) -> void:
	if _rng.randf() < dt * 3.0 * quality:
		_spawn(p, Vector3(0, 1.0, 0) + _rv(0.2), 1.6, 0.3, 1.2, Color(0.35, 0.34, 0.32, 0.35), false, 0.6, 0.2)


func scorch(p: Vector3, size: float) -> void:
	var d: Decal = _scorch[_scorch_i]
	_scorch_i = (_scorch_i + 1) % MAX_SCORCH
	d.size = Vector3(size, 3.0, size)
	d.position = p
	d.rotation.y = _rng.randf() * TAU
	d.visible = true


func _flash(p: Vector3, life: float, energy: float) -> void:
	var best := 0
	for i in MAX_LIGHTS:
		if not _lights[i].visible:
			best = i
			break
		if _light_t[i] > _light_t[best]:
			best = i
	var l: OmniLight3D = _lights[best]
	l.position = p
	l.visible = true
	l.omni_range = 4.0 + energy * 0.8
	l.set_meta("e", energy)
	l.set_meta("life", life)
	_light_t[best] = 0.0


# --- update -------------------------------------------------------------------

## projectiles: world.projectiles with interpolation alpha; h(p, air) gives height.
func update(dt: float, projectiles: Array, alpha: float, tick_dt: float, h: Callable) -> void:
	_update_particles(dt)
	_update_streaks(dt, projectiles, alpha, tick_dt, h)
	for i in MAX_LIGHTS:
		var l: OmniLight3D = _lights[i]
		if not l.visible:
			continue
		_light_t[i] += dt
		var life: float = l.get_meta("life")
		var k := 1.0 - _light_t[i] / life
		if k <= 0.0:
			l.visible = false
		else:
			l.light_energy = float(l.get_meta("e")) * k * k


func _update_particles(dt: float) -> void:
	var i := 0
	var na := 0
	var nb := 0
	var ba := PackedFloat32Array()
	var bb := PackedFloat32Array()
	while i < _n:
		_life[i] += dt
		if _life[i] >= _max[i]:
			_n -= 1
			_copy(_n, i)
			continue
		var v := _vel[i]
		v *= maxf(0.0, 1.0 - _drag[i] * dt)
		v.y += _rise[i] * dt
		_vel[i] = v
		var p := _pos[i] + v * dt
		if _rise[i] < 0.0 and ground.is_valid():
			var g: float = ground.call(Vector2(p.x, p.z))
			if p.y < g:
				p.y = g
				_vel[i] = Vector3.ZERO
		_pos[i] = p
		var t := _life[i] / _max[i]
		var s := lerpf(_s0[i], _s1[i], sqrt(t))
		var c := _col[i]
		var a := c.a * (1.0 - t * t)
		if _add[i] == 1:
			a = c.a * (1.0 - t)
		var row := PackedFloat32Array([s, 0, 0, p.x, 0, s, 0, p.y, 0, 0, s, p.z, c.r, c.g, c.b, a, t, _seed[i], 0, 0])
		if _add[i] == 1:
			bb.append_array(row)
			nb += 1
		else:
			ba.append_array(row)
			na += 1
		i += 1
	ba.resize(MAX_PARTICLES * 20)
	bb.resize(MAX_PARTICLES * 20)
	_mm_alpha.buffer = ba
	_mm_add.buffer = bb
	_mm_alpha.visible_instance_count = na
	_mm_add.visible_instance_count = nb


func _copy(from: int, to: int) -> void:
	_pos[to] = _pos[from]
	_vel[to] = _vel[from]
	_life[to] = _life[from]
	_max[to] = _max[from]
	_s0[to] = _s0[from]
	_s1[to] = _s1[from]
	_col[to] = _col[from]
	_add[to] = _add[from]
	_drag[to] = _drag[from]
	_rise[to] = _rise[from]
	_seed[to] = _seed[from]


func _update_streaks(dt: float, projectiles: Array, alpha: float, tick_dt: float, h: Callable) -> void:
	var n := 0
	var keep: Array = []
	for s in _streaks:
		s.life += dt
		if s.life < s.max:
			keep.append(s)
			if n < MAX_STREAKS:
				_set_streak(n, s.a, s.b, s.w, s.col)
				n += 1
	_streaks = keep
	for p in projectiles:
		if n >= MAX_STREAKS:
			break
		var t: float = clampf((p.t + alpha * tick_dt) / p.dur, 0.0, 1.0)
		var t0: float = clampf(t - 0.06 / maxf(p.dur, 0.1), 0.0, 1.0)
		var a := _proj_pos(p, t0, h)
		var b := _proj_pos(p, t, h)
		var col := Color(1.0, 0.75, 0.4)
		var w := 0.12
		match p.kind:
			"he":
				col = Color(1.0, 0.55, 0.25)
				w = 0.22
				a = _proj_pos(p, clampf(t - 0.03, 0.0, 1.0), h)
			"rocket", "aa_missile":
				col = Color(1.0, 0.9, 0.7)
				w = 0.14
				if _rng.randf() < dt * 30.0 * quality:
					_spawn(b, _rv(0.2), 0.9, 0.3, 1.1, Color(0.8, 0.78, 0.75, 0.45), false, 1.0, 0.2)
			"cannon":
				col = Color(1.0, 0.82, 0.5)
				w = 0.14
		if a.distance_squared_to(b) < 0.0001:
			a = b - Vector3(0.05, 0, 0)
		_set_streak(n, a, b, w, col)
		n += 1
	_mm_streak.visible_instance_count = n


func _proj_pos(p: Dictionary, t: float, h: Callable) -> Vector3:
	var from: Vector2 = p.from
	var to: Vector2 = p.to
	var xy := from.lerp(to, t)
	var y0: float = h.call(from, p.src_air) + 0.9
	var y1: float = h.call(to, p.air) + (0.6 if not p.air else 0.0)
	var y := lerpf(y0, y1, t)
	if p.ballistic:
		y += sin(t * PI) * (3.0 + from.distance_to(to) * 0.35)
	return Vector3(xy.x, y, xy.y)


func _set_streak(i: int, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.0001:
		return
	var z := d / l
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	var basis := Basis(x * w, y * w, z * l)
	_mm_streak.set_instance_transform(i, Transform3D(basis, (a + b) * 0.5))
	_mm_streak.set_instance_color(i, col)
