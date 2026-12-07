class_name GameAudio
extends Node
## Plays the battle and interface sounds named by simulation events, through
## the AssetResolver (users may replace any of them in custom/audio/).
## Battle sounds are positional (heard from the camera), limited per sound
## so a large battle stays readable; interface sounds are flat.

const WEAPON_SOUND := {"mg": "sfx/mg", "cannon": "sfx/cannon", "he": "sfx/howitzer", "flak": "sfx/flak",
	"aa_missile": "sfx/missile", "rocket": "sfx/rocket"}
const UI_SOUND := {"ack": "ui/ack", "ack_attack": "ui/ack_attack", "place": "ui/place", "error": "ui/error",
	"click": "ui/click", "alert": "ui/alert", "research": "ui/research", "discovery": "ui/discovery",
	"built": "ui/built", "victory": "ui/victory", "defeat": "ui/defeat"}
const POOL := 20

var resolver: AssetResolver
var _pool: Array = []
var _next := 0
var _ui: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _recent := {}            ## sound -> last play time (ms)
var _alert_t := -100000


func _init() -> void:
	resolver = AssetResolver.shared()
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 18.0
		p.max_distance = 260.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.6
		add_child(p)
		_pool.append(p)
	_ui = AudioStreamPlayer.new()
	_ui.volume_db = -6.0
	add_child(_ui)
	_ambient = AudioStreamPlayer.new()
	_ambient.volume_db = -14.0
	add_child(_ambient)
	var wind := resolver.get_audio("ambient/wind")
	if wind != null:
		if wind is AudioStreamWAV:
			var w := wind as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = int(w.get_length() * w.mix_rate)
		elif wind is AudioStreamOggVorbis:
			(wind as AudioStreamOggVorbis).loop = true
		_ambient.stream = wind
		_ambient.autoplay = true


func play(ui_name: String) -> void:
	var s := resolver.get_audio(UI_SOUND.get(ui_name, "ui/" + ui_name))
	if s == null or not is_inside_tree() or not _throttle(ui_name, 60):
		return
	_ui.stream = s
	_ui.play()


func play_at(sound: String, p: Vector3, volume_db: float = 0.0, min_gap_ms: int = 70) -> void:
	if not is_inside_tree() or not _throttle(sound, min_gap_ms):
		return
	var s := resolver.get_audio(sound)
	if s == null:
		return
	var pl: AudioStreamPlayer3D = _pool[_next]
	_next = (_next + 1) % POOL
	pl.stream = s
	pl.global_position = p
	pl.volume_db = volume_db
	pl.pitch_scale = randf_range(0.92, 1.08)
	pl.play()


func _throttle(key: String, gap_ms: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_recent.get(key, -100000)) < gap_ms:
		return false
	_recent[key] = now
	return true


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
			if ev.splash >= 0.5 and (m.reveal_all or fog.is_visible(ev.pos)):
				var p: Vector2 = ev.pos
				play_at("sfx/explosion_small", Vector3(p.x, m.view.ground_h(p), p.y), -6.0, 90)
		"destroyed":
			var p: Vector2 = ev.pos
			if m.reveal_all or ev.army == pl or fog.is_visible(p):
				play_at("sfx/explosion_large" if ev.building or ev.type in ["heavy_tank", "mech", "harvester"] else "sfx/explosion_small",
					Vector3(p.x, m.view.ground_h(p), p.y), 2.0, 120)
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
