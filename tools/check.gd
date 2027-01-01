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
	for z in range(-120, 121, 10):
		for x in range(-120, 121, 10):
			var p := Vector2(x, z) * 0.1
			if p.distance_to(patch) < 1.35: continue
			main.lawn.cut(p, 1.0, Vector2.UP)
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
	await _pond()
	await _prestige()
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
	expect("Pond water is excluded from mowable cells", not main.lawn.is_uncut(Vector2(0, -1.0)))
	# Deep water blocks the mower smoothly without teleporting, and bridge rails keep it on top of the deck.
	main.mower.place(Vector2(2.8, 3.4), 0)
	var pushed: Vector2 = main.garden.pond.collide(main.mower, Vector2(2.8, 3.0), 1.0 / 60)
	expect("deep water blocks the mower without teleporting", not Pond.is_blocked_water(pushed) and pushed.distance_to(Vector2(2.8, 3.4)) < 0.5)
	expect("bridges and stepping stones cross water dry", not Pond.is_blocked_water(Vector2(0.0, -1.0)) and not Pond.is_blocked_water(Vector2(-10.5, -1.2)))
	# Stepping stones can be entered smoothly from the side on dry land with zero invisible wall or snap.
	main.mower.place(Vector2(-9.6, 0.6), PI / 2)
	var step_side: Vector2 = main.garden.pond.collide(main.mower, Vector2(-10.0, 0.6), 1.0 / 60)
	expect("stepping stones allow smooth side entry from dry land", step_side.is_equal_approx(Vector2(-10.0, 0.6)))
	main.mower.place(Vector2(0.0, -1.0), 0)
	expect("mower rides on top of the bridge deck", main.mower.position.y > 0.12)
	var rail_clamped: Vector2 = main.garden.pond.collide(main.mower, Vector2(1.05, -1.0), 1.0 / 60)
	expect("bridge rails keep mower on bridge instead of falling into water", Pond.on_crossing(rail_clamped) and absf(rail_clamped.x) <= 1.25 - Pond.BRIDGE_RAIL_INSET - Pond.BRIDGE_RAIL_RADIUS + 0.02 and is_equal_approx(rail_clamped.y, -1.0))
	# Driving north all the way across the central bridge exits cleanly onto the north bank.
	main.mower.place(Vector2(0.0, 3.8), 0)
	main.mower.want = Vector2.UP
	for i in 480: main.mower._physics_process(1.0 / 60)
	expect("driving across central bridge reaches north bank (y=%.2f)" % main.mower.ground().y, main.mower.ground().y < -6.2)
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
	Game.add_coins(5000)
	main._buy(&"reed_cutter")
	expect("Reed Cutter improves marsh speed", Game.shallow_speed() > slow_before and Game.levels[&"reed_cutter"] == 1)
	wallet = Game.coins
	main.lawn.cut(reed_pos, 0.35, Vector2.UP)
	await wait(0.1)
	expect("harvesting a reed pays bonus coins and boosts flow", not main.garden.pond.reeds.has(reed_pos) and Game.coins >= wallet + Game.reed_reward() and main.flow >= 0.13)
	# Pond treasure and restoration.
	main.lawn.cut(Pond.FINDS[0].spot, 0.45, Vector2.UP)
	await wait(0.1)
	expect("Pond treasure is discovered on cut", &"pond_duck" in Game.found)
	main.lawn.cut(Vector2(0, 8), 9.0, Vector2.UP)
	await wait(0.15)
	expect("Pond restoration blooms lily pads, lotus, frogs, dragonflies",
		main.garden.pond._pads.visible_instance_count > 5 and main.garden.pond._lotus.visible_instance_count > 0 and main.garden.pond._frogs.visible_instance_count > 0 and main.garden.pond._dragonflies.visible_instance_count > 0)
	await main._power_down()
	var pond_cells: int = main.lawn.cut_cells
	var pond_coins := Game.coins
	Game.lawn_id = "front"
	Game.levels[&"reed_cutter"] = 0
	Game.found.clear()
	Game.load_game()
	main._build_lawn()
	expect("Pond save/load restores lawn, cuts, Reed Cutter, finds and reeds",
		Game.is_pond() and main.lawn.cut_cells == pond_cells and Game.levels[&"reed_cutter"] == 1 and &"pond_duck" in Game.found and reed_pos not in main.garden.pond.reeds)
	# Seamless 3-lawn dock travel.
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("Pond dock shows travel buttons to Orchard and Front lawn", main.hud._travel.visible and main.hud._travel_alt.visible)
	await main._travel("front")
	expect("dock travels from Pond to Front lawn", Game.lawn_id == "front")
	await main._travel("pond")
	expect("returning to Pond preserves cuts without repaying", Game.is_pond() and main.lawn.cut_cells == pond_cells and is_equal_approx(Game.coins, pond_coins))
	# Pond completion.
	main.lawn.cut(Vector2.ZERO, 26.0, Vector2.UP)
	await wait(0.2)
	expect("Pond completion earns golden lotus and 3000 coins", main._won and main.hud._banner_title.text == "Pond restored" and Game.coins >= pond_coins + 3000)
	# Far north fence in Pond stops mower; south gate returns to Orchard.
	main.mower.place(Vector2(0, -15.4), 0)
	key(KEY_W, true)
	await wait(0.6)
	key(KEY_W, false)
	expect("Pond far north fence stops the mower", Game.is_pond() and main.state == main.State.MOWING and main.mower.ground().y < -15.4)
	main.mower.place(Vector2(0, 14.2), PI)
	key(KEY_S, true)
	await wait(1.5)
	key(KEY_S, false)
	expect("driving south from Pond returns to Orchard north gate", Game.orchard and main.mower.ground().distance_to(Lawn.ORCHARD_NORTH_GATE) < 2.5)


