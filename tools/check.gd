extends Node
## Plays the first trip with real input events and checks what a player would notice.
## godot --headless --audio-driver Dummy --path . -- --check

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


func wait(s: float) -> void: await get_tree().create_timer(s).timeout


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
	expect("collector doubles the golden bonus", is_equal_approx(Game.coins - before, (8.0 * Game.coin_multiplier() + 16.0) * (1.0 + main.flow)))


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
	var pause: Button = main.hud.buddy_panel._buttons[2]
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
	expect("Tier 2 upgrades are locked on the front lawn", not Game.orchard_unlocked and not Game.is_unlocked(&"bramble") and not Game.is_unlocked(&"overdrive") and Game.active_cap(&"blades") == 8)
	main.launch()
	_check_routes()
	var patch := Vector2(-8.0, -5.0)
	for z in range(-120, 121, 4):
		for x in range(-120, 121, 4):
			var p := Vector2(x, z) * 0.1
			if p.distance_to(patch) < 0.8: continue
			main.lawn.cut(p, 0.5, Vector2.UP)
	await wait(0.3)
	var near: Vector2 = main.lawn.nearest_uncut(Vector2.ZERO)
	expect("leaving one patch keeps progress between 95%% and 100%% (%.4f)" % main.lawn.progress(), main.lawn.progress() >= 0.95 and main.lawn.progress() < 1.0)
	expect("nearest_uncut finds the remaining patch", near.is_finite() and near.distance_to(patch) <= 0.8)
	expect("uncut_patches reports at least one patch", main.lawn.uncut_patches(Vector2.ZERO, 6).size() >= 1)
	expect("patch beacon shows for the remaining patch", main._beacons[0].visible)
	expect("progress label shows decimal precision above 95%% (%s)" % main.hud._progress_label.text, "." in main.hud._progress_label.text)
	expect("patch guide HUD pointer is visible", main.hud.is_patch_guide_visible())
	main.lawn.cut(patch, 1.0, Vector2.UP)
	for z in range(-120, 121, 4):
		for x in range(-120, 121, 4): main.lawn.cut(Vector2(x, z) * 0.1, 0.5, Vector2.UP)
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
	Settings.set_value(&"master_volume", 35)
	Settings.set_value(&"vsync", true)
	Settings.load_settings()
	expect("settings persist and reload cleanly", Settings.get_value(&"camera_shake") == 0 and Settings.get_value(&"master_volume") == 35 and Settings.get_value(&"vsync") == true)
	Settings.reset_defaults()
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.1)
	expect("Esc opens settings and pauses the tree", main.hud.is_settings_open() and get_tree().paused)
	var vp := get_viewport().get_visible_rect().size
	var menu: Control = main.hud._settings_menu
	var card: Control = menu.get_child(1)
	var cr := card.get_global_rect()
	expect("settings menu fills viewport and centers card", menu.size.is_equal_approx(vp) and cr.position.x > 0 and cr.position.y > 0 and cr.end.x < vp.x and cr.end.y < vp.y)
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.1)
	expect("Esc closes settings and unpauses the tree", not main.hud.is_settings_open() and not get_tree().paused)
	await _orchard()
	DirAccess.remove_absolute(Game.save_path)
	DirAccess.remove_absolute(Settings.config_path)
	get_tree().quit(mini(failed, 1))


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
	expect("Orchard expands scale and unlocks Tier 2", main.lawn.half == Lawn.ORCHARD_HALF and Game.orchard_unlocked and Game.is_unlocked(&"bramble") and Game.is_unlocked(&"overdrive") and Game.active_cap(&"blades") == 11)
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
	main.lawn.cut(apple, 0.25, Vector2.UP, 3)
	await wait(0.1)
	expect("apple pays and boosts flow", Game.coins >= wallet + 35 and main.flow >= 0.17)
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
	expect("Orchard completion earns the golden apple", main._won and main.hud._banner_title.text == "Harvest complete" and Game.coins >= coins + 1500)
	coins = Game.coins
	Game.load_game()
	main._build_lawn()
	await wait(0.1)
	expect("completed Orchard pays only once", main._won and is_equal_approx(Game.coins, coins))
	main.mower.place(Vector2(0, -(Lawn.ORCHARD_HALF - 0.6)), 0)
	key(KEY_W, true)
	await wait(0.9)
	key(KEY_W, false)
	expect("the far fence stops the mower in the Orchard", Game.orchard and main.state == main.State.MOWING and main.mower.ground().y < -(Lawn.ORCHARD_HALF - 0.5))
	main.mower.place(Vector2(0, Lawn.ORCHARD_HALF - 3.0), PI)
	key(KEY_S, true)
	await wait(2.6)
	key(KEY_S, false)
	expect("reversing the path returns through the front gate", not Game.orchard and main.mower.ground().distance_to(Lawn.FRONT_GATE) < 2 and main.mower.forward().y > 0)
