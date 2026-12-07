extends GutTest
## AssetResolver contract (assets/README.md): override precedence, missing
## and invalid fallback, supported formats (PNG; OGG and WAV), override-root
## selection, caching, and template coverage of every icon and sound used.

var _root: String


func before_each() -> void:
	_root = OS.get_user_data_dir().path_join("test_overrides_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_root.path_join("graphics/icons"))
	DirAccess.make_dir_recursive_absolute(_root.path_join("audio/ui"))


func after_each() -> void:
	_rm(_root)


func _rm(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for s in d.get_directories():
		_rm(path.path_join(s))
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(path)


func _png(rel: String, size: Vector2i) -> void:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color.MAGENTA)
	img.save_png(_root.path_join(rel))


func _bytes(rel: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(_root.path_join(rel), FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func test_png_override_takes_precedence() -> void:
	_png("graphics/icons/light_tank.png", Vector2i(33, 17))
	var r := AssetResolver.new(_root)
	assert_eq(r.get_texture("icons/light_tank").get_size(), Vector2(33, 17))
	assert_true(r.has_override("icons/light_tank"))


func test_missing_override_uses_template() -> void:
	var t := AssetResolver.new(_root).get_texture("icons/light_tank")
	assert_not_null(t)
	assert_eq(t.resource_path, "res://assets/graphics/icons/template_light_tank.png")


func test_invalid_png_falls_back_with_warning() -> void:
	_bytes("graphics/icons/light_tank.png", "not an image".to_utf8_buffer())
	var t := AssetResolver.new(_root).get_texture("icons/light_tank")
	assert_eq(t.resource_path, "res://assets/graphics/icons/template_light_tank.png")
	assert_push_warning_count(1)


func test_unsupported_extension_ignored() -> void:
	_png("graphics/icons/light_tank.jpg", Vector2i(8, 8))
	var t := AssetResolver.new(_root).get_texture("icons/light_tank")
	assert_eq(t.resource_path, "res://assets/graphics/icons/template_light_tank.png")


func test_ogg_and_wav_overrides() -> void:
	_bytes("audio/ui/ack.ogg", FileAccess.get_file_as_bytes("res://tests/support/fixtures/tone.ogg"))
	_bytes("audio/ui/error.wav", FileAccess.get_file_as_bytes("res://tests/support/fixtures/tone.wav"))
	var r := AssetResolver.new(_root)
	assert_true(r.get_audio("ui/ack") is AudioStreamOggVorbis)
	assert_true(r.has_audio_override("ui/ack"))
	assert_true(r.get_audio("ui/error") is AudioStreamWAV)
	assert_true(r.has_audio_override("ui/error"))


func test_invalid_audio_falls_back() -> void:
	_bytes("audio/ui/ack.ogg", "junk".to_utf8_buffer())
	var r := AssetResolver.new(_root)
	var s := r.get_audio("ui/ack")
	assert_not_null(s)
	assert_eq(s.resource_path, "res://assets/audio/ui/template_ack.wav")
	assert_false(r.has_audio_override("ui/ack"))
	assert_push_warning_count(1)


func test_results_cached_for_session() -> void:
	var r := AssetResolver.new(_root)
	var a := r.get_texture("icons/light_tank")
	_png("graphics/icons/light_tank.png", Vector2i(5, 5))
	assert_eq(r.get_texture("icons/light_tank"), a, "changes apply after restart")


func test_override_root_selection() -> void:
	assert_eq(AssetResolver.compute_override_root(true, "/games/bastion/Bastion.exe", "/proj/custom"), "/proj/custom")
	assert_eq(AssetResolver.compute_override_root(false, "/games/bastion/Bastion.x86_64", "/proj/custom"), "/games/bastion/custom")


func test_every_icon_and_sound_has_a_template() -> void:
	for t in Defs.UNITS.keys() + Defs.BUILDINGS.keys():
		assert_true(ResourceLoader.exists(AssetResolver.fallback_path("icons/" + t)), "icon " + t)
	for k in GameAudio.UI_SOUND:
		assert_ne(AssetResolver.audio_fallback_path(GameAudio.UI_SOUND[k]), "", "sound " + k)
	for k in GameAudio.WEAPON_SOUND:
		assert_ne(AssetResolver.audio_fallback_path(GameAudio.WEAPON_SOUND[k]), "", "sound " + k)
	for s in ["sfx/heavy_cannon", "sfx/explosion_small", "sfx/explosion_large", "ambient/wind"]:
		assert_ne(AssetResolver.audio_fallback_path(s), "", s)
