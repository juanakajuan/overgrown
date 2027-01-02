extends Node3D
## The loop: wake up, mow until the battery dies, dock, spend, go again.

enum State { TITLE, INTRO, MOWING, DYING, DOCKED, TRAVEL }

const COINS_PER_M2 := 8.0
const WAKE_SPOT := Vector2(-1.05, 7.7)
const GUIDE_THRESHOLD := 0.90
const GUIDE_BEACONS := 6

var preview: CanvasLayer
var state := State.INTRO
var lawn: Lawn
var garden: Garden
var weather: Weather
var grass_finder: GrassFinder
var hud: Hud
var photo_mode: PhotoMode
var timelapse: Timelapse
var zen_mode: ZenMode
var mower: Mower
var buddies: Array[Mower] = []
var camera: Camera3D
var flow := 0.0               ## 0..1, fills while cutting fresh grass
var trip := {coins = 0.0, start = 0.0, flow = 0.0}
var autopilot := false        ## tools/demo.gd drives for screenshots and pacing runs

var _battery := 1.0
var _grace := 0.0
var _pending := 0.0           ## coins earned since the last pop-up
var _pop_timer := 0.0
var _zoom := 1.0
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _cam_blend := 1.0         ## 0 right after a cut to a new shot, 1 when settled
var _pollen: GPUParticles3D
var _attributes := CameraAttributesPractical.new()
var _milestone := 0
var _won := false
var _time := 0.0
var _beacons: Array[Node3D] = []
var _guide_timer := 0.0
var _guide_patches: Array[Vector2] = []
var _guide_announced := false
var _bramble_fx_cd := 0.0
var _splash_fx_cd := 0.0
var _piles_left := 0
var _bramble_contract_cd := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var automated := "--check" in args or "--preview" in args or "--check-preview" in args or "--campaign" in args or "--demo" in args
	if "--demo" in args or "--fresh" in args or "--campaign" in args or "--preview" in args: Game.persist = false
	if "--check" in args:
		Game.save_path = "user://check.json"
		DirAccess.remove_absolute(Game.save_path)
	elif not automated and Game.persist:
		SaveSlots.migrate_legacy()
		Game.select_slot(SaveSlots.most_recent_slot())
	var saved := Game.load_game()
	_build_lawn()
	for i in GUIDE_BEACONS:
		var beacon := Effects.patch_beacon()
		beacon.visible = false
		add_child(beacon)
		_beacons.append(beacon)
	mower = _make_mower(0, false)
	mower.place(WAKE_SPOT, PI * 0.90)      # facing us; it turns round when it starts
	for i in Game.levels[&"buddy"]: _add_buddy()
	if &"boombox" in Game.found: Sfx.start_music()

	camera = Camera3D.new()
	camera.fov = 42
	camera.near = 0.05
	camera.attributes = _attributes
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	_pollen = Effects.pollen()
	_pollen.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pollen.visible = bool(Settings.get_value(&"pollen"))
	_pollen.amount_ratio = Accessibility.particle_scale()
	add_child(_pollen)
	_zoom = clampf(float(Settings.get_value(&"camera_zoom")) / 100.0, 0.6, 1.6)
	hud = Hud.new()
	add_child(hud)
	photo_mode = PhotoMode.new()
	add_child(photo_mode)
	zen_mode = ZenMode.new()
	add_child(zen_mode)
	timelapse = Timelapse.new()
	timelapse.auto_play = not automated
	add_child(timelapse)
	weather = Weather.new()
	add_child(weather)
	weather.attach_hud(hud)
	hud.register_weather_pill(weather._hud_pill)
	weather.sync_trip(Game.runs)
	weather.update(0.0, garden, lawn, _cam_look)
	mower.weather = weather
	for b in buddies: b.weather = weather
	grass_finder = GrassFinder.new()
	add_child(grass_finder)
	hud.launch_pressed.connect(launch)
	hud.grass_finder_pressed.connect(trigger_grass_finder)
	hud.buy_pressed.connect(_buy)
	hud.perk_buy_pressed.connect(_buy_perk)
	hud.cosmetic_selected.connect(_select_cosmetic)
	hud.next_season_pressed.connect(_start_next_season)
	hud.contract_selected.connect(_select_contract)
	hud.contracts_rotated.connect(_rotate_contracts)
	hud.journal_claim_pressed.connect(_claim_journal_reward)
	hud.buddy_panel.selected.connect(_set_buddy_mode)
	hud.buddy_panel.style_changed.connect(_set_buddy_style)
	hud.reset_pressed.connect(_reset)
	hud.play_slot_requested.connect(_start_from_title)
	hud.zen_requested.connect(enter_zen_mode)
	hud.title_pressed.connect(return_to_title)
	hud.quit_pressed.connect(_quit)
	hud.photo_mode_pressed.connect(photo_mode.enter)
	photo_mode.snapshot_saved.connect(func(_p: String) -> void: if not is_zen(): Game.achievements.record_snapshot())
	hud.timelapse_pressed.connect(timelapse.play)
	Settings.changed.connect(_on_setting_changed)
	hud.travel_pressed.connect(_travel)
	Game.treasure_found.connect(func(id: StringName, _r: int) -> void: if id == &"boombox": Sfx.start_music())
	if automated:
		state = State.INTRO
		_snap_camera()
		hud.show_intro(not saved.is_empty())
		Music.set_context(Game.lawn_id, false, false)
	else:
		state = State.TITLE
		for b in buddies: b.active = false
		_snap_camera()
		hud.show_title()
		Music.set_context(Game.lawn_id, true, false)
	if "--preview" in args:
		Settings.persist = false
		preview = (load("res://scripts/dev_menu.gd") as GDScript).new()
		preview.standalone = true
		add_child(preview)
	if "--check-preview" in args: add_child((load("res://tools/check_preview.gd") as GDScript).new())
	if "--check" in args: add_child((load("res://tools/check.gd") as GDScript).new())
	if "--demo" in args: add_child((load("res://tools/demo.gd") as GDScript).new())
	if "--campaign" in args: add_child((load("res://tools/campaign.gd") as GDScript).new())


func is_zen() -> bool:
	return zen_mode != null and zen_mode.active


func enter_zen_mode(template: StringName = &"meadow") -> void:
	if zen_mode:
		zen_mode.enter(template)


