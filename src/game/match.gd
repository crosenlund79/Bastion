class_name Match
extends Node3D
## One skirmish: owns the simulation, the AI commanders and the presentation.
## The simulation advances in fixed 0.1 s ticks scaled by game speed; the
## tactical pause stops ticks while orders can still be issued (commands
## apply immediately and execute when time resumes).

signal finished(result: String)

const SPEEDS := [0.5, 1.0, 1.5, 2.0, 3.0]

var world: SimWorld
var player := 0
var ais: Array = []
var view: WorldView
var cam: CameraRig
var controller: PlayerController
var hud: Hud
var audio: GameAudio
var paused := false
var speed_i := 1
var _acc := 0.0
var _over := false
var seed := 1
var reveal_all := false
var tick_ms := 0.0          ## smoothed simulation cost per tick (HUD / perf)


func start(p_seed: int = 1, opts: Dictionary = {}) -> void:
	seed = p_seed
	world = SimWorld.create(seed)
	world.setup_start(0)
	world.setup_start(1)
	player = 0
	ais = [AICommander.new(world, 1, seed + 1)]
	if opts.get("ai_vs_ai", false):
		ais.append(AICommander.new(world, 0, seed))
	reveal_all = opts.get("reveal", false)
	_setup_presentation()
	var hq := world.hq(player)
	cam.snap(hq.pos + Vector2(4, 10), 70.0)
	hud.message("Industrial Command online. Follow the objectives (top right) or press F1 for help.", "info")


## Continues a saved match. Returns false if the save cannot be used.
func load_saved(data: Dictionary) -> bool:
	var r := SaveGame.restore(data)
	if r.is_empty():
		return false
	world = r.world
	ais = r.ais
	seed = r.seed
	var meta: Dictionary = r.meta
	player = int(meta.get("player", 0))
	reveal_all = bool(meta.get("reveal", false))
	speed_i = int(meta.get("speed_i", 1))
	_setup_presentation()
	controller.groups = meta.get("groups", {})
	hud.restore_state(meta.get("hud", {}))
	var c: Array = meta.get("cam", [])
	if c.size() == 4:
		cam.snap(Vector2(c[0], c[1]), c[2])
		cam.yaw = c[3]
	else:
		var hq := world.hq(player)
		cam.snap(hq.pos if hq != null else Vector2(world.map.w, world.map.h) * 0.5, 70.0)
	paused = true
	hud.message("Game loaded (%s). Paused — press Space to continue." % _clock_text(), "info")
	return true


func _setup_presentation() -> void:
	view = WorldView.new()
	add_child(view)
	view.reveal_all = reveal_all
	view.setup(world, player)
	cam = CameraRig.new()
	cam.terrain = view.terrain
	cam.map_size = Vector2(world.map.w, world.map.h)
	add_child(cam)
	audio = GameAudio.new()
	add_child(audio)
	hud = Hud.new()
	add_child(hud)
	controller = PlayerController.new()
	add_child(controller)
	controller.setup(self)
	controller.selection_changed.connect(func(): audio.selection(controller.selection))
	hud.setup(self)


## Writes the quicksave (or `slot`). Not possible once the match is decided.
func save(slot: String = SaveGame.QUICK) -> bool:
	if _over or world.winner >= 0:
		hud.message("The skirmish is over; nothing to save.", "error")
		return false
	var meta := {
		"player": player, "reveal": reveal_all, "speed_i": speed_i,
		"groups": controller.groups.duplicate(true),
		"cam": [cam.target.x, cam.target.z, cam.dist, cam.yaw],
		"hud": hud.save_state(),
	}
	var err := SaveGame.write(SaveGame.snapshot(world, ais, seed, meta), slot)
	if err != OK:
		hud.message("Saving failed (error %d)." % err, "error")
		return false
	hud.message("Game saved (%s game time)." % _clock_text(), "info")
	audio.play("click")
	return true


## Asks the game to reload the quicksave (the title scene rebuilds the match).
func request_load() -> void:
	if not SaveGame.exists():
		hud.message("No saved game yet (F5 saves).", "error")
		return
	finished.emit("load")


func _clock_text() -> String:
	var t := int(world.time)
	return "%02d:%02d" % [t / 60, t % 60]


func set_speed(i: int) -> void:
	speed_i = clampi(i, 0, SPEEDS.size() - 1)


func toggle_pause() -> void:
	paused = not paused


func issue(cmd: Dictionary) -> bool:
	var ok := Commands.issue(world, player, cmd)
	return ok


func _process(delta: float) -> void:
	if world == null:
		return
	if not paused and not _over:
		_acc += minf(delta, 0.1) * SPEEDS[speed_i]
		var steps := 0
		while _acc >= Defs.TICK and steps < 6:
			_acc -= Defs.TICK
			steps += 1
			_tick()
	var alpha := clampf(_acc / Defs.TICK, 0.0, 1.0) if not paused else 1.0
	view.sync(alpha, delta, cam.zoom_t())
	audio.update(delta, self)
	if world.winner >= 0 and not _over:
		_over = true
		var won := world.winner == player
		hud.game_over(won)
		audio.play("victory" if won else "defeat")


func _tick() -> void:
	var t0 := Time.get_ticks_usec()
	for ai in ais:
		ai.update(Defs.TICK)
	world.tick()
	tick_ms = lerpf(tick_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	for ev in world.drain_events():
		view.handle_event(ev, 1.0)
		hud.handle_event(ev)
		audio.handle_event(ev, self)
