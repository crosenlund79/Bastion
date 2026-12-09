class_name GameAudio
extends Node
## Plays the battle, machinery and interface sounds of a match through the
## AssetResolver (users may replace any of them in custom/audio/).
##
## Operation 002 #007 mix:
## - One-shots (weapons, impacts, explosions) are positional, limited per sound
##   (VOICE_LIMIT) and by priority, so a large battle stays readable: a new
##   sound takes over the farthest voice of the same kind, or of a less
##   important kind, or is skipped.
## - Engines, aircraft, machinery, harvesting and welding are looping emitters:
##   every LOOP_SCAN seconds the loudest nearby sources get one of LOOP_VOICES
##   emitters (at most LOOP_PER_SOUND per sound). A crowd of the same vehicle
##   raises its emitters a little instead of adding voices, so a big army does
##   not become 200 engines.
## - The listener sits above the camera's focus point, oriented like the
##   camera. Zooming out to the strategic view fades the close-up machinery,
##   muffles the battle (low-pass on the World bus) and lets the wind come up.
## Interface sounds are flat (Master bus) and throttled.

const WEAPON_SOUND := {"mg": "sfx/mg", "cannon": "sfx/cannon", "he": "sfx/howitzer", "flak": "sfx/flak",
	"aa_missile": "sfx/missile", "rocket": "sfx/rocket"}
const UI_SOUND := {"ack": "ui/ack", "ack_attack": "ui/ack_attack", "place": "ui/place", "error": "ui/error",
	"click": "ui/click", "alert": "ui/alert", "research": "ui/research", "discovery": "ui/discovery",
	"built": "ui/built", "victory": "ui/victory", "defeat": "ui/defeat", "select": "ui/select",
	"unit_ready": "ui/unit_ready"}
const POOL := 24
const BUS := "World"
## Most voices one one-shot sound may use at once.
const VOICE_LIMIT := {"sfx/mg": 3, "sfx/cannon": 4, "sfx/heavy_cannon": 3, "sfx/howitzer": 3,
	"sfx/flak": 3, "sfx/missile": 3, "sfx/rocket": 3, "sfx/impact_metal": 3,
	"sfx/explosion_small": 4, "sfx/explosion_large": 3}
## Which sounds may take over a busy voice (higher wins).
const PRIORITY := {"sfx/explosion_large": 5, "sfx/howitzer": 4, "sfx/heavy_cannon": 4,
	"sfx/explosion_small": 3, "sfx/cannon": 3, "sfx/missile": 2, "sfx/rocket": 2, "sfx/flak": 2,
	"sfx/impact_metal": 1, "sfx/mg": 1}

const LOOP_VOICES := 10
const LOOP_PER_SOUND := 2
const LOOP_SCAN := 0.25
## Loop level (dB) relative to the one-shots.
const LOOP_DB := {"loops/engine_tracked": -9.0, "loops/engine_wheeled": -11.0, "loops/mech_walk": -8.0,
	"loops/rotor": -6.0, "loops/jet": -9.0, "loops/turboprop": -12.0, "loops/factory": -8.0,
	"loops/refinery": -9.0, "loops/power_plant": -13.0, "loops/harvester": -9.0, "loops/welding": -6.0}
const UNIT_LOOP := {"heavy_tank": "loops/engine_tracked", "artillery": "loops/engine_tracked",
	"harvester": "loops/engine_tracked", "constructor": "loops/engine_tracked",
	"light_tank": "loops/engine_wheeled", "aa_vehicle": "loops/engine_wheeled", "mech": "loops/mech_walk",
	"gunship": "loops/rotor", "fighter": "loops/jet", "survey": "loops/turboprop"}

var resolver: AssetResolver
var listener: AudioListener3D
var _pool: Array = []
var _ui: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _recent := {}            ## sound -> last play time (ms)
var _alert_t := -100000
var _loops: Array = []       ## loop emitters (AudioStreamPlayer3D) with metas key / sound / gain
var _scan_t := 0.0
var _hear := 60.0            ## loop hearing radius (ground distance from the focus)
var _detail := 1.0           ## close-up machinery level (fades out with zoom)
var _last_sel := {}