func _build_lawn(percent := 0) -> void:
	# Freed after the new lawn is built, so shared models and textures stay cached.
	var old: Array[Node] = [lawn, garden]
	lawn = Lawn.new()
	if is_zen(): lawn.zen_template = zen_mode.template_id
	add_child(lawn)
	lawn.setup(PackedByteArray() if is_zen() else Game.current_mask(), percent)
	if percent > 0 and not is_zen():
		for item in Garden.treasures():
			if not lawn.is_uncut(item.spot):
				if item.id not in Game.found: Game.found.append(item.id)
				lawn.add_treasure_obstacle(item.id)
	garden = Garden.new()
	add_child(garden)
	garden.setup(lawn)
	for node in old:
		if node: node.free()
	_milestone = int(lawn.progress() * 4)
	_won = false if is_zen() else lawn.progress() >= Game.GOAL
	if not is_zen():
		if Game.orchard: Game.unlock_orchard()
		if Game.is_pond(): Game.unlock_pond()
		if Game.is_greenhouse(): Game.unlock_greenhouse()
		if Game.is_vineyard(): Game.unlock_vineyard()
		if Game.is_estate(): Game.unlock_estate()
	_guide_announced = lawn.progress() >= GUIDE_THRESHOLD
	lawn.flower_cut.connect(_on_flower)
	lawn.cut_stroke.connect(func(c: Vector2, r: float, d: Vector2) -> void:
		if timelapse and not is_zen(): timelapse.record_stroke(Game.lawn_id, c, r, d))
	_guide_patches.clear()
	if grass_finder: grass_finder.clear()
	if _won:
		_open_reward()
		Game.prestige.mark_lawn_completed(Game.lawn_id)
	if not is_zen():
		if percent > 0:
			Game.journal.backfill_from_game(Game)
		Game.sync_journal(Game.lawn_id, lawn.progress(), true)
	if mower:
		mower.lawn = lawn
		mower.garden = garden
		mower.weather = weather
	if weather: weather.update(0.0, garden, lawn, _cam_look)
	Music.set_context(Game.lawn_id, state == State.TITLE, state == State.DOCKED)
	for i in buddies.size():
		buddies[i].lawn = lawn
		buddies[i].garden = garden
		buddies[i].weather = weather
		buddies[i].place(BuddyRoles.dock_spot(lawn, i), BuddyRoles.dock_heading(i))


func _open_reward() -> void:
	if Game.is_estate():
		garden.estate.trophy()
	elif Game.is_vineyard():
		garden.vineyard.trophy()
		Game.unlock_lawn("estate")
	elif Game.is_greenhouse():
		garden.greenhouse.trophy()
		Game.unlock_lawn("vineyard")
		if garden.gate: garden.gate.visible = false
	elif Game.is_pond():
		garden.pond.trophy()
		Game.unlock_lawn("greenhouse")
		if garden.gate: garden.gate.visible = false
	elif Game.orchard:
		garden.orchard.trophy()
		Game.unlock_lawn("pond")
		if garden.gate: garden.gate.visible = false
	else:
		Game.unlock_lawn("orchard")
		if garden.gate: garden.gate.visible = false


func _travel(target := "") -> void:
	var prev_finale := Game.prev_finale_lawn()
	if target == "":
		if Game.lawn_id == "front": target = "orchard"
		elif Game.lawn_id == "orchard": target = "pond" if (_won and Game.is_lawn_unlocked("pond")) else "front"
		elif Game.lawn_id == "pond": target = "greenhouse" if (_won and Game.is_lawn_unlocked("greenhouse")) else "orchard"
		elif Game.lawn_id == "greenhouse": target = "vineyard" if (_won and Game.is_lawn_unlocked("vineyard")) else "pond"
		elif Game.lawn_id == prev_finale: target = "estate" if (_won and Game.is_lawn_unlocked("estate")) else "greenhouse"
		elif Game.lawn_id == "estate": target = prev_finale
		else: target = "greenhouse"
	var allowed := target != Game.lawn_id and (Game.is_lawn_unlocked(target) or (_won and ((Game.lawn_id == "front" and target == "orchard") or (Game.lawn_id == "orchard" and target == "pond") or (Game.lawn_id == "pond" and target == "greenhouse") or (Game.lawn_id == "greenhouse" and target == "vineyard") or (Game.lawn_id == prev_finale and target == "estate"))))
	if state not in [State.MOWING, State.DOCKED] or not allowed: return
	var prev := Game.lawn_id
	var through_gate := state == State.MOWING
	if through_gate: Game.runs += 1
	state = State.TRAVEL
	mower.active = false
	await hud.fade(true)
	Game.save_game(lawn.cut_data, lawn.progress())
	Game.lawn_id = target
	Game.unlock_lawn(target)
	_build_lawn()
	if through_gate:
		if prev == "front" and target == "orchard": mower.place(Lawn.ORCHARD_GATE, 0.0)
		elif prev == "orchard" and target == "front": mower.place(Lawn.FRONT_GATE, PI)
		elif prev == "orchard" and target == "pond": mower.place(Pond.SOUTH_GATE, 0.0)
		elif prev == "pond" and target == "orchard": mower.place(Lawn.ORCHARD_NORTH_GATE, PI)
		elif prev == "pond" and target == "greenhouse": mower.place(Greenhouse.SOUTH_GATE, 0.0)
		elif prev == "greenhouse" and target == "pond": mower.place(Pond.NORTH_GATE, PI)
		elif prev == "greenhouse" and target == "vineyard": mower.place(Vineyard.SOUTH_GATE, 0.0)
		elif prev == "vineyard" and target == "greenhouse": mower.place(Greenhouse.NORTH_GATE, PI)
		elif prev == prev_finale and target == "estate": mower.place(GrandEstate.SOUTH_GATE, 0.0)
		elif prev == "estate" and target == prev_finale: mower.place(lawn.dock, 0.0)
		else: mower.place(lawn.dock, 0)
	else:
		mower.place(lawn.dock, 0)
	Game.save_game(lawn.cut_data, lawn.progress())
	_pending = 0
	state = State.DOCKED
	launch()
	_snap_camera()
	hud.fade(false)


func _make_mower(slot: int, buddy: bool) -> Mower:
	var m := Mower.new()
	m.lawn = lawn
	m.garden = garden
	m.weather = weather
	m.slot = slot
	m.is_buddy = buddy
	add_child(m)
	m.mowed.connect(_on_mowed.bind(m))
	return m


