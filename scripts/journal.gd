class_name Journal
extends RefCounted
## Garden Journal & discoveries: tracks hidden treasures, restored wildlife,
## botanicals, and lawn/season milestones across all three lawns.

const CATEGORIES: Array[Dictionary] = [
	{id = &"treasures", label = "Treasures", icon = "magnifying-glass"},
	{id = &"wildlife", label = "Wildlife", icon = "plant"},
	{id = &"botanicals", label = "Botanicals", icon = "plant"},
	{id = &"milestones", label = "Milestones", icon = "coins"},
]

## Ordered catalog of all collectible entries.
const ENTRIES: Array[Dictionary] = [
	# Front Lawn Treasures (7)
	{id = &"gnome", category = &"treasures", lawn = "front", name = "Gerald", hint = "Lost in the Front Lawn grass.", desc = "He has been guarding this lawn for years. Badly.", color = Color("e2592e")},
	{id = &"duck", category = &"treasures", lawn = "front", name = "Captain Quack", hint = "Lost in the Front Lawn grass.", desc = "A long way from any bath.", color = Color("f0b429")},
	{id = &"boombox", category = &"treasures", lawn = "front", name = "The Boombox", hint = "Lost in the Front Lawn grass.", desc = "Still has batteries. Still has taste.", color = Color("4a5568")},
	{id = &"can", category = &"treasures", lawn = "front", name = "Leaky Can", hint = "Lost in the Front Lawn grass.", desc = "Ironically, this caused the whole situation.", color = Color("7b8a8b")},
	{id = &"ball", category = &"treasures", lawn = "front", name = "Next Door's Ball", hint = "Lost in the Front Lawn grass.", desc = "They stopped asking for it in spring.", color = Color("d97742")},
	{id = &"cat", category = &"treasures", lawn = "front", name = "Concrete Cat", hint = "Lost in the Front Lawn grass.", desc = "Unimpressed by your work so far.", color = Color("8c8c84")},
	{id = &"chest", category = &"treasures", lawn = "front", name = "An Actual Treasure Chest", hint = "Lost in the Front Lawn grass.", desc = "In a garden this size? Sure.", color = Color("c58a2b")},

	# Orchard Treasures (3)
	{id = &"pail", category = &"treasures", lawn = "orchard", name = "The Picking Pail", hint = "Hidden beneath the Orchard grass.", desc = "One apple in the pail, two for the picker.", color = Color("a66b3c")},
	{id = &"lantern", category = &"treasures", lawn = "orchard", name = "The Night Watch", hint = "Hidden beneath the Orchard grass.", desc = "For catching whoever ate the apples.", color = Color("d99b26")},
	{id = &"cider", category = &"treasures", lawn = "orchard", name = "Vintage Cider", hint = "Hidden beneath the Orchard grass.", desc = "So that's where the rest went.", color = Color("8c4d27")},

	# The Pond Treasures (4)
	{id = &"pond_duck", category = &"treasures", lawn = "pond", name = "Admiral Quack", hint = "Hidden along The Pond shore.", desc = "Claimed the whole pond while nobody was looking.", color = Color("f0b429")},
	{id = &"pond_lantern", category = &"treasures", lawn = "pond", name = "The Pier Lantern", hint = "Hidden along The Pond shore.", desc = "Kept the frogs up past their bedtime.", color = Color("e09132")},
	{id = &"pond_bucket", category = &"treasures", lawn = "pond", name = "Tackle Bucket", hint = "Hidden along The Pond shore.", desc = "Still smells faintly of minnows.", color = Color("5d8aa8")},
	{id = &"pond_chest", category = &"treasures", lawn = "pond", name = "Sunken Coffer", hint = "Hidden along The Pond shore.", desc = "Fished up from the reeds. Still dry inside.", color = Color("b57b24")},

	# The Greenhouse Treasures (4)
	{id = &"gh_watering_can", category = &"treasures", lawn = "greenhouse", name = "Heirloom Copper Can", hint = "Hidden beneath The Greenhouse ivy.", desc = "Still warm from the conservatory sun.", color = Color("c97b4b")},
	{id = &"gh_planter", category = &"treasures", lawn = "greenhouse", name = "Botanist's Terrarium", hint = "Hidden beneath The Greenhouse ivy.", desc = "A tiny jungle that never needed mowing.", color = Color("4f9d69")},
	{id = &"gh_lantern", category = &"treasures", lawn = "greenhouse", name = "Conservatory Sunlamp", hint = "Hidden beneath The Greenhouse ivy.", desc = "Kept the orchids awake through three winters.", color = Color("f0b429")},
	{id = &"gh_chest", category = &"treasures", lawn = "greenhouse", name = "Seed Vault Coffer", hint = "Hidden beneath The Greenhouse ivy.", desc = "Packed with heirloom bulbs and golden pollen.", color = Color("d49a2a")},

	# The Vineyard Treasures (4)
	{id = &"vy_barrel", category = &"treasures", lawn = "vineyard", name = "Reserve Oak Cask", hint = "Hidden among The Vineyard terraces.", desc = "Aged three summers beneath the hillside vines.", color = Color("8a532d")},
	{id = &"vy_lantern", category = &"treasures", lawn = "vineyard", name = "Cellar Master's Lantern", hint = "Hidden among The Vineyard terraces.", desc = "Still smells faintly of crushed grapes and cedar.", color = Color("e5a336")},
	{id = &"vy_bucket", category = &"treasures", lawn = "vineyard", name = "Copper Harvest Pail", hint = "Hidden among The Vineyard terraces.", desc = "Brimming with sun-dried lavender sprigs.", color = Color("b86b3a")},
	{id = &"vy_chest", category = &"treasures", lawn = "vineyard", name = "Vintner's Strongbox", hint = "Hidden among The Vineyard terraces.", desc = "Sealed with wax and full of vintage harvest coins.", color = Color("c58a2b")},

	# The Grand Estate Treasures (4)
	{id = &"estate_crown_can", category = &"treasures", lawn = "estate", name = "Gilded Watering Can", hint = "Hidden in The Grand Estate courtyard.", desc = "Kept the royal roses glowing through summer droughts.", color = Color("e6b84c")},
	{id = &"estate_statue", category = &"treasures", lawn = "estate", name = "Marble Manor Bust", hint = "Hidden in The Grand Estate courtyard.", desc = "Still judging the hedges from its favorite pedestal.", color = Color("d9d2c5")},
	{id = &"estate_lantern", category = &"treasures", lawn = "estate", name = "Grand Terrace Lantern", hint = "Hidden in The Grand Estate courtyard.", desc = "Lit the midnight garden strolls along the fountain.", color = Color("f2b84b")},
	{id = &"estate_coffer", category = &"treasures", lawn = "estate", name = "Royal Estate Coffer", hint = "Hidden in The Grand Estate courtyard.", desc = "Filled with gilded shears and vintage seed packets.", color = Color("a83c5e")},

	# Restored Wildlife Species (8)
	{id = &"wildlife_front_butterfly", category = &"wildlife", lawn = "front", threshold = 0.10, name = "Azure Swallowtail", hint = "Restore 10% of the Front Lawn.", desc = "Blue-winged butterflies return to sun themselves on fresh clover.", color = Color("4cdcff")},
	{id = &"wildlife_front_songbird", category = &"wildlife", lawn = "front", threshold = 0.33, name = "Garden Robin", hint = "Restore 33% of the Front Lawn.", desc = "Warm-breasted songbirds perch along the front fence to sing.", color = Color("f77224")},
	{id = &"wildlife_orchard_butterfly", category = &"wildlife", lawn = "orchard", threshold = 0.10, name = "Monarch Glider", hint = "Restore 10% of the Orchard.", desc = "Amber-winged butterflies drift between the apple boughs.", color = Color("ff8816")},
	{id = &"wildlife_orchard_songbird", category = &"wildlife", lawn = "orchard", threshold = 0.33, name = "Orchard Bluebird", hint = "Restore 33% of the Orchard.", desc = "Golden-bibbed bluebirds keep watch over the fruit trees.", color = Color("385f91")},
	{id = &"wildlife_pond_dragonfly", category = &"wildlife", lawn = "pond", threshold = 0.08, name = "Teal Darner", hint = "Restore 8% of The Pond.", desc = "Iridescent dragonflies dart low across the open water.", color = Color("1fd9c8")},
	{id = &"wildlife_pond_butterfly", category = &"wildlife", lawn = "pond", threshold = 0.10, name = "Mint Morpho", hint = "Restore 10% of The Pond.", desc = "Seafoam-winged butterflies trace lazy loops by the marsh.", color = Color("59f2c8")},
	{id = &"wildlife_pond_frog", category = &"wildlife", lawn = "pond", threshold = 0.12, name = "Lily Hopper", hint = "Restore 12% of The Pond.", desc = "Bright green pond frogs claim the floating lily pads.", color = Color("4ea836")},
	{id = &"wildlife_pond_songbird", category = &"wildlife", lawn = "pond", threshold = 0.33, name = "Marsh Kingfisher", hint = "Restore 33% of The Pond.", desc = "Teal-backed birds survey the shallows from the wooden posts.", color = Color("1f7a8c")},
	{id = &"wildlife_gh_hummingbird", category = &"wildlife", lawn = "greenhouse", threshold = 0.08, name = "Emerald Hummingbird", hint = "Restore 8% of The Greenhouse.", desc = "Jewel-green hummingbirds hover between the sunlit planter beds.", color = Color("2bbf7a")},
	{id = &"wildlife_gh_luna_moth", category = &"wildlife", lawn = "greenhouse", threshold = 0.14, name = "Luna Moth", hint = "Restore 14% of The Greenhouse.", desc = "Luminous jade moths glide softly beneath the vaulted glass arches.", color = Color("9ef0b8")},
	{id = &"wildlife_gh_songbird", category = &"wildlife", lawn = "greenhouse", threshold = 0.33, name = "Conservatory Wren", hint = "Restore 33% of The Greenhouse.", desc = "Bright wrens nest along the iron rafters above the blooms.", color = Color("d49a2a")},
	{id = &"wildlife_vy_honeybee", category = &"wildlife", lawn = "vineyard", threshold = 0.08, name = "Golden Honeybee", hint = "Restore 8% of The Vineyard.", desc = "Warm honeybees hum over the fragrant lavender terraces.", color = Color("f6b822")},
	{id = &"wildlife_vy_swallow", category = &"wildlife", lawn = "vineyard", threshold = 0.16, name = "Vineyard Swallow", hint = "Restore 16% of The Vineyard.", desc = "Swift swallows glide above the sunlit grapevine trellises.", color = Color("3c5a99")},
	{id = &"wildlife_estate_firefly", category = &"wildlife", lawn = "estate", threshold = 0.08, name = "Dusk Fireflies", hint = "Restore 8% of The Grand Estate.", desc = "Warm golden lanterns drift across the parterre beds at sunset.", color = Color("ffe066")},
	{id = &"wildlife_estate_peacock", category = &"wildlife", lawn = "estate", threshold = 0.14, name = "Royal Garden Peacock", hint = "Restore 14% of The Grand Estate.", desc = "Iridescent peacocks strut proudly around the marble fountain plaza.", color = Color("16789c")},

	# Restored Botanicals / Flowers / Lily Pads (7)
	{id = &"botanical_front_daisy", category = &"botanicals", lawn = "front", threshold = 0.05, name = "Lilac Daisy", hint = "Restore 5% of the Front Lawn.", desc = "Wild lavender-pink daisies wake up along the sunlit borders.", color = Color("f198ff")},
	{id = &"botanical_jacaranda", category = &"botanicals", lawn = "front", threshold = 0.25, name = "Jacaranda Blooms", hint = "Restore 25% of the Front Lawn.", desc = "Petals drift gently from the old jacaranda over tidy turf.", color = Color("b682ff")},
	{id = &"botanical_orchard_daisy", category = &"botanicals", lawn = "orchard", threshold = 0.05, name = "Cream Meadow Daisy", hint = "Restore 5% of the Orchard.", desc = "Butter-cream blossoms line the stone path through the trees.", color = Color("f2d57e")},
	{id = &"botanical_orchard_apple", category = &"botanicals", lawn = "orchard", threshold = 0.25, name = "Heritage Orchard Apples", hint = "Restore 25% of the Orchard.", desc = "Crisp red apples ripen and tumble into the cleared rows.", color = Color("df2419")},
	{id = &"botanical_pond_daisy", category = &"botanicals", lawn = "pond", threshold = 0.05, name = "Mist Blossom", hint = "Restore 5% of The Pond.", desc = "Cool ice-blue shore flowers sprout along the damp banks.", color = Color("6bc5e8")},
	{id = &"botanical_pond_lily_pad", category = &"botanicals", lawn = "pond", threshold = 0.15, name = "Floating Lily Pads", hint = "Restore 15% of The Pond.", desc = "Broad green pads bob across the quiet pond surface.", color = Color("4e8f38")},
	{id = &"botanical_pond_lotus", category = &"botanicals", lawn = "pond", threshold = 0.20, name = "Pink Pond Lotus", hint = "Restore 20% of The Pond.", desc = "Rosy lotus crowns open once the surrounding marsh breathes.", color = Color("ff9ac2")},
	{id = &"botanical_gh_orchid", category = &"botanicals", lawn = "greenhouse", threshold = 0.05, name = "Heirloom Orchid", hint = "Restore 5% of The Greenhouse.", desc = "Sun-warmed orchids unfurl inside the raised conservatory beds.", color = Color("f2a2d4")},
	{id = &"botanical_gh_fern", category = &"botanicals", lawn = "greenhouse", threshold = 0.15, name = "Conservatory Fern", hint = "Restore 15% of The Greenhouse.", desc = "Arching emerald fronds line the cobblestone garden walkways.", color = Color("3ca668")},
	{id = &"botanical_gh_sunbloom", category = &"botanicals", lawn = "greenhouse", threshold = 0.25, name = "Golden Sunbloom", hint = "Restore 25% of The Greenhouse.", desc = "Radiant heirloom blossoms crown the central conservatory plaza.", color = Color("ffd05c")},
	{id = &"botanical_vy_lavender", category = &"botanicals", lawn = "vineyard", threshold = 0.05, name = "Sunlit Lavender", hint = "Restore 5% of The Vineyard.", desc = "Fragrant violet rows perfume the stone terraces as you mow.", color = Color("9a6be8")},
	{id = &"botanical_vy_rose", category = &"botanicals", lawn = "vineyard", threshold = 0.18, name = "Terrace Climbing Rose", hint = "Restore 18% of The Vineyard.", desc = "Warm golden-blush roses bloom along the limestone walls and trellises.", color = Color("e8728c")},
	{id = &"botanical_estate_rose", category = &"botanicals", lawn = "estate", threshold = 0.05, name = "Manor Crimson Rose", hint = "Restore 5% of The Grand Estate.", desc = "Velvety crimson and blush roses fill the formal parterre borders.", color = Color("d63354")},
	{id = &"botanical_estate_hydrangea", category = &"botanicals", lawn = "estate", threshold = 0.15, name = "Estate Hydrangea", hint = "Restore 15% of The Grand Estate.", desc = "Periwinkle hydrangea globes bloom beside the marble fountain.", color = Color("7a9eff")},
	{id = &"botanical_estate_clover", category = &"botanicals", lawn = "estate", threshold = 0.25, name = "Royal Golden Clover", hint = "Restore 25% of The Grand Estate.", desc = "Luminous golden clover rings circle the parterre and fountain plaza.", color = Color("f5c542")},

	# Lawn & Season Milestones (7)
	{id = &"milestone_first_cut", category = &"milestones", lawn = "any", name = "First Quarter Restored", hint = "Reach 25% restoration on any lawn.", desc = "The first real clearing appears in the overgrowth.", color = Color("5f8a2c")},
	{id = &"milestone_front_restored", category = &"milestones", lawn = "front", name = "Front Lawn Restored", hint = "Restore the Front Lawn to 97%.", desc = "The stone gate opens north toward the forgotten orchard.", color = Color("5f8a2c")},
	{id = &"milestone_orchard_restored", category = &"milestones", lawn = "orchard", name = "Harvest Complete", hint = "Restore the Orchard to 97%.", desc = "A golden apple shines at the dock and the Pond path opens.", color = Color("e09f24")},
	{id = &"milestone_pond_restored", category = &"milestones", lawn = "pond", name = "Pond Restored", hint = "Restore The Pond to 97%.", desc = "A golden lotus blooms on the pier and the Greenhouse path opens.", color = Color("2b9e8f")},
	{id = &"milestone_greenhouse_restored", category = &"milestones", lawn = "greenhouse", name = "Estate Restored", hint = "Restore The Greenhouse to 97%.", desc = "A golden orchid crowns the sunlit conservatory and opens The Vineyard.", color = Color("3aa66b")},
	{id = &"milestone_vineyard_restored", category = &"milestones", lawn = "vineyard", name = "Vineyard Restored", hint = "Restore The Vineyard to 97%.", desc = "Golden grapes shimmer above the sunlit terraced hills and open The Grand Estate.", color = Color("8a42b8")},
	{id = &"milestone_estate_restored", category = &"milestones", lawn = "estate", name = "Grand Finale Complete", hint = "Restore The Grand Estate to 97%.", desc = "The Manor Courtyard and Marble Fountain gleam in golden hour.", color = Color("f5c542")},
	{id = &"milestone_all_lawns", category = &"milestones", lawn = "any", name = "Estate Caretaker", hint = "Restore all six lawns in one season.", desc = "Every fence, orchard row, shoreline, glasshouse, vineyard terrace, and manor courtyard sparkles again.", color = Color("c58a2b")},
	{id = &"milestone_season_2", category = &"milestones", lawn = "any", name = "New Season Begins", hint = "Advance to Season 2.", desc = "Spring returns with thicker turf and fresh Season Seeds.", color = Color("e2592e")},
	{id = &"milestone_season_perk", category = &"milestones", lawn = "any", name = "Perennial Growth", hint = "Unlock any permanent Season Perk.", desc = "A lasting improvement that carries across every season.", color = Color("7b5ea7")},
]

