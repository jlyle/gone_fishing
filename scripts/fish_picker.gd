class_name FishPicker
extends RefCounted
## Decides which fish bites, based on spot, bait and time of day.
## Weight = bait preference x time of day x rarity x season x luck.
## Luck mostly helps the rare fish.


static func pick(spot_id: String, bait_id: String, tod: String, luck: int = 0) -> String:
	var pool: Array = []
	var total := 0.0
	for id in GameState.species:
		var s: Dictionary = GameState.species[id]
		if not s["spots"].has(spot_id):
			continue
		var bait_w := float(s["baits"].get(bait_id, 0.0))
		if bait_w <= 0.0:
			continue
		var rarity := float(s.get("rarity", 1.0))
		var w := bait_w * float(s["times"].get(tod, 1.0)) * rarity
		w *= GameState.season_mult(str(id))
		w *= 1.0 + float(luck) * 0.6 * (1.0 - clampf(rarity, 0.0, 1.0))
		pool.append([id, w])
		total += w
	if pool.is_empty():
		return ""
	var r := randf() * total
	for entry in pool:
		r -= entry[1]
		if r <= 0.0:
			return entry[0]
	return pool[-1][0]


## Most fish are small; a long cast and luck nudge size upward.
static func roll_size(species_id: String, cast_power: float = 0.0, luck: int = 0) -> float:
	var s: Dictionary = GameState.species[species_id]
	var t := pow(randf(), maxf(0.6, 2.0 - cast_power * 0.6 - float(luck) * 0.25))
	return snappedf(lerpf(float(s["min_cm"]), float(s["max_cm"]), t), 0.1)