func _add_buddy() -> void:
	if buddies.size() >= Game.max_cap(&"buddy"): return
	var idx := buddies.size()
	var b := _make_mower(idx + 1, true)
	b.scale = Vector3.ONE * 0.62
	b.configure_buddy()
	b.place(BuddyRoles.dock_spot(lawn, idx), BuddyRoles.dock_heading(idx))
	b.cheer()
	buddies.append(b)


# ---------------------------------------------------------------- flow of a trip

func launch() -> void:
	if state not in [State.INTRO, State.DOCKED]: return
	state = State.MOWING
	_battery = 1.0
	flow = 0.0
	Sfx.reset_flow()
	if weather: weather.sync_trip(Game.runs)
	trip = {coins = 0.0, start = lawn.progress(), flow = 0.0}
	Game.contracts.ensure_board(Game.lawn_id, lawn.progress())
	Game.contracts.begin_trip(lawn.progress(), 0.0)
	if not is_zen(): Game.achievements.begin_trip()
	_piles_left = lawn.routes.piles.size()
	mower.charge = 1.0
	mower.active = true
	mower.cheer()
	_cam_blend = 0.0
	Sfx.play("power_up", -9)
	Sfx.muffle(false)
	Music.play_lawn(Game.lawn_id)
	Music.set_docked(false)
	garden.dock_glow(false)
	hud.show_play(Game.runs == 0)
	if Game.is_estate():
		hud.announce("The Grand Estate", "Grand Finale trophy earned." if _won else "Golden clover rings & ancient manor hedges await. Tier VI Capstone upgrades unlocked!", "")
	elif Game.is_vineyard():
		hud.announce("The Vineyard", "Golden harvest earned · The Grand Estate is open from the dock." if _won else "Terraced hills, fragrant lavender rows & grapevine brush await. Tier V upgrades & 3rd Buddy unlocked!", "")
	elif Game.is_greenhouse():
		hud.announce("The Greenhouse", "The Vineyard is open to the north." if _won else "Tangled ivy & sunlit solar pads await. Tier IV upgrades unlocked!", "")
	elif Game.is_pond():
		hud.announce("The Pond", "The Greenhouse is open to the north." if _won else "Thick marsh reeds and deep bog take multiple passes. Tier III upgrades unlocked!", "")
	elif Game.orchard:
		hud.announce("The Orchard", "The Pond is open to the north." if _won else "Thick weeds and brambles take multiple passes. Tier II upgrades unlocked!", "")
	elif _won:
		hud.announce("The Orchard is open", "Follow the stone path or visit from the dock.", "")


func _power_down() -> void:
	state = State.DYING
	mower.active = false
	if grass_finder: grass_finder.clear()
	hud.complete_onboarding_hint(&"low_battery")
	Game.runs += 1
	if not is_zen(): Game.achievements.finish_trip()
	Sfx.play("power_down", -8)
	hud.battery_dead()
	await get_tree().create_timer(1.15).timeout
	await hud.fade(true)
	mower.place(lawn.dock, 0)
	state = State.DOCKED
	_snap_camera()
	garden.dock_glow(true)
	Sfx.muffle(true)
	Game.save_game(lawn.cut_data, lawn.progress())
	hud.show_shop(trip, lawn.progress())
	hud.fade(false)


func _set_buddy_mode(index: int, mode: String) -> void:
	Game.buddy_modes[index] = BuddyRoles.normalize_mode(mode)
	if index >= 0 and index < buddies.size():
		buddies[index].configure_buddy()
	Game.save_game(lawn.cut_data, lawn.progress())


func _set_buddy_style(index: int, paint_id: StringName, hat_id: StringName) -> void:
	Game.set_buddy_style(index, paint_id, hat_id)
	if index >= 0 and index < buddies.size():
		buddies[index].cheer()
	Game.save_game(lawn.cut_data, lawn.progress())


func _buy(id: StringName) -> void:
	if not Game.buy(id):
		Sfx.play("click", -6, 0.7)
		return
	hud.complete_onboarding_hint(&"first_upgrade")
	Sfx.play_upgrade_fanfare()
	Gamepad.rumble(&"upgrade")
	mower.celebrate_upgrade()
	Effects.upgrade_celebration(self, mower.position + Vector3.UP * 0.25)
	if id == &"buddy": _add_buddy()
	if id in Game.BUDDY_PARTS or id == &"elite_buddy":
		for b in buddies: b.configure_buddy()
	Game.save_game(lawn.cut_data, lawn.progress())


func _buy_perk(id: StringName) -> void:
	if not Game.buy_perk(id):
		Sfx.play("click", -6, 0.7)
		return
	Sfx.play("upgrade", -7, randf_range(0.96, 1.06))
	Gamepad.rumble(&"upgrade")
	mower.cheer()
	Effects.burst(self, mower.position + Vector3.UP * 0.25, Color(1.0, 0.8, 0.35), true)
	if id == &"buddy_turbo":
		for b in buddies: b.configure_buddy()
	Game.save_game(lawn.cut_data, lawn.progress())


func _select_contract(index: int) -> void:
	if not Game.contracts.accept_index(index):
		Sfx.play("click", -6, 0.7)
		return
	Sfx.play("click", -14, 1.15)
	Game.contracts_changed.emit()
	Game.save_game(lawn.cut_data)
	hud.refresh_shop()


func _rotate_contracts() -> void:
	Game.contracts.rotate_board(Game.lawn_id, lawn.progress())
	Sfx.play("click", -14, 1.05)
	Game.contracts_changed.emit()
	Game.save_game(lawn.cut_data)
	hud.refresh_shop()


func _on_contract_completed(c: Dictionary) -> void:
	trip.coins += float(c.get("reward_coins", 0))
	hud.announce("Contract Complete!", "%s  ·  %s" % [str(c.get("title", "")), str(c.get("desc", ""))], Contracts.reward_text(c))
	Sfx.play("find", -4, 1.15)
	Gamepad.rumble(&"contract")
	mower.cheer()
	for i in 5:
		Effects.burst(self, mower.position + Vector3(randf_range(-1.2, 1.2), 0.35, randf_range(-1.2, 1.2)), Color.from_hsv(randf(), 0.65, 1.0), true)
	Game.contracts_changed.emit()
	Achievements.check_state()
	Game.save_game(lawn.cut_data)


