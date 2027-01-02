extends Node
## Plays the first trip with real input events and checks what a player would notice.
## Run it with tools/check.sh

var main: Node3D
var failed := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()
	_run()


func expect(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok: failed += 1


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func click(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = get_window().get_final_transform() * at
	e.global_position = e.position
	e.pressed = down
	Input.parse_input_event(e)


func joy_btn(btn: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func joy_axis(axis: JoyAxis, val: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = val
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func wait(s: float) -> void: await get_tree().create_timer(s).timeout


func _check_front_obstacles() -> void:
	var lawn: Lawn = main.lawn
	var player: Mower = main.mower
	var saved_pos := player.ground()
	var saved_heading := player._heading
	var saved_want := player.want
	# Unfound chest shelf at (1.75, 10.6) must be drivable (no phantom obstacle).
	var chest_spot := Vector2(1.75, 10.6)
	expect("chest not yet found before obstacle check", &"chest" not in Game.found)
	player.place(Vector2(0.8, 10.6), -PI * 0.5)
	player.want = Vector2.RIGHT
	var min_chest_dist := INF
	for i in 60:
		player._physics_process(1.0 / 60)
		min_chest_dist = minf(min_chest_dist, player.ground().distance_to(chest_spot))
	expect("previously blocked chest spot is drivable before chest is found (min_d=%.2f)" % min_chest_dist, min_chest_dist < 0.25 and player.ground().x > 1.85)
	# Bucket next to barrel at (11.2, 8.6) must block the mower.
	var bucket := Vector2(11.2, 8.6)
	var bucket_gap := 0.32 * 0.86 + Mower.BODY_RADIUS * 0.8
	player.place(Vector2(10.2, 8.6), -PI * 0.5)
	player.want = Vector2.RIGHT
	for i in 60:
		player._physics_process(1.0 / 60)
	expect("bucket next to barrel blocks the mower (d=%.2f >= %.2f)" % [player.ground().distance_to(bucket), bucket_gap - 0.02], player.ground().distance_to(bucket) >= bucket_gap - 0.02)
	# SW mossy rock at (-9.9, 11.2) must also block the mower.
	var sw_rock := Vector2(-9.9, 11.2)
	var rock_gap := 0.58 * 0.86 + Mower.BODY_RADIUS * 0.8
	player.place(Vector2(-8.7, 11.2), PI * 0.5)
	player.want = Vector2.LEFT
	for i in 60:
		player._physics_process(1.0 / 60)
	expect("SW mossy rock blocks the mower (d=%.2f >= %.2f)" % [player.ground().distance_to(sw_rock), rock_gap - 0.02], player.ground().distance_to(sw_rock) >= rock_gap - 0.02)
	# Once the chest is found, its shelf obstacle engages cleanly.
	lawn.add_treasure_obstacle(&"chest")
	var chest_gap := 0.46 * 0.86 + Mower.BODY_RADIUS * 0.8
	player.place(Vector2(0.8, 10.6), -PI * 0.5)
	player.want = Vector2.RIGHT
	for i in 60:
		player._physics_process(1.0 / 60)
	expect("chest shelf blocks the mower once chest is found (d=%.2f >= %.2f)" % [player.ground().distance_to(chest_spot), chest_gap - 0.02], player.ground().distance_to(chest_spot) >= chest_gap - 0.02)
	lawn.obstacles.erase(Lawn.TREASURE_OBSTACLES[&"chest"])
	player.place(saved_pos, saved_heading)
	player.want = saved_want


func _check_routes() -> void:
	var lawn: Lawn = main.lawn
	var player: Mower = main.mower
	var start := Vector2(-6, -9)
	var cut := lawn.cut(start, 0.25, Vector2.UP)
	expect("gold pays only on fresh cuts", cut.z > 0 and is_equal_approx(cut.z, cut.x) and lawn.cut(start, 0.25, Vector2.UP).z == 0)
	var centers := lawn.routes.piles.keys()
	var first: Vector2 = centers[0]
	player.place(first + Vector2.DOWN * 0.7, 0)
	player.want = Vector2.UP
	for i in 30: player._physics_process(1.0 / 60)
	expect("brush blocks the starter mower", player.ground().distance_to(first) >= 0.67 and lawn.routes.piles.has(first))
	for i in 60: player._physics_process(1.0 / 60)
	expect("pushing clears a passage", not lawn.routes.piles.has(first) and player.ground().distance_to(first) < 0.5)
	Game.save_game(lawn.cut_data)
	var restored := Lawn.new()
	restored.cut_data = Game.load_game()
	restored.routes.setup(restored)
	expect("cleared brush stays gone after reload", not restored.routes.piles.has(first) and restored.routes.piles.has(centers[1]))
	restored.routes.free()
	restored.free()
	Game.buy(&"sharp")
	player.place(centers[1] + Vector2.DOWN * 0.68, 0)
	player._physics_process(1.0 / 60)
	expect("brush cutter clears on contact", not lawn.routes.piles.has(centers[1]))
	Game.buy(&"mulch")
	player.gold_area = 1.0
	var before := Game.coins
	main._on_mowed(1.0, 0.0, player)
	expect("collector doubles the golden bonus", is_equal_approx(Game.coins - before, (8.0 * Game.coin_multiplier() + 16.0) * (1.0 + main.flow) * main.weather.coin_multiplier()))


func _run() -> void:
	expect("vsync defaults to off", Settings.get_value(&"vsync") == false)
	expect("master volume defaults to 50%", Settings.get_value(&"master_volume") == 50 and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)))
	expect("camera shake defaults to 100%", Settings.get_value(&"camera_shake") == 100)
	await wait(1.0)
	key(KEY_SPACE, true); key(KEY_SPACE, false)
	await wait(0.1)
	expect("any key starts the first trip", main.state == main.State.MOWING)
	var from: Vector2 = main.mower.ground()
	key(KEY_W, true)
	await wait(4.0)
	key(KEY_W, false)
	expect("W drives up the screen", main.mower.ground().y < from.y - 2.0)
	expect("driving cuts grass and pays", main.lawn.cut_cells > 0 and Game.coins > 0)
	print("      drove through x=%.2f" % main.mower.ground().x)
	expect("the gnome is straight ahead of the start", &"gnome" in Game.found)
	from = main.mower.ground()
	click(get_viewport().get_visible_rect().size * Vector2(0.9, 0.5), true)
	await wait(1.5)
	click(Vector2.ZERO, false)
	expect("holding the mouse drives toward it", main.mower.ground().x > from.x + 0.8)
	key(KEY_R, true); key(KEY_R, false)
	await wait(2.6)
	expect("the trip ends at the dock", main.state == main.State.DOCKED and main.mower.ground() == Lawn.DOCK)
	Game.add_coins(5000)
	main.hud.refresh_shop()
	await wait(0.2)
	var button: Button = main.hud._cards[&"blades"].button
	var before := Game.cut_radius()
	var center := button.get_global_rect().get_center()
	click(center, true); await wait(0.05); click(center, false)
	await wait(0.2)
	expect("clicking a card buys it", Game.cut_radius() > before)
	expect("buddy parts need a buddy", not Game.can_buy(&"buddy_motor"))
	main._buy(&"buddy")
	var cells: int = main.lawn.cut_cells
	await wait(3.0)
	expect("the little friend mows while docked", main.lawn.cut_cells > cells)
	main._buy(&"buddy_motor")
	main._buy(&"buddy_blades")
	main.hud.refresh_shop()
	await wait(0.1)
	var buddy: Mower = main.buddies[0]
	expect("buddy upgrades stay below player stats", is_equal_approx(buddy.speed_scale, 0.69) and is_equal_approx(buddy.cut_scale, 0.69))
	var pause: Button = main.hud.buddy_panel.mode_button(0, "Pause")
	center = pause.get_global_rect().get_center()
	click(center, true); await wait(0.05); click(center, false)
	await wait(0.1)
	expect("pause stops the buddy", not buddy.active and buddy.velocity == Vector2.ZERO)
	Game.buddy_modes.fill("Roam")
	Game.levels[&"buddy_motor"] = 0
	var coins := Game.coins
	Game.coins = 0
	Game.levels[&"blades"] = 0
	expect("a save restores coins, upgrades and the lawn", Game.load_game() == main.lawn.cut_data and is_equal_approx(Game.coins, coins) and Game.levels[&"blades"] == 1)
	expect("dock choice and motor survive reload", Game.buddy_modes[0] == "Pause" and Game.levels[&"buddy_motor"] == 1)
	main._set_buddy_mode(0, "Edges")
	buddy.steer_self(0.016)
	expect("edges heads for the fence", buddy.active and is_equal_approx(maxf(absf(buddy._target.x), absf(buddy._target.y)), Lawn.HALF - 0.55))
	expect("the gate starts closed", main.garden.gate.visible and not main.hud._travel.visible)
	expect("Tier 2 upgrades are locked on the front lawn", not Game.orchard_unlocked and not Game.is_unlocked(&"bramble") and not Game.is_unlocked(&"overdrive") and Game.tier_cap(&"blades") == 4 and Game.active_cap(&"blades") == 4)
	expect("Tier 3 upgrades are locked on the front lawn", not Game.pond_unlocked and not Game.is_unlocked(&"reed_cutter") and not Game.is_unlocked(&"hydro_turbine"))
	main.launch()
	_check_front_obstacles()
	_check_routes()
	var patch := Vector2(-8.0, -5.0)
	for z in range(-120, 121, 10):
		for x in range(-120, 121, 10):
			var p := Vector2(x, z) * 0.1
			if p.distance_to(patch) < 1.35: continue
			main.lawn.cut(p, 1.05, Vector2.UP)
	await wait(0.3)
	var near: Vector2 = main.lawn.nearest_uncut(Vector2.ZERO)
	expect("leaving one patch keeps progress between 95%% and 100%% (%.4f)" % main.lawn.progress(), main.lawn.progress() >= 0.95 and main.lawn.progress() < 1.0)
	expect("nearest_uncut finds the remaining patch", near.is_finite() and near.distance_to(patch) <= 0.8)
	expect("uncut_patches reports at least one patch", main.lawn.uncut_patches(Vector2.ZERO, 6).size() >= 1)
	expect("patch beacon shows for the remaining patch", main._beacons[0].visible)
	expect("progress label shows decimal precision above 95%% (%s)" % main.hud._progress_label.text, "." in main.hud._progress_label.text)
	expect("patch guide HUD pointer is visible", main.hud.is_patch_guide_visible())
	main.lawn.cut(Vector2.ZERO, 18.0, Vector2.UP)
	await wait(0.3)
	expect("a fully mown lawn is exactly 100%% (%.4f) and wins" % main.lawn.progress(), main.lawn.progress() == 1.0 and main._won)
	expect("nearest_uncut returns INF once 100% mown", main.lawn.nearest_uncut(Vector2.ZERO) == Vector2.INF)
	expect("patch beacon hides once 100% mown", not main._beacons[0].visible)
	expect("patch guide HUD pointer hides once 100% mown", not main.hud.is_patch_guide_visible())
	main.mower.velocity = Vector2(2.0, -1.5)
	var shot_full: Array = main._shot(false)
	Settings.set_value(&"camera_shake", 0)
	var shot_calm: Array = main._shot(false)
	expect("camera shake 0% removes look-ahead and speed FOV delta", is_equal_approx(float(shot_calm[2]), 44.0) and float(shot_full[2]) > 44.0 and shot_calm[1].distance_to(main.mower.position + Vector3(0, 0.12, -0.55)) < 0.001)
	expect("cursor defaults to Paper Pointer (0) at 100% size", int(Settings.get_value(&"cursor")) == 0 and int(Settings.get_value(&"cursor_size")) == 100)
	expect("cursor scales with resolution (900p->32, 4K->77, 4K@150%->115)", Settings.cursor_pixel_size(Vector2i(1600, 900), 100) == 32 and Settings.cursor_pixel_size(Vector2i(3840, 2160), 100) == 77 and Settings.cursor_pixel_size(Vector2i(3840, 2160), 150) == 115)
	var cursors_ok := Settings.CURSORS.size() == 5
	for spec: Dictionary in Settings.CURSORS:
		var def_tex := Settings.cursor_texture(spec.id, "default", 77)
		var hov_tex := Settings.cursor_texture(spec.id, "hover", 77)
		if def_tex == null or hov_tex == null or def_tex.get_size() != Vector2(77, 77) or hov_tex.get_size() != Vector2(77, 77):
			cursors_ok = false
	expect("all 5 custom cursor default and hover textures render at 4K size (77x77)", cursors_ok)
	Settings.set_value(&"master_volume", 35)
	Settings.set_value(&"vsync", true)
	Settings.set_value(&"cursor", 2)
	Settings.set_value(&"cursor_size", 140)
	Settings.load_settings()
	expect("settings persist and reload cleanly", Settings.get_value(&"camera_shake") == 0 and Settings.get_value(&"master_volume") == 35 and Settings.get_value(&"vsync") == true and int(Settings.get_value(&"cursor")) == 2 and int(Settings.get_value(&"cursor_size")) == 140)
	Settings.reset_defaults()
	expect("reset_defaults restores Paper Pointer cursor at 100%", int(Settings.get_value(&"cursor")) == 0 and int(Settings.get_value(&"cursor_size")) == 100)
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.1)
	expect("Esc opens settings and pauses the tree", main.hud.is_settings_open() and get_tree().paused)
	var vp := get_viewport().get_visible_rect().size
	var menu: Control = main.hud._settings_menu
	var card: Control = menu.get_child(1)
	var cr := card.get_global_rect()
	expect("settings menu fills viewport and centers card", menu.size.is_equal_approx(vp) and cr.position.x > 0 and cr.position.y > 0 and cr.end.x < vp.x and cr.end.y < vp.y)
	var graphics: Vector2 = menu._tab_buttons[&"graphics"].get_global_rect().get_center()
	click(graphics, true); await wait(0.05); click(graphics, false)
	await wait(0.1)
	expect("Graphics exposes grass, shadow, ground, sunlight, wind and contact shading", menu._widgets.has_all([&"grass_detail", &"shadow_quality", &"ambient_occlusion", &"ground_detail", &"sunlight", &"layered_wind"]))
	if menu._widgets.has(&"ambient_occlusion"):
		var toggle: Vector2 = menu._widgets[&"ambient_occlusion"].button.get_global_rect().get_center()
		click(toggle, true); await wait(0.05); click(toggle, false)
		await wait(0.05)
		Settings.load_settings()
		expect("contact shading toggle persists", Settings.get_value(&"ambient_occlusion") == false)
		Settings.reset_defaults()
	menu._select_tab(&"controls")
	expect("Controls tab shows Cursor choice and Cursor Size slider", menu._widgets.has(&"cursor") and (menu._widgets[&"cursor"].options as Array).size() == 6 and menu._widgets[&"cursor"].label.text == "Paper Pointer" and menu._widgets.has(&"cursor_size") and menu._widgets[&"cursor_size"].label.text == "100%")
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.1)
	expect("Esc closes settings and unpauses the tree", not main.hud.is_settings_open() and not get_tree().paused)
	_check_audio_and_feel()
	_check_music()
	_check_weather()
	await _orchard()
	await _pond()
	await _greenhouse()
	await _vineyard()
	await _grand_estate()
	await _prestige()
	await _cosmetics()
	await _journal()
	await _contracts()
	await _photo_mode()
	await _timelapse()
	await _ui_polish_and_grass_finder()
	await _save_slots_and_title()
	await _gamepad()
	await _integration_audit()
	await _buddy_personalities()
	await _accessibility()
	await _achievements()
	await _zen_mode()
	await _progression_tier_caps()
	SaveSlots.remove_files(Game.save_path)
	DirAccess.remove_absolute(Settings.config_path)
	Sfx.shutdown()
	Music.shutdown()
	expect("shutdown stops motor and ambient loops", not Sfx._motor.playing and not Sfx._breeze_player.playing and not Sfx._water_amb_player.playing and not Sfx._rain_player.playing)
	var music_bus := AudioServer.get_bus_index("Music")
	expect("music shutdown clears decks, streams, and bus filter", not Music._decks[0].playing and not Music._decks[1].playing and Music._decks[0].stream == null and Music._decks[1].stream == null and Music._lowpass == null and (music_bus == -1 or AudioServer.get_bus_effect_count(music_bus) == 0))
	get_tree().quit(mini(failed, 1))


func _check_audio_and_feel() -> void:
	expect("upgrade purchase played the fanfare", Sfx.sfx_counts.get(&"upgrade_fanfare", 0) > 0)
	main.mower.celebrate_upgrade()
	expect("celebrate_upgrade starts the bounce", main.mower._bounce > 0.0)
	Sfx.play_bramble_crunch(0.9)
	Sfx.play_reed_slice(0.9)
	Sfx.play_water_splash(0.8)
	Sfx.play_apple_squish(0.5)
	expect("bramble crunch sfx records a play", Sfx.sfx_counts.get(&"bramble_crunch", 0) >= 1)
	expect("reed slice sfx records a play", Sfx.sfx_counts.get(&"reed_slice", 0) >= 1)
	expect("water splash sfx records a play", Sfx.sfx_counts.get(&"water_splash", 0) >= 1)
	expect("apple squish sfx records a play", Sfx.sfx_counts.get(&"apple_squish", 0) >= 1)
	Sfx.reset_flow()
	Sfx._last_flow_chime = -1.0
	var tier_before: int = Sfx.sfx_counts.get(&"flow_tier", 0)
	var drop_before: int = Sfx.sfx_counts.get(&"flow_drop", 0)
	Sfx.update_flow(0.30, 1.0)
	expect("crossing first flow tier chimes once", Sfx.flow_tier == 1 and Sfx.sfx_counts.get(&"flow_tier", 0) == tier_before + 1)
	Sfx._last_flow_chime = -1.0
	Sfx.update_flow(1.0, 1.0)
	var max_count: int = Sfx.sfx_counts.get(&"flow_tier", 0)
	expect("reaching max flow chimes once", Sfx.flow_tier == 4 and max_count == tier_before + 2)
	Sfx._last_flow_chime = -1.0
	Sfx.update_flow(1.0, 1.0)
	Sfx.update_flow(0.95, 1.0)
	Sfx.update_flow(1.0, 1.0)
	expect("staying near max flow does not re-chime", Sfx.flow_tier == 4 and Sfx.sfx_counts.get(&"flow_tier", 0) == max_count)
	Sfx.update_flow(0.0, 1.0)
	expect("losing flow plays the drop cue once", Sfx.flow_tier == 0 and Sfx.sfx_counts.get(&"flow_drop", 0) == drop_before + 1)
	Sfx.update_flow(0.0, 1.0)
	expect("staying at zero flow does not replay drop cue", Sfx.sfx_counts.get(&"flow_drop", 0) == drop_before + 1)
	for fx in [Effects.bramble_debris(main, Vector3.ZERO), Effects.reed_debris(main, Vector3.ZERO), Effects.water_splash(main, Vector3.ZERO), Effects.apple_squish(main, Vector3.ZERO)]:
		expect("debris effect emits particles", fx is GPUParticles3D and (fx as GPUParticles3D).emitting)
		fx.queue_free()
	var celebration: Node3D = Effects.upgrade_celebration(main, Vector3.ZERO)
	var emitting_children := 0
	for c in celebration.get_children():
		if c is GPUParticles3D and (c as GPUParticles3D).emitting:
			emitting_children += 1
	expect("upgrade celebration has 2 emitting particle children", emitting_children == 2)
	celebration.queue_free()
	Sfx.set_ambient_state("front", 0.0)
	var front_lo := Sfx.ambient_bird_gain
	expect("front lawn starts with no frogs and quiet water", Sfx.ambient_frog_gain == 0.0 and Sfx.ambient_water_db <= -55.0)
	Sfx.set_ambient_state("front", 0.9)
	expect("restored front lawn raises bird gain", Sfx.ambient_bird_gain > front_lo + 0.5)
	Sfx.set_ambient_state("pond", 0.0)
	var pond_lo := Sfx.ambient_frog_gain
	var water_lo := Sfx.ambient_water_db
	Sfx.set_ambient_state("pond", 0.9)
	expect("restored pond raises frog gain and water level", Sfx.ambient_frog_gain > pond_lo + 0.4 and Sfx.ambient_water_db > water_lo)
	Settings.set_value(&"ambience_volume", 0)
	var amb_bus := AudioServer.get_bus_index("Ambience")
	expect("ambience volume 0 mutes the Ambience bus", AudioServer.is_bus_mute(amb_bus))
	Settings.set_value(&"ambience_volume", 100)
	expect("ambience volume 100 unmutes the Ambience bus", not AudioServer.is_bus_mute(amb_bus))


