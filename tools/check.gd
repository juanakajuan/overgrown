extends Node
## Plays the first trip with real input events and checks what a player would notice.
## godot --headless --audio-driver Dummy --path . -- --check

var main: Node3D
var failed := 0


func _ready() -> void:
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


func _run() -> void:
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
	main._buy(&"buddy")
	var cells: int = main.lawn.cut_cells
	await wait(3.0)
	expect("the little friend mows while docked", main.lawn.cut_cells > cells)
	Game.save_game(main.lawn.cut_data)
	var coins := Game.coins
	Game.coins = 0
	Game.levels[&"blades"] = 0
	expect("a save restores coins, upgrades and the lawn", Game.load_game() == main.lawn.cut_data and is_equal_approx(Game.coins, coins) and Game.levels[&"blades"] == 1)
	main.launch()
	for z in range(-120, 121, 4):
		for x in range(-120, 121, 4): main.lawn.cut(Vector2(x, z) * 0.1, 0.5, Vector2.UP)
	await wait(0.3)
	expect("a fully mown lawn is exactly 100%% (%.4f) and wins" % main.lawn.progress(), main.lawn.progress() == 1.0 and main._won)
	DirAccess.remove_absolute(Game.save_path)
	get_tree().quit(mini(failed, 1))