func _claim_journal_reward(reward_id: StringName) -> void:
	var res := Game.claim_journal_reward(reward_id)
	if not res.get("ok", false): return
	Sfx.play("find", -5, 1.08)
	var parts: Array[String] = []
	if int(res.coins) > 0: parts.append("+%d" % int(res.coins))
	if int(res.seeds) > 0: parts.append("+%d %s" % [int(res.seeds), "seed" if int(res.seeds) == 1 else "seeds"])
	hud.announce(res.name, res.desc, " · ".join(parts))
	if state == State.DOCKED: hud.refresh_shop()
	Game.save_game(lawn.cut_data)


func _select_cosmetic(slot: StringName, id: StringName) -> void:
	var result := Game.select_cosmetic(slot, id)
	if result == 0:
		Sfx.play("click", -6, 0.7)
		return
	Sfx.play("upgrade" if result == 2 else "click", -8, randf_range(0.98, 1.12))
	mower.cheer()
	if result == 2:
		Effects.burst(self, mower.position + Vector3.UP * 0.25, Color(1.0, 0.82, 0.42), true)
	hud.refresh_shop()
	Game.save_game(lawn.cut_data)


func _start_next_season() -> void:
	if state not in [State.DOCKED, State.MOWING] or not Game.prestige.can_prestige(): return
	state = State.TRAVEL
	mower.active = false
	hud.close_prompt()
	await hud.fade(true)
	var awarded := Game.start_next_season()
	for buddy in buddies: buddy.free()
	buddies.clear()
	if timelapse: timelapse._last_record_pos.clear()
	_build_lawn()
	mower.place(lawn.dock, 0)
	_pending = 0
	_grace = 0
	flow = 0.0
	Sfx.reset_flow()
	_battery = 1.0
	mower.charge = 1.0
	trip = {coins = 0.0, start = 0.0, flow = 0.0}
	Game.save_game(lawn.cut_data, lawn.progress())
	state = State.DOCKED
	_snap_camera()
	garden.dock_glow(true)
	Sfx.muffle(true)
	hud.show_shop(trip, lawn.progress())
	hud.set_shop_tab("perks")
	hud.fade(false)
	Sfx.play("find", -4, 0.9)
	hud.announce("Season %d" % Game.prestige.season, "Fresh lawns await. Spend Season Seeds on permanent perks!", "+%d seeds" % awarded)


func _start_from_title(slot: int, is_new: bool) -> void:
	if Game.persist:
		Game.select_slot(slot)
	if is_new:
		Game.clear_state()
		if Game.persist: SaveSlots.delete_slot(slot)
	else:
		Game.load_game()
	for buddy in buddies: buddy.free()
	buddies.clear()
	if timelapse: timelapse._last_record_pos.clear()
	_build_lawn()
	mower.place(WAKE_SPOT if Game.lawn_id == "front" else lawn.dock, PI * 0.90 if Game.lawn_id == "front" else 0.0)
	for i in Game.levels[&"buddy"]: _add_buddy()
	if &"boombox" in Game.found: Sfx.start_music()
	if weather: weather.sync_trip(Game.runs)
	_pending = 0
	_grace = 0
	hud._hint_done = &"move" in Game.hints_done
	hud._shown_coins = Game.coins
	hud.hide_title()
	state = State.INTRO
	launch()


func return_to_title() -> void:
	if state == State.TITLE: return
	if photo_mode and photo_mode.active: photo_mode.exit()
	if timelapse and timelapse.active: timelapse.stop()
	get_tree().paused = false
	hud.close_settings()
	hud.close_journal()
	hud.close_prompt()
	if is_zen():
		zen_mode.exit()
	elif Game.persist and lawn:
		Game.save_game(lawn.cut_data, lawn.progress())
	mower.active = false
	mower.want = Vector2.ZERO
	if grass_finder: grass_finder.clear()
	for b in buddies: b.active = false
	flow = 0.0
	Sfx.reset_flow()
	Sfx.muffle(false)
	state = State.TITLE
	Music.set_title_mode(true, Game.lawn_id)
	_cam_blend = 0.0
	hud.show_title()


func _reset() -> void:
	Game.reset()
	get_tree().reload_current_scene()


func _quit() -> void:
	get_tree().paused = false
	if state not in [State.MOWING, State.TITLE]: Game.save_game(lawn.cut_data, lawn.progress())
	Sfx.shutdown()
	Music.shutdown()
	get_tree().quit()


func _on_setting_changed(key: StringName, value: Variant) -> void:
	match key:
		&"camera_zoom":
			_zoom = clampf(float(value) / 100.0, 0.6, 1.6)
		&"pollen":
			if _pollen: _pollen.visible = bool(value)
		&"particle_density":
			if _pollen: _pollen.amount_ratio = Accessibility.particle_scale()


# ---------------------------------------------------------------- earning

func _on_mowed(area: float, toughness: float, by: Mower) -> void:
	if is_zen():
		if by == mower and area > 0.0005 and state == State.MOWING:
			Sfx.snip(maxf(mower.fresh(), 0.22))
		return
	var value := area * COINS_PER_M2 * (1.0 + 1.6 * toughness) * Game.coin_multiplier()
	if by == mower:
		var gold_mult := Game.estate_golden_multiplier() if Game.is_estate() else 1.0
		value += by.gold_area * COINS_PER_M2 * gold_mult * (2 if Game.levels[&"mulch"] else 1) * Game.prestige.golden_bonus_multiplier()
		value *= (1.0 + flow) * (weather.coin_multiplier() if weather else 1.0)
		trip.coins += value
		_pending += value
		_grace = 0.55
		Game.contracts.record_mowed(by.gold_area)
		if area > 0.0 and not is_zen():
			Game.achievements.record_mowed(area, weather != null and weather.state == Weather.State.RAIN)
		if area > 0.0005 and state == State.MOWING:
			if Game.orchard and lawn.required_passes_at(mower.ground()) >= 3:
				Sfx.play_bramble_crunch(maxf(mower.fresh(), 0.25))
			else:
				Sfx.snip(maxf(mower.fresh(), 0.22))
	Game.add_coins(value)


func _on_flower(at: Vector3, color: Color) -> void:
	Effects.burst(self, at, color, false)
	if state != State.MOWING: return
	if is_zen():
		Sfx.play("cut_4", -20, randf_range(1.2, 1.5))
		return
	var bonus := 2.5 * Game.coin_multiplier()
	Game.add_coins(bonus)
	trip.coins += bonus
	flow = minf(flow + 0.03, Game.max_flow())
	Sfx.play("cut_4", -20, randf_range(1.2, 1.5))