func _prestige() -> void:
	# 1. Legacy save without a prestige block loads as a fresh Season 1.
	var legacy := FileAccess.open(Game.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({coins = 500, levels = Game.levels, runs = 3, found = Game.found}))
	legacy.close()
	Game.load_game()
	main._build_lawn()
	expect("legacy save without prestige loads as Season 1",
		Game.prestige.season == 1 and Game.prestige.tokens == 0 and not Game.prestige.has_any_perk() and not Game.prestige.can_prestige())
	# 2. All three lawns are required, and the dock button appears once they are done.
	Game.prestige.mark_lawn_completed("front")
	Game.prestige.mark_lawn_completed("orchard")
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("front and orchard alone cannot prestige", not Game.prestige.can_prestige() and not main.hud._prestige_btn.visible)
	Game.prestige.mark_lawn_completed("pond")
	main.hud.show_shop(main.trip, main.lawn.progress())
	expect("restoring all three lawns unlocks Next Season at the dock", Game.prestige.can_prestige() and main.hud._prestige_btn.visible)
	expect("Season Perks tab appears once prestige is available", main.hud._shop_tabs.visible and Game.prestige.is_perks_tab_visible())
	# 3. Prompt opens and closes.
	main.hud.open_prestige_prompt()
	expect("Next Season prompt opens with Season 2 details", main.hud.is_prestige_prompt_open() and "2" in main.hud._prestige_title.text and "3" in main.hud._prestige_body.text)
	main.hud.close_prestige_prompt()
	expect("Next Season prompt closes", not main.hud.is_prestige_prompt_open())
	# 4. Starting the next season advances and resets the run.
	Game.coins = 1234.0
	Game.runs = 5
	Game.levels[&"buddy"] = 1
	main._add_buddy()
	await main._start_next_season()
	expect("Next Season advances to Season 2 and awards 3 Season Seeds", Game.prestige.season == 2 and Game.prestige.tokens == 3 and Game.prestige.total_tokens_earned == 3)
	expect("Next Season resets lawn, wallet, upgrades, finds and buddies",
		Game.lawn_id == "front" and Game.unlocked == ["front"] and is_zero_approx(Game.coins) and Game.runs == 0 and Game.found.is_empty() and Game.levels[&"blades"] == 0 and Game.levels[&"reed_cutter"] == 0 and main.buddies.is_empty() and main.lawn.progress() == 0 and not main.hud._prestige_btn.visible)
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
