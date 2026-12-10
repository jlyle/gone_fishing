class_name FishPicker
extends RefCounted
## Decides which fish bites, based on spot, bait and time of day.
## Weight = bait preference x time-of-day modifier x rarity.


static func pick(spot_id: String, bait_id: String, tod: String) -> String:
	var pool: Array = []
	var total := 0.0
	for id in GameState.species:
		var s: Dictionary = GameState.species[id]
		if not s["spots"].has(spot_id):
			continue
		var bait_w := float(s["baits"].get(bait_id, 0.0))
		if bait_w <= 0.0:
			continue
		var w := bait_w * float(s["times"].get(tod, 1.0)) * float(s.get("rarity", 1.0))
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


## Most fish are small; a long cast (cast_power near 1.0) nudges size upward.
static func roll_size(species_id: String, cast_power: float = 0.0) -> float:
	var s: Dictionary = GameState.species[species_id]
	var t := pow(randf(), 2.0 - cast_power * 0.6)
	return snappedf(lerpf(float(s["min_cm"]), float(s["max_cm"]), t), 0.1)
