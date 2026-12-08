class_name KeyboardMode
extends RefCounted
## Keyboard-only test mode: a development and playtesting utility for
## sessions where the mouse cannot be captured (for example a cloud PC in a
## browser). When enabled, the battlefield ignores the mouse: the aim point is
## the fixed centre of the screen (the camera moves, nothing else does), F and
## Q act as the primary and secondary buttons there, and Tab / Shift+Tab /
## Enter / Esc drive the interface. The standard controls are unchanged while
## the mode is off. The setting and the keyboard look sensitivity persist in
## user://settings.cfg. Layout: docs/CONTROLS.md.

const SENS_MIN := 0.25
const SENS_MAX := 3.0
const SENS_STEP := 0.25

static var enabled := false
static var sensitivity := 1.0
## Settings file; tests point this elsewhere so they never touch the player's settings.
static var path := "user://settings.cfg"


static func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	enabled = bool(cf.get_value("keyboard_test_mode", "enabled", false))
	sensitivity = clampf(float(cf.get_value("keyboard_test_mode", "sensitivity", 1.0)), SENS_MIN, SENS_MAX)


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(path)   # keep any other sections
	cf.set_value("keyboard_test_mode", "enabled", enabled)
	cf.set_value("keyboard_test_mode", "sensitivity", sensitivity)
	cf.save(path)


static func set_enabled(on: bool) -> void:
	enabled = on
	save_settings()


static func set_sensitivity(s: float) -> void:
	sensitivity = clampf(snappedf(s, 0.05), SENS_MIN, SENS_MAX)
	save_settings()
