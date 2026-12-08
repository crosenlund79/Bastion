class_name CameraRig
extends Node3D
## RTS camera: orbits a ground target. Zoom runs from close inspection of a
## single vehicle to a strategic view of the whole battlefield, tilting
## towards top-down as it rises. Pans with arrow keys / screen edges / middle drag,
## rotates with Q / E or Alt + middle drag. Picks ground points by ray march.

const MIN_DIST := 7.0
const MAX_DIST := 330.0

var camera: Camera3D
var terrain: TerrainView
var target := Vector3(128, 0, 128)
var yaw := deg_to_rad(-35.0)
var dist := 60.0
var _want_dist := 60.0
var _want_target := Vector3.ZERO
var edge_pan := true
## Keyboard-only test mode: no edge pan, Q is not rotate (it is the secondary
## action), Ctrl+arrows rotate and zoom, Page Up / Page Down zoom, and the
## keys pause while an interface element has keyboard focus.
var keyboard := false
var key_sens := 1.0
var map_size := Vector2(256, 256)
var _dragging := false
var _rotating := false


func _init() -> void:
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.near = 0.3
	camera.far = 2000.0
	add_child(camera)
	_want_dist = dist
	_want_target = target


func _ready() -> void:
	camera.current = true
	_apply()


func focus(p: Vector2, d: float = -1.0) -> void:
	_want_target = Vector3(p.x, 0, p.y)
	if d > 0.0:
		_want_dist = d


func snap(p: Vector2, d: float = -1.0) -> void:
	focus(p, d)
	target = _want_target
	if d > 0.0:
		dist = d
	_apply()


## 0 (closest) .. 1 (strategic).
func zoom_t() -> float:
	return clampf((dist - MIN_DIST) / (MAX_DIST - MIN_DIST), 0.0, 1.0)


func pitch() -> float:
	return deg_to_rad(lerpf(48.0, 78.0, pow(zoom_t(), 0.6)))


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var speed := (14.0 + dist * 0.9) * dt
	var mv := Vector2.ZERO
	if keyboard:
		mv = _keyboard_look(dt)
	elif not _text_focus():
		# Arrow keys only: letter keys are unit commands (A attack-move, S stop).
		if Input.is_key_pressed(KEY_UP):
			mv.y -= 1
		if Input.is_key_pressed(KEY_DOWN):
			mv.y += 1
		if Input.is_key_pressed(KEY_LEFT):
			mv.x -= 1
		if Input.is_key_pressed(KEY_RIGHT):
			mv.x += 1
		if Input.is_key_pressed(KEY_Q):
			yaw -= 1.6 * dt
		if Input.is_key_pressed(KEY_E):
			yaw += 1.6 * dt
	if edge_pan and not keyboard and DisplayServer.window_is_focused():
		var vp := get_viewport()
		var m := vp.get_mouse_position()
		var s := vp.get_visible_rect().size
		if m.x >= 0 and m.y >= 0 and m.x <= s.x and m.y <= s.y:
			if m.x < 4:
				mv.x -= 1
			elif m.x > s.x - 5:
				mv.x += 1
			if m.y < 4:
				mv.y -= 1
			elif m.y > s.y - 5:
				mv.y += 1
	if mv != Vector2.ZERO:
		var fwd := Vector2(sin(yaw), -cos(yaw)) * -1.0
		fwd = Vector2(-sin(yaw), -cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		var d := (right * mv.x - fwd * mv.y).normalized() * speed * (key_sens if keyboard else 1.0)
		_want_target += Vector3(d.x, 0, d.y)
	_want_target.x = clampf(_want_target.x, 0.0, map_size.x)
	_want_target.z = clampf(_want_target.z, 0.0, map_size.y)
	var k := 1.0 - exp(-dt * 12.0)
	target = target.lerp(_want_target, k)
	dist = lerpf(dist, _want_dist, 1.0 - exp(-dt * 10.0))
	_apply()


## Keyboard-only test mode: arrows move the aim point (the camera target at
## the screen centre); Ctrl+Left/Right rotate, Ctrl+Up/Down and Page Up/Down
## zoom; E still rotates. Held keys move smoothly, scaled by the sensitivity.
## Nothing moves while an interface element has focus (arrows navigate it).
func _keyboard_look(dt: float) -> Vector2:
	var mv := Vector2.ZERO
	if get_viewport().gui_get_focus_owner() != null:
		return mv
	var ctrl := Input.is_key_pressed(KEY_CTRL)
	var up := Input.is_key_pressed(KEY_UP)
	var down := Input.is_key_pressed(KEY_DOWN)
	var left := Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_RIGHT)
	var zoom := 0.0
	if ctrl:
		if left:
			yaw -= 1.6 * dt * key_sens
		if right:
			yaw += 1.6 * dt * key_sens
		zoom = (1.0 if down else 0.0) - (1.0 if up else 0.0)
	else:
		mv = Vector2((1.0 if right else 0.0) - (1.0 if left else 0.0), (1.0 if down else 0.0) - (1.0 if up else 0.0))
	if Input.is_key_pressed(KEY_E):
		yaw += 1.6 * dt * key_sens
	if Input.is_key_pressed(KEY_PAGEUP):
		zoom -= 1.0
	if Input.is_key_pressed(KEY_PAGEDOWN):
		zoom += 1.0
	if zoom != 0.0:
		_want_dist = clampf(_want_dist * pow(2.2, zoom * dt * key_sens), MIN_DIST, MAX_DIST)
	return mv


