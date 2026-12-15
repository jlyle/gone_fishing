extends Node
## Global game state: money, bait, unlocked spots, journal and the in-game clock.
## Saved to user://save.json after every change.

signal money_changed(amount: int)
signal journal_updated(species_id: String)

const SAVE_PATH := "user://save.json"
## 1 real second = 1 game minute, so a full day lasts 24 real minutes.
const MINUTES_PER_REAL_SECOND := 1.0

# Static data loaded from res://data/*.json
var species: Dictionary = {}
var baits: Dictionary = {}
var spots: Dictionary = {}
var rods: Dictionary = {}
var scenery: Dictionary = {}  # palette + layout shared with tools/mockup.py

# Player progress
var owned_rods: Array = ["cane_pole"]
var current_rod: String = "cane_pole"
var money: int = 20
var bait_inventory: Dictionary = {"nightcrawler": 10}
var current_bait: String = "nightcrawler"
var current_spot: String = "pond"
var unlocked_spots: Array = ["pond"]
var journal: Dictionary = {}  # species_id -> {"count": int, "best_cm": float}
var game_minutes: float = 6.0 * 60.0  # start at 06:00


func _ready() -> void:
	species = _load_json("res://data/species.json")
	baits = _load_json("res://data/baits.json")
	spots = _load_json("res://data/spots.json")
	rods = _load_json("res://data/rods.json")
	scenery = _load_json("res://data/scenery.json")
	get_tree().root.theme = UITheme.build()
	load_game()


func _process(delta: float) -> void:
	game_minutes = fmod(game_minutes + delta * MINUTES_PER_REAL_SECOND, 1440.0)


# --- Clock ---------------------------------------------------------------

func hour() -> int:
	return int(game_minutes / 60.0)


func time_of_day() -> String:
	var h := hour()
	if h >= 5 and h < 8:
		return "dawn"
	if h >= 8 and h < 17:
		return "day"
	if h >= 17 and h < 20:
		return "dusk"
	return "night"


func clock_text() -> String:
	var h := hour()
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, int(game_minutes) % 60, "AM" if h < 12 else "PM"]


# --- Money ---------------------------------------------------------------

func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)
	save_game()


func spend(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	money_changed.emit(money)
	save_game()
	return true


# --- Bait ----------------------------------------------------------------

func bait_count(bait_id: String) -> int:
	return int(bait_inventory.get(bait_id, 0))


func total_bait() -> int:
	var n := 0
	for id in bait_inventory:
		n += int(bait_inventory[id])
	return n


func bait_name(bait_id: String) -> String:
	return str(baits.get(bait_id, {}).get("name", bait_id))


## Uses one of the current bait. Returns false if there is none.
func use_bait() -> bool:
	if bait_count(current_bait) <= 0:
		return false
	bait_inventory[current_bait] = bait_count(current_bait) - 1
	if bait_count(current_bait) <= 0:
		cycle_bait()
	save_game()
	return true


## Switches to the next bait the player actually has.
func cycle_bait() -> void:
	var ids := baits.keys()
	var start := ids.find(current_bait)
	for i in range(1, ids.size() + 1):
		var id: String = ids[(start + i) % ids.size()]
		if bait_count(id) > 0:
			current_bait = id
			return


func buy_bait(bait_id: String) -> bool:
	var b: Dictionary = baits[bait_id]
	if not spend(int(b["price"])):
		return false
	bait_inventory[bait_id] = bait_count(bait_id) + int(b["pack"])
	if bait_count(current_bait) <= 0:
		current_bait = bait_id
	save_game()
	return true


## Free fallback so a broke player with no bait is never stuck.
func dig_worms() -> void:
	bait_inventory["nightcrawler"] = bait_count("nightcrawler") + 3
	if bait_count(current_bait) <= 0:
		current_bait = "nightcrawler"
	save_game()


# --- Rods ----------------------------------------------------------------

## Stats of the equipped rod. tension_limit: how much strain before the
## line snaps (1.0 = cane pole). reel_speed: multiplier on reeling.
func rod() -> Dictionary:
	return rods.get(current_rod, {"name": "Cane Pole", "tension_limit": 1.0, "reel_speed": 1.0})


func owns_rod(rod_id: String) -> bool:
	return owned_rods.has(rod_id)


## Buys the rod if needed, then equips it.
func buy_rod(rod_id: String) -> bool:
	if not owns_rod(rod_id):
		if not spend(int(rods[rod_id]["price"])):
			return false
		owned_rods.append(rod_id)
	current_rod = rod_id
	save_game()
	return true


# --- Spots ---------------------------------------------------------------

func unlock_spot(spot_id: String) -> bool:
	if unlocked_spots.has(spot_id):
		return true
	if not spend(int(spots[spot_id]["price"])):
		return false
	unlocked_spots.append(spot_id)
	save_game()
	return true


# --- Catches -------------------------------------------------------------

## Logs a catch in the journal. Returns true if it's a new size record.
func record_catch(species_id: String, size_cm: float) -> bool:
	var entry: Dictionary = journal.get(species_id, {"count": 0, "best_cm": 0.0})
	var is_record := size_cm > float(entry["best_cm"])
	entry["count"] = int(entry["count"]) + 1
	if is_record:
		entry["best_cm"] = size_cm
	journal[species_id] = entry
	journal_updated.emit(species_id)
	save_game()
	return is_record


func sell_value(species_id: String, size_cm: float) -> int:
	var s: Dictionary = species[species_id]
	var size_factor := size_cm / float(s["max_cm"])
	return maxi(1, roundi(float(s["price"]) * (0.5 + size_factor)))


# --- Save / load ---------------------------------------------------------

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save file.")
		return
	f.store_string(JSON.stringify({
		"money": money,
		"bait_inventory": bait_inventory,
		"current_bait": current_bait,
		"current_spot": current_spot,
		"unlocked_spots": unlocked_spots,
		"journal": journal,
		"owned_rods": owned_rods,
		"current_rod": current_rod,
		"game_minutes": game_minutes,
	}, "  "))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data := _load_json(SAVE_PATH)
	money = int(data.get("money", money))
	bait_inventory = data.get("bait_inventory", bait_inventory)
	current_bait = str(data.get("current_bait", current_bait))
	current_spot = str(data.get("current_spot", current_spot))
	unlocked_spots = data.get("unlocked_spots", unlocked_spots)
	journal = data.get("journal", journal)
	owned_rods = data.get("owned_rods", owned_rods)
	current_rod = str(data.get("current_rod", current_rod))
	game_minutes = float(data.get("game_minutes", game_minutes))


func reset_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("Bad JSON in " + path)
	return {}