## Completion rewards claimable from the Journal modal.
const REWARDS: Array[Dictionary] = [
	{id = &"reward_front_treasures", category = &"treasures", name = "Front Lawn Finds", desc = "Find all 7 Front Lawn treasures", entries = [&"gnome", &"duck", &"boombox", &"can", &"ball", &"cat", &"chest"], coins = 350, seeds = 0},
	{id = &"reward_orchard_treasures", category = &"treasures", name = "Orchard Finds", desc = "Find all 3 Orchard treasures", entries = [&"pail", &"lantern", &"cider"], coins = 600, seeds = 0},
	{id = &"reward_pond_treasures", category = &"treasures", name = "Pond Finds", desc = "Find all 4 Pond treasures", entries = [&"pond_duck", &"pond_lantern", &"pond_bucket", &"pond_chest"], coins = 1200, seeds = 0},
	{id = &"reward_greenhouse_treasures", category = &"treasures", name = "Greenhouse Finds", desc = "Find all 4 Greenhouse treasures", entries = [&"gh_watering_can", &"gh_planter", &"gh_lantern", &"gh_chest"], coins = 2500, seeds = 1},
	{id = &"reward_vineyard_treasures", category = &"treasures", name = "Vineyard Finds", desc = "Find all 4 Vineyard treasures", entries = [&"vy_barrel", &"vy_lantern", &"vy_bucket", &"vy_chest"], coins = 4500, seeds = 1},
	{id = &"reward_estate_treasures", category = &"treasures", name = "Grand Estate Finds", desc = "Find all 4 Grand Estate treasures", entries = [&"estate_crown_can", &"estate_statue", &"estate_lantern", &"estate_coffer"], coins = 6000, seeds = 2},
	{id = &"reward_all_treasures", category = &"treasures", name = "Master Collector", desc = "Discover all 26 hidden treasures", entries = [], match_category = &"treasures", coins = 2500, seeds = 1},
	{id = &"reward_all_wildlife", category = &"wildlife", name = "Wildlife Sanctuary", desc = "Restore all 15 wildlife species", entries = [], match_category = &"wildlife", coins = 1400, seeds = 1},
	{id = &"reward_all_botanicals", category = &"botanicals", name = "Master Botanist", desc = "Restore all 15 botanical species", entries = [], match_category = &"botanicals", coins = 1200, seeds = 1},
	{id = &"reward_all_milestones", category = &"milestones", name = "Seasoned Groundskeeper", desc = "Complete all 10 lawn & season milestones", entries = [], match_category = &"milestones", coins = 2400, seeds = 2},
	{id = &"reward_full_journal", category = &"milestones", name = "Complete Garden Journal", desc = "Complete every entry in the Garden Journal", entries = [], match_all = true, coins = 3000, seeds = 3},
]