func _check_music() -> void:
	var bus := AudioServer.get_bus_index("Music")
	expect("dedicated Music bus exists and routes to Master", bus != -1 and AudioServer.get_bus_send(bus) == &"Master")
	expect("Music bus has low-pass filter attached", bus != -1 and AudioServer.get_bus_effect_count(bus) >= 1 and Music._lowpass != null)
	Music.set_track_override(&"")
	Music.set_context("front", false, false, 0.1)
	var front_stream := Music.active_player().stream
	expect("front lawn loads front_lawn.ogg as looping stream", Music.current_track == &"front" and front_stream is AudioStreamOggVorbis and (front_stream as AudioStreamOggVorbis).loop and front_stream.resource_path.ends_with("front_lawn.ogg"))
	var fades_before := Music.crossfade_count
	Music.play_lawn("orchard", 0.1)
	var orchard_stream := Music.active_player().stream
	expect("switching to orchard crossfades to orchard.ogg", Music.current_track == &"orchard" and Music.crossfade_count == fades_before + 1 and orchard_stream is AudioStreamOggVorbis and orchard_stream.resource_path.ends_with("orchard.ogg"))
	Music.play_lawn("pond", 0.1)
	var pond_stream := Music.active_player().stream
	expect("switching to pond crossfades to pond.ogg", Music.current_track == &"pond" and Music.crossfade_count == fades_before + 2 and pond_stream is AudioStreamOggVorbis and pond_stream.resource_path.ends_with("pond.ogg"))
	Music.set_title_mode(true, "front", 0.1)
	expect("title mode softens cutoff and mix db", Music.title_mode and Music.target_cutoff_hz < Music.CUTOFF_OPEN_HZ and Music.target_mix_db < Music.BASE_DB)
	Music.set_context("front", false, false, 0.1)
	var open_db := Music.target_mix_db
	Music.set_docked(true)
	expect("docking ducks music volume and lowers low-pass cutoff", Music.docked and Music.target_cutoff_hz <= Music.CUTOFF_DOCK_HZ and Music.target_mix_db < open_db - 2.0)
	Music.set_docked(false)
	Music.set_flow(0.0, 1.0)
	var idle_db := Music.target_mix_db
	Music.set_flow(1.0, 1.0)
	expect("high mowing flow gently lifts music energy", Music.flow_intensity >= 0.99 and Music.target_mix_db > idle_db + 1.5)
	Music.set_flow(0.0, 1.0)
	# Music Volume persistence + Master mute interaction
	Settings.set_value(&"music_volume", 35)
	Settings.save_settings()
	Settings.set_value(&"music_volume", 100, false)
	Settings.load_settings()
	expect("music_volume persists across save/load", int(Settings.get_value(&"music_volume")) == 35)
	Settings.set_value(&"music_volume", 0)
	expect("music_volume 0 mutes Music bus", AudioServer.is_bus_mute(bus))
	Settings.set_value(&"music_volume", 100)
	expect("music_volume 100 unmutes Music bus", not AudioServer.is_bus_mute(bus))
	var master_bus := AudioServer.get_bus_index("Master")
	Settings.set_value(&"master_volume", 0)
	expect("master_volume 0 mutes Master bus (silencing Music)", AudioServer.is_bus_mute(master_bus))
	Settings.reset_defaults()


func _check_weather() -> void:
	var w: Weather = main.weather
	expect("weather system and HUD pill exist", w != null and w.hud_visible())
	w.set_override(-1)
	w.set_golden_override(-1.0)
	w.sync_trip(0)
	var s0 := w.state
	w.sync_trip(1)
	var s1 := w.state
	w.sync_trip(2)
	var s2 := w.state
	w.sync_trip(3)
	var s3 := w.state
	expect("weather cycles Clear -> Morning Dew -> Gentle Rain across trips", s0 == Weather.State.CLEAR and s1 == Weather.State.DEW and s2 == Weather.State.RAIN and s3 == Weather.State.CLEAR)

	# Morning Dew coin & flow bonus on fresh cuts.
	w.set_override(Weather.State.CLEAR)
	w.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	main.mower.gold_area = 0.0
	var c0 := Game.coins
	main._on_mowed(1.0, 0.0, main.mower)
	var clear_pay := Game.coins - c0
	w.set_override(Weather.State.DEW)
	w.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	var c1 := Game.coins
	main._on_mowed(1.0, 0.0, main.mower)
	var dew_pay := Game.coins - c1
	expect("Morning Dew boosts fresh-cut coins and flow", dew_pay > clear_pay and w.coin_multiplier() > 1.0 and w.flow_multiplier() > 1.0 and "Morning Dew" in w.hud_text())

	# Gentle Rain drag modifier & procedural rain ambience respecting Settings volume.
	w.set_override(Weather.State.RAIN)
	w.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	main._process(0.016)
	expect("Gentle Rain applies wet grass drag and raises rain ambience", w.drag_modifier() < 1.0 and main.mower.weather_drag < 1.0 and Sfx.ambient_rain_db > -25.0 and Sfx._rain_player.bus == &"Ambience" and "Gentle Rain" in w.hud_text())
	w.set_override(Weather.State.CLEAR)
	w.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	expect("Clear weather silences rain ambience", Sfx.ambient_rain_db <= -55.0)

	# Golden-hour progression toward 97% completion.
	w.set_golden_override(-1.0)
	expect("golden hour progresses smoothly toward 97% completion", w.compute_golden(0.0) == 0.0 and w.compute_golden(0.76) > 0.2 and w.compute_golden(0.76) < 0.8 and is_equal_approx(w.compute_golden(Game.GOAL), 1.0))
	w.set_golden_override(0.85)
	w.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	expect("golden hour override updates progress and HUD pill", is_equal_approx(w.golden_progress, 0.85) and "Golden" in w.hud_text())

	# Weather particle factories instantiate cleanly.
	for fx in [Effects.dew_sparkles(), Effects.rain(), Effects.rain_splashes()]:
		expect("weather particle effect builds cleanly", fx is GPUParticles3D)
		fx.free()
	w.set_override(-1)
	w.set_golden_override(-1.0)
	w.sync_trip(Game.runs)
	w.update(0.0, main.garden, main.lawn, Vector3.ZERO)


func _orchard() -> void:
	# Recreate a pre-Orchard save just over the threshold, with no unlock flag.
	main.buddies[0].active = false
	var mask: PackedByteArray = main.lawn.cut_data.duplicate()
	var remove := floori(main.lawn.mowable_cells * 0.03)
	for y in range(Lawn.FIRST, Lawn.RES - Lawn.FIRST):
		for x in range(Lawn.FIRST, Lawn.RES - Lawn.FIRST):
			var i := (y * Lawn.RES + x) * 4
			if main.lawn.field_data[i + 3] > 127 and remove > 0:
				mask[i] = 0
				remove -= 1
	var file := FileAccess.open(Game.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({coins = 1234, levels = Game.levels, runs = 9, found = Game.found,
		mask = Marshalls.raw_to_base64(mask.compress(FileAccess.COMPRESSION_ZSTD)), mask_size = mask.size()}))
	file.close()
	Game.load_game()
	main._build_lawn()
	expect("legacy 97% save opens the gate", not main.garden.gate.visible and main.lawn.progress() >= 0.97 and main.lawn.progress() < 0.971)
	expect("legacy buddies default to roaming", Game.buddy_modes[0] == "Roam")
	expect("legacy wallet restored", Game.coins == 1234 and Game.runs == 9)
	main.mower.place(Vector2(-5, -11.4), 0)
	key(KEY_W, true)
	await wait(0.35)
	# Driving onto the threshold can cut the edge of the path.
	var wallet := Game.coins
	mask = main.lawn.cut_data.duplicate()
	key(KEY_W, false)
	await wait(0.8)
	expect("driving through enters a fresh Orchard", Game.orchard and main.lawn.progress() == 0)
	if not Game.orchard: return
	expect("Orchard expands scale and unlocks Tier 2", main.lawn.half == Lawn.ORCHARD_HALF and Game.orchard_unlocked and Game.is_unlocked(&"bramble") and Game.is_unlocked(&"overdrive") and Game.active_cap(&"blades") == 6)
	expect("Tier 3 upgrades stay locked in Orchard", not Game.pond_unlocked and not Game.is_unlocked(&"reed_cutter") and not Game.is_unlocked(&"hydro_turbine") and Game.active_cap(&"blades") == 6)
	expect("wallet, upgrades and buddies travel", is_equal_approx(Game.coins, wallet) and Game.levels[&"blades"] == 1 and main.buddies[0].lawn == main.lawn)
	var bramble_spot := Vector2.INF
	for z in range(-15, 13, 1):
		for x in range(-15, 15, 1):
			var p := Vector2(x, z)
			if main.lawn.is_uncut(p) and main.lawn.required_passes_at(p) == 3:
				bramble_spot = p
				break
		if bramble_spot != Vector2.INF: break
	expect("Orchard has 3-pass dense brambles", bramble_spot != Vector2.INF)
	if bramble_spot != Vector2.INF:
		var bi: int = main.lawn._index(bramble_spot)
		main.lawn._cut_tick = 100
		main.lawn.cut(bramble_spot, 0.3, Vector2.UP, 1)
		var pass1: int = main.lawn.cut_data[bi]
		main.lawn._cut_tick = 130
		main.lawn.cut(bramble_spot, 0.3, Vector2.UP, 1)
		var pass2: int = main.lawn.cut_data[bi]
		main.lawn._cut_tick = 160
		main.lawn.cut(bramble_spot, 0.3, Vector2.UP, 1)
		var pass3: int = main.lawn.cut_data[bi]
		expect("3-pass brambles clear in 3 distinct passes", pass1 > 0 and pass1 < 200 and pass2 > pass1 and pass2 < 200 and pass3 >= 200)
	Game.add_coins(10000)
	var bought_t2 := main._buy(&"bramble") == null and Game.levels[&"bramble"] == 1 and Game.cut_power() == 2
	Game.coins = wallet
	expect("buying Bramble Mulcher raises cut power to 2", bought_t2)
	var apple: Vector2 = main.garden.orchard._fallen.keys()[0]
	var before_squish: int = Sfx.sfx_counts.get(&"apple_squish", 0)
	main.lawn.cut(apple, 0.25, Vector2.UP, 3)
	await wait(0.1)
	expect("apple pays and boosts flow", Game.coins >= wallet + 35 and main.flow >= 0.17)
	expect("harvesting an apple plays the squish sfx", Sfx.sfx_counts.get(&"apple_squish", 0) > before_squish)
	main.lawn.cut(Orchard.FINDS[0].spot, 0.5, Vector2.UP, 3)
	await wait(0.1)
	await main._power_down()
	var cells: int = main.lawn.cut_cells
	var coins := Game.coins
	Game.orchard = false
	Game.orchard_unlocked = false
	Game.levels[&"bramble"] = 0
	Game.found.clear()
	Game.load_game()
	main._build_lawn()
	expect("resume restores Orchard, Tier 2, finds and picked fruit", Game.orchard and Game.orchard_unlocked and Game.levels[&"bramble"] == 1 and main.lawn.cut_cells == cells and &"pail" in Game.found and apple not in main.garden.orchard._fallen)
	main.hud._travel.pressed.emit()
	await wait(0.8)
	expect("dock returns to the original lawn", not Game.orchard and main.lawn.cut_data == mask and &"gnome" in Game.found)
	await main._travel()
	expect("revisit keeps progress without repaying fruit or finds", main.lawn.cut_cells == cells and is_equal_approx(Game.coins, coins))
	main.lawn.cut(Vector2.ZERO, 28, Vector2.UP, 3)
	await wait(0.2)
	expect("Orchard completion earns the golden apple and unlocks Pond", main._won and Game.is_lawn_unlocked("pond") and not main.garden.gate.visible and main.hud._banner_title.text == "Harvest complete" and Game.coins >= coins + 1500)
	coins = Game.coins
	Game.load_game()
	main._build_lawn()
	await wait(0.1)
	expect("completed Orchard pays only once", main._won and is_equal_approx(Game.coins, coins))
	main.mower.place(Vector2(0, Lawn.ORCHARD_HALF - 3.0), PI)
	key(KEY_S, true)
	await wait(2.6)
	key(KEY_S, false)
	expect("reversing the path returns through the front gate", not Game.orchard and main.mower.ground().distance_to(Lawn.FRONT_GATE) < 2 and main.mower.forward().y > 0)


func _pond() -> void:
	# Verify backwards-compatible 2-lawn save (no lawn/unlocked fields).
	var two_lawn := FileAccess.open(Game.save_path, FileAccess.WRITE)
	two_lawn.store_string(JSON.stringify({
		coins = 4321, levels = Game.levels, runs = 12, found = Game.found, orchard = true,
		lawns = {
			front = {mask = Marshalls.raw_to_base64(Game.masks["front"].compress(FileAccess.COMPRESSION_ZSTD)), mask_size = Game.masks["front"].size()},
			orchard = {mask = Marshalls.raw_to_base64(Game.masks["orchard"].compress(FileAccess.COMPRESSION_ZSTD)), mask_size = Game.masks["orchard"].size()},
		}}))
	two_lawn.close()
	Game.load_game()
	main._build_lawn()
	expect("2-lawn save loads cleanly into Orchard with Pond unlocked on 97%", Game.orchard and main._won and Game.is_lawn_unlocked("pond") and is_equal_approx(Game.coins, 4321))
	main.mower.place(Vector2(0, -(Lawn.ORCHARD_HALF - 0.6)), 0)
	key(KEY_W, true)
	await wait(0.45)
	var wallet := Game.coins
	key(KEY_W, false)
	await wait(0.8)
	expect("driving north from completed Orchard enters a fresh Pond", Game.is_pond() and main.lawn.progress() == 0 and main.lawn.half == Pond.HALF)
	if not Game.is_pond(): return
	expect("entering Pond unlocks Tier 3 upgrades and raised caps", Game.pond_unlocked and Game.is_unlocked(&"reed_cutter") and Game.is_unlocked(&"hydro_turbine") and Game.active_cap(&"blades") == 8 and Game.active_cap(&"bramble") == 4)
	expect("Pond water is excluded from mowable cells", not main.lawn.is_uncut(Vector2(0, -1.0)))
	# Deep water blocks the mower smoothly without teleporting, and bridge rails keep it on top of the deck.
	main.mower.place(Vector2(2.8, 4.7), 0)
	var pushed: Vector2 = main.garden.pond.collide(main.mower, Vector2(2.8, 4.1), 1.0 / 60)
	expect("deep water blocks the mower without teleporting", not Pond.is_blocked_water(pushed) and pushed.distance_to(Vector2(2.8, 4.7)) < 0.8)
	expect("bridges and stepping stones cross water dry", not Pond.is_blocked_water(Vector2(0.0, -1.0)) and not Pond.is_blocked_water(Vector2(-15.0, -1.5)))
	# Stepping stones can be entered smoothly from the side on dry land with zero invisible wall or snap.
	main.mower.place(Vector2(-13.2, 0.8), PI / 2)
	var step_side: Vector2 = main.garden.pond.collide(main.mower, Vector2(-13.6, 0.8), 1.0 / 60)
	expect("stepping stones allow smooth side entry from dry land", step_side.is_equal_approx(Vector2(-13.6, 0.8)))
	main.mower.place(Vector2(0.0, -1.0), 0)
	expect("mower rides on top of the bridge deck", main.mower.position.y > 0.12)
	var rail_clamped: Vector2 = main.garden.pond.collide(main.mower, Vector2(1.15, -1.0), 1.0 / 60)
	expect("bridge rails keep mower on bridge instead of falling into water", Pond.on_crossing(rail_clamped) and absf(rail_clamped.x) <= 1.35 - Pond.BRIDGE_RAIL_INSET - Pond.BRIDGE_RAIL_RADIUS + 0.02 and is_equal_approx(rail_clamped.y, -1.0))
	# Driving north all the way across the central bridge exits cleanly onto the north bank.
	main.mower.place(Vector2(0.0, 5.2), 0)
	main.mower.want = Vector2.UP
	for i in 620: main.mower._physics_process(1.0 / 60)
	expect("driving across central bridge reaches north bank (y=%.2f)" % main.mower.ground().y, main.mower.ground().y < -7.8)
	var bog_spot := Vector2.INF
	for z in range(-20, 18, 1):
		for x in range(-20, 20, 1):
			var p := Vector2(x, z)
			if main.lawn.is_uncut(p) and main.lawn.required_passes_at(p) >= 12:
				bog_spot = p
				break
		if bog_spot != Vector2.INF: break
	expect("Pond has multi-pass marsh/bog patches", bog_spot != Vector2.INF)
	if bog_spot != Vector2.INF:
		var bi: int = main.lawn._index(bog_spot)
		main.lawn._cut_tick = 100
		main.lawn.cut(bog_spot, 0.3, Vector2.UP, 3)
		var p1: int = main.lawn.cut_data[bi]
		main.lawn._cut_tick = 130
		main.lawn.cut(bog_spot, 0.3, Vector2.UP, 3)
		var p2: int = main.lawn.cut_data[bi]
		main.lawn._cut_tick = 160
		main.lawn.cut(bog_spot, 0.3, Vector2.UP, 3)
		var p3: int = main.lawn.cut_data[bi]
		main.lawn._cut_tick = 190
		main.lawn.cut(bog_spot, 0.3, Vector2.UP, 3)
		var p4: int = main.lawn.cut_data[bi]
		expect("dense Pond bog takes 4 passes even with Tier 2 cut power", p1 > 0 and p1 < 200 and p2 > p1 and p2 < 200 and p3 > p2 and p3 < 200 and p4 >= 200)
	# Tall reeds resist starter mower, clear cleanly on push without teleporting, and pay with Reed Cutter.
	var push_reed: Vector2 = main.garden.pond.reeds.keys()[0]
	var reed_pos: Vector2 = main.garden.pond.reeds.keys()[1]
	var slow_before := Game.shallow_speed()
	main.mower.place(push_reed + Vector2.DOWN * 0.56, 0)
	main.mower.want = Vector2.UP
	main.mower._physics_process(1.0 / 60)
	expect("tall reeds resist without Reed Cutter", main.garden.pond.reeds.has(push_reed) and slow_before < 0.7)
	for i in 50: main.mower._physics_process(1.0 / 60)
	expect("pushing through tall reeds clears them without teleporting to bridge", not main.garden.pond.reeds.has(push_reed) and main.mower.ground().distance_to(push_reed) < 1.5)
	Game.add_coins(25000)
	main._buy(&"reed_cutter")
	expect("Reed Cutter improves marsh speed", Game.shallow_speed() > slow_before and Game.levels[&"reed_cutter"] == 1)
	var power_before := Game.cut_power()
	main._buy(&"hydro_turbine")
	expect("Hydro Turbine raises cut power and flow gain", Game.levels[&"hydro_turbine"] == 1 and Game.cut_power() == power_before + 1 and Game.flow_gain_scale() > 1.0)
	wallet = Game.coins
	var before_slice: int = Sfx.sfx_counts.get(&"reed_slice", 0)
	main.lawn.cut(reed_pos, 0.35, Vector2.UP, 12)
	await wait(0.1)
	expect("harvesting a reed pays bonus coins and boosts flow", not main.garden.pond.reeds.has(reed_pos) and Game.coins >= wallet + Game.reed_reward() and main.flow >= 0.13)
	expect("harvesting a reed plays the slice sfx", Sfx.sfx_counts.get(&"reed_slice", 0) > before_slice)
	var splash_spot := Vector2.INF
	for z in range(-16, 16):
		for x in range(-16, 16):
			var q := Vector2(x, z) * 0.5
			if Pond.is_shallow(q) and not Pond.is_blocked_water(q):
				splash_spot = q
				break
		if splash_spot != Vector2.INF: break
	expect("Pond has a shallow water edge to splash at", splash_spot != Vector2.INF)
	if splash_spot != Vector2.INF:
		var before_splash: int = Sfx.sfx_counts.get(&"water_splash", 0)
		main.mower.place(splash_spot, 0)
		main.mower.velocity = Vector2(1.5, 0)
		main._splash_fx_cd = 0.0
		Sfx._last_splash = -1.0
		main._process(0.016)
		expect("driving through the shallow edge plays the water splash sfx", Sfx.sfx_counts.get(&"water_splash", 0) > before_splash)
	# Pond treasure and restoration.
	main.lawn.cut(Pond.FINDS[0].spot, 0.45, Vector2.UP, 12)
	await wait(0.1)
	expect("Pond treasure is discovered on cut", &"pond_duck" in Game.found)
	main.lawn.cut(Vector2(0, 12), 13.5, Vector2.UP, 12)
	await wait(0.15)
	expect("Pond restoration blooms lily pads, lotus, frogs, dragonflies",
		main.garden.pond._pads.visible_instance_count > 5 and main.garden.pond._lotus.visible_instance_count > 0 and main.garden.pond._frogs.visible_instance_count > 0 and main.garden.pond._dragonflies.visible_instance_count > 0)
	await main._power_down()
	var pond_cells: int = main.lawn.cut_cells
	var pond_coins := Game.coins
	Game.lawn_id = "front"
	Game.levels[&"reed_cutter"] = 0
	Game.levels[&"hydro_turbine"] = 0
	Game.pond_unlocked = false
	Game.found.clear()
	Game.load_game()
	main._build_lawn()
	expect("Pond save/load restores lawn, cuts, Reed Cutter, finds and reeds",
		Game.is_pond() and main.lawn.cut_cells == pond_cells and Game.levels[&"reed_cutter"] == 1 and Game.levels[&"hydro_turbine"] == 1 and Game.pond_unlocked and &"pond_duck" in Game.found and reed_pos not in main.garden.pond.reeds)
	# Seamless 3-lawn dock travel.
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("Pond dock shows travel buttons to Orchard and Front lawn", main.hud._travel.visible and main.hud._travel_alt.visible)
	await main._travel("front")
	expect("dock travels from Pond to Front lawn", Game.lawn_id == "front")
	await main._travel("pond")
	expect("returning to Pond preserves cuts without repaying", Game.is_pond() and main.lawn.cut_cells == pond_cells and is_equal_approx(Game.coins, pond_coins))
	# Pond water ripples respond to Gentle Rain.
	main.weather.set_override(Weather.State.RAIN)
	main.weather.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	var rip_rain: float = float(main.garden.pond.water_material.get_shader_parameter(&"rain_intensity"))
	main.weather.set_override(Weather.State.CLEAR)
	main.weather.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	var rip_clear: float = float(main.garden.pond.water_material.get_shader_parameter(&"rain_intensity"))
	main.weather.set_override(-1)
	main.weather.sync_trip(Game.runs)
	main.weather.update(0.0, main.garden, main.lawn, Vector3.ZERO)
	expect("Pond water shader ripples activate in Gentle Rain", rip_rain > 0.9 and rip_clear < 0.05)
	# Pond completion.
	main.lawn.cut(Vector2.ZERO, 36.0, Vector2.UP, 12)
	await wait(0.2)
	expect("Pond completion earns golden lotus, 3000 coins, and unlocks Greenhouse", main._won and Game.is_lawn_unlocked("greenhouse") and not main.garden.gate.visible and main.hud._banner_title.text == "Pond restored" and Game.coins >= pond_coins + 3000)
	# South gate returns to Orchard.
	main.mower.place(Vector2(0, Pond.HALF - 1.8), PI)
	key(KEY_S, true)
	await wait(1.5)
	key(KEY_S, false)
	expect("driving south from Pond returns to Orchard north gate", Game.orchard and main.mower.ground().distance_to(Lawn.ORCHARD_NORTH_GATE) < 2.5)


