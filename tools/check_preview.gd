extends Node

var out := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	_run()


func _snap(title: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))


func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"


func _run() -> void:
	var save := _digest(Game.save_path)
	var settings := _digest(Settings.config_path)
	var main := get_parent()
	var menu: CanvasLayer = main.preview
	await get_tree().create_timer(2.5).timeout
	assert(not Game.persist and not Settings.persist and get_tree().paused)
	menu.progress.value = 55
	menu.upgrades[&"blades"].value = 4
	menu.battery.button_pressed = true
	menu.fly.button_pressed = true
	menu._apply()
	assert(absf(main.lawn.progress() - 0.55) < 0.0001 and not main._won)
	var origin: Vector3 = main.camera.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().create_timer(1.0).timeout
	key.pressed = false
	Input.parse_input_event(key)
	assert(main._battery == 1 and main.camera.position.y > origin.y and main.mower.ground() == main.lawn.dock)
	await get_tree().create_timer(2.0).timeout
	await _snap("front")
	var reopen := InputEventKey.new()
	reopen.physical_keycode = KEY_F3
	reopen.pressed = true
	Input.parse_input_event(reopen)
	await get_tree().process_frame
	assert(get_tree().paused and menu.panel.is_visible_in_tree())
	menu.lawn_choice.selected = 1
	menu.progress.value = 100
	for slider in menu.upgrades.values(): slider.value = slider.max_value
	menu.fly.button_pressed = false
	await get_tree().create_timer(0.25).timeout
	await _snap("menu")
	menu._apply()
	assert(Game.orchard and main._won and main.lawn.progress() == 1 and main.buddies.size() == 2)
	assert(main.buddies[0].speed_scale == Game.buddy_scale(&"buddy_motor"))
	await get_tree().create_timer(4.5).timeout
	await _snap("orchard")
	await main._power_down()
	assert(main.state == main.State.DOCKED)
	menu._toggle(true)
	menu.progress.value = 0
	menu.upgrades[&"buddy"].value = 0
	menu.battery.button_pressed = false
	menu._apply()
	assert(main.lawn.progress() == 0 and not main._won and main.buddies.is_empty())
	await get_tree().create_timer(0.5).timeout
	assert(main._battery < 1)
	Settings.save_settings()
	Game.reset()
	assert(save == _digest(Game.save_path) and settings == _digest(Settings.config_path))
	print("PASS save isolation, preview rebuild, flight, battery, buddies, docking and reset")
	main._quit()
