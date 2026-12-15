extends Node
## Global game state: money, bait, unlocked spots, journal and the in-game clock.
## Saved to user://save.json after every change.

signal money_changed(amount: int)
signal journal_updated(species_id: String)

const SAVE_PATH := "user://save.json"
## 1 real second = 1 game minute, so a full day lasts 24 real minutes.
const MINUTES_PER_REAL_SECOND := 1.0
## Releasing a fish adds a luck stack (up to LUCK_MAX) good for LUCK_CASTS casts.
const LUCK_MAX := 3
const LUCK_CASTS := 5

# Static data loaded from res://data/*.json
var species: Dictionary = {}
var baits: Dictionary = {}
var spots: Dictionary = {}
var rods: Dictionary = {}
var scenery: Dictionary = {}  # palette + layout shared with tools/mockup.py
var seasons: Dictionary = {}
var tournaments: Array = []
var tier_names: Array = ["Bronze", "Silver", "Gold"]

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
var luck: int = 0
var luck_casts: int = 0
# Weekly tournament progress
var tourney_week: int = -1
var tourney_id: String = ""
var tourney_value: float = 0.0
var tourney_tier: int = 0  # medals already paid out
var tourney_seen: Array = []  # species caught this week (for "variety")


func _ready() -> void:
	species = _load_json("res://data/species.json")
	baits = _load_json("res://data/baits.json")
	spots = _load_json("res://data/spots.json")
	rods = _load_json("res://data/rods.json")
	scenery = _load_json("res://data/scenery.json")
	seasons = _load_json("res://data/seasons.json")
	var tdata := _load_json("res://data/tournaments.json")
	tournaments = tdata.get("list", [])
	tier_names = tdata.get("tiers", tier_names)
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


# --- Luck ----------------------------------------------------------------

func add_luck() -> void:
	luck = mini(LUCK_MAX, luck + 1)
	luck_casts = LUCK_CASTS
	save_game()


## Call once per cast that used luck.
func use_luck_cast() -> void:
	if luck <= 0:
		return
	luck_casts -= 1
	if luck_casts <= 0:
		luck = 0
		luck_casts = 0
	save_game()


# --- Seasons (follow the real calendar) -------------------------------------

func season_id() -> String:
	var month := int(Time.get_date_dict_from_system()["month"])
	for id in seasons:
		for m in seasons[id]["months"]:
			if int(m) == month:
				return str(id)
	return "winter"


func season() -> Dictionary:
	return seasons.get(season_id(), {})


func season_mult(species_id: String) -> float:
	return float(season().get("fish", {}).get(species_id, 1.0))


# --- Weekly tournament (Monday to Sunday, real calendar) --------------------

func _days_since_epoch() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


func week_index() -> int:
	# Jan 1 1970 was a Thursday; +3 makes weeks start on Monday.
	return floori((_days_since_epoch() + 3) / 7.0)


func days_left_in_week() -> int:
	return 7 - posmod(_days_since_epoch() + 3, 7)


## This week's challenge. Rolls over (and resets progress) on Monday.
func tournament() -> Dictionary:
	if tournaments.is_empty():
		return {}
	var wk := week_index()
	if wk != tourney_week or tourney_id == "":
		tourney_week = wk
		tourney_id = str(tournaments[posmod(hash(wk), tournaments.size())]["id"])
		tourney_value = 0.0
		tourney_tier = 0
		tourney_seen = []
		save_game()
	for t in tournaments:
		if str(t["id"]) == tourney_id:
			return t
	return {}


## Counts a catch toward the tournament and pays out any medals reached.
## Returns {"counted": bool, "tier": medals now held, "new_tier": bool, "prize": int}.
func tournament_catch(species_id: String, size_cm: float, tod: String) -> Dictionary:
	var result := {"counted": false, "tier": tourney_tier, "new_tier": false, "prize": 0}
	var t := tournament()
	if t.is_empty():
		return result
	var allowed: Array = t.get("species", [])
	var times: Array = t.get("times", [])
	if not allowed.is_empty() and not allowed.has(species_id):
		return result
	if not times.is_empty() and not times.has(tod):
		return result
	match str(t["type"]):
		"biggest":
			tourney_value = maxf(tourney_value, size_cm)
		"count":
			tourney_value += 1.0
		"variety":
			if not tourney_seen.has(species_id):
				tourney_seen.append(species_id)
			tourney_value = float(tourney_seen.size())
	result["counted"] = true

	var tiers: Array = t["tiers"]
	var prizes: Array = t["prizes"]
	var reached := tourney_tier
	var prize := 0
	while reached < tiers.size() and tourney_value >= float(tiers[reached]):
		prize += int(prizes[reached])
		reached += 1
	if reached > tourney_tier:
		tourney_tier = reached
		money += prize
		money_changed.emit(money)
		result["new_tier"] = true
		result["prize"] = prize
	result["tier"] = tourney_tier
	save_game()
	return result


## e.g. "41.2 cm  ·  Gold at 55 cm" or "Caught 3  ·  Silver at 7".
func tournament_progress_text() -> String:
	var t := tournament()
	if t.is_empty():
		return ""
	var tiers: Array = t["tiers"]
	var biggest := str(t["type"]) == "biggest"
	var current: String
	if biggest:
		current = "Best %.1f cm" % tourney_value if tourney_value > 0.0 else "No entry yet"
	elif str(t["type"]) == "variety":
		current = "%d species" % int(tourney_value)
	else:
		current = "Caught %d" % int(tourney_value)
	if tourney_tier >= tiers.size():
		return current + "  ·  All medals won!"
	var goal := "%d cm" % int(tiers[tourney_tier]) if biggest else "%d" % int(tiers[tourney_tier])
	return "%s  ·  %s at %s" % [current, tier_names[tourney_tier], goal]


## The equipped rod breaks: it's gone and the cane pole comes back out.
## Returns the broken rod's name.
func break_rod() -> String:
	var rod_name := str(rod()["name"])
	owned_rods.erase(current_rod)
	current_rod = "cane_pole"
	if not owned_rods.has("cane_pole"):
		owned_rods.append("cane_pole")
	save_game()
	return rod_name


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
		"luck": luck,
		"luck_casts": luck_casts,
		"tourney_week": tourney_week,
		"tourney_id": tourney_id,
		"tourney_value": tourney_value,
		"tourney_tier": tourney_tier,
		"tourney_seen": tourney_seen,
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
	luck = int(data.get("luck", luck))
	luck_casts = int(data.get("luck_casts", luck_casts))
	tourney_week = int(data.get("tourney_week", tourney_week))
	tourney_id = str(data.get("tourney_id", tourney_id))
	tourney_value = float(data.get("tourney_value", tourney_value))
	tourney_tier = int(data.get("tourney_tier", tourney_tier))
	tourney_seen = data.get("tourney_seen", tourney_seen)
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