func _greenhouse() -> void:
	# 1. Backwards-compatible 3-lawn save migration: Pond >= 97% without greenhouse keys unlocks Greenhouse.
	var pond_mask := PackedByteArray()
	pond_mask.resize(Lawn.RES * Lawn.RES * 4)
	for i in range(0, pond_mask.size(), 4):
		pond_mask[i] = 255
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		coins = 9876,
		levels = {blades = 11, battery = 11, motor = 10, sharp = 8, mulch = 10, buddy = 0, bramble = 4, overdrive = 5, reed_cutter = 3, hydro_turbine = 3},
		found = ["pond_duck"],
		runs = 18,
		lawn = "pond",
		unlocked = ["front", "orchard", "pond"],
		orchard = false,
		orchard_unlocked = true,
		pond_unlocked = true,
		lawn_progress = {front = 0.99, orchard = 0.98, pond = 0.98},
		lawns = {pond = {mask = Marshalls.raw_to_base64(pond_mask.compress(FileAccess.COMPRESSION_ZSTD)), mask_size = pond_mask.size()}},
	}))
	f.close()
	Game.load_game()
	main._build_lawn()
	main.state = main.State.DOCKED
	main.launch()
	expect("3-lawn save migrates cleanly into Pond with Greenhouse unlocked and north gate open",
		Game.is_pond() and main._won and Game.is_lawn_unlocked("greenhouse") and not main.garden.gate.visible and is_equal_approx(Game.coins, 9876))
	# 2. Drive north through Pond's open gate into a fresh Greenhouse.
	main.mower.place(Vector2(0, -(Pond.HALF - 1.8)), 0)
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	expect("driving north from completed Pond enters a fresh Greenhouse", Game.is_greenhouse() and main.lawn.progress() == 0 and main.lawn.half == Greenhouse.HALF)
	if not Game.is_greenhouse(): return
	expect("entering Greenhouse unlocks Tier 4 upgrades and raised caps",
		Game.greenhouse_unlocked and Game.is_unlocked(&"vine_shears") and Game.is_unlocked(&"solar_canopy") and Game.active_cap(&"blades") == 10 and Game.active_cap(&"bramble") == 6)
	# 3. Planter bed collision slides smoothly outside the raised bed.
	var bed_center := Greenhouse.PLANTER_BEDS[0].get_center()
	var pushed: Vector2 = main.garden.greenhouse.collide(main.mower, bed_center, 1.0 / 60)
	expect("raised planter bed collision pushes mower outward", pushed.distance_to(bed_center) > 0.05)
	# 4. Tangled ivy vines resist without Vine Shears, clear by pushing, and shear cleanly with Vine Shears.
	var vine_keys: Array = main.garden.greenhouse.vines.keys()
	expect("Greenhouse spawns tangled ivy vine clumps", vine_keys.size() >= 20)
	var push_vine: Vector2 = vine_keys[0]
	var shear_vine: Vector2 = vine_keys[1]
	main.mower.place(push_vine + Vector2.DOWN * 0.56, 0.0)
	main.mower.want = Vector2.UP
	main.mower._physics_process(1.0 / 60)
	expect("tangled ivy resists without Vine Shears", main.garden.greenhouse.vines.has(push_vine))
	for i in 55: main.mower._physics_process(1.0 / 60)
	expect("pushing through tangled ivy clears it without teleporting", not main.garden.greenhouse.vines.has(push_vine) and main.mower.ground().distance_to(push_vine) < 1.8)
	# Buy Tier 4 upgrades (Vine Shears & Solar Canopy) and verify harvest + SFX.
	Game.coins = 100000.0
	var snip_before: int = Sfx.sfx_counts.get(&"vine_snip", 0)
	main._buy(&"vine_shears")
	main._buy(&"solar_canopy")
	expect("Tier 4 Vine Shears and Solar Canopy can be purchased", Game.levels[&"vine_shears"] == 1 and Game.levels[&"solar_canopy"] == 1)
	var wallet := Game.coins
	main.flow = 0.0
	main.lawn.cut(shear_vine, 0.4, Vector2.UP, 24)
	await wait(0.1)
	expect("shearing tangled ivy pays bonus coins, boosts flow, and triggers vine SFX",
		not main.garden.greenhouse.vines.has(shear_vine) and Game.coins >= wallet + Game.ivy_reward() and main.flow >= 0.13 and Sfx.sfx_counts.get(&"vine_snip", 0) > snip_before)
	# 5. Mid-lawn solar recharge pad recharges battery and triggers warm glow + SFX.
	var pad_pos := Greenhouse.SOLAR_PADS[0]
	main._battery = 0.42
	main.mower.charge = 0.42
	var solar_sfx_before: int = Sfx.sfx_counts.get(&"solar_charge", 0)
	main.mower.place(pad_pos, 0.0)
	await wait(0.6)
	expect("mid-lawn solar pad recharges battery, glows, and plays solar SFX",
		main._battery > 0.55 and main.garden.greenhouse.active_pad == 0 and Sfx.sfx_counts.get(&"solar_charge", 0) > solar_sfx_before)
	# 6. Hidden Greenhouse treasure, heirloom blooms, and conservatory wildlife return as you mow.
	var find_spot: Vector2 = Greenhouse.FINDS[0].spot
	main.lawn.cut(find_spot, 1.2, Vector2.UP, 20)
	main.lawn.cut(Vector2(-8.0, 8.0), 10.0, Vector2.UP, 20)
	main.lawn.cut(Vector2(8.0, 8.0), 10.0, Vector2.UP, 20)
	await wait(0.25)
	expect("Greenhouse treasure is discovered on cut", &"gh_watering_can" in Game.found)
	expect("heirloom blooms, hummingbirds, and luna moths appear as Greenhouse restores",
		main.garden.greenhouse._heirlooms.visible_instance_count > 5 and main.garden.greenhouse._hummingbirds.visible_instance_count > 0 and main.garden.greenhouse._luna_moths.visible_instance_count > 0)
	# 7. Save/load roundtrip preserves Greenhouse state.
	var gh_cells: int = main.lawn.cut_cells
	var gh_coins := Game.coins
	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	Game.greenhouse_unlocked = false
	Game.levels[&"vine_shears"] = 0
	Game.levels[&"solar_canopy"] = 0
	Game.load_game()
	main._build_lawn()
	expect("Greenhouse save/load restores lawn, cuts, Tier 4 upgrades, finds and vines",
		Game.is_greenhouse() and main.lawn.cut_cells == gh_cells and Game.levels[&"vine_shears"] == 1 and Game.levels[&"solar_canopy"] == 1 and Game.greenhouse_unlocked and &"gh_watering_can" in Game.found and shear_vine not in main.garden.greenhouse.vines)
	# 8. Seamless 4-lawn dock travel.
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("Greenhouse dock shows 3 travel buttons to Pond, Orchard, and Front lawn",
		main.hud._travel.visible and main.hud._travel_alt.visible and main.hud._travel_third.visible)
	await main._travel("front")
	expect("dock travels from Greenhouse to Front lawn", Game.lawn_id == "front")
	await main._travel("greenhouse")
	expect("returning to Greenhouse preserves cuts without repaying", Game.is_greenhouse() and main.lawn.cut_cells == gh_cells and is_equal_approx(Game.coins, gh_coins))
	# 9. Greenhouse completion earns golden orchid + 6000 coins and unlocks Vineyard.
	main.lawn.cut(Vector2.ZERO, 30.0, Vector2.UP, 24)
	await wait(0.25)
	expect("Greenhouse completion earns golden orchid, 6000 coins, and unlocks Vineyard",
		main._won and Game.is_lawn_unlocked("vineyard") and main.hud._banner_title.text == "Estate restored" and Game.coins >= gh_coins + 6000)
	# 10. South gate returns to Pond north gate.
	main.mower.place(Vector2(0, Greenhouse.HALF - 1.8), PI)
	key(KEY_S, true)
	await wait(1.5)
	key(KEY_S, false)
	expect("driving south from Greenhouse returns to Pond north gate", Game.is_pond() and main.mower.ground().distance_to(Pond.NORTH_GATE) < 2.5)


func _grand_estate() -> void:
	# 1. 5-lawn save with completed Vineyard migrates cleanly and unlocks Grand Estate.
	var prev_finale := Game.prev_finale_lawn()
	var old_5lawn := {
		coins = 55000.0,
		levels = {blades = 12, battery = 12, motor = 11, sharp = 8, mulch = 11, buddy = 2, bramble = 5, overdrive = 6, reed_cutter = 3, hydro_turbine = 3, vine_shears = 4, solar_canopy = 4, turbo_mulcher = 3, buddy_motor = 5, buddy_blades = 5},
		found = ["gnome", "gh_watering_can"],
		runs = 14,
		lawn = prev_finale,
		orchard_unlocked = true,
		pond_unlocked = true,
		greenhouse_unlocked = true,
		vineyard_unlocked = true,
		unlocked = ["front", "orchard", "pond", "greenhouse", "vineyard"],
		lawn_progress = {front = 0.99, orchard = 0.99, pond = 0.99, greenhouse = 0.99, vineyard = 0.98},
		lawns = {},
	}
	var save_f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	save_f.store_string(JSON.stringify(old_5lawn))
	save_f.close()
	Game.load_game()
	main._build_lawn()
	expect("5-lawn completed save migrates cleanly and unlocks Grand Estate",
		Game.is_lawn_unlocked("estate") and is_equal_approx(Game.coins, 55000.0))

	# 2. Travel via dock to a fresh 42x42m Grand Estate and verify Tier 6 capstone unlocks.
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("compact dock travel grid exposes 5 destinations at 1280x720",
		main.hud._travel.visible and main.hud._travel_alt.visible and main.hud._travel_third.visible and main.hud._travel_fourth.visible and main.hud._travel_fifth.visible and main.hud._travel_grid.columns == 3)
	await main._travel("estate")
	expect("dock travel enters a fresh 42x42m Grand Estate",
		Game.is_estate() and main.lawn.progress() == 0.0 and main.lawn.half == GrandEstate.HALF and is_equal_approx(main.lawn.half * 2.0, 42.0))
	if not Game.is_estate(): return
	expect("entering Grand Estate unlocks Tier 6 Master Deck, Elite Buddy and raised caps",
		Game.estate_unlocked and Game.is_unlocked(&"master_deck") and Game.is_unlocked(&"elite_buddy") and Game.active_cap(&"blades") == 14 and Game.active_cap(&"bramble") == 8)

	# 3. Central sunken marble fountain SDF collision and formal parterre bed collision.
	var pushed_fountain: Vector2 = main.garden.estate.collide(main.mower, Vector2(0.8, 0.4), 1.0 / 60)
	expect("central sunken marble fountain rim pushes mower outside radius",
		GrandEstate.fountain_sdf(pushed_fountain) >= 0.30)
	var parterre_center := GrandEstate.PARTERRE_BEDS[0].get_center()
	var pushed_parterre: Vector2 = main.garden.estate.collide(main.mower, parterre_center, 1.0 / 60)
	expect("formal parterre border SDF pushes mower smoothly outside bed",
		GrandEstate.parterre_sdf(pushed_parterre) > GrandEstate.parterre_sdf(parterre_center))

	# 4. Golden Clover Rings painted into cut map and paying enhanced Estate golden bonus.
	var gold_spot := Vector2(4.7, 4.7)
	expect("Golden Clover Ring around fountain plaza is flagged in cut map",
		GrandEstate.is_golden_ring(gold_spot) and (main.lawn.cut_data[main.lawn._index(gold_spot) + 3] & 128) != 0)
	var gold_cut: Vector3 = main.lawn.cut(gold_spot, 0.40, Vector2.UP, Game.cut_power())
	expect("mowing Golden Clover Ring yields fresh golden area", gold_cut.z > 0.0)
	main.mower.gold_area = 1.0
	var coins_before_gold := Game.coins
	main._on_mowed(1.0, 0.0, main.mower)
	var expected_gold_pay: float = (8.0 * Game.coin_multiplier() + 8.0 * Game.estate_golden_multiplier() * (2.0 if Game.levels[&"mulch"] else 1.0) * Game.prestige.golden_bonus_multiplier()) * (1.0 + main.flow) * main.weather.coin_multiplier()
	expect("Grand Estate golden clover ring pays enhanced golden bonus",
		is_equal_approx(Game.coins - coins_before_gold, expected_gold_pay))

	# 5. Ancient multi-pass overgrowth & hedge clumps reward Tier 6 Master Deck + Elite Buddy.
	var high_pass_found := false
	for sy in range(-14, 15, 2):
		for sx in range(-14, 15, 2):
			if main.lawn.required_passes_at(Vector2(sx, sy)) >= 15:
				high_pass_found = true
				break
		if high_pass_found: break
	expect("Grand Estate spawns dense ancient multi-pass overgrowth (>= 15 passes)", high_pass_found)
	var hedge_keys: Array = main.garden.estate.hedges.keys()
	expect("Grand Estate spawns ancient hedge clumps", hedge_keys.size() >= 20)
	var push_hedge: Vector2 = hedge_keys[0]
	var carve_hedge: Vector2 = hedge_keys[1]
	main.mower.place(push_hedge + Vector2.DOWN * 0.60, 0)
	main.mower.want = Vector2.UP
	main.mower.active = true
	for i in 12: main.mower._physics_process(1.0 / 60)
	expect("ancient hedge resists without Master Deck", main.garden.estate.hedges.has(push_hedge))
	for i in 55: main.mower._physics_process(1.0 / 60)
	expect("pushing trims ancient hedge without teleporting",
		not main.garden.estate.hedges.has(push_hedge) and main.mower.ground().distance_to(push_hedge) < 1.8)
	var power_before := Game.cut_power()
	var radius_before := Game.cut_radius()
	var buddy_scale_before := Game.buddy_scale(&"buddy_blades")
	Game.coins = 200000.0
	expect("Tier 6 Master Deck and Elite Buddy are purchasable",
		Game.buy(&"master_deck") and Game.buy(&"elite_buddy"))
	expect("Master Deck increases cut_power, cut_radius and golden multiplier",
		Game.cut_power() == power_before + 3 and Game.cut_radius() > radius_before and Game.estate_golden_multiplier() >= 3.0)
	expect("Elite Buddy increases buddy_scale and adds golden trim to mower kit",
		Game.buddy_scale(&"buddy_blades") > buddy_scale_before and main.mower._kit.get_child_count() > 0)
	var wallet_before_carve := Game.coins
	main.mower.place(carve_hedge + Vector2.DOWN * 0.56, 0)
	main.mower.want = Vector2.UP
	main.mower._physics_process(1.0 / 60)
	main._harvest()
	expect("Master Deck slices ancient hedge on contact and awards hedge reward",
		not main.garden.estate.hedges.has(carve_hedge) and Game.coins >= wallet_before_carve + Game.hedge_reward())

	# 6. Hidden Estate treasure, formal roses/hydrangeas, dusk fireflies & strutting peacocks return.
	var find_spot: Vector2 = GrandEstate.FINDS[0].spot
	main.lawn.cut(find_spot, 0.55, Vector2.UP, 36)
	main.lawn.cut(Vector2(0.0, 10.0), 14.0, Vector2.UP, 36)
	main._track_progress()
	main.garden.estate._process(0.1)
	expect("Grand Estate treasure is discovered on cut and recorded in Journal",
		&"estate_crown_can" in Game.found and Game.journal.is_discovered(&"estate_crown_can"))
	expect("roses, hydrangeas, fireflies and peacocks appear as Grand Estate restores",
		main.garden.estate._roses.visible_instance_count > 3 and main.garden.estate._hydrangeas.visible_instance_count > 3 and main.garden.estate._fireflies.visible_instance_count > 0 and main.garden.estate._peacocks.visible_instance_count > 0)
	Game.contracts.ensure_board("estate", main.lawn.progress(), true)
	expect("Grand Estate generates dedicated estate contracts",
		Game.contracts.board_lawn == "estate" and Game.contracts.board.size() == 3)

	# 7. Save/load roundtrip preserves Grand Estate state.
	var es_cells: int = main.lawn.cut_cells
	var es_coins := Game.coins
	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	Game.lawn_id = "front"
	Game.estate_unlocked = false
	Game.levels[&"master_deck"] = 0
	Game.levels[&"elite_buddy"] = 0
	Game.load_game()
	main._build_lawn()
	expect("Grand Estate save/load restores lawn, cuts, Tier 6 upgrades, finds and hedges",
		Game.is_estate() and main.lawn.cut_cells == es_cells and Game.levels[&"master_deck"] == 1 and Game.levels[&"elite_buddy"] == 1 and Game.estate_unlocked and &"estate_crown_can" in Game.found and carve_hedge not in main.garden.estate.hedges)

	# 8. Dock travel roundtrip preserves cuts without repaying.
	await main._travel("front")
	expect("dock travels from Grand Estate to Front lawn", Game.lawn_id == "front")
	await main._travel("estate")
	expect("returning to Grand Estate preserves cuts without repaying",
		Game.is_estate() and main.lawn.cut_cells == es_cells and is_equal_approx(Game.coins, es_coins))

	# 9. Grand Finale completion banner + 12000 coin reward + terrace north wall & south return.
	main.lawn.cut(Vector2.ZERO, 36.0, Vector2.UP, 40)
	await wait(0.25)
	expect("Grand Estate completion triggers Grand Finale banner and 12000 coin reward",
		main._won and main.hud._banner_title.text == "Grand Finale: Estate Restored!" and Game.coins >= es_coins + 12000)
	main.mower.place(Vector2(0, -16.8), 0)
	key(KEY_W, true)
	await wait(0.5)
	key(KEY_W, false)
	expect("Grand Estate north manor terrace stops the mower",
		Game.is_estate() and main.state == main.State.MOWING and main.mower.ground().y >= -17.3)
	main.mower.place(Vector2(0, GrandEstate.HALF - 1.5), PI)
	key(KEY_S, true)
	await wait(1.5)
	key(KEY_S, false)
	expect("driving south from Grand Estate returns to previous finale lawn",
		Game.lawn_id == Game.prev_finale_lawn())
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	Game.levels[&"buddy"] = 0


