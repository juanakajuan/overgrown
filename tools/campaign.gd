extends Node
## Fixed-frame headless run through the real trip, shop and travel loop.

var main: Node3D
var strategy := "cheap"
var run_seed := 1
var frame := 0
var elapsed := 0.0
var trips := 0
var stalls := 0
var empty_shops := 0
var escape_angle := 0.0
var dry_time := 0.0
var recoveries := 0
var start := 0.0
var purchases: Array[StringName] = []


func _ready() -> void:
	main = get_parent()
	var fast_hz := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--strategy="): strategy = arg.trim_prefix("--strategy=")
		if arg.begins_with("--seed="): run_seed = int(arg.trim_prefix("--seed="))
		if arg.begins_with("--hz="): fast_hz = int(arg.trim_prefix("--hz="))
	if fast_hz > 0:
		Engine.physics_ticks_per_second = fast_hz
	if strategy not in ["cheap", "solo", "crew"]:
		get_tree().quit(2)
		return
	seed(run_seed)
	main.autopilot = true
	main.launch()


func _spend() -> void:
	purchases.clear()
	while true:
		var best := &""
		var price := INF
		for id in Game.UPGRADES:
			if not Game.can_buy(id): continue
			var buddy := id == &"buddy" or id in Game.BUDDY_PARTS
			if strategy == "solo" and buddy: continue
			var score := float(Game.cost(id))
			if strategy == "crew" and buddy: score *= 0.15
			if strategy == "solo" and id in [&"blades", &"motor"]: score *= 0.5
			if score < price:
				best = id
				price = score
		if best == &"": break
		main._buy(best)
		purchases.append(best)
	if purchases.is_empty(): empty_shops += 1


func _process(dt: float) -> void:
	# Wall-clock audio throttling also consumes the global RNG. Reset before physics.
	frame += 1
	seed(run_seed * 1000000 + frame)
	if main.state == main.State.MOWING:
		elapsed += dt
		var m: Mower = main.mower
		if strategy == "crew": m.want *= 0.75
		# Turn away after five dry seconds instead of pushing into a tree indefinitely.
		if dry_time < 0:
			m.want = Vector2.from_angle(escape_angle)
			dry_time += dt
		else:
			dry_time = 0.0 if m.fresh() > 0.05 else dry_time + dt
			if dry_time >= 5.0:
				recoveries += 1
				escape_angle = (-m.forward()).angle() + randf_range(-0.8, 0.8)
				m._target = Vector2.INF
				dry_time = -1.25
		if main._won:
			main._power_down()
		elif elapsed > 1800:
			_summary()
			get_tree().quit(1)
	elif main.state == main.State.DOCKED:
		var progress: float = main.lawn.progress()
		dry_time = 0
		if progress - start < 0.01 and not main._won: stalls += 1
		if main._won and Game.is_greenhouse():
			_summary()
			get_tree().quit()
			return
		_spend()
		print("DOCK ", trips + 1, " %.1fs %.2f%% " % [elapsed, progress * 100], purchases, " left=", int(Game.coins))
		if main._won:
			_summary()
			elapsed = 0
			trips = 0
			recoveries = 0
			stalls = 0
			empty_shops = 0
			start = 0
			main._travel()
		else:
			start = progress
			trips += 1
			main.launch()


func _summary() -> void:
	print("RESULT ", strategy, " ", run_seed, " ", Game.lawn_id,
		" trips=%d seconds=%.1f stalls=%d empty=%d turns=%d left=%d " % [trips + 1, elapsed, stalls, empty_shops, recoveries, Game.coins], Game.levels)