var discovered: Dictionary[StringName, bool] = {}
var claimed: Dictionary[StringName, bool] = {}
var _unread: Dictionary[StringName, bool] = {}
var _entry_map: Dictionary[StringName, Dictionary] = {}
var _reward_map: Dictionary[StringName, Dictionary] = {}


func _init() -> void:
	for entry in ENTRIES:
		_entry_map[entry.id] = entry
	for reward in REWARDS:
		_reward_map[reward.id] = reward
	reset()


func reset() -> void:
	discovered.clear()
	claimed.clear()
	_unread.clear()


func is_discovered(id: StringName) -> bool:
	return discovered.get(id, false)


func is_claimed(reward_id: StringName) -> bool:
	return claimed.get(reward_id, false)


func entry_def(id: StringName) -> Dictionary:
	return _entry_map.get(id, {})


func reward_def(reward_id: StringName) -> Dictionary:
	return _reward_map.get(reward_id, {})


func entries_for_category(cat: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in ENTRIES:
		if entry.category == cat:
			out.append(entry)
	return out


func rewards_for_category(cat: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for reward in REWARDS:
		if reward.category == cat:
			out.append(reward)
	return out


func _reward_entry_ids(reward: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	if reward.get("match_all", false):
		for entry in ENTRIES:
			out.append(entry.id)
		return out
	var cat: StringName = reward.get("match_category", &"")
	if cat != &"":
		for entry in ENTRIES:
			if entry.category == cat:
				out.append(entry.id)
		return out
	for id: StringName in reward.entries:
		out.append(id)
	return out


func reward_progress(reward_id: StringName) -> Vector2i:
	var reward := reward_def(reward_id)
	if reward.is_empty(): return Vector2i.ZERO
	var ids := _reward_entry_ids(reward)
	var done := 0
	for id in ids:
		if is_discovered(id): done += 1
	return Vector2i(done, ids.size())


func can_claim(reward_id: StringName) -> bool:
	if not _reward_map.has(reward_id) or is_claimed(reward_id): return false
	var prog := reward_progress(reward_id)
	return prog.y > 0 and prog.x >= prog.y


func claimable_count() -> int:
	var count := 0
	for reward in REWARDS:
		if can_claim(reward.id): count += 1
	return count


func unread_count() -> int:
	return _unread.size()


func mark_seen() -> void:
	_unread.clear()


func category_progress(cat: StringName) -> Vector2i:
	var done := 0
	var total := 0
	for entry in ENTRIES:
		if entry.category != cat: continue
		total += 1
		if is_discovered(entry.id): done += 1
	return Vector2i(done, total)


func total_progress() -> Vector2i:
	var done := 0
	for entry in ENTRIES:
		if is_discovered(entry.id): done += 1
	return Vector2i(done, ENTRIES.size())


func discover(id: StringName, silent := false) -> bool:
	if not _entry_map.has(id) or is_discovered(id): return false
	discovered[id] = true
	if not silent:
		_unread[id] = true
	return true


func discover_all(silent := true) -> void:
	for entry in ENTRIES:
		discover(entry.id, silent)


func sync_lawn_progress(lawn_id: String, progress: float, silent := false) -> Array[StringName]:
	var added: Array[StringName] = []
	if progress >= 0.25 and discover(&"milestone_first_cut", silent):
		added.append(&"milestone_first_cut")
	for entry in ENTRIES:
		if entry.lawn != lawn_id or not entry.has("threshold"): continue
		if progress >= float(entry.threshold) and discover(entry.id, silent):
			added.append(entry.id)
	if progress >= Game.GOAL:
		var m_id := _lawn_milestone_id(lawn_id)
		if m_id != &"" and discover(m_id, silent):
			added.append(m_id)
	return added


func sync_milestones(prestige: Prestige, silent := false) -> Array[StringName]:
	var added: Array[StringName] = []
	for id in prestige.completed_lawns:
		var m_id := _lawn_milestone_id(id)
		if m_id != &"" and discover(m_id, silent):
			added.append(m_id)
	if prestige.can_prestige() and discover(&"milestone_all_lawns", silent):
		added.append(&"milestone_all_lawns")
	if prestige.season >= 2 and discover(&"milestone_season_2", silent):
		added.append(&"milestone_season_2")
	if prestige.has_any_perk() and discover(&"milestone_season_perk", silent):
		added.append(&"milestone_season_perk")
	return added


## Auto-backfill discoveries from legacy or existing Game state without spamming alerts.
func backfill_from_game(game: Node) -> void:
	for id: StringName in game.found:
		discover(id, true)
	var restored_lawns: Array[String] = []
	for id: String in game.prestige.completed_lawns:
		if id not in restored_lawns: restored_lawns.append(id)
	if (game.orchard_unlocked or game.is_lawn_unlocked("orchard")) and "front" not in restored_lawns:
		restored_lawns.append("front")
	if (game.pond_unlocked or game.is_lawn_unlocked("pond")) and "orchard" not in restored_lawns:
		restored_lawns.append("orchard")
	if (game.greenhouse_unlocked or game.is_lawn_unlocked("greenhouse")) and "pond" not in restored_lawns:
		restored_lawns.append("pond")
	if (game.vineyard_unlocked or game.is_lawn_unlocked("vineyard")) and "greenhouse" not in restored_lawns:
		restored_lawns.append("greenhouse")
	if (game.estate_unlocked or game.is_lawn_unlocked("estate")) and game.prev_finale_lawn() not in restored_lawns:
		restored_lawns.append(game.prev_finale_lawn())
	for id in restored_lawns:
		sync_lawn_progress(id, 1.0, true)
	sync_milestones(game.prestige, true)


func claim_reward(reward_id: StringName) -> Dictionary:
	if not can_claim(reward_id): return {ok = false}
	var reward := reward_def(reward_id)
	claimed[reward_id] = true
	return {
		ok = true,
		id = reward_id,
		name = reward.name,
		desc = reward.desc,
		coins = int(reward.coins),
		seeds = int(reward.seeds),
	}


func _lawn_milestone_id(lawn_id: String) -> StringName:
	match lawn_id:
		"front": return &"milestone_front_restored"
		"orchard": return &"milestone_orchard_restored"
		"pond": return &"milestone_pond_restored"
		"greenhouse": return &"milestone_greenhouse_restored"
		"vineyard": return &"milestone_vineyard_restored"
		"estate": return &"milestone_estate_restored"
		_: return &""


func to_dict() -> Dictionary:
	var disc_list: Array[String] = []
	for entry in ENTRIES:
		if is_discovered(entry.id):
			disc_list.append(String(entry.id))
	var claim_list: Array[String] = []
	for reward in REWARDS:
		if is_claimed(reward.id):
			claim_list.append(String(reward.id))
	return {
		discovered = disc_list,
		claimed = claim_list,
	}


func from_dict(raw: Variant) -> void:
	reset()
	if raw is not Dictionary: return
	var raw_disc: Variant = raw.get("discovered", [])
	if raw_disc is Array:
		for x in raw_disc:
			var id := StringName(str(x))
			if _entry_map.has(id):
				discovered[id] = true
	var raw_claimed: Variant = raw.get("claimed", [])
	if raw_claimed is Array:
		for x in raw_claimed:
			var id := StringName(str(x))
			if _reward_map.has(id):
				claimed[id] = true