func _vineyard() -> void:
	# 1. Backwards-compatible 4-lawn save migration: Greenhouse >= 97% without vineyard keys unlocks Vineyard.
	var gh_mask := PackedByteArray()
	gh_mask.resize(Lawn.RES * Lawn.RES * 4)
	for i in range(0, gh_mask.size(), 4):
		gh_mask[i] = 255
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		coins = 45678,
		levels = {blades = 15, battery = 15, motor = 14, sharp = 11, mulch = 14, buddy = 0, bramble = 6, overdrive = 8, reed_cutter = 4, hydro_turbine = 3, vine_shears = 4, solar_canopy = 4, buddy_motor = 6, buddy_blades = 6},
		found = ["gh_watering_can"],
		runs = 26,
		lawn = "greenhouse",
		unlocked = ["front", "orchard", "pond", "greenhouse"],
		orchard = false,
		orchard_unlocked = true,
		pond_unlocked = true,
		greenhouse_unlocked = true,
		lawn_progress = {front = 0.99, orchard = 0.98, pond = 0.98, greenhouse = 0.98},
		lawns = {greenhouse = {mask = Marshalls.raw_to_base64(gh_mask.compress(FileAccess.COMPRESSION_ZSTD)), mask_size = gh_mask.size()}},
	}))
	f.close()
	Game.load_game()
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	main._build_lawn()
	for i in Game.levels[&"buddy"]: main._add_buddy()
	main.state = main.State.DOCKED
	main.launch()
	expect("4-lawn save migrates cleanly into Greenhouse with Vineyard unlocked and north gate open",
		Game.is_greenhouse() and main._won and Game.is_lawn_unlocked("vineyard") and (main.garden.gate == null or not main.garden.gate.visible) and is_equal_approx(Game.coins, 45678))
	# 2. Drive north through Greenhouse's open gate into a fresh Vineyard.
	main.mower.place(Vector2(0, -(Greenhouse.HALF - 1.8)), 0)
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	expect("driving north from completed Greenhouse enters a fresh Vineyard", Game.is_vineyard() and main.lawn.progress() == 0 and main.lawn.half == Vineyard.HALF)
	if not Game.is_vineyard(): return
	expect("entering Vineyard unlocks Tier 5 Turbo Mulcher and 3rd Buddy cap",
		Game.vineyard_unlocked and Game.is_unlocked(&"turbo_mulcher") and Game.active_cap(&"buddy") == 3 and Game.active_cap(&"blades") == 12)
	# 3. Terrace wall collision slides smoothly outside; stone ramp is passable.
	var wall_center := Vineyard.TERRACE_WALLS[0].get_center()
	var pushed: Vector2 = main.garden.vineyard.collide(main.mower, wall_center, 1.0 / 60)
	expect("terrace stone wall collision pushes mower outward", pushed.distance_to(wall_center) > 0.05)
	var ramp_center := Vineyard.STONE_RAMPS[0].get_center()
	var on_ramp: Vector2 = main.garden.vineyard.collide(main.mower, ramp_center, 1.0 / 60)
	expect("terrace stone ramp is passable without wall pushback", on_ramp.distance_to(ramp_center) < 0.01)
	# 4. Fragrant lavender rows grant speed & Flow Streak boost when mowed cleanly.
	var lav_row := Vineyard.LAVENDER_ROWS[0]
	var lav_start := Vector2(lav_row.position.x + 1.0, lav_row.get_center().y)
	main.flow = 0.0
	main.mower.place(lav_start, -PI * 0.5)
	key(KEY_D, true)
	await wait(0.9)
	key(KEY_D, false)
	expect("mowing fragrant lavender row boosts flow streak and harvests lavender",
		main.flow >= 0.14 and main.lawn.cut_cells > 20)
	# 5. Thick multi-pass grapevine brush resists without Turbo Mulcher, clears by pushing, and shreds with Turbo Mulcher.
	var brush_keys: Array = main.garden.vineyard.brush.keys()
	expect("Vineyard spawns thick woody grapevine brush clumps", brush_keys.size() >= 20)
	var push_brush: Vector2 = brush_keys[0]
	var turbo_brush: Vector2 = brush_keys[1]
	main.mower.place(push_brush + Vector2.DOWN * 0.58, 0.0)
	main.mower.want = Vector2.UP
	main.mower._physics_process(1.0 / 60)
	expect("woody grapevine brush resists without Turbo Mulcher", main.garden.vineyard.brush.has(push_brush))
	for i in 62: main.mower._physics_process(1.0 / 60)
	expect("pushing through grapevine brush clears it without teleporting",
		not main.garden.vineyard.brush.has(push_brush) and main.mower.ground().distance_to(push_brush) < 1.8)
	# 6. Buy Tier 5 Turbo Mulcher + 3rd Buddy slot and verify kit & brush shredding.
	Game.coins = 500000.0
	main._buy(&"turbo_mulcher")
	main._buy(&"buddy")
	main._buy(&"buddy")
	main._buy(&"buddy")
	expect("Tier 5 Turbo Mulcher and 3rd Buddy can be purchased and spawned",
		Game.levels[&"turbo_mulcher"] == 1 and Game.levels[&"buddy"] == 3 and main.buddies.size() == 3)
	for b_i in main.buddies.size():
		main._set_buddy_mode(b_i, "Pause")
	var wallet := Game.coins
	main.flow = 0.0
	main.lawn.cut(turbo_brush, 0.45, Vector2.UP, Game.cut_power())
	await wait(0.12)
	expect("Turbo Mulcher shreds grapevine brush for bonus coins and flow",
		not main.garden.vineyard.brush.has(turbo_brush) and Game.coins >= wallet + Game.grape_reward() and main.flow >= 0.13)
	# 7. Hidden Vineyard treasure, blooming roses, honeybees, swallows, journal & contracts.
	var find_spot: Vector2 = Vineyard.FINDS[0].spot
	main.lawn.cut(find_spot, 1.3, Vector2.UP, 36)
	main.lawn.cut(Vector2(-9.0, 9.0), 11.0, Vector2.UP, 36)
	main.lawn.cut(Vector2(9.0, 9.0), 11.0, Vector2.UP, 36)
	await wait(0.25)
	expect("Vineyard treasure is discovered and recorded in Journal",
		&"vy_barrel" in Game.found and Game.journal.is_discovered(&"vy_barrel"))
	expect("blooming roses, honeybees, and swallows appear as Vineyard restores",
		main.garden.vineyard._roses.visible_instance_count > 5 and main.garden.vineyard._bees.visible_instance_count > 0 and main.garden.vineyard._swallows.visible_instance_count > 0)
	Game.contracts.rotate_board("vineyard", main.lawn.progress())
	expect("Vineyard generates tiered contracts board", Game.contracts.board_lawn == "vineyard" and Game.contracts.board.size() == 3)
	# 8. Save/load roundtrip preserves Vineyard state, Tier 5 upgrades, 3rd buddy, finds, and brush.
	var vy_cells: int = main.lawn.cut_cells
	var vy_coins := Game.coins
	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	Game.vineyard_unlocked = false
	Game.levels[&"turbo_mulcher"] = 0
	Game.levels[&"buddy"] = 0
	Game.load_game()
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	main._build_lawn()
	for i in Game.levels[&"buddy"]: main._add_buddy()
	expect("Vineyard save/load restores lawn, cuts, Tier 5 Turbo Mulcher, 3rd buddy, finds and brush",
		Game.is_vineyard() and main.lawn.cut_cells == vy_cells and Game.levels[&"turbo_mulcher"] == 1 and Game.levels[&"buddy"] == 3 and main.buddies.size() == 3 and Game.vineyard_unlocked and &"vy_barrel" in Game.found and turbo_brush not in main.garden.vineyard.brush)
	# 9. Seamless 5-lawn dock travel (4 compact buttons in 2x2 grid).
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("Vineyard dock shows 4 travel buttons for all other lawns",
		main.hud._travel.visible and main.hud._travel_alt.visible and main.hud._travel_third.visible and main.hud._travel_fourth.visible)
	await main._travel("front")
	expect("dock travels from Vineyard to Front lawn", Game.lawn_id == "front")
	await main._travel("vineyard")
	expect("returning to Vineyard preserves cuts without repaying", Game.is_vineyard() and main.lawn.cut_cells == vy_cells and is_equal_approx(Game.coins, vy_coins))
	# 10. Vineyard completion earns golden harvest + 12000 coins; far north wall stops mower; south gate returns to Greenhouse.
	main.lawn.cut(Vector2.ZERO, 38.0, Vector2.UP, 36)
	await wait(0.25)
	expect("Vineyard completion earns golden harvest and 12000 coins",
		main._won and main.hud._banner_title.text == "Vineyard restored" and Game.coins >= vy_coins + 12000)
	main.mower.place(Vector2(0, -(Vineyard.HALF - 0.6)), 0)
	key(KEY_W, true)
	await wait(0.6)
	key(KEY_W, false)
	expect("Vineyard far north wall stops the mower", Game.is_vineyard() and main.state == main.State.MOWING and main.mower.ground().y < -(Vineyard.HALF - 0.6))
	main.mower.place(Vector2(0, Vineyard.HALF - 1.4), PI)
	key(KEY_S, true)
	for _step in 30:
		if Game.is_greenhouse(): break
		await wait(0.05)
	key(KEY_S, false)
	await wait(0.1)
	expect("driving south from Vineyard returns to Greenhouse north gate", Game.is_greenhouse() and main.mower.ground().distance_to(Greenhouse.NORTH_GATE) < 2.5)
	# Reset buddies cleanly before _prestige() so downstream tests start with expected buddy count.
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	Game.levels[&"buddy"] = 0


func _prestige() -> void:
	# 1. Legacy save without a prestige block loads as a fresh Season 1.
	var legacy := FileAccess.open(Game.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({coins = 500, levels = Game.levels, runs = 3, found = Game.found}))
	legacy.close()
	Game.load_game()
	main._build_lawn()
	expect("legacy save without prestige loads as Season 1",
		Game.prestige.season == 1 and Game.prestige.tokens == 0 and not Game.prestige.has_any_perk() and not Game.prestige.can_prestige())
	# 2. All lawns are required, and the dock button appears once they are done.
	Game.prestige.mark_lawn_completed("front")
	Game.prestige.mark_lawn_completed("orchard")
	Game.prestige.mark_lawn_completed("pond")
	Game.prestige.mark_lawn_completed("greenhouse")
	Game.prestige.mark_lawn_completed("vineyard")
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("earlier lawns alone cannot prestige without Grand Estate", not Game.prestige.can_prestige() and not main.hud._prestige_btn.visible)
	Game.prestige.mark_lawn_completed("estate")
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("restoring all six lawns unlocks Next Season at the dock", Game.prestige.can_prestige() and main.hud._prestige_btn.visible)
	expect("Season Perks tab appears once prestige is available", main.hud._shop_tabs.visible and Game.prestige.is_perks_tab_visible())
	# 3. Prompt opens and closes.
	main.hud.open_prestige_prompt()
	expect("Next Season prompt opens with Season 2 details", main.hud.is_prompt_open() and "2" in main.hud._prompt_title.text and "3" in main.hud._prompt_body.text)
	var prev_state: int = main.state
	main.state = main.State.DOCKED
	for code: Key in [KEY_SPACE, KEY_J, KEY_P]:
		key(code, true); key(code, false)
	await wait(0.05)
	expect("game shortcuts do nothing behind the Next Season prompt",
		main.state == main.State.DOCKED and main.hud.is_prompt_open() and not main.hud.is_journal_open() and not main.photo_mode.active)
	main.state = prev_state
	main.hud.close_prompt()
	expect("Next Season prompt closes", not main.hud.is_prompt_open())
	# 4. Starting the next season advances and resets the run.
	Game.coins = 1234.0
	Game.runs = 5
	Game.levels[&"buddy"] = 1
	main._add_buddy()
	await main._start_next_season()
	expect("Next Season advances to Season 2 and awards 3 Season Seeds", Game.prestige.season == 2 and Game.prestige.tokens == 3 and Game.prestige.total_tokens_earned == 3)
	expect("Next Season resets lawn, wallet, upgrades, finds and buddies",
		Game.lawn_id == "front" and Game.unlocked == ["front"] and is_zero_approx(Game.coins) and Game.runs == 0 and Game.found.is_empty() and Game.levels[&"blades"] == 0 and Game.levels[&"reed_cutter"] == 0 and Game.levels[&"vine_shears"] == 0 and Game.levels[&"solar_canopy"] == 0 and main.buddies.is_empty() and main.lawn.progress() == 0 and not main.hud._prestige_btn.visible)
	expect("Season 2 raises grass toughness and coin multiplier", Game.prestige.toughness_bonus() > 0 and Game.prestige.season_coin_multiplier() > 1.0)
	expect("Next Season opens on the Season Perks tab", main.hud.get_shop_tab() == "perks" and main.hud._perks_box.visible)
	# 5. Buy all four permanent perks and observe their live effects.
	Game.prestige.tokens += 40
	var battery_before := Game.battery_seconds()
	var width_before := Game.prestige.golden_width_scale()
	var golden_before := Game.prestige.golden_bonus_multiplier()
	var buddy_before := Game.buddy_scale(&"buddy_motor")
	var coins_before := Game.coin_multiplier()
	var bought := true
	for id in Prestige.PERKS:
		main._buy_perk(id)
		if Game.prestige.perk_level(id) != 1: bought = false
	expect("all four permanent perks can be bought", bought)
	expect("Head Start Battery adds 6 s of battery", is_equal_approx(Game.battery_seconds() - battery_before, 6.0))
	expect("Golden Grass Rate widens strips and boosts golden bonus", Game.prestige.golden_width_scale() > width_before and Game.prestige.golden_bonus_multiplier() > golden_before)
	expect("Buddy Turbo raises buddy scale", Game.buddy_scale(&"buddy_motor") > buddy_before)
	expect("Harvest Multiplier raises coin multiplier", Game.coin_multiplier() > coins_before)
	var tokens_after := Game.prestige.tokens
	# 6. Save and reload keep the season and every perk.
	Game.save_game(main.lawn.cut_data)
	Game.prestige.reset()
	expect("prestige reset returns to Season 1 with no perks", Game.prestige.season == 1 and Game.prestige.tokens == 0 and not Game.prestige.has_any_perk())
	Game.load_game()
	main._build_lawn()
	expect("save restores season, seeds and all four perk levels",
		Game.prestige.season == 2 and Game.prestige.tokens == tokens_after and Game.prestige.perk_level(&"head_start_battery") == 1 and Game.prestige.perk_level(&"golden_grass_rate") == 1 and Game.prestige.perk_level(&"buddy_turbo") == 1 and Game.prestige.perk_level(&"harvest_multiplier") == 1)
	# 7. Season 2 -> 3 pays 5 seeds and keeps permanent perks while resetting upgrades.
	Game.prestige.unlock_all_for_prestige()
	Game.levels[&"blades"] = 3
	Game.coins = 77.0
	await main._start_next_season()
	expect("Season 2 to 3 awards 5 seeds and keeps permanent perks",
		Game.prestige.season == 3 and Game.prestige.tokens == tokens_after + 5 and Game.prestige.perk_level(&"head_start_battery") == 1 and Game.prestige.perk_level(&"golden_grass_rate") == 1 and Game.prestige.perk_level(&"buddy_turbo") == 1 and Game.prestige.perk_level(&"harvest_multiplier") == 1)
	expect("Season 3 resets standard upgrades and coins", Game.levels[&"blades"] == 0 and is_zero_approx(Game.coins) and Game.lawn_id == "front" and main.lawn.progress() == 0)


func _save_slots_and_title() -> void:
	var prev_base := SaveSlots.base_dir
	var prev_path := Game.save_path
	SaveSlots.base_dir = "user://check_slots/"
	DirAccess.make_dir_recursive_absolute(SaveSlots.base_dir)
	for i in range(1, SaveSlots.SLOT_COUNT + 1):
		SaveSlots.delete_slot(i)
	if FileAccess.file_exists(SaveSlots.legacy_path()):
		DirAccess.remove_absolute(SaveSlots.legacy_path())

	# 1. Legacy overgrown.json seamlessly migrates into Slot 1.
	var legacy_file := FileAccess.open(SaveSlots.legacy_path(), FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({
		coins = 777.0,
		levels = {blades = 3, motor = 2},
		found = ["gnome"],
		runs = 6,
		lawn = "front",
		unlocked = ["front"],
		prestige = {season = 2, tokens = 4, total_tokens_earned = 4, completed_lawns = [], perks = {}},
		lawn_progress = {front = 0.64, orchard = 0.0, pond = 0.0},
	}))
	legacy_file.close()
	var migrated := SaveSlots.migrate_legacy()
	expect("legacy overgrown.json migrates into Slot 1", migrated and SaveSlots.slot_exists(1) and not FileAccess.file_exists(SaveSlots.legacy_path()))
	var s1 := SaveSlots.get_summary(1)
	expect("migrated Slot 1 summary preserves lawn, progress, coins, season and runs",
		s1.exists and s1.lawn_id == "front" and is_equal_approx(float(s1.progress), 0.64) and is_equal_approx(float(s1.coins), 777.0) and int(s1.season) == 2 and int(s1.runs) == 6)

	# 2. 3-slot isolation: write distinct states to Slots 1, 2, 3 and verify no bleed.
	Game.select_slot(1)
	Game.load_game()
	expect("loading Slot 1 restores migrated coins and upgrades", is_equal_approx(Game.coins, 777.0) and Game.levels[&"blades"] == 3 and Game.runs == 6 and Game.prestige.season == 2)

	Game.select_slot(2)
	Game.clear_state()
	Game.lawn_id = "orchard"
	Game.unlock_orchard()
	Game.coins = 3000.0
	Game.cosmetics.buy(&"paint", &"meadow_sage")
	Game.cosmetics.equip(&"paint", &"meadow_sage")
	Game.coins = 2450.0
	Game.runs = 11
	Game.levels[&"blades"] = 5
	Game.prestige.season = 3
	Game.journal.discover(&"duck")
	Game.contracts.ensure_board("orchard", 0.42)
	Game.contracts.accept_index(0)
	main._build_lawn(42)
	Game.save_game(main.lawn.cut_data, main.lawn.progress())

	Game.select_slot(3)
	Game.clear_state()
	Game.lawn_id = "pond"
	Game.unlock_pond()
	Game.coins = 8888.0
	Game.runs = 19
	Game.levels[&"reed_cutter"] = 2
	main._build_lawn(75)
	Game.save_game(main.lawn.cut_data, main.lawn.progress())

	# Verify summaries for all 3 slots are independent and accurate.
	var summaries := SaveSlots.all_summaries()
	expect("all 3 save slots report independent summary metadata",
		summaries.size() == 3
		and summaries[0].lawn_id == "front" and is_equal_approx(float(summaries[0].coins), 777.0)
		and summaries[1].lawn_id == "orchard" and is_equal_approx(float(summaries[1].coins), 2450.0) and int(summaries[1].season) == 3 and float(summaries[1].progress) >= 0.40
		and summaries[2].lawn_id == "pond" and is_equal_approx(float(summaries[2].coins), 8888.0) and int(summaries[2].runs) == 19 and float(summaries[2].progress) >= 0.72)

	# Reload Slot 1 and Slot 2 to confirm full isolation including cosmetics, journal, and contracts.
	Game.select_slot(1)
	Game.load_game()
	expect("Slot 1 stays isolated after saving Slots 2 and 3 (including cosmetics/journal/contracts)",
		Game.lawn_id == "front" and is_equal_approx(Game.coins, 777.0) and Game.levels[&"blades"] == 3 and Game.levels[&"reed_cutter"] == 0
		and Game.cosmetics.equipped_id(&"paint") == &"classic_cream"
		and not Game.journal.is_discovered(&"duck")
		and Game.contracts.get_active().is_empty())
	Game.select_slot(2)
	Game.load_game()
	expect("Slot 2 restores Orchard state, cosmetics, journal and contracts without leaking Slot 3 data",
		Game.lawn_id == "orchard" and is_equal_approx(Game.coins, 2450.0) and Game.levels[&"blades"] == 5 and Game.prestige.season == 3 and Game.levels[&"reed_cutter"] == 0
		and Game.cosmetics.equipped_id(&"paint") == &"meadow_sage"
		and Game.journal.is_discovered(&"duck")
		and not Game.contracts.get_active().is_empty())

	# 3. Crash-safe atomic saves, .bak creation, corrupt-primary recovery, and full file cleanup.
	Game.select_slot(2)
	var slot2_path := SaveSlots.slot_path(2)
	var slot2_bak := SaveSlots.backup_path(slot2_path)
	var slot2_tmp := SaveSlots.temp_path(slot2_path)
	Game.coins = 3333.0
	Game.runs = 12
	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	expect("second atomic save creates .bak of previous valid save and leaves no .tmp",
		FileAccess.file_exists(slot2_path) and FileAccess.file_exists(slot2_bak) and not FileAccess.file_exists(slot2_tmp))

	# Truncate/corrupt primary .json and verify automatic recovery from .bak.
	var corrupt_file := FileAccess.open(slot2_path, FileAccess.WRITE)
	corrupt_file.store_string("{\"coins\": 9999, \"levels\":")
	corrupt_file.close()
	Game.clear_state()
	Game.select_slot(2)
	Game.load_game()
	expect("corrupt primary .json automatically recovers previous valid save from .bak",
		Game.lawn_id == "orchard" and is_equal_approx(Game.coins, 2450.0) and Game.runs == 11 and Game.levels[&"blades"] == 5)
	var recovered_summary := SaveSlots.get_summary(2)
	expect("slot summary matches recovered .bak state",
		recovered_summary.exists and recovered_summary.lawn_id == "orchard" and is_equal_approx(float(recovered_summary.coins), 2450.0))

	# Missing primary .json with valid .bak still reports slot_exists and recovers cleanly.
	DirAccess.remove_absolute(slot2_path)
	expect("slot_exists remains true when primary is missing but .bak exists", SaveSlots.slot_exists(2))
	Game.clear_state()
	Game.load_game()
	expect("missing primary .json recovers from .bak cleanly",
		is_equal_approx(Game.coins, 2450.0) and Game.runs == 11 and FileAccess.file_exists(slot2_path))

	# Leave a stray .tmp alongside .json and .bak, then confirm delete_slot removes all three.
	var stray_tmp := FileAccess.open(slot2_tmp, FileAccess.WRITE)
	stray_tmp.store_string("partial")
	stray_tmp.close()
	var deleted := SaveSlots.delete_slot(2)
	expect("deleting Slot 2 removes .json, .bak, and .tmp while leaving other slots intact",
		deleted and not SaveSlots.slot_exists(2)
		and not FileAccess.file_exists(slot2_path) and not FileAccess.file_exists(slot2_bak) and not FileAccess.file_exists(slot2_tmp)
		and SaveSlots.slot_exists(1) and SaveSlots.slot_exists(3))
	expect("empty Slot 2 summary reports exists=false", not SaveSlots.get_summary(2).exists)
	expect("migrate_legacy does not resurrect deleted slots", not SaveSlots.migrate_legacy())

	# 4. Title screen, flyover camera, save slots picker, delete modal, and transition into gameplay.
	main.return_to_title()
	await wait(0.15)
	expect("return_to_title enters TITLE state and shows TitleScreen", main.state == main.State.TITLE and main.hud.title_screen.is_open())
	var shot_a: Array = TitleScreen.camera_shot(0.0)
	var shot_b: Array = TitleScreen.camera_shot(2.5)
	expect("title screen flyover camera animates smoothly over the lawn", (shot_a[0] as Vector3).distance_to(shot_b[0] as Vector3) > 1.0)
	expect("Settings hides Title Screen button while on Title Screen", not main.hud._settings_menu._title_btn.visible)

	main.hud.title_screen.show_slots_picker()
	await wait(0.05)
	expect("Save Slots picker opens and shows 3 slot cards", main.hud.title_screen.is_slots_open() and main.hud.title_screen._slot_cards.size() == 3)
	main.hud.title_screen.open_delete_confirm(3)
	await wait(0.05)
	expect("delete confirmation modal opens for Slot 3", main.hud.title_screen.is_confirm_open() and "Slot 3" in main.hud.title_screen._confirm_title.text)
	main.hud.title_screen._on_confirm_accepted()
	await wait(0.05)
	expect("confirming delete removes Slot 3 and closes modal", not SaveSlots.slot_exists(3) and not main.hud.title_screen.is_confirm_open())

	# Transition from Title Screen into Slot 1 gameplay.
	main.hud.title_screen.play_slot_requested.emit(1, false)
	await wait(0.55)
	expect("playing Slot 1 transitions cleanly from Title Screen into MOWING",
		main.state == main.State.MOWING and not main.hud.title_screen.is_open() and Game.active_slot == 1 and is_equal_approx(Game.coins, 777.0))
	expect("Settings shows Title Screen button during gameplay", main.hud._settings_menu._title_btn.visible)

	# Clean up isolated slot test directory and restore state.
	for i in range(1, SaveSlots.SLOT_COUNT + 1):
		SaveSlots.delete_slot(i)
	DirAccess.remove_absolute(SaveSlots.base_dir)
	SaveSlots.base_dir = prev_base
	Game.save_path = prev_path