func _text_focus() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _apply() -> void:
	var ground := 0.0
	if terrain != null:
		ground = terrain.smooth_at(Vector2(target.x, target.z))
	target.y = lerpf(target.y, ground, 0.2) if absf(target.y - ground) < 6.0 else ground
	var p := pitch()
	var off := Vector3(sin(yaw) * cos(p), sin(p), cos(yaw) * cos(p)) * dist
	camera.transform = Transform3D(Basis.looking_at(-off, Vector3.UP), target + off)
	# Shadows reach further when zoomed out (they matter less there).
	camera.far = 600.0 + dist * 3.0


func handle_input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 1.0 / 1.18)
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 1.18)
			return true
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed and not mb.alt_pressed
			_rotating = mb.pressed and mb.alt_pressed
			return true
	if ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _rotating:
			yaw -= mm.relative.x * 0.006
			return true
		if _dragging:
			var scale := dist * 0.0022
			var right := Vector2(cos(yaw), -sin(yaw))
			var fwd := Vector2(-sin(yaw), -cos(yaw))
			var d := (-right * mm.relative.x + fwd * mm.relative.y) * scale
			_want_target += Vector3(d.x, 0, d.y)
			target += Vector3(d.x, 0, d.y)
			return true
	return false


func _zoom_at(screen: Vector2, factor: float) -> void:
	var before = ground_point(screen)
	_want_dist = clampf(_want_dist * factor, MIN_DIST, MAX_DIST)
	# Zoom towards the cursor when zooming in.
	if factor < 1.0 and before != null:
		var g: Vector3 = before
		_want_target = _want_target.lerp(Vector3(g.x, 0, g.z), 0.18)


## Ground point under a screen position (null if none), by marching the ray
## against the terrain heightfield.
func ground_point(screen: Vector2):
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if dir.y >= -0.001:
		return null
	var t := 0.0
	var step := 0.5
	var max_t := 3000.0
	# Start near the top of the terrain.
	var top := 6.0 * Defs.LEVEL_H
	if from.y > top:
		t = (from.y - top) / -dir.y
	var prev := from + dir * t
	while t < max_t:
		var p := from + dir * t
		var h := terrain.height_at(Vector2(p.x, p.z)) if terrain != null else 0.0
		if p.y <= h:
			# refine
			var lo := t - step
			var hi := t
			for i in 6:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= (terrain.height_at(Vector2(q.x, q.z)) if terrain != null else 0.0):
					hi = mid
				else:
					lo = mid
			var r := from + dir * hi
			return Vector3(clampf(r.x, 0, map_size.x - 0.01), r.y, clampf(r.z, 0, map_size.y - 0.01))
		prev = p
		t += step
		if p.y < -5.0:
			break
	return null


func unproject(p: Vector3) -> Vector2:
	return camera.unproject_position(p)


func is_behind(p: Vector3) -> bool:
	return camera.is_position_behind(p)
