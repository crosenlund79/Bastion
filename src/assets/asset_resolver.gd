class_name AssetResolver
extends RefCounted
## Single entry point for replaceable graphics and audio (contract:
## assets/README.md). Adapted from VoxelRacing's resolver.
##
## A logical name such as "icons/heavy_tank" resolves to:
##   1. user override   <override_root>/graphics/icons/heavy_tank.png
##   2. packaged fallback res://assets/graphics/icons/template_heavy_tank.png
## Audio works the same way: <override_root>/audio/<name>.ogg or .wav, else
## res://assets/audio/<dir>/template_<file>.wav. Missing or invalid overrides
## fall back (invalid ones with a warning). Results are cached for the
## session: override changes take effect after a game restart.

const GRAPHICS_DIR := "graphics"
const AUDIO_DIR := "audio"
const FALLBACK_ROOT := "res://assets/graphics"
const AUDIO_FALLBACK_ROOT := "res://assets/audio"
const GRAPHICS_EXTENSIONS: Array[String] = ["png"]
## OGG Vorbis and WAV both load at runtime in Godot 4.7 (load_from_buffer).
const AUDIO_EXTENSIONS: Array[String] = ["ogg", "wav"]

var override_root: String
var _tex := {}
var _overridden := {}
var _audio := {}
static var _shared: AssetResolver


func _init(p_override_root: String = "") -> void:
	if p_override_root.is_empty():
		override_root = compute_override_root(OS.has_feature("editor") or not OS.has_feature("template"),
			OS.get_executable_path(), ProjectSettings.globalize_path("res://custom"))
	else:
		override_root = p_override_root


static func shared() -> AssetResolver:
	if _shared == null:
		_shared = AssetResolver.new()
	return _shared


## Development (editor or running from the project): the project's custom/
## folder. Exported game: custom/ next to the executable.
static func compute_override_root(is_dev: bool, executable_path: String, project_custom_dir: String) -> String:
	if is_dev:
		return project_custom_dir
	return executable_path.get_base_dir().path_join("custom")


func override_path(logical_name: String, extension: String = "png") -> String:
	return override_root.path_join(GRAPHICS_DIR).path_join(logical_name + "." + extension)


func audio_override_path(logical_name: String, extension: String) -> String:
	return override_root.path_join(AUDIO_DIR).path_join(logical_name + "." + extension)


static func fallback_path(logical_name: String) -> String:
	return _template(FALLBACK_ROOT, logical_name, "png")


static func audio_fallback_path(logical_name: String) -> String:
	for ext in AUDIO_EXTENSIONS:
		var p := _template(AUDIO_FALLBACK_ROOT, logical_name, ext)
		if ResourceLoader.exists(p):
			return p
	return ""


static func _template(root: String, logical_name: String, ext: String) -> String:
	var dir := logical_name.get_base_dir()
	var file := "template_" + logical_name.get_file() + "." + ext
	return root.path_join(dir).path_join(file) if not dir.is_empty() else root.path_join(file)


func get_texture(logical_name: String) -> Texture2D:
	if _tex.has(logical_name):
		return _tex[logical_name]
	var t := _load_override(logical_name)
	if t != null:
		_overridden[logical_name] = true
	else:
		var p := fallback_path(logical_name)
		if ResourceLoader.exists(p):
			t = load(p) as Texture2D
		else:
			push_warning("AssetResolver: no template for '%s'." % logical_name)
	_tex[logical_name] = t
	return t


func has_override(logical_name: String) -> bool:
	get_texture(logical_name)
	return _overridden.has(logical_name)


func _load_override(logical_name: String) -> Texture2D:
	for ext in GRAPHICS_EXTENSIONS:
		var path := override_path(logical_name, ext)
		if not FileAccess.file_exists(path):
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		var err := ERR_FILE_CORRUPT
		if bytes.size() >= 8 and bytes.slice(0, 8) == PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]):
			err = img.load_png_from_buffer(bytes)
		if err != OK or img.is_empty():
			push_warning("AssetResolver: invalid override '%s'; using the template." % path)
			continue
		print_verbose("AssetResolver: override '%s'" % path)
		return ImageTexture.create_from_image(img)
	return null


func get_audio(logical_name: String) -> AudioStream:
	if _audio.has(logical_name):
		return _audio[logical_name]
	var s: AudioStream = null
	for ext in AUDIO_EXTENSIONS:
		var path := audio_override_path(logical_name, ext)
		if not FileAccess.file_exists(path):
			continue
		s = stream_from_bytes(FileAccess.get_file_as_bytes(path), ext)
		if s != null:
			_overridden["audio:" + logical_name] = true
			print_verbose("AssetResolver: audio override '%s'" % path)
			break
		push_warning("AssetResolver: invalid audio override '%s'; using the template." % path)
	if s == null:
		var p := audio_fallback_path(logical_name)
		if not p.is_empty():
			s = load(p) as AudioStream
	_audio[logical_name] = s
	return s


func has_audio_override(logical_name: String) -> bool:
	get_audio(logical_name)
	return _overridden.has("audio:" + logical_name)


## A runtime-decoded stream (null when the bytes are not that format).
static func stream_from_bytes(bytes: PackedByteArray, extension: String) -> AudioStream:
	var s: AudioStream = null
	if extension == "ogg" and bytes.size() > 4 and bytes.slice(0, 4).get_string_from_ascii() == "OggS":
		s = AudioStreamOggVorbis.load_from_buffer(bytes)
	elif extension == "wav" and bytes.size() > 12 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" \
			and bytes.slice(8, 12).get_string_from_ascii() == "WAVE":
		s = AudioStreamWAV.load_from_buffer(bytes)
	if s == null or s.get_length() <= 0.0:
		return null
	return s