func _journal() -> void:
	# 1. Catalog counts across all 4 categories.
	expect("journal catalog tracks 26 treasures, 15 wildlife, 15 botanicals, 10 milestones",
		Game.journal.category_progress(&"treasures").y == 26
		and Game.journal.category_progress(&"wildlife").y == 15
		and Game.journal.category_progress(&"botanicals").y == 15
		and Game.journal.category_progress(&"milestones").y == 10
		and Game.journal.total_progress().y == 66)

	# 2. Legacy save without journal block auto-backfills found treasures & restored lawns.
	var legacy := FileAccess.open(Game.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({
		coins = 250, levels = Game.levels, runs = 4,
		found = ["gnome", "duck", "pail", "pond_duck"],
		orchard_unlocked = true, pond_unlocked = true,
		unlocked = ["front", "orchard", "pond"],
	}))
	legacy.close()
	Game.journal.reset()
	Game.load_game()
	main._build_lawn()
	expect("legacy save backfills found treasures into journal",
		Game.journal.is_discovered(&"gnome") and Game.journal.is_discovered(&"duck")
		and Game.journal.is_discovered(&"pail") and Game.journal.is_discovered(&"pond_duck"))
	expect("legacy save backfills restored lawn wildlife, botanicals and milestones",
		Game.journal.is_discovered(&"wildlife_front_butterfly") and Game.journal.is_discovered(&"wildlife_front_songbird")
		and Game.journal.is_discovered(&"botanical_front_daisy") and Game.journal.is_discovered(&"botanical_orchard_apple")
		and Game.journal.is_discovered(&"milestone_front_restored") and Game.journal.is_discovered(&"milestone_orchard_restored"))

	# 3. Live discovery updates unread badge and unlocks rewards.
	Game.reset()
	main._build_lawn()
	main.state = main.State.MOWING
	expect("fresh reset starts with empty journal", Game.journal.total_progress().x == 0 and Game.journal.claimable_count() == 0)
	for def in Garden.TREASURES:
		Game.find_treasure(def.id, def.reward)
	expect("finding all 7 Front Lawn treasures makes Front Lawn Finds claimable",
		Game.journal.can_claim(&"reward_front_treasures") and Game.journal.claimable_count() >= 1 and main.hud._journal_badge.visible)

	# 4. Open Journal via J key, verify modal pauses tree, switch tabs, and click Claim button.
	key(KEY_J, true); key(KEY_J, false)
	await wait(0.1)
	expect("J opens Garden Journal modal and pauses the tree", main.hud.is_journal_open() and get_tree().paused and Game.journal.unread_count() == 0)
	var claim_btn: Button = main.hud._journal_panel.get_claim_button(&"reward_front_treasures")
	expect("claimable reward renders a Claim button in the modal", claim_btn != null)
	var coins_before := Game.coins
	if claim_btn:
		claim_btn.pressed.emit()
		await wait(0.05)
	expect("claiming Front Lawn Finds awards +350 coins and marks it claimed",
		is_equal_approx(Game.coins - coins_before, 350.0)
		and Game.journal.is_claimed(&"reward_front_treasures")
		and not Game.journal.can_claim(&"reward_front_treasures")
		and main.hud._banner_title.text == "Front Lawn Finds")
	# Duplicate claim is rejected.
	var dup := Game.claim_journal_reward(&"reward_front_treasures")
	expect("already-claimed reward cannot be claimed twice", not dup.get("ok", false) and is_equal_approx(Game.coins - coins_before, 350.0))

	# 5. Wildlife completion reward awards both coins and Season Seeds.
	Game.sync_journal("front", 0.5)
	Game.sync_journal("orchard", 0.5)
	Game.sync_journal("pond", 0.5)
	Game.sync_journal("greenhouse", 0.5)
	Game.sync_journal("vineyard", 0.5)
	Game.sync_journal("estate", 0.5)
	expect("restoring all 6 lawns to 50% discovers all 15 wildlife and 15 botanicals",
		Game.journal.category_progress(&"wildlife").x == 15 and Game.journal.category_progress(&"botanicals").x == 15)
	main.hud._journal_panel.select_tab(&"wildlife")
	await wait(0.05)
	var seeds_before := Game.prestige.tokens
	coins_before = Game.coins
	var wild_btn: Button = main.hud._journal_panel.get_claim_button(&"reward_all_wildlife")
	if wild_btn:
		wild_btn.pressed.emit()
		await wait(0.05)
	expect("Wildlife Sanctuary reward awards +1400 coins and +1 Season Seed",
		is_equal_approx(Game.coins - coins_before, 1400.0)
		and Game.prestige.tokens == seeds_before + 1
		and Game.journal.is_claimed(&"reward_all_wildlife"))

	# Close Journal via Esc.
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.1)
	expect("Esc closes Garden Journal and unpauses the tree", not main.hud.is_journal_open() and not get_tree().paused)

	# 6. Save/load persistence of journal discoveries and claimed rewards.
	var disc_before := Game.journal.total_progress().x
	Game.save_game(main.lawn.cut_data)
	Game.journal.reset()
	expect("journal reset clears memory before reload test", Game.journal.total_progress().x == 0)
	Game.load_game()
	expect("save/load restores exact journal discoveries and claimed rewards",
		Game.journal.total_progress().x == disc_before
		and Game.journal.is_claimed(&"reward_front_treasures")
		and Game.journal.is_claimed(&"reward_all_wildlife"))

	# 7. Next Season preserves journal discoveries and unlocks Season 2 milestone.
	Game.prestige.unlock_all_for_prestige()
	await main._start_next_season()
	expect("Next Season preserves journal progress and discovers Season 2 milestone",
		Game.journal.is_discovered(&"gnome")
		and Game.journal.is_claimed(&"reward_front_treasures")
		and Game.journal.is_discovered(&"milestone_season_2"))


func _cosmetics() -> void:
	# 1. Legacy save without cosmetics loads with defaults.
	var legacy := FileAccess.open(Game.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({coins = 100, levels = Game.levels, runs = 1, found = []}))
	legacy.close()
	Game.load_game()
	main._build_lawn()
	expect("legacy save without cosmetics loads defaults",
		Game.cosmetics.equipped_id(&"paint") == &"classic_cream" and Game.cosmetics.equipped_id(&"decal") == &"none" and Game.cosmetics.equipped_id(&"headlight") == &"standard" and Game.cosmetics.equipped_id(&"topper") == &"none")
	expect("milestone cosmetics stay locked on fresh save",
		not Game.cosmetics.is_unlocked(&"paint", &"orchard_red") and not Game.cosmetics.is_unlocked(&"paint", &"pond_teal") and not Game.cosmetics.is_unlocked(&"paint", &"midnight_gold") and not Game.cosmetics.is_unlocked(&"decal", &"daisy_trim"))
	# 2. Paint & Style tab in dock shop + coin purchase + 3D application.
	Game.coins = 1500.0
	Game.levels[&"blades"] = 3
	Game.levels[&"battery"] = 3
	Game.upgraded.emit(&"blades")
	main.hud.show_shop(main.trip, main.lawn.progress())
	main.hud._tab_style.emit_signal("pressed")
	await wait(0.05)
	expect("Paint & Style tab opens in dock shop", main.hud.get_shop_tab() == "style" and (main.hud._style_ui.root as Control).visible)
	var before_coins := Game.coins
	(main.hud._style_ui.cards[&"paint"][&"meadow_sage"].button as Button).emit_signal("pressed")
	await wait(0.05)
	var body := main.mower._model.find_child("Body", true, false) as MeshInstance3D
	var painted := 0
	for i in body.mesh.get_surface_count():
		if body.get_surface_override_material(i):
			painted += 1
			expect("only Basil's enamel changes paint", body.mesh.surface_get_material(i).resource_name == "Ocean")
	expect("buying Meadow Sage deducts 250 coins, equips paint, and tints Body",
		Game.cosmetics.equipped_id(&"paint") == &"meadow_sage" and is_equal_approx(Game.coins, before_coins - 250.0) and painted == 1 and body.material_override == null)
	# Buy decal, headlight, topper and check 3D attachments alongside upgrades.
	main._select_cosmetic(&"decal", &"racing_stripe")
	main._select_cosmetic(&"headlight", &"warm_lantern")
	main._select_cosmetic(&"topper", &"sprout_leaf")
	await wait(0.05)
	var kit: MowerKit = main.mower._kit
	var antenna := main.mower._model.find_child("Antenna", true, false) as Node3D
	expect("cosmetic 3D meshes attach cleanly alongside upgrade parts",
		kit.get_node_or_null("CosmeticDecal") != null and kit.get_node_or_null("CosmeticHeadlights") != null and antenna.get_node_or_null("CosmeticTopper") != null and kit._eco_lamps.size() == 2)
	# 3. Progression milestones & Season Seed purchase.
	Game.found.assign([&"gnome", &"ball", &"teapot", &"boots"])
	Game.unlock_pond()
	Game.prestige.season = 2
	Game.prestige.tokens = 2
	expect("milestones unlock Orchard Red, Pond Teal, Midnight Gold, Daisy Trim, Twin Rally, Tiny Flag, Golden Apple",
		Game.cosmetics.is_unlocked(&"paint", &"orchard_red") and Game.cosmetics.is_unlocked(&"paint", &"pond_teal") and Game.cosmetics.is_unlocked(&"paint", &"midnight_gold") and Game.cosmetics.is_unlocked(&"decal", &"daisy_trim") and Game.cosmetics.is_unlocked(&"headlight", &"twin_rally") and Game.cosmetics.is_unlocked(&"topper", &"tiny_flag") and Game.cosmetics.is_unlocked(&"topper", &"golden_apple"))
	main._select_cosmetic(&"decal", &"golden_leaf")
	main._select_cosmetic(&"paint", &"midnight_gold")
	main._select_cosmetic(&"headlight", &"twin_rally")
	main._select_cosmetic(&"topper", &"golden_apple")
	await wait(0.05)
	expect("Season Seed buys Golden Leaf and equips Midnight Gold + Twin Rally + Golden Apple",
		Game.prestige.tokens == 1 and Game.cosmetics.equipped_id(&"decal") == &"golden_leaf" and Game.cosmetics.equipped_id(&"paint") == &"midnight_gold" and Game.cosmetics.equipped_id(&"headlight") == &"twin_rally" and Game.cosmetics.equipped_id(&"topper") == &"golden_apple" and is_equal_approx(main.mower._headlight.spot_range, 4.8))
	# 4. Save and reload persistence.
	Game.save_game(main.lawn.cut_data)
	Game.cosmetics.reset()
	Game.cosmetics_changed.emit()
	expect("cosmetics reset returns to defaults", Game.cosmetics.equipped_id(&"paint") == &"classic_cream" and Game.cosmetics.equipped_id(&"topper") == &"none")
	Game.load_game()
	await wait(0.05)
	expect("save restores equipped and purchased cosmetics",
		Game.cosmetics.equipped_id(&"paint") == &"midnight_gold" and Game.cosmetics.equipped_id(&"decal") == &"golden_leaf" and Game.cosmetics.equipped_id(&"headlight") == &"twin_rally" and Game.cosmetics.equipped_id(&"topper") == &"golden_apple" and Game.cosmetics.is_unlocked(&"paint", &"meadow_sage"))
	# 5. Prestige keeps cosmetics and recorded milestones.
	Game.prestige.unlock_all_for_prestige()
	await main._start_next_season()
	expect("Next Season keeps equipped cosmetics and earned Orchard/Pond milestones",
		Game.cosmetics.equipped_id(&"paint") == &"midnight_gold" and Game.cosmetics.is_unlocked(&"paint", &"orchard_red") and Game.cosmetics.is_unlocked(&"paint", &"pond_teal") and Game.cosmetics.is_unlocked(&"topper", &"golden_apple"))


func _contracts() -> void:
	# 1. Legacy save without contracts block loads cleanly.
	var legacy := FileAccess.open(Game.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({coins = 100, levels = Game.levels, runs = 1, found = []}))
	legacy.close()
	Game.load_game()
	main._build_lawn()
	expect("legacy save without contracts loads cleanly",
		Game.contracts.completed_count == 0 and Game.contracts.active_id == "" and Game.contracts.board.is_empty())
	# 2. Board generation tailored to front, orchard, and pond with 3 distinct kinds.
	Game.contracts.ensure_board("front", 0.0, true)
	var front_kinds := {}
	for c in Game.contracts.board: front_kinds[str(c.kind)] = true
	expect("front lawn generates 3 distinct contracts", Game.contracts.board.size() == 3 and front_kinds.size() == 3)
	Game.contracts.ensure_board("pond", 0.2, true)
	var pond_hard: Dictionary = Game.contracts.board[2]
	expect("late pond hard contract awards 1 Season Seed",
		str(pond_hard.tier) == "hard" and int(pond_hard.reward_seeds) == 1 and int(pond_hard.reward_coins) > 0)
	# 3. Dock UI Contracts tab and accepting a contract.
	Game.lawn_id = "front"
	main._build_lawn()
	Game.contracts.ensure_board("front", 0.0, true)
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	main.hud.set_shop_tab("contracts")
	expect("dock Contracts tab opens with 3 cards",
		main.hud.get_shop_tab() == "contracts" and (main.hud._contracts_ui.box as Control).visible and (main.hud._contracts_ui.cards as Array).size() == 3)
	main._select_contract(0)
	var chosen_id := Game.contracts.active_id
	expect("selecting a contract activates it", Game.contracts.has_active() and chosen_id == str(Game.contracts.board[0].id))
	# 4. Save/load persistence for board, active contract, and completed count.
	Game.contracts.completed_count = 4
	var saved_board_len := Game.contracts.board.size()
	Game.save_game(main.lawn.cut_data)
	Game.contracts.reset()
	expect("contracts reset clears board and active id", Game.contracts.board.is_empty() and Game.contracts.active_id == "" and Game.contracts.completed_count == 0)
	Game.load_game()
	expect("save/load restores active contract, board and completed count",
		Game.contracts.active_id == chosen_id and Game.contracts.board.size() == saved_board_len and Game.contracts.completed_count == 4)
	# 5. Live HUD tracker, progress tracking, wall-bump failure, and completion rewards.
	Game.contracts.board[0] = {
		id = "test_flow_seed",
		kind = "flow_streak",
		tier = "hard",
		lawn_id = "front",
		title = "Flow Test",
		desc = "Keep flow ≥ 2.0× for 2s",
		icon = "lightning",
		target = 2.0,
		threshold = 2.0,
		reward_coins = 500,
		reward_seeds = 1,
		progress = 0.0,
		failed = false,
		completed = false,
	}
	Game.contracts.accept_id("test_flow_seed")
	main.launch()
	await wait(0.05)
	Contracts.update_hud_tracker(main.hud._contract_hud)
	expect("HUD contract tracker is visible while mowing with active contract", (main.hud._contract_hud.panel as Control).visible)
	var coins_before := Game.coins
	var seeds_before := Game.prestige.tokens
	var completed_before := Game.contracts.completed_count
	main.mower.place(Vector2.ZERO, 0.0)
	main.mower.velocity = Vector2(0, -1.0)
	var done_mid := Game.contracts.tick_trip(1.0, main.mower, main.lawn, 1.0, 0.0)
	expect("flow streak contract tracks partial progress", done_mid.is_empty() and is_equal_approx(float(Game.contracts.get_active().progress), 1.0))
	var done_fin := Game.contracts.tick_trip(1.1, main.mower, main.lawn, 1.0, 0.0)
	if not done_fin.is_empty(): main._on_contract_completed(done_fin)
	expect("completing contract awards coins, 1 Season Seed, increments count and shows toast",
		not done_fin.is_empty() and is_equal_approx(Game.coins - coins_before, 500.0) and Game.prestige.tokens == seeds_before + 1 and Game.contracts.completed_count == completed_before + 1 and main.hud._banner_title.text == "Contract Complete!")
	# 6. Clean gold contract fails on wall bump and hazard contract tracks hazards.
	Game.contracts.board[1] = {
		id = "test_clean_gold",
		kind = "clean_gold",
		tier = "medium",
		lawn_id = "front",
		title = "Golden Line",
		desc = "Cut 1.5 m² of golden grass without bumping a wall",
		icon = "knife",
		target = 1.5,
		threshold = 0.0,
		reward_coins = 250,
		reward_seeds = 0,
		progress = 0.0,
		failed = false,
		completed = false,
	}
	Game.contracts.accept_id("test_clean_gold")
	Game.contracts.begin_trip(main.lawn.progress(), 0.0)
	Game.contracts.record_mowed(0.8)
	main.mower.place(Vector2.ZERO, 0.0)
	Game.contracts.tick_trip(0.1, main.mower, main.lawn, 0.0, 0.0)
	expect("clean gold contract tracks golden grass area", is_equal_approx(float(Game.contracts.get_active().progress), 0.8) and not bool(Game.contracts.get_active().failed))
	var lim: float = main.lawn.half - 0.42
	main.mower.place(Vector2(lim, 0.0), 0.0)
	main.mower.velocity = Vector2(1.0, 0.0)
	Game.contracts.tick_trip(0.1, main.mower, main.lawn, 0.0, 0.0)
	expect("clean gold contract fails when bumping a wall", bool(Game.contracts.get_active().failed))


func _photo_mode() -> void:
	Game.lawn_id = "front"
	main._build_lawn(60)
	main.state = main.State.DOCKED
	main.launch()
	await wait(0.05)
	var pm: PhotoMode = main.photo_mode
	expect("photo mode starts inactive", pm != null and not pm.active)
	# Enter via P key while mowing.
	key(KEY_P, true); key(KEY_P, false)
	await get_tree().process_frame
	expect("P enters photo mode, pauses game, and hides gameplay HUD",
		pm.active and get_tree().paused and not main.hud.visible and pm.visible)
	# Camera orbit and WASD movement.
	var cam_before: Vector3 = main.camera.position
	pm.set_camera_orbit(Vector3(1.5, 0.4, -1.0), 0.7, 0.5, 6.0)
	expect("photo mode orbital camera moves cleanly", cam_before.distance_to(main.camera.position) > 0.5)
	# Switch across all 4 visual filter presets.
	var ids: Array[StringName] = []
	for k in [KEY_2, KEY_3, KEY_4, KEY_1]:
		key(k, true); key(k, false)
		await get_tree().process_frame
		ids.append(pm.current_preset().id)
	expect("photo mode cycles all 4 visual filter presets",
		ids == [&"warm_film", &"golden_bloom", &"crisp_pastel", &"natural"] and PhotoMode.PRESETS.size() == 4)
	# Hide UI toggle via H key.
	key(KEY_H, true); key(KEY_H, false)
	await get_tree().process_frame
	var hid := pm.ui_hidden and not pm._chrome.visible
	key(KEY_H, true); key(KEY_H, false)
	await get_tree().process_frame
	expect("H toggles photo mode UI visibility", hid and not pm.ui_hidden and pm._chrome.visible)
	# Snapshot saves PNG to user://photos/.
	pm.set_preset_by_id(&"golden_bloom")
	var saved_path := await pm.take_snapshot()
	var snap_ok := not saved_path.is_empty() and FileAccess.file_exists(saved_path) and FileAccess.get_file_as_bytes(saved_path).size() > 64 and "photos" in saved_path
	expect("photo mode snapshot writes a PNG to user://photos/ with toast",
		snap_ok and pm.last_saved_path == saved_path and "Saved" in pm._toast_label.text)
	if FileAccess.file_exists(saved_path):
		DirAccess.remove_absolute(saved_path)
	# Exit via Escape restores gameplay HUD and unpauses.
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await get_tree().process_frame
	expect("Escape exits photo mode cleanly", not pm.active and not get_tree().paused and main.hud.visible)
	# Settings menu entry point to Photo Mode.
	main.hud.open_settings()
	await get_tree().process_frame
	main.hud._settings_menu.photo_mode_pressed.emit()
	await get_tree().process_frame
	expect("Pause/Settings Photo Mode button enters photo mode", pm.active and not main.hud.is_settings_open())
	pm.exit()
	await get_tree().process_frame
	expect("exiting photo mode after settings entry leaves tree unpaused", not pm.active and not get_tree().paused)