func _harvest() -> void:
	if Game.orchard and garden.orchard:
		var apples := garden.orchard.harvest(lawn)
		if apples:
			var bonus := apples * 35
			Game.add_coins(bonus)
			if state != State.MOWING: return
			Game.contracts.record_hazard(apples)
			trip.coins += bonus
			_pending += bonus
			flow = minf(flow + 0.18 * apples, Game.max_flow())
			_grace = 0.8
			Sfx.play_apple_squish(flow)
	elif Game.is_pond() and garden.pond:
		var reeds := garden.pond.harvest(lawn)
		if reeds:
			var bonus := reeds * Game.reed_reward()
			Game.add_coins(bonus)
			if state != State.MOWING: return
			Game.contracts.record_hazard(reeds)
			if not is_zen(): Game.achievements.record_reed_harvest(reeds)
			trip.coins += bonus
			_pending += bonus
			flow = minf(flow + 0.14 * reeds, Game.max_flow())
			_grace = 0.8
			Sfx.play_reed_slice(clampf(0.5 + 0.25 * reeds, 0.0, 1.0))
			Gamepad.rumble(&"reed")


	elif Game.is_greenhouse() and garden.greenhouse:
		var vines := garden.greenhouse.harvest(lawn)
		if vines:
			var bonus := vines * Game.ivy_reward()
			Game.add_coins(bonus)
			if state != State.MOWING: return
			Game.contracts.record_hazard(vines)
			trip.coins += bonus
			_pending += bonus
			flow = minf(flow + 0.14 * vines, Game.max_flow())
			_grace = 0.8
			Sfx.play_vine_snip(clampf(0.5 + 0.25 * vines, 0.0, 1.0))
			Gamepad.rumble(&"reed")
	elif Game.is_vineyard() and garden.vineyard:
		var got := garden.vineyard.harvest(lawn)
		if got.x > 0:
			var bonus := got.x * Game.grape_reward()
			Game.add_coins(bonus)
			if state == State.MOWING:
				Game.contracts.record_hazard(got.x)
				trip.coins += bonus
				_pending += bonus
				flow = minf(flow + 0.14 * got.x, Game.max_flow())
				_grace = 0.85
				Sfx.play_bramble_crunch(clampf(0.5 + 0.25 * got.x, 0.0, 1.0))
				Gamepad.rumble(&"bramble")
		if got.y > 0 and state == State.MOWING:
			flow = minf(flow + 0.06 * got.y, Game.max_flow())
			_grace = maxf(_grace, 0.95)
			Effects.burst(self, mower.position + Vector3.UP * 0.28, Color("a574f2"), false)
			Sfx.play("cut_4", -18, randf_range(1.18, 1.45))
	elif Game.is_estate() and garden.estate:
		var cleared_hedges := garden.estate.harvest(lawn)
		if cleared_hedges:
			var bonus := cleared_hedges * Game.hedge_reward()
			Game.add_coins(bonus)
			if state != State.MOWING: return
			Game.contracts.record_hazard(cleared_hedges)
			trip.coins += bonus
			_pending += bonus
			flow = minf(flow + 0.16 * cleared_hedges, Game.max_flow())
			_grace = 0.8
			Sfx.play_vine_snip(clampf(0.5 + 0.25 * cleared_hedges, 0.0, 1.0))
			Gamepad.rumble(&"reed")


func _complete() -> void:
	_won = true
	_open_reward()
	Game.prestige.mark_lawn_completed(Game.lawn_id)
	Game.sync_journal(Game.lawn_id, lawn.progress())
	if not is_zen(): Achievements.check_state()
	if Game.is_estate():
		Game.add_coins(12000)
		trip.coins += 12000
		hud.announce("Grand Finale: Estate Restored!", "The Manor Courtyard gleams · Next Season unlocked at the dock!" if Game.prestige.can_prestige() else "The Manor Courtyard gleams · Royal Estate Crown earned!", "+12000", true)
	elif Game.is_vineyard():
		Game.add_coins(12000)
		trip.coins += 12000
		hud.announce("Vineyard restored", "Golden harvest earned · The Grand Estate is open at the dock!", "+12000", true)
	elif Game.is_greenhouse():
		Game.add_coins(6000)
		trip.coins += 6000
		hud.announce("Estate restored", "Golden orchid earned · The Vineyard is open to the north.", "+6000", true)
	elif Game.is_pond():
		Game.add_coins(3000)
		trip.coins += 3000
		hud.announce("Pond restored", "Golden lotus earned · The Greenhouse is open to the north.", "+3000", true)
	elif Game.orchard:
		Game.add_coins(1500)
		trip.coins += 1500
		hud.announce("Harvest complete", "Golden apple earned · The Pond is open to the north.", "+1500", true)
	else:
		hud.announce("The Orchard is open", "Follow the stone path or visit from the dock.", "", true)
	Game.save_game(lawn.cut_data, lawn.progress())
	Sfx.play("find", -4, 0.8)
	for i in 9:
		Effects.burst(self, mower.position + Vector3(randf_range(-2, 2), 0.4, randf_range(-2, 2)), Color.from_hsv(randf(), 0.6, 1.0), true)
	if state == State.DOCKED: hud.show_shop(trip, lawn.progress())
	elif timelapse and timelapse.auto_play and state == State.MOWING:
		timelapse.play()


func _track_progress() -> void:
	for def in garden.reveal(lawn):
		Game.find_treasure(def.id, def.reward)
		lawn.add_treasure_obstacle(def.id)
		trip.coins += def.reward
		hud.announce(def.name, def.line, "+%d" % def.reward)
		Sfx.play_treasure_jingle()
		Gamepad.rumble(&"treasure")
		mower.cheer()
	var p := lawn.progress()
	Game.sync_journal(Game.lawn_id, p)
	if not _won and p >= Game.GOAL:
		_complete()
	elif int(p * 4) > _milestone and p < Game.GOAL:
		_milestone = int(p * 4)
		var bonus := 200 * _milestone
		Game.add_coins(bonus)
		trip.coins += bonus
		hud.announce(["", "A quarter done", "Halfway there", "Nearly a garden"][_milestone], "It is starting to look like somebody lives here.", "+%d" % bonus)
		Sfx.play("find", -7, 1.1)


# ---------------------------------------------------------------- frame

