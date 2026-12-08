extends GutTest
## KeyboardMode settings: persisted, clamped, off by default.

const SETTINGS := "user://test_keyboard_settings.cfg"


func before_each() -> void:
	KeyboardMode.path = SETTINGS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func after_each() -> void:
	KeyboardMode.enabled = false
	KeyboardMode.sensitivity = 1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	KeyboardMode.path = "user://settings.cfg"


func test_off_by_default_without_a_settings_file() -> void:
	KeyboardMode.enabled = false
	KeyboardMode.load_settings()
	assert_false(KeyboardMode.enabled)
	assert_eq(KeyboardMode.sensitivity, 1.0)


func test_settings_persist_and_sensitivity_is_clamped() -> void:
	KeyboardMode.set_enabled(true)
	KeyboardMode.set_sensitivity(9.0)
	assert_eq(KeyboardMode.sensitivity, KeyboardMode.SENS_MAX)
	KeyboardMode.enabled = false
	KeyboardMode.sensitivity = 1.0
	KeyboardMode.load_settings()
	assert_true(KeyboardMode.enabled, "enabled survives a restart")
	assert_eq(KeyboardMode.sensitivity, KeyboardMode.SENS_MAX)
	KeyboardMode.set_sensitivity(0.0)
	assert_eq(KeyboardMode.sensitivity, KeyboardMode.SENS_MIN)