func _timelapse() -> void:
	var tl: Timelapse = main.timelapse
	expect("timelapse controller starts inactive", tl != null and not tl.active)
	Game.lawn_id = "front"
	tl.clear_lawn("front")
	main._build_lawn(0)
	main.state = main.State.DOCKED
	main.launch()
	# Record mowing strokes and verify compact persistence.
	for i in 20:
		main.lawn.cut(Vector2(-4.0 + i * 0.45, 4.0 - (i % 3) * 0.6), 0.45, Vector2.RIGHT)
	var recorded := tl.stroke_count("front")
	expect("mowing records compact timelapse strokes", recorded >= 15)
	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	Game.timelapse_strokes["front"] = []
	Game.load_game()
	expect("timelapse strokes persist through save/load", tl.stroke_count("front") == recorded)
	# Completion banner and dock expose Watch Timelapse button at 97%+.
	Game.masks["front"] = PackedByteArray()
	main._build_lawn(97)
	main._complete()
	expect("97% completion banner shows Watch Timelapse button", main.hud._banner_timelapse_btn.visible)
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("dock shows Watch Timelapse button on restored lawn", main.hud._dock_timelapse_btn.visible)
	# Playback progression and clean exit.
	var cells_before: int = main.lawn.cut_cells
	tl.play()
	await get_tree().process_frame
	expect("timelapse play pauses game, hides HUD, and pulls camera overhead",
		tl.active and get_tree().paused and not main.hud.visible and main.camera.position.y > 10.0)
	tl._process(2.0)
	var mid_prog := tl.progress
	expect("timelapse progresses smoothly through playback", mid_prog > 0.35 and mid_prog < 0.75 and not tl.completed)
	tl.seek_fraction(1.0)
	expect("timelapse completes at 100% playback with Done state", tl.completed and is_equal_approx(tl.progress, 1.0) and tl._skip_btn.text == "Done")
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await get_tree().process_frame
	expect("timelapse exits cleanly and restores lawn state and HUD",
		not tl.active and not get_tree().paused and main.hud.visible and main.lawn.cut_cells == cells_before)


func _gamepad() -> void:
	# 1. Rumble setting defaults to true and persists cleanly.
	expect("rumble defaults to on", Settings.get_value(&"rumble") == true)
	var before_r := Gamepad.rumble_count
	Gamepad._rumble_cd.clear()
	expect("rumble fires for bramble, reed, treasure, upgrade, contract",
		Gamepad.rumble(&"bramble") and Gamepad.rumble(&"reed") and Gamepad.rumble(&"treasure") and Gamepad.rumble(&"upgrade") and Gamepad.rumble(&"contract") and Gamepad.rumble_count == before_r + 5)
	Settings.set_value(&"rumble", false)
	Gamepad._rumble_cd.clear()
	var suppressed_r := Gamepad.rumble_count
	expect("rumble toggle off suppresses vibration pulses", not Gamepad.rumble(&"upgrade") and Gamepad.rumble_count == suppressed_r)
	Settings.load_settings()
	expect("rumble toggle false persists across settings reload", Settings.get_value(&"rumble") == false)
	Settings.set_value(&"rumble", true)

	# 2. Device-switch prompt state (KBM <-> Gamepad + preview override).
	Gamepad.set_prompt_override(0)
	key(KEY_W, true); key(KEY_W, false)
	await wait(0.05)
	expect("keyboard input sets KBM prompt state", not Gamepad.using_gamepad() and "WASD" in main.hud._play_prompts.text and "[J]" in main.hud._journal_btn.text)
	joy_btn(JOY_BUTTON_A, true); joy_btn(JOY_BUTTON_A, false)
	await wait(0.05)
	expect("joypad input switches prompts to Gamepad", Gamepad.using_gamepad() and "[LS]" in main.hud._play_prompts.text and "[X]" in main.hud._journal_btn.text and "[B]" in main.hud._settings_btn.text)
	Gamepad.set_prompt_override(1)
	key(KEY_W, true); key(KEY_W, false)
	await wait(0.05)
	expect("prompt override locks Gamepad prompts despite keyboard input", Gamepad.using_gamepad())
	Gamepad.set_prompt_override(0)
	key(KEY_W, true); key(KEY_W, false)
	await wait(0.05)
	expect("clearing prompt override restores KBM auto-switch", not Gamepad.using_gamepad())

	# 3. Analog left stick deadzone, curve, D-pad steering, and Y Grass Finder while mowing.
	Game.lawn_id = "front"
	main._build_lawn()
	main.state = main.State.DOCKED
	main.launch()
	main.mower.place(Vector2.ZERO, 0.0)
	joy_axis(JOY_AXIS_LEFT_X, 0.10)
	joy_axis(JOY_AXIS_LEFT_Y, -0.10)
	expect("stick inside deadzone produces zero drive vector", Gamepad.read_drive_vector() == Vector2.ZERO)
	joy_axis(JOY_AXIS_LEFT_X, 0.0)
	joy_axis(JOY_AXIS_LEFT_Y, -0.55)
	var half_v := Gamepad.read_drive_vector()
	joy_axis(JOY_AXIS_LEFT_Y, -1.0)
	var full_v := Gamepad.read_drive_vector()
	expect("analog stick scales smoothly with tilt", half_v.length() > 0.15 and half_v.length() < full_v.length() and is_equal_approx(full_v.length(), 1.0))
	var start_pos: Vector2 = main.mower.ground()
	await wait(0.6)
	joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	expect("left stick drives the mower forward", main.mower.ground().y < start_pos.y - 0.5)
	main.mower.place(Vector2.ZERO, 0.0)
	var dpad_start: Vector2 = main.mower.ground()
	joy_btn(JOY_BUTTON_DPAD_RIGHT, true)
	await wait(0.8)
	joy_btn(JOY_BUTTON_DPAD_RIGHT, false)
	expect("D-pad drives the mower right", main.mower.ground().x > dpad_start.x + 0.3)
	Gamepad.reset_virtual_axes()
	main.lawn.cut(main.mower.ground(), 2.5, Vector2.UP)
	joy_btn(JOY_BUTTON_Y, true); joy_btn(JOY_BUTTON_Y, false)
	await wait(0.1)
	expect("Y triggers Grass Finder beacons and HUD pointer", main.grass_finder.is_active() and main.hud.is_patch_guide_visible() and main.hud._patch_pointer.finder_mode)

	# 4. Dock Shop UI focus traversal, LB/RB tab cycling, Buddy Panel, and Next Season prompt.
	Game.add_coins(5000)
	Game.prestige.unlock_all_for_prestige()
	if main.buddies.is_empty(): main._buy(&"buddy")
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	main.hud.set_shop_tab("upgrades")
	await wait(0.05)
	joy_btn(JOY_BUTTON_DPAD_DOWN, true); joy_btn(JOY_BUTTON_DPAD_DOWN, false)
	await wait(0.05)
	var f0 := get_viewport().gui_get_focus_owner()
	expect("Dock Shop grabs focus and shows LB/RB tab badges on gamepad", f0 != null and main.hud._shop.is_ancestor_of(f0) and main.hud._shop_lb.visible and main.hud._shop_rb.visible)
	joy_btn(JOY_BUTTON_RIGHT_SHOULDER, true); joy_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(0.05)
	var tab1: String = main.hud.get_shop_tab()
	joy_btn(JOY_BUTTON_RIGHT_SHOULDER, true); joy_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(0.05)
	var tab2: String = main.hud.get_shop_tab()
	joy_btn(JOY_BUTTON_RIGHT_SHOULDER, true); joy_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(0.05)
	var tab3: String = main.hud.get_shop_tab()
	joy_btn(JOY_BUTTON_LEFT_SHOULDER, true); joy_btn(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.05)
	expect("LB/RB cycles all Dock Shop tabs cleanly", tab1 == "contracts" and tab2 == "style" and tab3 == "perks" and main.hud.get_shop_tab() == "style")
	var shop_ok := true
	for _i in 6:
		joy_btn(JOY_BUTTON_DPAD_DOWN, true); joy_btn(JOY_BUTTON_DPAD_DOWN, false)
		await wait(0.02)
		if not Gamepad.is_focus_inside(main.hud._shop): shop_ok = false
	expect("Dock Shop D-pad traversal has zero dead-end focus traps", shop_ok)
	main.hud.open_prestige_prompt()
	await wait(0.05)
	expect("Next Season prompt focuses cleanly on gamepad", Gamepad.is_focus_inside(main.hud._prompt))
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await wait(0.05)
	expect("B closes Next Season prompt and restores Dock Shop focus", not main.hud.is_prompt_open() and Gamepad.is_focus_inside(main.hud._shop))

	# 5. Garden Journal X toggle + LB/RB tab cycling + B close.
	joy_btn(JOY_BUTTON_X, true); joy_btn(JOY_BUTTON_X, false)
	await wait(0.05)
	var jtab0: StringName = main.hud._journal_panel.get_active_tab()
	joy_btn(JOY_BUTTON_RIGHT_SHOULDER, true); joy_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(0.05)
	var jtab1: StringName = main.hud._journal_panel.get_active_tab()
	expect("X opens Garden Journal and RB cycles its tabs", main.hud.is_journal_open() and jtab1 != jtab0 and Gamepad.is_focus_inside(main.hud._journal_panel))
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await wait(0.05)
	expect("B closes Garden Journal", not main.hud.is_journal_open())

	# 6. Settings Menu B open + LB/RB to Controls tab + Rumble toggle visible + B close.
	main.hud._settings_menu.select_tab(&"video")
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await wait(0.05)
	expect("B opens Settings menu when no modal is open", main.hud.is_settings_open() and Gamepad.is_focus_inside(main.hud._settings_menu))
	joy_btn(JOY_BUTTON_LEFT_SHOULDER, true); joy_btn(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.05)
	expect("LB cycles Settings to Accessibility tab with UI Text Scale widget", main.hud._settings_menu._active_tab == &"accessibility" and main.hud._settings_menu._widgets.has(&"ui_text_scale"))
	joy_btn(JOY_BUTTON_LEFT_SHOULDER, true); joy_btn(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.05)
	expect("second LB cycles Settings to Controls tab with Rumble widget", main.hud._settings_menu._active_tab == &"controls" and main.hud._settings_menu._widgets.has(&"rumble"))
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await wait(0.05)
	expect("B closes Settings menu", not main.hud.is_settings_open())

	# 7. Title Screen & Save Slots focus navigation + B back.
	main.return_to_title()
	await wait(0.1)
	var t0 := get_viewport().gui_get_focus_owner()
	joy_btn(JOY_BUTTON_DPAD_DOWN, true); joy_btn(JOY_BUTTON_DPAD_DOWN, false)
	await wait(0.05)
	var t1 := get_viewport().gui_get_focus_owner()
	expect("Title Screen D-pad moves focus between buttons", t0 != null and t1 != null and t1 != t0 and Gamepad.is_focus_inside(main.hud.title_screen._main_view))
	main.hud.title_screen.show_slots_picker()
	await wait(0.05)
	expect("Save Slots focuses cleanly on gamepad", Gamepad.is_focus_inside(main.hud.title_screen._slots_overlay))
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await wait(0.05)
	expect("B closes Save Slots and returns focus to Title Screen", not main.hud.title_screen.is_slots_open() and Gamepad.is_focus_inside(main.hud.title_screen._main_view))
	Gamepad.reset_virtual_axes()


func _rect_inside(r: Rect2, bounds: Rect2) -> bool:
	return r.size.x > 0.0 and r.size.y > 0.0 and r.position.x >= bounds.position.x - 0.5 and r.position.y >= bounds.position.y - 0.5 and r.end.x <= bounds.end.x + 0.5 and r.end.y <= bounds.end.y + 0.5


func _rects_non_overlapping(rects: Array[Rect2]) -> bool:
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				return false
	return true


func _ui_polish_and_grass_finder() -> void:
	# 1. Grass Finder targeting across all 3 lawns (Front Lawn, Orchard, Pond) with real G press.
	for lawn_id: String in Game.LAWNS:
		Game.lawn_id = lawn_id
		if lawn_id == "orchard": Game.unlock_orchard()
		elif lawn_id == "pond": Game.unlock_pond()
		Game.masks[lawn_id] = PackedByteArray()
		main._build_lawn(85)
		main.state = main.State.DOCKED
		main.launch()
		await wait(0.05)
		key(KEY_G, true); key(KEY_G, false)
		await wait(0.05)
		var gf: GrassFinder = main.grass_finder
		var tgt := gf.target
		var valid_water := true if lawn_id != "pond" else (not Pond.is_water(tgt))
		expect("Grass Finder targets valid uncut grass on %s" % lawn_id,
			gf.is_active() and tgt.is_finite() and main.lawn.is_uncut(tgt) and valid_water and main.hud.is_patch_guide_visible() and main.hud._patch_pointer.finder_mode)
		expect("Grass Finder HUD button highlights above 80%% on %s" % lawn_id,
			main.hud._finder_highlight and main.hud._finder_btn.visible)

	expect("small windows get a smaller canvas so text keeps its size",
		Ui.canvas_size(Vector2(1280, 720)) == Vector2i(1280, 720) and Ui.canvas_size(Vector2(3840, 2160)) == Vector2i(1600, 900) and Ui.canvas_size(Vector2(640, 360)) == Vector2i(1280, 720))

	# 2. 1280x720 layout non-overlap bounds checks (Play HUD, Dock Shop, Journal Modal).
	var win := get_window()
	var prev_size := win.size
	var prev_scale_size := win.content_scale_size
	var vp720 := Vector2(1280, 720)
	var bounds720 := Rect2(Vector2.ZERO, vp720)
	win.size = Vector2i(1280, 720)
	win.content_scale_size = Vector2i(1280, 720)
	main.hud.apply_layout(vp720)
	await get_tree().process_frame
	await get_tree().process_frame

	# Play HUD at 1280x720 with active contract + weather + journal + settings + fps + grass finder.
	Game.lawn_id = "front"
	main._build_lawn(85)
	Game.contracts.ensure_board("front", 0.85, true)
	Game.contracts.accept_index(0)
	main.state = main.State.DOCKED
	main.launch()
	main.hud._play.modulate.a = 1.0
	main.hud._fps_label.visible = true
	Contracts.update_hud_tracker(main.hud._contract_hud)
	await get_tree().process_frame
	await get_tree().process_frame
	var play_rects: Array[Rect2] = [
		main.hud._journal_btn.get_global_rect(),
		main.hud._settings_btn.get_global_rect(),
		main.hud._found_label.get_global_rect(),
		main.weather._hud_pill.get_global_rect(),
		(main.hud._contract_hud.panel as Control).get_global_rect(),
		main.hud._progress_label.get_global_rect(),
		main.hud._season_badge.get_global_rect(),
		main.hud._fps_label.get_global_rect(),
		main.hud._finder_btn.get_global_rect(),
		main.hud._battery_icon.get_global_rect(),
		main.hud._battery_bar.get_global_rect(),
		main.hud._play_prompts.get_global_rect(),
	]
	var play_in := true
	for r in play_rects:
		if not _rect_inside(r, bounds720): play_in = false
	expect("1280x720 Play HUD stays inside viewport with zero overlap",
		play_in and _rects_non_overlapping(play_rects))

	# Dock Shop at 1280x720 with all 4 tabs, 2 buddies, Pond upgrades, travel + prestige buttons.
	Game.unlock_pond()
	Game.prestige.unlock_all_for_prestige()
	Game.prestige.tokens = 5
	Game.levels[&"buddy"] = 2
	while main.buddies.size() < 2: main._add_buddy()
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	main.hud.apply_layout(vp720)
	await get_tree().process_frame
	await get_tree().process_frame
	var shop_r: Rect2 = main.hud._shop_panel.get_global_rect()
	var buddy_r: Rect2 = main.hud.buddy_panel.get_global_rect()
	var journal_r: Rect2 = main.hud._journal_btn.get_global_rect()
	var settings_r: Rect2 = main.hud._settings_btn.get_global_rect()
	var travel_r: Rect2 = main.hud._travel.get_global_rect()
	var travel_alt_r: Rect2 = main.hud._travel_alt.get_global_rect()
	var prestige_r: Rect2 = main.hud._prestige_btn.get_global_rect()
	var dock_rects: Array[Rect2] = [shop_r, buddy_r, journal_r, settings_r, travel_r, travel_alt_r, prestige_r]
	if main.hud._travel_third.visible:
		dock_rects.append(main.hud._travel_third.get_global_rect())
	if main.hud._dock_timelapse_btn.visible:
		dock_rects.append(main.hud._dock_timelapse_btn.get_global_rect())
	var dock_in := true
	for r in dock_rects:
		if not _rect_inside(r, bounds720): dock_in = false
	var tab_rects: Array[Rect2] = [
		main.hud._tab_upgrades.get_global_rect(),
		main.hud._tab_contracts.get_global_rect(),
		main.hud._tab_style.get_global_rect(),
		main.hud._tab_perks.get_global_rect(),
	]
	var tabs_r: Rect2 = main.hud._shop_tabs.get_global_rect()
	var tabs_ok := _rects_non_overlapping(tab_rects)
	for tr in tab_rects:
		if not _rect_inside(tr, tabs_r): tabs_ok = false
	expect("1280x720 Dock Shop, Buddy Panel, and controls stay in bounds with zero overlap",
		dock_in and _rects_non_overlapping(dock_rects) and tabs_ok)

	# Journal modal at 1280x720.
	main.hud.open_journal()
	await get_tree().process_frame
	var j_card_r: Rect2 = main.hud._journal_panel.card_rect()
	expect("1280x720 Journal modal fits inside viewport", _rect_inside(j_card_r, bounds720))
	main.hud.close_journal()

	win.size = prev_size
	win.content_scale_size = prev_scale_size
	main.hud.apply_layout(Vector2(prev_scale_size) if prev_scale_size.x > 0 else Vector2(1600, 900))
	await get_tree().process_frame

	# 3. Onboarding hints show contextually and dismiss permanently across save/load.
	Game.clear_state()
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	main.hud._hint_done = false
	main.hud.hide_onboarding_hint()
	main._build_lawn(0)
	main.state = main.State.INTRO
	main.launch()
	await wait(0.3)
	expect("onboarding move hint appears on first trip", main.hud.active_onboarding_hint() == &"move")
	key(KEY_W, true)
	await wait(0.15)
	key(KEY_W, false)
	await wait(0.45)
	expect("onboarding move hint dismisses permanently after driving",
		main.hud.is_onboarding_hint_done(&"move") and main.hud.active_onboarding_hint() != &"move")

	main._battery = 0.20
	main._update_onboarding_hints()
	await wait(0.3)
	expect("onboarding low battery hint appears below 25%", main.hud.active_onboarding_hint() == &"low_battery")
	key(KEY_R, true); key(KEY_R, false)
	await wait(2.2)
	expect("onboarding low battery hint dismisses on docking", main.hud.is_onboarding_hint_done(&"low_battery"))

	Game.add_coins(200)
	main._update_onboarding_hints()
	await wait(0.3)
	expect("onboarding first upgrade hint appears in dock", main.hud.active_onboarding_hint() == &"first_upgrade")
	main._buy(&"blades")
	await wait(0.4)
	expect("onboarding first upgrade hint dismisses after buying upgrade", main.hud.is_onboarding_hint_done(&"first_upgrade"))

	Game.masks[Game.lawn_id] = PackedByteArray()
	main._build_lawn(90)
	main.state = main.State.DOCKED
	main.launch()
	main._update_onboarding_hints()
	await wait(0.3)
	expect("onboarding grass finder hint appears near 90%+", main.hud.active_onboarding_hint() == &"grass_finder")
	key(KEY_G, true); key(KEY_G, false)
	await wait(0.4)
	expect("onboarding grass finder hint dismisses after pressing G", main.hud.is_onboarding_hint_done(&"grass_finder"))

	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	Game.clear_state()
	Game.load_game()
	expect("completed onboarding hints persist across save/load",
		&"move" in Game.hints_done and &"low_battery" in Game.hints_done and &"first_upgrade" in Game.hints_done and &"grass_finder" in Game.hints_done)


