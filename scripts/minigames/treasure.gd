## Mini game 3: Treasure Hunting. A chest is hidden somewhere in the forest. The hint on the
## screen says how far away it is ("hot" or "cold"). Walk to it and press Dig!
class_name Treasure
extends RefCounted

const DIG_RADIUS := 3.0


## A random spot between `min_r` and `max_r` metres from `centre` (on the ground).
static func random_spot(rng: RandomNumberGenerator, centre: Vector3, min_r: float, max_r: float) -> Vector3:
	var a := rng.randf() * TAU
	var d := rng.randf_range(min_r, max_r)
	return centre + Vector3(cos(a) * d, 0.0, sin(a) * d)


static func hint_for(distance: float) -> String:
	if distance < DIG_RADIUS:
		return "You are right on top of it! DIG!"
	if distance < 8.0:
		return "Burning hot!  %d m" % int(distance)
	if distance < 16.0:
		return "Warm...  %d m" % int(distance)
	if distance < 28.0:
		return "Cold...  %d m" % int(distance)
	return "Freezing!  %d m" % int(distance)


static func reward(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(60, 160)
