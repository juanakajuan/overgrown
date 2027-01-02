extends Node

var out := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if get_parent().preview: _run_standalone()
	else: _run_inplace()


func _snap(title: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))


func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"


func _press_key(code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = pressed
	Input.parse_input_event(key)


func _run_standalone() -> void:
	var save := _digest(Game.save_path)
	var settings := _digest(Settings.config_path)
	var main := get_parent()
	var menu: CanvasLayer = main.preview
	await get_tree().process_frame
	main.hud._fade.modulate.a = 0.0
	assert(not Game.persist and not Settings.persist and get_tree().paused)
	menu.progress.value = 55
	menu.upgrades[&"blades"].value = 4
	menu.battery.button_pressed = true
	menu.fly.button_pressed = true
	assert(Game.levels[&"blades"] == 4 and absf(main.lawn.progress() - 0.55) < 0.0001 and not main._won)
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	var origin: Vector3 = main.camera.position
	_press_key(KEY_E, true)
	await get_tree().create_timer(0.25).timeout
	_press_key(KEY_E, false)
	assert(main._battery == 1 and main.camera.position.y > origin.y and main.mower.ground() == main.lawn.dock)
	await get_tree().process_frame
	await _snap("front")
	_press_key(KEY_F3, true)
	await get_tree().process_frame
	assert(get_tree().paused and menu.panel.is_visible_in_tree())
	menu.lawn_choice.select(1)
	menu.lawn_choice.item_selected.emit(1)
	menu.progress.value = 100
	for slider in menu.upgrades.values(): slider.value = slider.max_value
	menu.fly.button_pressed = false
	assert(Game.orchard and main._won and main.lawn.progress() == 1 and main.buddies.size() == 3)
	assert(main.buddies[0].speed_scale == Game.buddy_scale(&"buddy_motor"))
	await get_tree().process_frame
	await _snap("menu")
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	await get_tree().create_timer(0.3).timeout
	await _snap("orchard")
	_press_key(KEY_F3, true)
	await get_tree().process_frame
	menu.lawn_choice.select(2)
	menu.lawn_choice.item_selected.emit(2)
	menu.progress.value = 100
	menu.upgrades[&"reed_cutter"].value = 3
	menu.upgrades[&"hydro_turbine"].value = 3
	assert(Game.is_pond() and main._won and main.lawn.progress() == 1 and Game.levels[&"reed_cutter"] == 3 and Game.levels[&"hydro_turbine"] == 3 and Game.pond_unlocked and main.garden.pond._lotus.visible_instance_count > 0)
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	await get_tree().create_timer(0.2).timeout
	await _snap("pond")
	_press_key(KEY_F3, true)
	await get_tree().process_frame
	menu.lawn_choice.select(3)
	menu.lawn_choice.item_selected.emit(3)
	menu.progress.value = 100
	menu.upgrades[&"vine_shears"].value = 3
	menu.upgrades[&"solar_canopy"].value = 3
	assert(Game.is_greenhouse() and main._won and main.lawn.progress() == 1 and Game.levels[&"vine_shears"] == 3 and Game.levels[&"solar_canopy"] == 3 and Game.greenhouse_unlocked and main.garden.greenhouse._heirlooms.visible_instance_count > 0)
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	await get_tree().create_timer(0.2).timeout
	await _snap("greenhouse")
	_press_key(KEY_F3, true)
	await get_tree().process_frame
	menu.lawn_choice.select(4)
	menu.lawn_choice.item_selected.emit(4)
	menu.progress.value = 100
	menu.upgrades[&"turbo_mulcher"].value = 3
	assert(Game.is_vineyard() and main._won and main.lawn.progress() == 1 and Game.levels[&"turbo_mulcher"] == 3 and Game.vineyard_unlocked and main.garden.vineyard._roses.visible_instance_count > 0 and main.garden.vineyard._bees.visible_instance_count > 0 and main.garden.vineyard._swallows.visible_instance_count > 0)
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	await get_tree().create_timer(0.2).timeout
	await _snap("vineyard")
	_press_key(KEY_F3, true)
	await get_tree().process_frame
	menu.lawn_choice.select(5)
	menu.lawn_choice.item_selected.emit(5)
	menu.progress.value = 100
	menu.upgrades[&"master_deck"].value = 4
	menu.upgrades[&"elite_buddy"].value = 3
	assert(Game.is_estate() and main._won and main.lawn.progress() == 1 and Game.levels[&"master_deck"] == 4 and Game.levels[&"elite_buddy"] == 3 and Game.estate_unlocked and main.garden.estate._roses.visible_instance_count > 0 and main.garden.estate._peacocks.visible_instance_count > 0)
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	await get_tree().create_timer(0.2).timeout
	await _snap("estate")
	await main._power_down()
	assert(main.state == main.State.DOCKED)
	menu._toggle(true)
	menu.progress.value = 0
	menu.upgrades[&"buddy"].value = 0
	menu.battery.button_pressed = false
	assert(main.state == main.State.DOCKED and main.lawn.progress() == 0 and not main._won and main.buddies.is_empty())
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	main.launch()
	await get_tree().create_timer(0.5).timeout
	assert(main._battery < 1)
	menu.season_slider.value = 2
	menu.tokens_slider.value = 5
	menu.weather_choice.select(3)
	menu._on_weather_selected(3)
	menu.golden_slider.value = 80
	assert(main.weather.state == Weather.State.RAIN and is_equal_approx(main.weather.golden_progress, 0.8))
	menu.weather_choice.select(0)
	menu._on_weather_selected(0)
	menu.golden_slider.value = -1
	var battery_before := Game.battery_seconds()
	menu.perks[&"head_start_battery"].value = 2
	assert(Game.prestige.season == 2 and Game.prestige.tokens == 5 and Game.prestige.perk_level(&"head_start_battery") == 2)
	assert(is_equal_approx(Game.battery_seconds() - battery_before, 12.0) and Game.prestige.toughness_bonus() > 0)
	menu._on_journal_fill()
	assert(Game.journal.total_progress().x == Game.journal.total_progress().y)
	menu._on_ach_all()
	assert(Game.achievements.total_progress() == Vector2i(18, 18))
	menu._on_journal_reset()
	assert(Game.journal.total_progress().x == 0)
	menu._on_ach_all()
	assert(Game.achievements.total_progress() == Vector2i(18, 18))
	menu._on_ach_reset()
	assert(Game.achievements.total_progress().x == 0)
	menu._on_ach_sample()
	assert(Game.achievements.total_progress().x == 1)
	menu.cosmetic_choices[&"paint"].select(2)
	menu.cosmetic_choices[&"paint"].item_selected.emit(2)
	menu.unlock_cosmetics.button_pressed = true
	assert(Game.cosmetics.equipped_id(&"paint") == &"orchard_red" and Game.cosmetics.unlock_all)
	assert(not menu.dirty and not Game.persist and not Settings.persist)
	assert(save == _digest(Game.save_path) and settings == _digest(Settings.config_path))
	Settings.save_settings()
	Game.reset()
	assert(save == _digest(Game.save_path) and settings == _digest(Settings.config_path))
	print("PASS standalone preview: save isolation, live rebuild, flight, battery, buddies, prestige, docking and reset")
	main._quit()


func _run_inplace() -> void:
	var save := _digest(Game.save_path)
	var settings := _digest(Settings.config_path)
	var main := get_parent()
	await get_tree().process_frame
	main.launch()
	_press_key(KEY_W, true)
	await get_tree().create_timer(0.8).timeout
	_press_key(KEY_W, false)
	await get_tree().process_frame
	_press_key(KEY_F3, true)
	_press_key(KEY_F3, false)
	await get_tree().process_frame
	var menu: CanvasLayer = main.preview
	var pos_before: Vector2 = main.mower.ground()
	var coins_before := Game.coins
	var cells_before: int = main.lawn.cut_cells
	var bat_before: float = main._battery
	var blades_before: int = Game.levels[&"blades"]
	var buddies_before: int = main.buddies.size()
	var test_blades := 4 if blades_before != 4 else 2
	var test_buddies := 2 if buddies_before != 2 else 0
	assert(main.state == main.State.MOWING and cells_before > 0 and bat_before < 1.0)
	assert(menu != null and not menu.standalone and not menu.dirty and get_tree().paused and Game.persist and Settings.persist)
	menu.upgrades[&"blades"].value = test_blades
	assert(Game.levels[&"blades"] == test_blades and menu.dirty and not Game.persist and not Settings.persist)
	assert(main.mower.ground().is_equal_approx(pos_before))
	menu.upgrades[&"buddy"].value = test_buddies
	assert(main.buddies.size() == test_buddies)
	var season_before := Game.prestige.season
	var harvest_before := Game.prestige.perk_level(&"harvest_multiplier")
	var journal_before := Game.journal.total_progress().x
	var ach_before := Game.achievements.total_progress().x
	var weather_override_before: int = main.weather.override_state
	var golden_override_before: float = main.weather.golden_override
	var test_season := 3 if season_before != 3 else 2
	var test_harvest := 2 if harvest_before != 2 else 1
	menu.season_slider.value = test_season
	menu.perks[&"harvest_multiplier"].value = test_harvest
	menu._on_journal_fill()
	assert(Game.journal.total_progress().x == Game.journal.total_progress().y)
	menu._on_ach_all()
	assert(Game.achievements.total_progress() == Vector2i(18, 18))
	menu.weather_choice.select(2)
	menu._on_weather_selected(2)
	menu.golden_slider.value = 75
	assert(main.weather.state == Weather.State.DEW and is_equal_approx(main.weather.golden_progress, 0.75))
	assert(Game.prestige.season == test_season and Game.prestige.perk_level(&"harvest_multiplier") == test_harvest and menu.dirty and Game.prestige.toughness_bonus() > 0 and Game.prestige.harvest_coin_multiplier() > 1.0)
	var paint_before := Game.cosmetics.equipped_id(&"paint")
	menu.cosmetic_choices[&"paint"].select(3)
	menu.cosmetic_choices[&"paint"].item_selected.emit(3)
	menu.unlock_cosmetics.button_pressed = true
	assert(Game.cosmetics.equipped_id(&"paint") == &"pond_teal" and Game.cosmetics.unlock_all)
	menu.battery.button_pressed = true
	assert(main._battery == 1.0)
	_press_key(KEY_ESCAPE, true)
	_press_key(KEY_ESCAPE, false)
	Input.flush_buffered_events()
	assert(not get_tree().paused and main.state == main.State.MOWING and main.mower.ground().is_equal_approx(pos_before))
	await get_tree().create_timer(0.4).timeout
	assert(main._battery == 1.0 and menu.badge.visible)
	Settings.save_settings()
	_press_key(KEY_F3, true)
	_press_key(KEY_F3, false)
	await get_tree().process_frame
	assert(get_tree().paused and menu.panel.is_visible_in_tree())
	menu._restore_run()
	assert(not get_tree().paused and not menu.dirty and Game.persist and Settings.persist)
	assert(Game.levels[&"blades"] == blades_before and main.buddies.size() == buddies_before and not menu.badge.visible)
	assert(Game.prestige.season == season_before and Game.prestige.perk_level(&"harvest_multiplier") == harvest_before and Game.prestige.tokens == 0 and not Game.prestige.has_any_perk())
	assert(Game.journal.total_progress().x == journal_before)
	assert(Game.achievements.total_progress().x == ach_before)
	assert(Game.cosmetics.equipped_id(&"paint") == paint_before and not Game.cosmetics.unlock_all)
	assert(main.weather.override_state == weather_override_before and is_equal_approx(main.weather.golden_override, golden_override_before))
	assert(main.mower.ground().is_equal_approx(pos_before) and is_equal_approx(Game.coins, coins_before))
	assert(main.lawn.cut_cells == cells_before and is_equal_approx(main._battery, bat_before))
	assert(save == _digest(Game.save_path) and settings == _digest(Settings.config_path))
	print("PASS in-place F3: live edits, no restart, save isolation and restore run")
	main._quit()
