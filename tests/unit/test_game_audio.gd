extends GutTest
## Operation 002 #007: audio mix rules: one-shot voice limits and priority,
## loop emitter selection, zoom mix, source mapping and sound coverage.

var audio: GameAudio


func before_each() -> void:
	audio = GameAudio.new()
	add_child_autofree(audio)


func _busy(pl: AudioStreamPlayer3D, sound: String, p: Vector3) -> void:
	pl.set_meta("sound", sound)
	pl.set_meta("until", Time.get_ticks_msec() + 60000)
	pl.global_position = p


func test_every_sound_the_mix_uses_resolves() -> void:
	var names: Array = GameAudio.WEAPON_SOUND.values() + GameAudio.UI_SOUND.values() + GameAudio.LOOP_DB.keys()
	names += ["sfx/heavy_cannon", "sfx/impact_metal", "sfx/explosion_small", "sfx/explosion_large", "ambient/wind"]
	for n in names:
		assert_not_null(audio.resolver.get_audio(n), n)
	for k in GameAudio.UNIT_LOOP:
		assert_true(GameAudio.LOOP_DB.has(GameAudio.UNIT_LOOP[k]), k)


func test_one_sound_is_limited_and_the_farthest_voice_is_replaced() -> void:
	var lim: int = GameAudio.VOICE_LIMIT["sfx/cannon"]
	for i in lim:
		_busy(audio._pool[i], "sfx/cannon", Vector3(10 + i * 10, 0, 0))
	var far: AudioStreamPlayer3D = audio._pool[lim - 1]
	assert_eq(audio.voice_for("sfx/cannon", Vector3(5, 0, 0)), far, "a nearer shot takes over the farthest")
	assert_null(audio.voice_for("sfx/cannon", Vector3(500, 0, 0)), "a farther shot is skipped")
	assert_ne(audio.voice_for("sfx/mg", Vector3(5, 0, 0)), null, "other sounds still get voices")


func test_full_pool_gives_way_only_to_more_important_sounds() -> void:
	for i in GameAudio.POOL:
		_busy(audio._pool[i], "sfx/mg" if i % 2 == 0 else "sfx/flak", Vector3(i, 0, 0))
	var v := audio.voice_for("sfx/explosion_large", Vector3(0, 0, 0))
	assert_eq(v.get_meta("sound"), "sfx/mg", "the least important kind gives way")
	assert_eq(v, audio._pool[GameAudio.POOL - 2], "the farthest of that kind")
	for i in GameAudio.POOL:
		_busy(audio._pool[i], "sfx/explosion_large", Vector3(i, 0, 0))
	assert_null(audio.voice_for("sfx/rocket", Vector3(0, 0, 0)), "nothing important is cut off")


func test_loop_picking_caps_voices_per_sound_and_counts_the_crowd() -> void:
	var src: Array = []
	for i in 60:
		src.append({"key": i, "sound": "loops/engine_tracked", "pos": Vector3(i * 0.5, 0, 0), "gain": 1.0})
	src.append({"key": 100, "sound": "loops/factory", "pos": Vector3(20, 0, 0), "gain": 1.0})
	src.append({"key": 101, "sound": "loops/rotor", "pos": Vector3(500, 0, 0), "gain": 1.0})
	var got := GameAudio.pick_loops(src, Vector3.ZERO, 60.0, GameAudio.LOOP_VOICES, GameAudio.LOOP_PER_SOUND)
	var per := {}
	for c in got:
		per[c.sound] = int(per.get(c.sound, 0)) + 1
	assert_eq(per.get("loops/engine_tracked"), GameAudio.LOOP_PER_SOUND)
	assert_eq(per.get("loops/factory"), 1)
	assert_false(per.has("loops/rotor"), "out of hearing range")
	assert_eq(got[0].key, 0, "the nearest engine first")
	assert_eq(got[0].crowd, 60)
	assert_true(got.size() <= GameAudio.LOOP_VOICES)


func test_zoom_mix_fades_machinery_and_muffles_the_strategic_view() -> void:
	var near := GameAudio.zoom_mix(0.0)
	var far := GameAudio.zoom_mix(1.0)
	assert_eq(near.detail, 1.0)
	assert_eq(far.detail, 0.0)
	assert_true(far.cutoff < near.cutoff / 5.0)
	assert_true(far.world_db < near.world_db)
	assert_true(far.ambient_db > near.ambient_db, "the wind comes up when zoomed out")


func test_units_and_structures_map_to_loops() -> void:
	var w := SimFixture.world()
	var base := SimFixture.base(w, 0)
	var h := w.spawn_unit(0, "harvester", base + Vector2(4, 4))
	h.h_state = SimUnit.H_HARVEST
	assert_eq(GameAudio.unit_loop(h), "loops/harvester")
	h.h_state = SimUnit.H_TO_REFINERY
	assert_eq(GameAudio.unit_loop(h), "loops/engine_tracked")
	var c := w.spawn_unit(0, "constructor", base + Vector2(6, 4))
	c.work_id = 5
	assert_eq(GameAudio.unit_loop(c), "loops/welding")
	assert_eq(GameAudio.unit_loop(w.spawn_unit(0, "gunship", c.pos)), "loops/rotor")
	var f := SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 12))
	f.power_eff = 1.0
	assert_eq(GameAudio.building_loop(f), "", "idle factory is quiet")
	f.queue.append("light_tank")
	assert_eq(GameAudio.building_loop(f), "loops/factory")


func test_selection_chirps_only_when_something_is_added() -> void:
	audio.selection([1, 2])
	assert_true(audio._recent.has("select"))
	audio._recent.clear()
	audio.selection([1])
	assert_false(audio._recent.has("select"), "losing members is silent")
	audio.selection([1, 3])
	assert_true(audio._recent.has("select"))
