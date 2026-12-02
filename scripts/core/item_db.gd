## All items that can be bought: food, water, toys and collars.
## Prices for food and water come from the game design (Basic 20 ... Special Fish 150; water 10 / 25 / 50).
class_name ItemDB
extends RefCounted

const ITEMS := {
	"food_basic":   {"name": "Basic Food",   "kind": "food",  "price": 20,  "hunger": 25.0, "happy": 0.0,  "growth": 12.0,  "color": Color(0.85, 0.6, 0.3)},
	"food_fish":    {"name": "Fish",         "kind": "food",  "price": 40,  "hunger": 40.0, "happy": 5.0,  "growth": 25.0,  "color": Color(0.4, 0.7, 0.95)},
	"food_chicken": {"name": "Chicken",      "kind": "food",  "price": 60,  "hunger": 55.0, "happy": 8.0,  "growth": 40.0,  "color": Color(0.95, 0.75, 0.4)},
	"food_premium": {"name": "Premium Food", "kind": "food",  "price": 100, "hunger": 80.0, "happy": 15.0, "growth": 70.0, "color": Color(0.9, 0.3, 0.45)},
	"food_special": {"name": "Special Fish", "kind": "food",  "price": 150, "hunger": 100.0, "happy": 25.0, "growth": 120.0, "color": Color(1.0, 0.82, 0.2)},
	"water_normal": {"name": "Normal Water", "kind": "water", "price": 10,  "thirst": 25.0, "happy": 0.0,  "growth": 3.0,  "color": Color(0.55, 0.8, 1.0)},
	"water_fresh":  {"name": "Fresh Water",  "kind": "water", "price": 25,  "thirst": 45.0, "happy": 3.0,  "growth": 8.0,  "color": Color(0.35, 0.75, 1.0)},
	"water_premium": {"name": "Premium Water", "kind": "water", "price": 50, "thirst": 80.0, "happy": 10.0, "growth": 15.0, "color": Color(0.5, 0.5, 1.0)},
	"toy_yarn":     {"name": "Yarn Ball",    "kind": "toy",   "price": 40,  "happy": 30.0, "growth": 0.0,  "color": Color(0.95, 0.4, 0.7)},
	"collar_red":    {"name": "Red Collar",    "kind": "collar", "price": 80, "happy": 20.0, "color": Color(0.95, 0.2, 0.25)},
	"collar_blue":   {"name": "Blue Collar",   "kind": "collar", "price": 80, "happy": 20.0, "color": Color(0.25, 0.45, 0.95)},
	"collar_green":  {"name": "Green Collar",  "kind": "collar", "price": 80, "happy": 20.0, "color": Color(0.2, 0.8, 0.4)},
	"collar_purple": {"name": "Purple Collar", "kind": "collar", "price": 80, "happy": 20.0, "color": Color(0.7, 0.35, 0.95)},
}


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func ids_of_kind(kind: String) -> Array:
	var out: Array = []
	for id in ITEMS:
		if ITEMS[id]["kind"] == kind:
			out.append(id)
	return out