func _buddy_personalities() -> void:
	var prev_path := Game.save_path
	var prev_persist := Game.persist
	Game.persist = true
	Game.save_path = "user://check.json"

	# 1. Setup Front lawn with 2 buddies for role & cosmetic tests
	main.hud.hide_title(true)
	main.hud.close_settings()
	main.hud.close_journal()
	main.hud.close_prompt()
	Game.clear_state()
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	Game.levels[&"buddy"] = 2
	main._build_lawn(0)
	main._add_buddy()
	main._add_buddy()
	var b0: Mower = main.buddies[0]
	var b1: Mower = main.buddies[1]
	expect("5 buddy modes registered", Game.BUDDY_MODES == ["Roam", "Edges", "Sweeper", "Hunter", "Pause"])

	# Roam role
	main._set_buddy_mode(0, "Roam")
	b0.place(Vector2(0.0, 5.0), 0.0)
	b0.steer_self(0.016)
	expect("Roam buddy picks an uncut grass target", b0.active and b0._target != Vector2.INF and main.lawn.is_uncut(b0._target))

	# Edges role: fence first, then obstacle perimeter
	main._set_buddy_mode(0, "Edges")
	b0.place(Vector2(0.0, 5.0), 0.0)
	b0.steer_self(0.016)
	expect("Edges buddy prioritizes fence borders", b0._target != Vector2.INF and is_equal_approx(maxf(absf(b0._target.x), absf(b0._target.y)), Lawn.HALF - 0.55))

	# Sweeper role on Front lawn: targets brush piles first
	main._set_buddy_mode(0, "Sweeper")
	b0.place(Vector2(0.0, 5.0), 0.0)
	b0.steer_self(0.016)
	expect("Sweeper targets brush pile on front lawn", b0._target != Vector2.INF and main.lawn.routes.piles.has(b0._target))

	# Hunter role on Front lawn: targets golden routes
	main._set_buddy_mode(1, "Hunter")
	b1.place(Vector2(-2.5, 5.5), 0.0)
	b1.steer_self(0.016)
	var hi: int = main.lawn._index(b1._target)
	expect("Hunter targets golden grass route on front lawn", b1._target != Vector2.INF and (main.lawn.cut_data[hi + 3] & 128) != 0)

	# Pause role: parks neatly at dock, stops movement, runs idle breathing & charging LED glow
	b0.place(Vector2(3.5, -2.0), 1.2)
	main._set_buddy_mode(0, "Pause")
	await wait(0.15)
	var expected_dock := BuddyRoles.dock_spot(main.lawn, 0)
	expect("Pause parks buddy neatly at dock and halts velocity",
		not b0.active and b0.velocity == Vector2.ZERO and b0.ground().distance_to(expected_dock) < 0.05)
	expect("Paused buddy pulses charging LEDs at dock",
		b0._leds[0].emission.g > 0.8 and b0._leds[0].emission.b > 0.6 and b0._leds[0].emission_energy_multiplier > 0.5)

	# 2. Orchard checks: Sweeper targets thick overgrowth/brambles, Hunter targets fallen apples
	Game.unlock_orchard()
	Game.lawn_id = "orchard"
	Game.masks["orchard"] = PackedByteArray()
	main._build_lawn(0)
	main._set_buddy_mode(0, "Sweeper")
	b0.place(Vector2(0.0, 0.0), 0.0)
	b0.steer_self(0.016)
	expect("Sweeper targets thick overgrowth/brambles on Orchard",
		b0._target != Vector2.INF and main.lawn.required_passes_at(b0._target) >= 2)
	main._set_buddy_mode(1, "Hunter")
	b1.place(Vector2(-5.0, 9.5), 0.0)
	b1.steer_self(0.016)
	expect("Hunter targets fallen apples on Orchard",
		b1._target != Vector2.INF and main.garden.orchard._fallen.has(b1._target))

	# Morning Dew sparkles: Hunter targets dew when apples/gold are absent
	main.garden.orchard._fallen.clear()
	main.weather.set_override(Weather.State.DEW)
	b1._target = Vector2.INF
	b1.steer_self(0.016)
	expect("Hunter targets uncut grass under Morning Dew sparkles",
		b1._target != Vector2.INF and main.lawn.is_uncut(b1._target))
	main.weather.set_override(-1)

	# 3. Pond check: Sweeper targets tall reeds
	Game.unlock_pond()
	Game.lawn_id = "pond"
	Game.masks["pond"] = PackedByteArray()
	main._build_lawn(0)
	main._set_buddy_mode(0, "Sweeper")
	b0.place(Vector2(0.0, 12.0), 0.0)
	b0.steer_self(0.016)
	expect("Sweeper targets tall reeds on Pond",
		b0._target != Vector2.INF and main.lawn.pond.reeds.has(b0._target))

	# 4. Buddy Panel real UI clicks for Paint & Hat + 3D Hat rendering + Match Player
	Game.lawn_id = "front"
	Game.masks["front"] = PackedByteArray()
	main._build_lawn(0)
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	await get_tree().process_frame
	await get_tree().process_frame
	var paint_btn: Button = main.hud.buddy_panel._paint_buttons[0]
	var hat_btn: Button = main.hud.buddy_panel._hat_buttons[0]
	var pc := paint_btn.get_global_rect().get_center()
	click(pc, true); await wait(0.05); click(pc, false)
	var hc := hat_btn.get_global_rect().get_center()
	click(hc, true); await wait(0.05); click(hc, false)
	await wait(0.1)
	expect("clicking BuddyPanel paint & hat cycles buddy 1 style",
		Game.buddy_style(0).paint == &"match_player" and Game.buddy_style(0).hat == &"sprout_cap")
	expect("buddy 3D kit spawns BuddyHat node when hat equipped",
		b0._kit != null and b0._kit.get_node_or_null("BuddyHat") != null)
	Game.set_buddy_style(1, &"buttercup", &"hard_hat")
	await get_tree().process_frame
	expect("buddy 2 renders distinct paint and Hard Hat",
		Game.buddy_style(1).paint == &"buttercup" and Game.buddy_style(1).hat == &"hard_hat" and b1._kit.get_node_or_null("BuddyHat") != null)

	# 5. Persistence & Save Slot isolation
	var slot_dir := "user://check_buddy_slots"
	DirAccess.make_dir_recursive_absolute(slot_dir)
	var s1 := slot_dir + "/slot_1.json"
	var s2 := slot_dir + "/slot_2.json"
	Game.save_path = s1
	Game.buddy_modes = ["Sweeper", "Hunter", "Roam"]
	Game.set_buddy_style(0, &"match_player", &"sprout_cap")
	Game.set_buddy_style(1, &"berry_coral", &"straw_hat")
	Game.save_game(main.lawn.cut_data, main.lawn.progress())

	Game.save_path = s2
	Game.clear_state()
	Game.levels[&"buddy"] = 2
	Game.buddy_modes = ["Edges", "Pause", "Roam"]
	Game.set_buddy_style(0, &"lavender", &"hard_hat")
	Game.set_buddy_style(1, &"mint_leaf", &"none")
	Game.save_game(main.lawn.cut_data, main.lawn.progress())

	Game.save_path = s1
	Game.load_game()
	expect("slot 1 restores buddy roles and styles cleanly",
		Game.buddy_modes == ["Sweeper", "Hunter", "Roam"] and Game.buddy_style(0).paint == &"match_player" and Game.buddy_style(0).hat == &"sprout_cap" and Game.buddy_style(1).paint == &"berry_coral" and Game.buddy_style(1).hat == &"straw_hat")

	Game.save_path = s2
	Game.load_game()
	expect("slot 2 stays isolated with its own buddy roles and styles",
		Game.buddy_modes == ["Edges", "Pause", "Roam"] and Game.buddy_style(0).paint == &"lavender" and Game.buddy_style(0).hat == &"hard_hat" and Game.buddy_style(1).paint == &"mint_leaf" and Game.buddy_style(1).hat == &"none")

	# 6. Legacy save compatibility (no buddy_styles field, old buddy_modes)
	var legacy_path := slot_dir + "/legacy.json"
	var lf := FileAccess.open(legacy_path, FileAccess.WRITE)
	lf.store_string(JSON.stringify({
		coins = 900.0,
		levels = {buddy = 2, blades = 2},
		found = [],
		runs = 4,
		buddy_modes = ["Edges", "UnknownOldMode"],
	}))
	lf.close()
	Game.save_path = legacy_path
	Game.load_game()
	expect("legacy save without buddy_styles loads with safe defaults",
		Game.buddy_modes == ["Edges", "Roam", "Roam"] and Game.buddy_style(0).paint == &"sky_blue" and Game.buddy_style(0).hat == &"none" and Game.buddy_style(1).paint == &"sky_blue" and Game.buddy_style(1).hat == &"none")

	SaveSlots.remove_files(s1)
	SaveSlots.remove_files(s2)
	SaveSlots.remove_files(legacy_path)
	DirAccess.remove_absolute(slot_dir)
	Game.save_path = prev_path
	Game.persist = prev_persist


func _integration_audit() -> void:
	# 1. PatchPointer top margin clears Season badge + modal z-ordering sits above _banner.
	var season_bottom: float = main.hud._season_badge.offset_bottom
	var pointer_arrow_top: float = Hud.PatchPointer.TOP_MARGIN - 17.0 - 14.0
	expect("PatchPointer top arrow clears Season badge without overlap", pointer_arrow_top > season_bottom)
	expect("modals and fade layer render above toast banner",
		main.hud._prompt.z_index > main.hud._banner.z_index
		and main.hud.title_screen.z_index > main.hud._banner.z_index
		and main.hud._settings_menu.z_index > main.hud._banner.z_index
		and main.hud._fade.z_index > main.hud._settings_menu.z_index)

	# 2. Mouse wheel scroll does not bleed into camera zoom on Title Screen or while prompt is open.
	main.return_to_title()
	await wait(0.05)
	var zoom_before: float = main._zoom
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	Input.flush_buffered_events()
	await get_tree().process_frame
	expect("mouse wheel does not zoom camera on Title Screen", is_equal_approx(main._zoom, zoom_before))

	# 3. Starting a new game from Title resets transient HUD and timelapse state.
	main.hud._hint_done = true
	main.hud._shown_coins = 9999.0
	main.timelapse._last_record_pos["front"] = Vector2(3.0, 4.0)
	var prev_persist := Game.persist
	Game.persist = false
	main._start_from_title(3, true)
	await wait(0.05)
	expect("New Game from Title resets HUD hint_done, shown_coins, and timelapse cursor",
		not main.hud._hint_done and is_equal_approx(main.hud._shown_coins, 0.0) and main.timelapse._last_record_pos.is_empty())
	Game.persist = prev_persist

	# 4. Prompt modal blocks mouse wheel zoom and hotkey bleed.
	Gamepad.set_device_gamepad(false)
	Game.prestige.unlock_all_for_prestige()
	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	main.hud.open_prestige_prompt()
	var focused := get_viewport().gui_get_focus_owner()
	if focused: focused.release_focus()
	await get_tree().process_frame
	zoom_before = main._zoom
	Input.parse_input_event(wheel)
	Input.flush_buffered_events()
	key(KEY_SPACE, true); key(KEY_SPACE, false)
	key(KEY_J, true); key(KEY_J, false)
	key(KEY_P, true); key(KEY_P, false)
	await get_tree().process_frame
	expect("open confirmation prompt blocks wheel zoom and Space/J/P hotkey bleed",
		is_equal_approx(main._zoom, zoom_before)
		and main.state == main.State.DOCKED
		and main.hud.is_prompt_open()
		and not main.hud.is_journal_open()
		and not main.photo_mode.active)
	main.hud.close_prompt()

	# 5. Photo Mode & Timelapse block hotkeys, close open modals, and support gamepad controls.
	main.state = main.State.DOCKED
	main.launch()
	await wait(0.05)
	main.hud.open_journal()
	await get_tree().process_frame
	main.photo_mode.enter()
	await get_tree().process_frame
	expect("Photo Mode closes open Journal modal on enter", main.photo_mode.active and not main.hud.is_journal_open())
	key(KEY_G, true); key(KEY_G, false)
	key(KEY_J, true); key(KEY_J, false)
	key(KEY_R, true); key(KEY_R, false)
	await get_tree().process_frame
	expect("Photo Mode blocks G/J/R gameplay bleed",
		main.photo_mode.active and not main.grass_finder.is_active() and not main.hud.is_journal_open() and main.state == main.State.MOWING)
	var p0: int = main.photo_mode.preset_index
	joy_btn(JOY_BUTTON_RIGHT_SHOULDER, true); joy_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
	await get_tree().process_frame
	var p1: int = main.photo_mode.preset_index
	joy_btn(JOY_BUTTON_Y, true); joy_btn(JOY_BUTTON_Y, false)
	await get_tree().process_frame
	var hid_gp: bool = main.photo_mode.ui_hidden
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await get_tree().process_frame
	expect("Photo Mode supports gamepad RB preset cycle, Y hide UI, and B exit",
		p1 != p0 and hid_gp and not main.photo_mode.active and not get_tree().paused)

	main.timelapse.play()
	await get_tree().process_frame
	key(KEY_P, true); key(KEY_P, false)
	key(KEY_G, true); key(KEY_G, false)
	key(KEY_J, true); key(KEY_J, false)
	await get_tree().process_frame
	expect("Timelapse blocks P/G/J input bleed",
		main.timelapse.active and not main.photo_mode.active and not main.grass_finder.is_active() and not main.hud.is_journal_open())
	main.timelapse._process(1.5)
	joy_btn(JOY_BUTTON_Y, true); joy_btn(JOY_BUTTON_Y, false)
	await get_tree().process_frame
	var restarted_gp: bool = main.timelapse.progress < 0.05
	joy_btn(JOY_BUTTON_B, true); joy_btn(JOY_BUTTON_B, false)
	await get_tree().process_frame
	expect("Timelapse supports gamepad Y restart and B exit without opening Settings",
		restarted_gp and not main.timelapse.active and not main.hud.is_settings_open() and not get_tree().paused)

	# 6. Paused tree fades out mower motor hum.
	Sfx._motor.volume_db = -20.0
	get_tree().paused = true
	Sfx._process(0.5)
	var muted_db := Sfx._motor.volume_db
	get_tree().paused = false
	expect("pausing the tree fades out the mower motor loop", muted_db < -50.0)

	# 7. Next Season resets lawn_progress and rebuilds 3D MowerKit to level 0 while keeping cosmetics.
	Game.lawn_progress["front"] = 0.98
	Game.lawn_progress["orchard"] = 0.99
	Game.lawn_progress["pond"] = 0.97
	Game.levels[&"battery"] = 4
	Game.levels[&"motor"] = 4
	Game.upgraded.emit(&"battery")
	Game.prestige.unlock_all_for_prestige()
	await main._start_next_season()
	var wheel_l := main.mower._model.find_child("WheelL", true, false) as Node3D
	expect("Next Season resets lawn_progress across all 3 lawns and strips 3D upgrade parts",
		is_equal_approx(float(Game.lawn_progress["front"]), 0.0)
		and is_equal_approx(float(Game.lawn_progress["orchard"]), 0.0)
		and is_equal_approx(float(Game.lawn_progress["pond"]), 0.0)
		and main.mower._kit._eco_lamps.is_empty()
		and is_equal_approx(wheel_l.scale.x, 1.0))


func _accessibility() -> void:
	# 1. Accessibility tab & 4 settings defaults + persistence + Reset to Defaults
	var has_tab := false
	for tab in Settings.TABS:
		if tab.id == &"accessibility":
			has_tab = true
			break
	expect("Accessibility tab registered in Settings.TABS", has_tab)
	expect("accessibility settings default cleanly",
		int(Settings.get_value(&"ui_text_scale")) == 0
		and bool(Settings.get_value(&"reduced_motion")) == false
		and int(Settings.get_value(&"particle_density")) == 0
		and bool(Settings.get_value(&"high_contrast_finder")) == false)

	Settings.set_value(&"ui_text_scale", 2)
	Settings.set_value(&"reduced_motion", true)
	Settings.set_value(&"particle_density", 2)
	Settings.set_value(&"high_contrast_finder", true)
	Settings.save_settings()
	Settings.load_settings()
	expect("all 4 accessibility settings persist across save/load",
		int(Settings.get_value(&"ui_text_scale")) == 2
		and bool(Settings.get_value(&"reduced_motion")) == true
		and int(Settings.get_value(&"particle_density")) == 2
		and bool(Settings.get_value(&"high_contrast_finder")) == true)

	# 2. Settings UI Accessibility tab + gamepad cycling
	main.hud.open_settings()
	main.hud._settings_menu.select_tab(&"accessibility")
	await get_tree().process_frame
	expect("Settings Accessibility tab mounts all 4 controls",
		main.hud._settings_menu._widgets.has(&"ui_text_scale")
		and main.hud._settings_menu._widgets.has(&"reduced_motion")
		and main.hud._settings_menu._widgets.has(&"particle_density")
		and main.hud._settings_menu._widgets.has(&"high_contrast_finder"))

	# 3. 130% UI Text Scale at 1280x720 non-overlap bounds (Settings, HUD, Shop)
	var win := get_window()
	var prev_size := win.size
	var prev_scale_size := win.content_scale_size
	var vp1280 := Vector2(1280, 720)
	win.size = Vector2i(1280, 720)
	win.content_scale_size = Vector2i(1280, 720)
	main.hud.apply_layout(vp1280)
	await get_tree().process_frame
	await get_tree().process_frame
	var card_rect: Rect2 = main.hud._settings_menu._card.get_global_rect()
	expect("Settings modal at 130% text scale fits inside 1280x720 viewport",
		card_rect.position.x >= 0.0 and card_rect.position.y >= 0.0
		and card_rect.end.x <= vp1280.x + 1.0 and card_rect.end.y <= vp1280.y + 1.0)
	main.hud.close_settings()

	main.state = main.State.MOWING
	main.hud._shop.visible = false
	main.hud._play.visible = true
	main.hud._play.modulate.a = 1.0
	main.hud._fps_label.visible = true
	main.hud.apply_layout(vp1280)
	await get_tree().process_frame
	await get_tree().process_frame
	var r_prog: Rect2 = main.hud._progress_label.get_global_rect()
	var r_pbar: Rect2 = main.hud._progress_bar.get_global_rect()
	var r_fps: Rect2 = main.hud._fps_label.get_global_rect()
	var r_jrn: Rect2 = main.hud._journal_btn.get_global_rect()
	var r_set: Rect2 = main.hud._settings_btn.get_global_rect()
	var r_stack: Rect2 = main.hud._top_right_stack.get_global_rect()
	var r_bat: Rect2 = main.hud._battery_bar.get_global_rect()
	var r_prm: Rect2 = main.hud._play_prompts.get_global_rect()
	var r_fnd: Rect2 = main.hud._finder_btn.get_global_rect()
	var hud_ok: bool = (
		main.hud._progress_label.label_settings.font_size > Ui.TEXT
		and not r_prog.intersects(r_pbar)
		and not r_prog.intersects(r_fps)
		and not r_fps.intersects(r_jrn)
		and not r_jrn.intersects(r_set)
		and r_stack.position.y >= r_set.end.y - 1.0
		and not r_bat.intersects(r_prm)
		and not r_bat.intersects(r_fnd)
	)
	if not hud_ok:
		print("      HUD130 rects prog=%s pbar=%s fps=%s jrn=%s set=%s stack=%s bat=%s prm=%s fnd=%s" % [r_prog, r_pbar, r_fps, r_jrn, r_set, r_stack, r_bat, r_prm, r_fnd])
	expect("130% HUD text scale increases label font size and avoids overlaps at 1280x720", hud_ok)

	main.state = main.State.DOCKED
	main.hud.show_shop(main.trip, main.lawn.progress())
	main.hud.apply_layout(vp1280)
	await get_tree().process_frame
	var r_shop: Rect2 = main.hud._shop_panel.get_global_rect()
	var r_buddy: Rect2 = main.hud.buddy_panel.get_global_rect()
	expect("130% Dock Shop avoids overlap with top bar and buddy panel at 1280x720",
		r_shop.position.y >= r_set.end.y - 1.0
		and r_buddy.end.x <= r_shop.position.x + 1.0)

	# 4. Reduced Motion disables camera shake & tones down burst particle counts
	Settings.set_value(&"camera_shake", 100, false)
	Settings.set_value(&"reduced_motion", true, false)
	main.state = main.State.MOWING
	main.mower.velocity = Vector2(3.0, 0.0)
	var shot_rm: Array = main._shot(false)
	expect("Reduced Motion disables camera shake and speed FOV zoom",
		is_equal_approx(Accessibility.camera_shake_factor(), 0.0)
		and is_equal_approx(float(shot_rm[2]), 44.0)
		and Accessibility.scaled_particle_amount(60, true) < 60)

	# 5. Particle density scales pollen & bursts; High-Contrast Grass Finder toggles cleanly
	Settings.set_value(&"particle_density", 1, false)
	var reduced_ratio: float = main._pollen.amount_ratio
	Settings.set_value(&"particle_density", 2, false)
	var minimal_ratio: float = main._pollen.amount_ratio
	expect("Weather & Particle Density scales pollen and particle ratios",
		is_equal_approx(reduced_ratio, 0.55) and is_equal_approx(minimal_ratio, 0.20))

	Settings.set_value(&"high_contrast_finder", true, false)
	expect("High-Contrast Grass Finder state activates cleanly", main.grass_finder.is_high_contrast())
	expect("Localization helper preserves default English strings",
		Accessibility.t("Settings") == "Settings" and Accessibility.t("Accessibility") == "Accessibility")

	# 6. Reset to Defaults restores all 4 accessibility settings
	Settings.reset_defaults()
	expect("Reset to Defaults restores all 4 accessibility settings",
		int(Settings.get_value(&"ui_text_scale")) == 0
		and bool(Settings.get_value(&"reduced_motion")) == false
		and int(Settings.get_value(&"particle_density")) == 0
		and bool(Settings.get_value(&"high_contrast_finder")) == false
		and not main.grass_finder.is_high_contrast()
		and is_equal_approx(main._pollen.amount_ratio, 1.0))

	win.size = prev_size
	win.content_scale_size = prev_scale_size
	main.hud.apply_layout(Vector2(prev_scale_size))