func _init() -> void:
	resolver = AssetResolver.shared()
	_ensure_bus()
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 12.0
		p.max_distance = 400.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.7
		p.bus = BUS
		p.set_meta("until", 0)
		add_child(p)
		_pool.append(p)
	for i in LOOP_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7.0
		p.max_distance = 220.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.7
		p.bus = BUS
		p.volume_db = -80.0
		p.set_meta("sound", "")
		p.set_meta("gain", 0.0)
		p.set_meta("want", 0.0)
		add_child(p)
		_loops.append(p)
	listener = AudioListener3D.new()
	add_child(listener)
	_ui = AudioStreamPlayer.new()
	_ui.volume_db = -6.0
	add_child(_ui)
	_ambient = AudioStreamPlayer.new()
	_ambient.volume_db = -14.0
	add_child(_ambient)
	var wind := resolver.get_audio("ambient/wind")
	if wind != null:
		_ambient.stream = _looped(wind)
		_ambient.autoplay = true


func _ready() -> void:
	listener.make_current()


static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, "Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(i, lp)


static func _looped(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s


# --- interface ---------------------------------------------------------------------

func play(ui_name: String) -> void:
	var gap := 150 if ui_name in ["ack", "ack_attack", "select"] else 60
	if ui_name == "unit_ready":
		gap = 1500
	var s := resolver.get_audio(UI_SOUND.get(ui_name, "ui/" + ui_name))
	if s == null or not is_inside_tree() or not _throttle(ui_name, gap):
		return
	_ui.stream = s
	_ui.play()


## Selection feedback: a chirp when units or structures join the selection
## (not when a selection shrinks because members died).
func selection(ids: Array) -> void:
	var added := false
	var now := {}
	for id in ids:
		now[id] = true
		if not _last_sel.has(id):
			added = true
	_last_sel = now
	if added:
		play("select")


# --- one-shots ---------------------------------------------------------------------

func play_at(sound: String, p: Vector3, volume_db: float = 0.0, min_gap_ms: int = 70) -> void:
	if not is_inside_tree() or not _throttle(sound, min_gap_ms):
		return
	var s := resolver.get_audio(sound)
	if s == null:
		return
	var pl := voice_for(sound, p)
	if pl == null:
		return
	var pitch := randf_range(0.92, 1.08)
	pl.stream = s
	pl.global_position = p
	pl.volume_db = volume_db + randf_range(-1.5, 1.0)
	pl.pitch_scale = pitch
	pl.set_meta("sound", sound)
	pl.set_meta("until", Time.get_ticks_msec() + int(s.get_length() * 1000.0 / pitch) + 20)
	pl.play()


## The pool voice a new `sound` at `p` should use, or null to skip it.
func voice_for(sound: String, p: Vector3) -> AudioStreamPlayer3D:
	var now := Time.get_ticks_msec()
	var lp := listener.global_position if listener.is_inside_tree() else Vector3.ZERO
	var same: Array = []
	var free: AudioStreamPlayer3D = null
	for pl in _pool:
		if int(pl.get_meta("until")) > now:
			if pl.get_meta("sound", "") == sound:
				same.append(pl)
		elif free == null:
			free = pl
	var d := p.distance_to(lp)
	if same.size() >= int(VOICE_LIMIT.get(sound, 3)):
		var far: AudioStreamPlayer3D = null
		for pl in same:
			if far == null or pl.global_position.distance_to(lp) > far.global_position.distance_to(lp):
				far = pl
		return far if d < far.global_position.distance_to(lp) else null
	if free != null:
		return free
	# Everything busy: take the least important, farthest voice that is not
	# more important than this sound.
	var pr := int(PRIORITY.get(sound, 1))
	var best: AudioStreamPlayer3D = null
	var best_q := 99
	var best_d := -1.0
	for pl in _pool:
		var q := int(PRIORITY.get(pl.get_meta("sound", ""), 1))
		var pd: float = pl.global_position.distance_to(lp)
		if q > pr:
			continue
		if q < best_q or (q == best_q and pd > best_d):
			best = pl
			best_q = q
			best_d = pd
	return best


func _throttle(key: String, gap_ms: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_recent.get(key, -100000)) < gap_ms:
		return false
	_recent[key] = now
	return true


# --- per-frame: listener, zoom mix, loop emitters ----------------------------------------

## Zoom 0 (closest) .. 1 (strategic) -> World bus level and low-pass cutoff,
## close-up machinery level and ambience level.
static func zoom_mix(z: float) -> Dictionary:
	var far := smoothstep(0.25, 1.0, z)
	return {"world_db": lerpf(0.0, -7.0, z), "cutoff": lerpf(18000.0, 1800.0, far),
		"detail": 1.0 - smoothstep(0.3, 0.7, z), "ambient_db": lerpf(-16.0, -9.0, z)}


## Loop of a unit type: engine / rotor / jet, or the work it is doing.
static func unit_loop(u: SimUnit) -> String:
	if u.type == "harvester" and u.h_state == SimUnit.H_HARVEST:
		return "loops/harvester"
	if u.type == "constructor" and (u.work_id >= 0 or u.work_tile.x >= 0):
		return "loops/welding"
	return UNIT_LOOP.get(u.type, "")


## Loop of a structure that is working.
static func building_loop(b: SimBuilding) -> String:
	if not b.built:
		return ""
	var powered := b.power_eff > 0.05
	match b.type:
		"factory", "airfield":
			return "loops/factory" if powered and not b.queue.is_empty() else ""
		"refinery":
			return "loops/refinery" if b.operating else ""
		"power_plant":
			return "loops/power_plant"
	return ""


## Chooses which sources get an emitter. `sources`: {key, sound, pos (Vector3),
## gain}. Returns up to `voices` of them (at most `per_sound` per sound), the
## loudest at the listener first, each with "level" (gain with distance) and
## "crowd" (sources of that sound in hearing range).
## Sources in `keep` (already heard) count half again as loud, so emitters stay
## on their vehicles instead of hopping between similar ones.
static func pick_loops(sources: Array, at: Vector3, radius: float, voices: int, per_sound: int, keep: Dictionary = {}) -> Array:
	var cand: Array = []
	var crowd := {}
	var r0 := radius * 0.3
	for s in sources:
		var p: Vector3 = s.pos
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d > radius:
			continue
		var c: Dictionary = s.duplicate()
		c.level = float(s.gain) / (1.0 + (d / r0) * (d / r0))
		c.rank = c.level * (1.5 if keep.has(s.key) else 1.0)
		cand.append(c)
		crowd[s.sound] = int(crowd.get(s.sound, 0)) + 1
	cand.sort_custom(func(a, b): return a.rank > b.rank)
	var out: Array = []
	var per := {}
	for c in cand:
		if out.size() >= voices:
			break
		if int(per.get(c.sound, 0)) >= per_sound:
			continue
		per[c.sound] = int(per.get(c.sound, 0)) + 1
		c.crowd = crowd[c.sound]
		out.append(c)
	return out


## Called by Match every frame.
func update(dt: float, m: Match) -> void:
	if m == null or m.cam == null:
		return
	var cam := m.cam
	var z := cam.zoom_t()
	var mix := zoom_mix(z)
	var bi := AudioServer.get_bus_index(BUS)
	if bi >= 0:
		AudioServer.set_bus_volume_db(bi, mix.world_db)
		var lp := AudioServer.get_bus_effect(bi, 0) as AudioEffectLowPassFilter
		if lp != null:
			lp.cutoff_hz = mix.cutoff
	_ambient.volume_db = mix.ambient_db
	_detail = mix.detail
	var focus := cam.target
	var h := clampf(cam.dist * 0.25, 4.0, 40.0)
	var basis := cam.camera.global_basis if cam.camera != null and cam.camera.is_inside_tree() else Basis()
	if listener.is_inside_tree():
		listener.global_transform = Transform3D(basis, focus + Vector3(0, h, 0))
	_hear = 24.0 + cam.dist * 0.35
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = LOOP_SCAN
		var keep := {}
		for pl in _loops:
			if _key(pl) != null and float(pl.get_meta("want")) > 0.0:
				keep[_key(pl)] = true
		_assign(pick_loops(_sources(m), focus, _hear, LOOP_VOICES, LOOP_PER_SOUND, keep))
	_fade(dt, m)


## Engines, aircraft, machinery and work the player can see near the focus.
func _sources(m: Match) -> Array:
	var out: Array = []
	if _detail <= 0.01:
		return out
	var w := m.world
	for u in w.units:
		if not u.alive or not m.view.player_sees(u):
			continue
		var snd := unit_loop(u)
		if snd == "":
			continue
		var gain := 1.0
		if snd.begins_with("loops/engine") or snd == "loops/mech_walk":
			if u.pos.distance_squared_to(u.prev_pos) < 0.0004:
				if snd == "loops/mech_walk":
					continue
				gain = 0.25   # idling
		out.append({"key": u.id, "sound": snd, "pos": _pos_of(m, u), "gain": gain})
	for b in w.buildings:
		if not b.alive or not m.view.player_sees(b):
			continue
		var snd := building_loop(b)
		if snd != "":
			out.append({"key": b.id, "sound": snd, "pos": _pos_of(m, b), "gain": 1.0 + 0.3 * b.assist_n})
	return out


func _pos_of(m: Match, e: SimEntity) -> Vector3:
	return Vector3(e.pos.x, m.view.entity_h(e.pos, e.is_air(), e.type) + 0.5, e.pos.y)


func _assign(picked: Array) -> void:
	var want := {}
	for c in picked:
		want[c.key] = c
	# Keep emitters whose source is still wanted; fade the others out.
	for pl in _loops:
		var k = _key(pl)
		if k != null and want.has(k) and want[k].sound == pl.get_meta("sound"):
			pl.set_meta("want", _level(want[k]))
			want.erase(k)
		else:
			pl.set_meta("want", 0.0)
	# New sources take silent emitters, starting at a random point of the loop
	# so two emitters of one sound never play in step.
	for k in want:
		var c: Dictionary = want[k]
		var pl := _free_loop()
		if pl == null:
			break
		var s := resolver.get_audio(c.sound)
		if s == null:
			continue
		pl.stream = _looped(s)
		pl.set_meta("key", k)
		pl.set_meta("sound", c.sound)
		pl.set_meta("gain", 0.0)
		pl.set_meta("want", _level(c))
		pl.global_position = c.pos
		pl.volume_db = -80.0
		pl.pitch_scale = randf_range(0.95, 1.05)
		pl.play(randf() * s.get_length())


func _level(c: Dictionary) -> float:
	# A crowd of one sound is a little louder, not more voices.
	return minf(1.0, float(c.gain)) * (1.0 + 0.18 * log(float(c.crowd)) / log(2.0))


## Source an emitter plays (null when free; set_meta(null) removes the meta).
static func _key(pl: Node) -> Variant:
	return pl.get_meta("key") if pl.has_meta("key") else null


func _free_loop() -> AudioStreamPlayer3D:
	for pl in _loops:
		if _key(pl) == null:
			return pl
	for pl in _loops:
		if float(pl.get_meta("want")) <= 0.0 and float(pl.get_meta("gain")) < 0.05:
			return pl
	return null


func _fade(dt: float, m: Match) -> void:
	var k := 1.0 - exp(-dt * 5.0)
	for pl in _loops:
		var key = _key(pl)
		if key == null:
			continue
		var g := lerpf(float(pl.get_meta("gain")), float(pl.get_meta("want")) * _detail, k)
		pl.set_meta("gain", g)
		if g < 0.003 and float(pl.get_meta("want")) <= 0.0:
			pl.stop()
			pl.set_meta("key", null)
			pl.set_meta("sound", "")
			continue
		pl.volume_db = float(LOOP_DB.get(pl.get_meta("sound"), -10.0)) + linear_to_db(maxf(g, 0.0001))
		var e := m.world.get_entity(int(key))
		if e != null and e.alive:
			pl.global_position = _pos_of(m, e)


# --- simulation events -----------------------------------------------------------------

func handle_event(ev: Dictionary, m: Match) -> void:
	var pl := m.player
	var fog: FogOfWar = m.world.armies[pl].fog
	match ev.type:
		"fire":
			var e := m.world.get_entity(ev.id)
			if e == null or not (m.reveal_all or e.army == pl or fog.is_visible(e.pos)):
				return
			var snd: String = WEAPON_SOUND.get(ev.kind, "sfx/cannon")
			if ev.weapon == "cannon_120" or ev.weapon == "turret_gun":
				snd = "sfx/heavy_cannon"
			var h := m.view.entity_h(e.pos, e.is_air())
			play_at(snd, Vector3(e.pos.x, h, e.pos.y), -4.0)
		"impact":
			if not (m.reveal_all or fog.is_visible(ev.pos)):
				return
			var p: Vector2 = ev.pos
			if ev.splash >= 0.5:
				play_at("sfx/explosion_small", Vector3(p.x, m.view.ground_h(p), p.y), -6.0, 90)
			elif ev.get("hit", false) and ev.kind == "cannon":
				play_at("sfx/impact_metal", Vector3(p.x, m.view.ground_h(p) + 0.5, p.y), -9.0, 120)
		"destroyed":
			var p: Vector2 = ev.pos
			if m.reveal_all or ev.army == pl or fog.is_visible(p):
				play_at("sfx/explosion_large" if ev.building or ev.type in ["heavy_tank", "mech", "harvester"] else "sfx/explosion_small",
					Vector3(p.x, m.view.ground_h(p), p.y), 2.0, 120)
		"produced":
			var u := m.world.get_entity(ev.id)
			if u != null and u.army == pl:
				play("unit_ready")
		"notify":
			if ev.army != pl:
				return
			match ev.kind:
				"attack", "loss", "power":
					var now := Time.get_ticks_msec()
					if now - _alert_t > 6000:
						_alert_t = now
						play("alert")
				"research":
					play("research")
				"discovery":
					play("discovery")
				"built":
					play("built")