func _unhandled_input(event: InputEvent) -> void:
	if (photo_mode and photo_mode.active) or (timelapse and timelapse.active): return
	var modal_open: bool = hud.is_prompt_open() or hud.is_settings_open() or hud.is_journal_open() or (preview != null and preview.panel.is_visible_in_tree())
	if event is InputEventMouseButton and event.pressed:
		if state == State.MOWING and not modal_open:
			var inv := -1.0 if bool(Settings.get_value(&"invert_zoom")) else 1.0
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom = clampf(_zoom - 0.08 * inv, 0.6, 1.6)
				Settings.set_value(&"camera_zoom", roundi(_zoom * 100.0), false)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom = clampf(_zoom + 0.08 * inv, 0.6, 1.6)
				Settings.set_value(&"camera_zoom", roundi(_zoom * 100.0), false)
	if event is InputEventJoypadButton and event.pressed:
		if _handle_gamepad_button(event as InputEventJoypadButton):
			get_viewport().set_input_as_handled()
		return
	var press: bool = (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if not press: return
	if hud.is_prompt_open() and not (event is InputEventKey and event.physical_keycode == KEY_F11): return
	if event is InputEventKey:
		match event.physical_keycode:
			KEY_ESCAPE:
				if state == State.TITLE and not hud.is_settings_open(): return
				if hud.is_journal_open():
					hud.close_journal()
				else:
					hud.toggle_settings()
				get_viewport().set_input_as_handled()
				return
			KEY_J:
				if not is_zen() and state in [State.MOWING, State.DOCKED] and not hud.is_settings_open() and not (preview and preview.panel.is_visible_in_tree()):
					hud.toggle_journal()
					get_viewport().set_input_as_handled()
				return
			KEY_Z:
				if is_zen() and state == State.MOWING and not modal_open:
					zen_mode.toggle_toolbar()
					get_viewport().set_input_as_handled()
				return
			KEY_P:
				if state in [State.MOWING, State.DOCKED] and not hud.is_settings_open() and not hud.is_journal_open() and not (preview and preview.panel.is_visible_in_tree()):
					photo_mode.enter()
					get_viewport().set_input_as_handled()
				return
			KEY_F3:
				if state != State.TITLE and OS.is_debug_build() and not preview and not hud.is_settings_open() and not hud.is_journal_open() and state not in [State.DYING, State.TRAVEL]:
					preview = (load("res://scripts/dev_menu.gd") as GDScript).new()
					add_child(preview)
					get_viewport().set_input_as_handled()
				return
			KEY_F11:
				var cur := int(Settings.get_value(&"window_mode"))
				Settings.set_value(&"window_mode", 1 if cur == 0 else 0)
				return
			KEY_R:
				if not is_zen() and state == State.MOWING and not modal_open: _power_down()
				return
			KEY_G:
				if not is_zen() and state == State.MOWING and not modal_open:
					trigger_grass_finder()
					get_viewport().set_input_as_handled()
				return
	if state == State.TITLE or modal_open: return
	if state == State.INTRO and _time > 0.6: launch()
	elif state == State.DOCKED and event is InputEventKey and event.physical_keycode in [KEY_SPACE, KEY_ENTER]: launch()


func _handle_gamepad_button(jb: InputEventJoypadButton) -> bool:
	if hud.is_settings_open() or hud.is_journal_open() or hud.is_prompt_open() or state == State.TITLE:
		return false
	if state == State.INTRO:
		if _time > 0.6 and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
			launch()
			return true
		return false
	if state == State.MOWING:
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				hud.toggle_settings()
				return true
			JOY_BUTTON_X:
				if not (preview and preview.panel.is_visible_in_tree()):
					hud.toggle_journal()
				return true
			JOY_BUTTON_Y:
				trigger_grass_finder()
				return true
			JOY_BUTTON_BACK:
				_power_down()
				return true
		return false
	if state == State.DOCKED:
		match jb.button_index:
			JOY_BUTTON_X:
				if not (preview and preview.panel.is_visible_in_tree()):
					hud.toggle_journal()
				return true
			JOY_BUTTON_Y:
				if hud.get_shop_tab() == "contracts":
					_rotate_contracts()
				else:
					launch()
				return true
			JOY_BUTTON_START:
				hud.toggle_settings()
				return true
		return Gamepad.handle_ui_button(jb, hud._shop, func() -> void: hud.toggle_settings(), func(step: int) -> void: hud.cycle_shop_tab(step))
	return false


func _read_input() -> Vector2:
	var v := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if v == Vector2.ZERO: v = Gamepad.read_drive_vector()
	if v == Vector2.ZERO: v = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if v == Vector2.ZERO and bool(Settings.get_value(&"mouse_drive")) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var mouse := get_viewport().get_mouse_position()
		var hit: Variant = Plane(Vector3.UP, 0.1).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if hit != null:
			v = Vector2(hit.x, hit.z) - mower.ground()
			if v.length() < 0.25: return Vector2.ZERO
			return v.normalized() * clampf(v.length() / 0.7, 0.4, 1.0)
	return v.limit_length(1.0)


func _process(dt: float) -> void:
	_bramble_fx_cd = maxf(0.0, _bramble_fx_cd - dt)
	_splash_fx_cd = maxf(0.0, _splash_fx_cd - dt)
	_bramble_contract_cd = maxf(0.0, _bramble_contract_cd - dt)
	_time += dt
	_harvest()
	if not is_zen() and state != State.MOWING and not _won and lawn.progress() >= Game.GOAL:
		_complete()
	if state == State.MOWING:
		if preview and preview.flying: mower.want = Vector2.ZERO
		elif not autopilot: mower.want = _read_input()
		else: mower.steer_self(dt)
		if mower.want != Vector2.ZERO: hud.hint_done()
		var hint_msg := ""
		if Game.is_estate() and garden.estate:
			hint_msg = garden.estate.hint(mower)
		elif Game.is_vineyard() and garden.vineyard:
			hint_msg = garden.vineyard.hint(mower)
		elif Game.is_greenhouse() and garden.greenhouse:
			hint_msg = garden.greenhouse.hint(mower)
		elif Game.is_pond() and garden.pond:
			hint_msg = garden.pond.hint(mower)
		else:
			hint_msg = lawn.routes.hint(mower)
		if hint_msg == "" and Game.orchard and mower.fresh() > 0.05:
			var req := lawn.required_passes_at(mower.ground())
			if req > Game.cut_power():
				hint_msg = "Dense brambles · %d passes (upgrade Bramble Mulcher)" % req if req >= 3 else "Thick weeds · %d passes" % req
		hud.route_hint(hint_msg, dt)
		var solar_pad := Greenhouse.on_solar_pad(mower.ground()) if (Game.is_greenhouse() and garden.greenhouse) else -1
		if Game.is_greenhouse() and garden.greenhouse:
			garden.greenhouse.set_solar_active(solar_pad, dt)
		if not (preview and preview.unlimited) and not is_zen():
			if solar_pad >= 0:
				if not is_zen(): Game.achievements.record_solar_pad()
				if _battery < 0.999:
					Sfx.play_solar_charge()
				_battery = minf(1.0, _battery + dt * Game.solar_recharge_rate())
			else:
				_battery -= dt * mower.battery_drain() / Game.battery_seconds()
		mower.charge = _battery
		_grace -= dt
		var w_flow := weather.flow_multiplier() if weather else 1.0
		var lav_flow := 1.85 if (Game.is_vineyard() and Vineyard.is_lavender(mower.ground())) else 1.0
		flow = clampf(flow + (dt * 0.11 * mower.fresh() * Game.flow_gain_scale() * w_flow * lav_flow if _grace > 0.3 else (-dt * 0.45 if _grace < 0 else 0.0)), 0, Game.max_flow())
		trip.flow = maxf(trip.flow, flow)
		Sfx.update_flow(flow, Game.max_flow())
		Music.set_flow(flow, Game.max_flow())
		_pop_timer -= dt
		if _pending >= 5.0 and _pop_timer <= 0:
			hud.pop_coins(_pending, camera.unproject_position(mower.position + Vector3.UP * 0.35))
			_pending = 0
			_pop_timer = 0.24
			Sfx.coin(flow)
		if mower.fresh() > 0.02:
			if Game.orchard and lawn.required_passes_at(mower.ground()) >= 3:
				Sfx.play_bramble_crunch(mower.fresh())
				Gamepad.rumble(&"bramble")
				if _bramble_fx_cd <= 0.0:
					_bramble_fx_cd = 0.22
					Effects.bramble_debris(self, mower.position + Vector3.UP * 0.14)
				if _bramble_contract_cd <= 0.0:
					_bramble_contract_cd = 0.85
					Game.contracts.record_hazard(1)
					if not is_zen(): Game.achievements.record_bramble_cut(1)
			else:
				Sfx.snip(mower.fresh())
		if Game.is_pond() and lawn.pond and mower.velocity.length() > 0.35 and _splash_fx_cd <= 0.0:
			var p := mower.ground()
			if Pond.is_shallow(p) or (Pond.water_sdf(p) < 0.48 and not Pond.on_crossing(p)):
				var intensity := clampf(mower.velocity.length() / 3.0, 0.25, 1.0)
				_splash_fx_cd = lerpf(0.32, 0.16, intensity)
				Sfx.play_water_splash(intensity)
				Effects.water_splash(self, mower.position + Vector3.UP * 0.06)
		if not is_zen():
			_track_progress()
			var cur_piles := lawn.routes.piles.size()
			if cur_piles < _piles_left:
				Game.contracts.record_hazard(_piles_left - cur_piles)
			_piles_left = cur_piles
			var done_contract := Game.contracts.tick_trip(dt, mower, lawn, flow, trip.coins)
			if not done_contract.is_empty():
				_on_contract_completed(done_contract)
			Game.achievements.tick_trip(mower, lawn, flow)
		var zoom_axis := Gamepad.read_zoom_axis()
		if absf(zoom_axis) > 0.0:
			var inv := -1.0 if bool(Settings.get_value(&"invert_zoom")) else 1.0
			_zoom = clampf(_zoom + zoom_axis * inv * dt * 0.85, 0.6, 1.6)
			Settings.set_value(&"camera_zoom", roundi(_zoom * 100.0), false)
		var at := mower.ground()
		var gate_edge := lawn.half - 0.5
		if _battery <= 0 and not is_zen():
			_power_down()
		elif not autopilot and not is_zen() and Lawn.at_gate(at.x):
			if at.y < -gate_edge and mower.want.y < -0.5:
				if Game.lawn_id == "front" and _won: _travel("orchard")
				elif Game.lawn_id == "orchard" and _won: _travel("pond")
				elif Game.lawn_id == "pond" and _won: _travel("greenhouse")
				elif Game.lawn_id == "greenhouse" and _won: _travel("vineyard")
			elif at.y > gate_edge and mower.want.y > 0.5:
				if Game.lawn_id == "orchard": _travel("front")
				elif Game.lawn_id == "pond": _travel("orchard")
				elif Game.lawn_id == "greenhouse": _travel("pond")
				elif Game.lawn_id == "vineyard": _travel("greenhouse")
				elif Game.lawn_id == "estate": _travel(Game.prev_finale_lawn())
	else:
		if Game.is_greenhouse() and garden.greenhouse:
			garden.greenhouse.set_solar_active(-1, dt)
		mower.want = Vector2.ZERO
		flow = 0.0
		Sfx.reset_flow()
		Music.set_flow(0.0, 1.0)
	Sfx.motor(minf(mower.velocity.length() / 2.5, 1.0) * 0.8 + 0.2 if mower.active else 0.0, mower.strain)
	Sfx.set_ambient_state(Game.lawn_id, lawn.progress())
	hud.tick(dt, Game.coins, _battery, flow, lawn.progress())
	if preview and preview.flying and state == State.MOWING: preview.move_camera(dt)
	else: _move_camera(dt)
	if weather:
		var drag_mod := weather.drag_modifier()
		mower.weather_drag = drag_mod
		for b in buddies: b.weather_drag = drag_mod
		weather.update(dt, garden, lawn, _cam_look)
	if Game.orchard and garden.orchard: garden.orchard.clear_view(camera.position, mower.position)
	if not is_zen():
		_update_guide(dt)
		_update_onboarding_hints()
	else:
		for b in _beacons: b.visible = false
		hud.set_patch_guide(false, Vector2.ZERO, true, 0.0, false)


func trigger_grass_finder() -> bool:
	if state != State.MOWING or grass_finder == null or lawn == null:
		return false
	var ok := grass_finder.trigger(lawn, mower.ground())
	if ok:
		Sfx.play("find", -12, 1.35)
		hud.complete_onboarding_hint(&"grass_finder")
		hud.set_grass_finder_state(true, lawn.progress(), grass_finder.distance_m)
	else:
		Sfx.play("click", -12, 1.15)
	return ok


func _total_upgrades() -> int:
	var total := 0
	for id in Game.UPGRADES:
		total += int(Game.levels[id])
	return total


func _can_afford_any_upgrade() -> bool:
	for id in Game.UPGRADES:
		if id not in Game.BUDDY_PARTS and Game.can_buy(id):
			return true
	return false


func _update_onboarding_hints() -> void:
	if state == State.MOWING:
		if _battery <= 0.25 and not hud.is_onboarding_hint_done(&"low_battery") and hud.is_onboarding_hint_done(&"move"):
			hud.show_onboarding_hint(&"low_battery", "Battery low · press R to return to dock early", false)
		elif lawn.progress() >= 0.88 and lawn.cut_cells < lawn.mowable_cells and not hud.is_onboarding_hint_done(&"grass_finder"):
			hud.show_onboarding_hint(&"grass_finder", "Almost spotless · press G to pulse the Grass Finder", false)
	elif state == State.DOCKED:
		if not hud.is_onboarding_hint_done(&"first_upgrade") and _total_upgrades() == 0 and _can_afford_any_upgrade():
			hud.show_onboarding_hint(&"first_upgrade", "Pick an upgrade on the right, then press Space to mow again", true)


func _update_guide(dt: float) -> void:
	if grass_finder:
		grass_finder.tick(dt, lawn, mower.ground(), state == State.MOWING)
		hud.set_grass_finder_state(grass_finder.is_active(), lawn.progress(), grass_finder.distance_m)
	var active := state == State.MOWING and lawn.progress() >= GUIDE_THRESHOLD and lawn.cut_cells < lawn.mowable_cells
	if not active:
		for b in _beacons: b.visible = false
	else:
		if not _guide_announced:
			_guide_announced = true
			hud.announce("Almost spotless", "The last patches are glowing in the grass.", "")
		_guide_timer -= dt
		if _guide_timer <= 0.0 or _guide_patches.is_empty():
			_guide_timer = 0.2
			_guide_patches = lawn.uncut_patches(mower.ground(), _beacons.size(), 1.8)
		for i in _beacons.size():
			if i < _guide_patches.size():
				var p := _guide_patches[i]
				_beacons[i].position = Vector3(p.x, 0.0, p.y)
				_beacons[i].visible = true
			else:
				_beacons[i].visible = false
	if grass_finder and grass_finder.is_active():
		var world_pos := Vector3(grass_finder.target.x, 0.45, grass_finder.target.y)
		var in_front := not camera.is_position_behind(world_pos)
		var screen_pos := camera.unproject_position(world_pos)
		hud.set_patch_guide(true, screen_pos, in_front, grass_finder.distance_m, true)
	elif active and not _guide_patches.is_empty():
		var world_pos := Vector3(_guide_patches[0].x, 0.35, _guide_patches[0].y)
		var in_front := not camera.is_position_behind(world_pos)
		var screen_pos := camera.unproject_position(world_pos)
		var dist := mower.ground().distance_to(_guide_patches[0])
		hud.set_patch_guide(true, screen_pos, in_front, dist, false)
	else:
		hud.set_patch_guide(false, Vector2.ZERO, true, 0.0, false)


# ---------------------------------------------------------------- camera

## [position, look-at, fov, depth-of-field focus distance or 0]
func _shot(interpolated := true) -> Array:
	var m := mower.get_global_transform_interpolated().origin if interpolated and state == State.MOWING else mower.position
	var shake := Accessibility.camera_shake_factor()
	match state:
		State.TITLE:
			return TitleScreen.camera_shot(_time)
		State.INTRO:
			var drift := sin(_time * 0.22) * 0.12 * shake
			return [m + Vector3(-0.30 + drift, 0.50, 1.95), m + Vector3(-0.62, 0.47, 0.0), 40.0, 2.1]
		State.DOCKED:
			var sway := sin(_time * 0.3) * 0.05 * shake
			return [m + Vector3(-0.95 + sway, 0.62, -1.75), m + Vector3(-0.50, 0.10, 0.0), 48.0 if (Game.orchard or Game.is_pond() or Game.is_greenhouse()) else 38.0, 1.95]
		_:
			var ahead := Vector3(mower.velocity.x, 0, mower.velocity.y) * 0.35 * shake
			var dist := 3.9 * _zoom
			return [m + ahead * 0.6 + Vector3(0, sin(0.68) * dist, cos(0.68) * dist), m + ahead + Vector3(0, 0.12, -0.55), 44.0 + mower.velocity.length() * 1.3 * shake, 0.0]


func _snap_camera() -> void:
	var s := _shot(false)
	_cam_pos = s[0]
	_cam_look = s[1]
	camera.fov = s[2]
	_cam_blend = 1.0


func _move_camera(dt: float) -> void:
	var s := _shot()
	_cam_blend = minf(_cam_blend + dt / 2.2, 1.0)
	var blend_rate := 3.4 if Accessibility.reduced_motion() else lerpf(0.9, 5.5, _cam_blend * _cam_blend)
	var k := 1.0 - exp(-dt * blend_rate)
	_cam_pos = _cam_pos.lerp(s[0], k)
	_cam_look = _cam_look.lerp(s[1], k)
	camera.fov = lerpf(camera.fov, s[2], k)
	camera.look_at_from_position(_cam_pos, _cam_look)
	var close: bool = s[3] > 0
	var dof: bool = close and bool(Settings.get_value(&"dof"))
	var focus: float = _cam_pos.distance_to(mower.get_global_transform_interpolated().origin if state == State.MOWING else mower.position)
	_attributes.dof_blur_far_enabled = dof
	_attributes.dof_blur_near_enabled = dof
	_attributes.dof_blur_far_distance = focus + 0.7
	_attributes.dof_blur_far_transition = 2.5
	_attributes.dof_blur_near_distance = focus - 0.75
	_attributes.dof_blur_near_transition = 0.8
	_attributes.exposure_multiplier = lerpf(_attributes.exposure_multiplier, 0.72 if state == State.DOCKED else 1.0, k)
	_attributes.dof_blur_amount = 0.09
	_pollen.position = Vector3(_cam_look.x, 0, _cam_look.z)
