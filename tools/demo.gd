extends Node
## Plays the game unattended, takes screenshots and prints pacing.
## godot --path . --fixed-fps 30 -- --demo --out=/abs/dir [--trips=1] [--shots=4] [--grant=500] [--fast=8] [--premow]

var main: Node3D
var out := "/tmp"
var trips := 1
var shots := 4
var grant := 0
var premow := false


func _ready() -> void:
	main = get_parent()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--trips="): trips = int(a.substr(8))
		if a.begins_with("--shots="): shots = int(a.substr(8))
		if a.begins_with("--grant="): grant = int(a.substr(8))
		if a.begins_with("--fast="):
			Engine.time_scale = float(a.substr(7))
			Engine.max_physics_steps_per_frame = 200
		if a == "--premow": premow = true
	_run()


## Stripes over the southern half, to see a lawn in progress.
func _mow_half() -> void:
	var lane := 0
	for x in range(-23, 24):
		if x % 2: continue
		lane += 1
		for z in range(-10, 116):
			main.lawn.cut(Vector2(x * 0.5, z * 0.1), 0.54, Vector2(0.12, -1 if lane % 2 else 1).normalized())


func wait(s: float) -> void: await get_tree().create_timer(s).timeout


func snap(file: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, file])
	print("SHOT %s fps=%d gpu=%.1fms prims=%dk" % [file, Engine.get_frames_per_second(), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _run() -> void:
	if premow: _mow_half()
	await wait(3.5)
	await snap("intro")
	main.autopilot = true
	Game.add_coins(grant)
	if grant: _spend()
	var clock := 0.0
	for t in trips:
		main.launch()
		if t == 0:
			main.mower._target = Garden.TREASURES[0].spot
			main.mower._retarget = 5.0
		var length := Game.battery_seconds()
		for s in shots:
			await wait(length / (shots + 1))
			await snap("trip%d_%d" % [t, s])
		while main.state != 3: await wait(0.2)
		clock += length
		print("TRIP %d at %.0fs: +%.0f coins, lawn %.1f%%, found %d" % [t, clock, main.trip.coins, main.lawn.progress() * 100, Game.found.size()])
		await wait(1.6)
		if t < 2 or t == trips - 1: await snap("shop%d" % t)
		_spend()
		await wait(0.3)
	print("LEVELS ", Game.levels)
	get_tree().quit()


func _spend() -> void:
	while true:
		var best := &""
		for id in Game.UPGRADES:
			if Game.can_buy(id) and (best == &"" or Game.cost(id) < Game.cost(best)): best = id
		if best == &"": return
		main._buy(best)
