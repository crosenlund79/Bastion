extends GutTest
## Operation 002 #007 through the real match scene: loop emitters follow the
## vehicles near the camera, stay within their limits, and fade out at the
## strategic zoom.

var m: Match


func before_each() -> void:
	m = Match.new()
	add_child_autofree(m)
	m.start(1, {})
	await wait_process_frames(2)


## Emitters playing a wanted source (not those fading out).
func _active() -> Array:
	return m.audio._loops.filter(func(pl): return GameAudio._key(pl) != null and float(pl.get_meta("want")) > 0.0)


func _sounding() -> Array:
	return m.audio._loops.filter(func(pl): return GameAudio._key(pl) != null)


func test_moving_army_uses_a_few_emitters_and_strategic_zoom_fades_them() -> void:
	var c := SimFixture.toward_centre(m.world, 0, 14)
	var ids: Array = []
	for i in 30:
		ids.append(m.world.spawn_unit(0, "heavy_tank" if i % 2 == 0 else "light_tank", c + Vector2((i % 6) * 1.6, (i / 6) * 1.6)).id)
	m.issue({"type": "move", "units": ids, "pos": c + Vector2(20, 0)})
	m.cam.snap(c, 20.0)
	for i in 30:
		await wait_process_frames(1)
		m._tick()
	var active := _active()
	assert_gt(active.size(), 0, "engines are heard near the camera")
	assert_true(active.size() <= GameAudio.LOOP_VOICES)
	var per := {}
	for pl in active:
		per[pl.get_meta("sound")] = int(per.get(pl.get_meta("sound"), 0)) + 1
	for s in per:
		assert_true(per[s] <= GameAudio.LOOP_PER_SOUND, s)
	assert_true(per.has("loops/engine_tracked") or per.has("loops/engine_wheeled"))
	# Strategic view: machinery fades out, the World bus is muffled.
	m.cam.snap(c, CameraRig.MAX_DIST)
	await wait_seconds(1.6)
	assert_eq(_sounding().size(), 0, "no close-up machinery at strategic zoom")
	var bi := AudioServer.get_bus_index(GameAudio.BUS)
	var lp := AudioServer.get_bus_effect(bi, 0) as AudioEffectLowPassFilter
	assert_lt(lp.cutoff_hz, 3000.0)