func _achievements() -> void:
	# 1. Catalog has all 18 Steam-ready achievements with required metadata.
	var ids: Array[StringName] = []
	var valid_meta := Achievements.CATALOG.size() == 18
	for entry in Achievements.CATALOG:
		if not entry.has_all(["id", "title", "desc", "category", "icon"]):
			valid_meta = false
		if entry.id in ids:
			valid_meta = false
		ids.append(entry.id)
	expect("achievements catalog defines 18 unique Steam-ready entries with metadata", valid_meta)

	# 2. Unlock API, toast emission, non-blocking mouse filter, and z-order below Settings/Fade.
	Game.clear_state()
	main.hud._achievement_toast.hide_now()
	var emitted: Array[StringName] = []
	var on_unlock := func(id: StringName) -> void: emitted.append(id)
	Game.achievement_unlocked.connect(on_unlock)
	var first_ok := Achievements.unlock(&"first_cut")
	var dup_ok := Achievements.unlock(&"first_cut")
	await get_tree().process_frame
	var toast: Achievements.ToastOverlay = main.hud._achievement_toast
	expect("Achievements.unlock unlocks once, emits signal, and shows non-blocking toast below Settings/Fade",
		first_ok and not dup_ok and emitted == [&"first_cut"]
		and toast.is_showing() and toast.current_id() == &"first_cut"
		and toast.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and toast.z_index < main.hud._settings_menu.z_index
		and toast.z_index < main.hud._fade.z_index)
	Game.achievement_unlocked.disconnect(on_unlock)
	toast.hide_now()

	# 3. Gameplay & state triggers unlock all remaining achievements.
	Game.achievements.begin_trip()
	Game.achievements.record_mowed(1.2, true)
	Game.achievements.tick_trip(main.mower, main.lawn, Game.max_flow())
	Game.achievements.finish_trip()
	Game.achievements.record_bramble_cut(5)
	Game.achievements.record_reed_harvest(5)
	Game.achievements.record_solar_pad()
	Game.achievements.record_snapshot()
	Game.levels[&"buddy"] = 2
	Game.set_buddy_style(0, &"mint_leaf", &"straw_hat")
	Game.cosmetics.unlock_all = true
	Game.cosmetics.equip(&"paint", &"orchard_red")
	Game.cosmetics.equip(&"topper", &"sprout_leaf")
	Game.contracts.completed_count = 3
	for entry in Game.journal.entries_for_category(&"milestones"):
		Game.journal.discover(entry.id, true)
	Game.prestige.unlock_all_for_prestige()
	Game.prestige.season = 2
	Achievements.check_state(true)
	expect("all 18 achievements unlock through gameplay and state hooks",
		Game.achievements.total_progress() == Vector2i(18, 18))
	Game.cosmetics.unlock_all = false

	# 4. Legacy save without achievements key silently backfills already-earned milestones.
	var prev_persist := Game.persist
	var prev_path := Game.save_path
	Game.persist = true
	var legacy_path := "user://check_ach_legacy.json"
	Game.save_path = legacy_path
	SaveSlots.remove_files(legacy_path)
	var legacy_payload := JSON.stringify({
		coins = 500.0,
		levels = {blades = 3, buddy = 2},
		found = ["gnome"],
		runs = 6,
		orchard = false,
		orchard_unlocked = true,
		pond_unlocked = true,
		greenhouse_unlocked = false,
		lawn = "front",
		unlocked = ["front", "orchard", "pond"],
		lawn_progress = {front = 0.99, orchard = 0.98, pond = 0.20, greenhouse = 0.0},
		buddy_styles = [{paint = "buttercup", hat = "straw_hat"}, {paint = "sky_blue", hat = "none"}],
		prestige = {season = 2, tokens = 1, total_tokens_earned = 1, completed_lawns = ["front", "orchard"], perks = {}},
		contracts = {completed_count = 3, board = [], active_id = "", board_lawn = "", rotation_seed = 1},
	})
	SaveSlots.write_atomic(legacy_path, legacy_payload)
	toast.hide_now()
	var silent_emits := 0
	var count_emit := func(_id: StringName) -> void: silent_emits += 1
	Game.achievement_unlocked.connect(count_emit)
	Game.load_game()
	Game.achievement_unlocked.disconnect(count_emit)
	expect("legacy save silently backfills earned achievements without spamming toasts",
		silent_emits == 0 and not toast.is_showing()
		and Game.achievements.is_unlocked(&"first_cut")
		and Game.achievements.is_unlocked(&"front_restored")
		and Game.achievements.is_unlocked(&"orchard_harvest")
		and Game.achievements.is_unlocked(&"bramble_buster")
		and Game.achievements.is_unlocked(&"buddy_squad")
		and Game.achievements.is_unlocked(&"contract_pro")
		and Game.achievements.is_unlocked(&"next_season")
		and not Game.achievements.is_unlocked(&"greenhouse_finale")
		and not Game.achievements.is_unlocked(&"shutterbug"))
	SaveSlots.remove_files(legacy_path)

	# 5. Save-slot isolation & atomic .bak recovery for achievements.
	var prev_dir := SaveSlots.base_dir
	SaveSlots.base_dir = "user://check_ach_slots"
	for s in SaveSlots.SLOT_COUNT: SaveSlots.delete_slot(s + 1)
	Game.select_slot(1)
	Game.clear_state()
	Achievements.unlock(&"first_cut", true)
	Achievements.unlock(&"shutterbug", true)
	Game.save_game(main.lawn.cut_data, 0.2)
	# Write a second save to Slot 1 so .bak is created.
	Achievements.unlock(&"weatherproof", true)
	Game.save_game(main.lawn.cut_data, 0.25)

	Game.select_slot(2)
	Game.clear_state()
	Achievements.unlock(&"solar_powered", true)
	Game.save_game(main.lawn.cut_data, 0.1)

	Game.select_slot(1)
	Game.load_game()
	expect("Slot 1 achievements persist and stay isolated from Slot 2",
		Game.achievements.is_unlocked(&"shutterbug")
		and Game.achievements.is_unlocked(&"weatherproof")
		and not Game.achievements.is_unlocked(&"solar_powered"))
	Game.select_slot(2)
	Game.load_game()
	expect("Slot 2 achievements persist and stay isolated from Slot 1",
		Game.achievements.is_unlocked(&"solar_powered")
		and not Game.achievements.is_unlocked(&"shutterbug"))

	# Corrupt Slot 1 primary save and verify .bak recovers prior achievements.
	var s1_path := SaveSlots.slot_path(1)
	var cf := FileAccess.open(s1_path, FileAccess.WRITE)
	cf.store_string("{corrupt")
	cf.close()
	Game.select_slot(1)
	Game.load_game()
	expect("corrupt primary save recovers achievements from atomic .bak",
		Game.achievements.is_unlocked(&"first_cut") and Game.achievements.is_unlocked(&"shutterbug"))
	for s in SaveSlots.SLOT_COUNT: SaveSlots.delete_slot(s + 1)
	SaveSlots.base_dir = prev_dir
	Game.save_path = prev_path
	Game.persist = prev_persist

	# 6. 1280x720 Trophy Shelf layout & gamepad focus inside Garden Journal.
	var win := get_window()
	var prev_win_size := win.size
	var vp_prev := win.content_scale_size
	win.size = Vector2i(1280, 720)
	win.content_scale_size = Vector2i(1280, 720)
	main.hud.apply_layout(Vector2(1280, 720))
	Gamepad.set_device_gamepad(true)
	main.hud.open_journal(&"trophies")
	await get_tree().process_frame
	await get_tree().process_frame
	var panel: JournalPanel = main.hud._journal_panel
	var cr := panel.card_rect()
	var tabs_fit := true
	for btn: Button in panel._tab_buttons.values():
		var br := btn.get_global_rect()
		if br.position.x < cr.position.x - 1.0 or br.end.x > cr.end.x + 1.0:
			tabs_fit = false
	expect("Trophy Shelf tab fits 1280x720 with all 5 tabs inside card and gamepad focus",
		panel.get_active_tab() == &"trophies"
		and cr.position.x >= 0.0 and cr.position.y >= 0.0
		and cr.end.x <= 1280.0 and cr.end.y <= 720.0
		and tabs_fit
		and Gamepad.is_focus_inside(panel))
	main.hud.close_journal()
	Gamepad.set_device_gamepad(false)
	win.size = prev_win_size
	win.content_scale_size = vp_prev
	main.hud.apply_layout(Vector2(vp_prev))
	toast.hide_now()


func _zen_mode() -> void:
	var prev_path := Game.save_path
	var prev_persist := Game.persist
	var zen_slot := "user://check_zen_slot.json"
	Game.save_path = zen_slot
	Game.persist = true
	Game.clear_state()
	Game.coins = 777.0
	Game.runs = 5
	Game.save_game(main.lawn.cut_data, main.lawn.progress())
	var digest_before := FileAccess.get_sha256(zen_slot)

	# 1. Enter Zen Mode from Title Screen button.
	main.return_to_title()
	await wait(0.05)
	var zen_btn: Button = main.hud.title_screen._zen_btn
	expect("Title Screen exposes Zen Mode button", zen_btn != null and zen_btn.visible)
	zen_btn.pressed.emit()
	await wait(0.05)
	expect("Zen Mode activates cleanly with Game.persist disabled",
		main.is_zen() and not Game.persist and main.state == main.State.MOWING
		and main.zen_mode.visible and main.zen_mode.toolbar_open
		and main.lawn.zen_template == &"meadow" and is_equal_approx(main.lawn.half, 18.0))
	expect("Zen Mode hides campaign coins, battery, and journal HUD",
		not main.hud._coin_label.visible and not main.hud._battery_bar.visible and not main.hud._journal_btn.visible)

	# 2. Mowing in Zen Mode cuts grass with infinite battery and zero coins.
	var coins_before := Game.coins
	key(KEY_W, true)
	await wait(1.25)
	key(KEY_W, false)
	await get_tree().process_frame
	expect("Zen mowing cuts grass with infinite battery and zero coin mutation",
		main.lawn.cut_cells > 0 and is_equal_approx(main._battery, 1.0) and is_equal_approx(Game.coins, coins_before)
		and not Game.achievements.is_unlocked(&"first_cut") and not Game.achievements.is_unlocked(&"weatherproof"))

	# 3. Collapsible Zen toolbar toggles via Z key.
	key(KEY_Z, true); key(KEY_Z, false)
	await get_tree().process_frame
	var collapsed_ok: bool = not main.zen_mode.toolbar_open and main.zen_mode._collapsed_btn.visible
	key(KEY_Z, true); key(KEY_Z, false)
	await get_tree().process_frame
	expect("Zen toolbar collapses and reopens with Z key", collapsed_ok and main.zen_mode.toolbar_open and main.zen_mode._panel.visible)

	# 4. All 3 templates build cleanly + Hedge Maze collision pushes out of hedges.
	main.zen_mode.select_template(&"maze")
	await get_tree().process_frame
	var pushed := ZenMode.collide_point(&"maze", Vector2(-6.0, 10.0), Mower.BODY_RADIUS)
	expect("Hedge Maze template builds cleanly and collides with hedges",
		main.lawn.zen_template == &"maze" and is_equal_approx(main.lawn.half, 16.0)
		and main.lawn.mowable_cells > 0 and not pushed.is_equal_approx(Vector2(-6.0, 10.0)))

	main.zen_mode.select_template(&"stripes")
	await get_tree().process_frame
	expect("Stripe Canvas template builds cleanly with zero interior obstacles",
		main.lawn.zen_template == &"stripes" and is_equal_approx(main.lawn.half, 15.0)
		and main.lawn.obstacles.is_empty() and main.lawn.mowable_cells > 0)

	# 5. Live Weather, Golden Hour, and Mower Size/Speed presets.
	main.zen_mode.set_weather(Weather.State.RAIN)
	main.zen_mode.set_golden(0.85)
	main.zen_mode.set_preset(2)
	expect("Zen toolbar updates weather, golden hour, and Turbo mower preset",
		main.weather.state == Weather.State.RAIN
		and is_equal_approx(main.weather.golden_progress, 0.85)
		and main.mower.cut_scale > 2.0 and main.mower.speed_scale > 1.8)

	# 6. Regrow Grass resets cut cells back to 0.
	main.lawn.cut(Vector2(0.0, 0.0), 1.5, Vector2.UP, 1)
	var cut_before: int = main.lawn.cut_cells
	main.zen_mode.regrow_grass()
	await get_tree().process_frame
	expect("Regrow Grass resets cut cells and progress to zero",
		cut_before > 0 and main.lawn.cut_cells == 0 and is_equal_approx(main.lawn.progress(), 0.0))

	# 7. Photo Mode integration hides and restores Zen toolbar.
	main.photo_mode.enter()
	await get_tree().process_frame
	var hidden_in_photo: bool = main.photo_mode.active and not main.zen_mode.visible
	main.photo_mode.exit()
	await get_tree().process_frame
	expect("Photo Mode hides Zen toolbar on enter and restores it on exit",
		hidden_in_photo and not main.photo_mode.active and main.zen_mode.visible)

	# 8. Return to Title exits cleanly, restores Game.persist, and never mutates save slot.
	main.return_to_title()
	await wait(0.05)
	var digest_after := FileAccess.get_sha256(zen_slot)
	expect("Return to Title exits Zen Mode, restores Game.persist, and leaves save slot untouched",
		not main.is_zen() and main.state == main.State.TITLE
		and Game.persist and is_equal_approx(main.mower.cut_scale, 1.0) and is_equal_approx(main.mower.speed_scale, 1.0)
		and digest_before == digest_after and is_equal_approx(Game.coins, 777.0) and Game.runs == 5
		and not Game.achievements.is_unlocked(&"weatherproof"))

	SaveSlots.remove_files(zen_slot)
	Game.save_path = prev_path
	Game.persist = prev_persist


func _progression_tier_caps() -> void:
	Game.clear_state()
	main._build_lawn()
	main.state = main.State.DOCKED
	Game.coins = 500000.0
	main.hud.show_shop(main.trip, main.lawn.progress())
	await get_tree().process_frame

	# 1. Lawn 1 tier-cap locking for core upgrades and future-tier scaling.
	expect("Front Lawn starts at unlocked_tier 1 with Lv 4 core caps and Lv 12/14 future caps",
		Game.unlocked_tier() == 1
		and Game.tier_cap(&"blades") == 4 and Game.tier_cap(&"battery") == 4 and Game.tier_cap(&"motor") == 4 and Game.tier_cap(&"sharp") == 4 and Game.tier_cap(&"mulch") == 4
		and Game.max_cap(&"blades") == 14
		and Game.tier_cap(&"blades", 5) == 12 and Game.tier_cap(&"blades", 6) == 14)

	for _i in 4:
		Game.buy(&"blades")
	Game.buy(&"buddy")
	Game.buy(&"buddy")
	main.hud.refresh_shop()
	await get_tree().process_frame

	var blades_card: Dictionary = main.hud._cards[&"blades"]
	var buddy_card: Dictionary = main.hud._cards[&"buddy"]
	expect("Lawn 1 core upgrade locks at Lv 4 with Tier Max badge and next-lawn unlock label",
		Game.levels[&"blades"] == 4 and not Game.can_buy(&"blades") and not Game.buy(&"blades")
		and Game.at_tier_cap(&"blades") and not Game.fully_maxed(&"blades")
		and Game.next_tier_unlock_label(&"blades") == "Orchard unlocks Lv 6"
		and (blades_card.badge as Label).visible and (blades_card.badge as Label).text == "Tier Max"
		and (blades_card.price as Label).text == "Orchard unlocks Lv 6")
	expect("Buddy Lv 2 shows Tier Max teaser for 3rd Buddy on Vineyard",
		Game.at_tier_cap(&"buddy") and not Game.fully_maxed(&"buddy")
		and Game.next_tier_unlock_label(&"buddy") == "Vineyard unlocks Lv 3"
		and (buddy_card.badge as Label).visible and (buddy_card.badge as Label).text == "Tier Max"
		and (buddy_card.price as Label).text == "Vineyard unlocks Lv 3")

	# 2. Unlocking Orchard immediately raises caps and makes Lv 5-6 purchasable in dock shop.
	Game.unlock_lawn("orchard")
	main.hud.refresh_shop()
	await get_tree().process_frame
	expect("unlocking Orchard raises unlocked_tier to 2 and makes Lv 5 blades immediately purchasable",
		Game.unlocked_tier() == 2 and Game.tier_cap(&"blades") == 6
		and Game.can_buy(&"blades") and not Game.at_tier_cap(&"blades")
		and (blades_card.badge as Label).visible and (blades_card.badge as Label).text == "T2"
		and (blades_card.price as Label).text == str(Game.cost(&"blades")))
	Game.buy(&"blades")
	Game.buy(&"blades")
	main.hud.refresh_shop()
	expect("Orchard caps core upgrades at Lv 6 with Pond unlock teaser",
		Game.levels[&"blades"] == 6 and Game.at_tier_cap(&"blades")
		and Game.next_tier_unlock_label(&"blades") == "Pond unlocks Lv 8")

	# 3. Unlocking Pond raises caps to Lv 8; unlocking Greenhouse raises caps to Lv 10 (final Max).
	Game.unlock_lawn("pond")
	expect("unlocking Pond raises unlocked_tier to 3 and blades cap to Lv 8",
		Game.unlocked_tier() == 3 and Game.tier_cap(&"blades") == 8 and Game.can_buy(&"blades"))
	Game.buy(&"blades")
	Game.buy(&"blades")
	expect("Pond caps core upgrades at Lv 8 with Greenhouse unlock teaser",
		Game.levels[&"blades"] == 8 and Game.at_tier_cap(&"blades")
		and Game.next_tier_unlock_label(&"blades") == "Greenhouse unlocks Lv 10")

	Game.unlock_lawn("greenhouse")
	expect("unlocking Greenhouse raises unlocked_tier to 4 and blades cap to Lv 10",
		Game.unlocked_tier() == 4 and Game.tier_cap(&"blades") == 10 and Game.can_buy(&"blades"))
	Game.buy(&"blades")
	Game.buy(&"blades")
	main.hud.refresh_shop()
	expect("Greenhouse caps core upgrades at Lv 10 with Vineyard unlock teaser",
		Game.levels[&"blades"] == 10 and Game.at_tier_cap(&"blades")
		and Game.next_tier_unlock_label(&"blades") == "Vineyard unlocks Lv 12")
	Game.unlock_lawn("vineyard")
	expect("unlocking Vineyard raises unlocked_tier to 5, blades cap to Lv 12, and buddy cap to 3",
		Game.unlocked_tier() == 5 and Game.tier_cap(&"blades") == 12 and Game.tier_cap(&"buddy") == 3 and Game.can_buy(&"blades") and Game.can_buy(&"buddy"))
	Game.buy(&"blades")
	Game.buy(&"blades")
	Game.buy(&"buddy")
	main.hud.refresh_shop()
	expect("Vineyard caps blades at Lv 12 with Grand Estate teaser and Lv 3 buddy reaches final Max",
		Game.levels[&"blades"] == 12 and Game.at_tier_cap(&"blades")
		and Game.next_tier_unlock_label(&"blades") == "Grand Estate unlocks Lv 14"
		and Game.levels[&"buddy"] == 3 and Game.fully_maxed(&"buddy") and not Game.at_tier_cap(&"buddy")
		and not (buddy_card.badge as Label).visible and (buddy_card.price as Label).text == "Max")
	Game.unlock_lawn("estate")
	expect("unlocking Grand Estate raises unlocked_tier to 6 and blades cap to Lv 14",
		Game.unlocked_tier() == 6 and Game.tier_cap(&"blades") == 14 and Game.can_buy(&"blades"))
	Game.buy(&"blades")
	Game.buy(&"blades")
	main.hud.refresh_shop()
	expect("Grand Estate Lv 14 blades reaches final Max without Tier Max badge",
		Game.levels[&"blades"] == 14 and Game.fully_maxed(&"blades") and not Game.at_tier_cap(&"blades")
		and Game.next_tier_unlock_label(&"blades") == ""
		and not (blades_card.badge as Label).visible and (blades_card.price as Label).text == "Max")

	# 4. Legacy save compatibility: higher levels on Lawn 1 are preserved without clamping or spurious unlocks.
	var prev_persist := Game.persist
	Game.persist = true
	var legacy_file := FileAccess.open(Game.save_path, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({
		coins = 500.0,
		levels = {blades = 8, battery = 15, motor = 14, sharp = 4, mulch = 8},
		runs = 7,
		found = [],
		lawn = "front",
		unlocked = ["front"],
		orchard_unlocked = false,
		pond_unlocked = false,
		greenhouse_unlocked = false,
	}))
	legacy_file.close()
	Game.load_game()
	expect("legacy save preserves existing higher upgrade levels without clamping or spurious unlocks",
		Game.unlocked_tier() == 1 and not Game.orchard_unlocked
		and Game.levels[&"blades"] == 8 and Game.levels[&"battery"] == 15 and Game.levels[&"motor"] == 14)
	Game.persist = prev_persist
