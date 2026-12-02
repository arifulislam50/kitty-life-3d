## Rooms you can walk into: your house, food shops, restaurants, the pet shop, the cat market and
## neighbour houses. Every room is a real 3D room built far away from the town; the game teleports
## the cat in and out through the doors.
class_name Interiors
extends Node3D

const ROOM_W := 18.0
const ROOM_D := 14.0
const ROOM_H := 5.0
const FAR_X := 3000.0

## id, display name, kind, shop items, floor colour, wall colour
const BUILDINGS := [
	{"id": "home", "name": "My Cat House", "kind": "home", "items": [], "floor": Color(0.85, 0.6, 0.35), "wall": Color(1.0, 0.92, 0.75)},
	{"id": "foodshop", "name": "Food Shop", "kind": "shop", "items": ["food_basic", "water_normal", "water_fresh"], "floor": Color(0.95, 0.75, 0.4), "wall": Color(1.0, 0.85, 0.5)},
	{"id": "fishhouse", "name": "Fish House", "kind": "shop", "items": ["food_fish", "food_special"], "floor": Color(0.55, 0.8, 0.95), "wall": Color(0.7, 0.9, 1.0)},
	{"id": "chicken", "name": "Chicken Diner", "kind": "shop", "items": ["food_chicken", "food_premium"], "floor": Color(1.0, 0.6, 0.45), "wall": Color(1.0, 0.78, 0.62)},
	{"id": "cafe", "name": "Water Cafe", "kind": "shop", "items": ["water_normal", "water_fresh", "water_premium"], "floor": Color(0.5, 0.85, 0.8), "wall": Color(0.75, 0.97, 0.92)},
	{"id": "petshop", "name": "Pet Shop", "kind": "pet", "items": [], "floor": Color(1.0, 0.7, 0.85), "wall": Color(1.0, 0.85, 0.92)},
	{"id": "market", "name": "Cat Market", "kind": "market", "items": [], "floor": Color(0.6, 0.75, 1.0), "wall": Color(0.82, 0.9, 1.0)},
	{"id": "neighbour1", "name": "Neighbour House", "kind": "cozy", "items": [], "floor": Color(0.9, 0.7, 0.5), "wall": Color(0.95, 0.8, 1.0)},
	{"id": "neighbour2", "name": "Neighbour House", "kind": "cozy", "items": [], "floor": Color(0.7, 0.85, 0.5), "wall": Color(1.0, 0.95, 0.7)},
	{"id": "neighbour3", "name": "Neighbour House", "kind": "cozy", "items": [], "floor": Color(0.85, 0.65, 0.65), "wall": Color(0.8, 1.0, 0.85)},
	{"id": "neighbour4", "name": "Neighbour House", "kind": "cozy", "items": [], "floor": Color(0.75, 0.7, 0.9), "wall": Color(1.0, 0.82, 0.82)},
]

var rooms: Dictionary = {}     # id -> {"entry": Vector3, "exit": Vector3, "name": String, "spots": [{id, node, radius, label}]}


func build() -> void:
	name = "Interiors"
	var i := 0
	for b in BUILDINGS:
		_room(i, b)
		i += 1


func _room(i: int, b: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Room_" + b["id"]
	root.position = Vector3(FAR_X + i * 60.0, 0, 0)
	add_child(root)
	var fl: Color = b["floor"]
	var wl: Color = b["wall"]
	PropFactory.box(root, "Floor", Vector3(0, -0.25, 0), Vector3(ROOM_W, 0.5, ROOM_D), fl, true)
	var wt := 0.4
	PropFactory.box(root, "WallBack", Vector3(0, ROOM_H * 0.5, -ROOM_D * 0.5), Vector3(ROOM_W, ROOM_H, wt), wl, true)
	PropFactory.box(root, "WallLeft", Vector3(-ROOM_W * 0.5, ROOM_H * 0.5, 0), Vector3(wt, ROOM_H, ROOM_D), wl, true)
	PropFactory.box(root, "WallRight", Vector3(ROOM_W * 0.5, ROOM_H * 0.5, 0), Vector3(wt, ROOM_H, ROOM_D), wl, true)
	PropFactory.box(root, "WallFront", Vector3(0, ROOM_H * 0.5, ROOM_D * 0.5), Vector3(ROOM_W, ROOM_H, wt), wl.darkened(0.08), true)
	PropFactory.box(root, "Rug", Vector3(0, 0.02, 1.0), Vector3(7, 0.04, 5), Color(0.95, 0.35, 0.45))
	PropFactory.box(root, "RugStripe", Vector3(0, 0.03, 1.0), Vector3(5.5, 0.04, 3.5), Color(1.0, 0.85, 0.3))
	# skirting board and windows
	PropFactory.box(root, "Skirting", Vector3(0, 0.2, -ROOM_D * 0.5 + 0.25), Vector3(ROOM_W - 0.5, 0.4, 0.1), Color(1, 1, 1))
	for wx in [-5.5, 5.5]:
		PropFactory.box(root, "WindowFrame", Vector3(wx, 3.1, -ROOM_D * 0.5 + 0.25), Vector3(2.6, 2.0, 0.1), Color(0.5, 0.3, 0.15))
		PropFactory.box(root, "WindowGlass", Vector3(wx, 3.1, -ROOM_D * 0.5 + 0.32), Vector3(2.3, 1.7, 0.1), Color(0.6, 0.88, 1.0))
	var light := OmniLight3D.new()
	light.name = "RoomLight"
	light.position = Vector3(0, 4.2, 0)
	light.omni_range = 30.0
	light.light_energy = 1.4
	light.light_color = Color(1.0, 0.95, 0.85)
	root.add_child(light)
	PropFactory.sign_label(root, b["name"], Vector3(0, 4.1, -ROOM_D * 0.5 + 0.6), Color(1, 0.95, 0.6)).pixel_size = 0.006
	# the exit door in the front wall
	PropFactory.box(root, "ExitDoor", Vector3(0, 1.3, ROOM_D * 0.5 - 0.15), Vector3(2.0, 2.6, 0.2), Color(0.5, 0.3, 0.15))
	PropFactory.sign_label(root, "EXIT", Vector3(0, 3.1, ROOM_D * 0.5 - 0.5), Color(1, 0.5, 0.4)).pixel_size = 0.005
	var spots: Array = []
	var exit_m := Marker3D.new()
	exit_m.name = "ExitSpot"
	exit_m.position = Vector3(0, 0, ROOM_D * 0.5 - 1.4)
	root.add_child(exit_m)
	spots.append({"id": "exit", "node": exit_m, "radius": 2.6, "label": "Exit"})
	match b["kind"]:
		"home": _furnish_home(root, spots)
		"shop": _furnish_shop(root, b["items"], spots)
		"pet": _furnish_pet(root, spots)
		"market": _furnish_market(root, spots)
		"cozy": _furnish_cozy(root, b["id"], spots)
	rooms[b["id"]] = {"entry": root.global_position + Vector3(0, 0.3, ROOM_D * 0.5 - 3.2), "name": b["name"], "spots": spots, "root": root}


func _spot(root: Node3D, spots: Array, id: String, pos: Vector3, radius: float, label: String) -> Marker3D:
	var m := Marker3D.new()
	m.name = "Spot_" + id
	m.position = pos
	root.add_child(m)
	spots.append({"id": id, "node": m, "radius": radius, "label": label})
	return m


# ---------------------------------------------------------------- furniture
func _furnish_home(root: Node3D, spots: Array) -> void:
	PropFactory.cylinder(root, "BedBase", Vector3(-5, 0.25, -3), 1.5, 0.5, Color(0.3, 0.5, 1.0))
	PropFactory.cylinder(root, "BedCushion", Vector3(-5, 0.55, -3), 1.1, 0.15, Color(0.9, 0.95, 1.0))
	_spot(root, spots, "sleep", Vector3(-5, 0, -3), 3.0, "Sleep")
	PropFactory.box(root, "ToyBox", Vector3(5, 0.5, -3.5), Vector3(1.6, 1.0, 1.2), Color(1.0, 0.85, 0.2), true)
	PropFactory.sphere(root, "ToyBall", Vector3(4.6, 1.2, -3.5), 0.25, Color(0.95, 0.25, 0.3))
	_spot(root, spots, "play", Vector3(5, 0, -3.5), 3.0, "Play")
	PropFactory.box(root, "Tub", Vector3(6.5, 0.4, 2.5), Vector3(2.0, 0.8, 1.2), Color(1, 1, 1), true)
	PropFactory.box(root, "TubWater", Vector3(6.5, 0.78, 2.5), Vector3(1.7, 0.06, 0.9), Color(0.55, 0.85, 1.0))
	_spot(root, spots, "bath", Vector3(6.5, 0, 2.5), 3.0, "Bath")
	PropFactory.box(root, "Sofa", Vector3(-6.5, 0.5, 2.5), Vector3(1.4, 1.0, 3.0), Color(0.95, 0.4, 0.6), true)


func _furnish_shop(root: Node3D, items: Array, spots: Array) -> void:
	PropFactory.box(root, "Counter", Vector3(0, 0.6, -2.2), Vector3(14, 1.2, 1.0), Color(0.6, 0.38, 0.2), true)
	var n := items.size()
	for k in n:
		var id: String = items[k]
		var item := ItemDB.get_item(id)
		var x := (k - (n - 1) * 0.5) * 4.6
		var pos := Vector3(x, 0, -3.8)
		PropFactory.box(root, "Stand_" + id, Vector3(x, 0.5, -4.6), Vector3(3.4, 1.0, 1.6), Color(0.98, 0.9, 0.7), true)
		_display(root, id, Vector3(x, 1.0, -4.6))
		var l := PropFactory.sign_label(root, "%s\n%d coins" % [item["name"], item["price"]], Vector3(x, 2.5, -4.6), Color(1, 1, 1))
		l.pixel_size = 0.004
		_spot(root, spots, "shelf:" + id, Vector3(x, 0, -2.9), 2.6, "%s - %d coins" % [item["name"], item["price"]])


func _display(parent: Node3D, id: String, pos: Vector3) -> void:
	var item := ItemDB.get_item(id)
	var col: Color = item["color"]
	match item["kind"]:
		"water":
			for j in 3:
				PropFactory.cylinder(parent, "Bottle", pos + Vector3(-0.9 + j * 0.9, 0.5, 0), 0.28, 1.0, col)
				PropFactory.cylinder(parent, "BottleCap", pos + Vector3(-0.9 + j * 0.9, 1.05, 0), 0.12, 0.15, Color(1, 1, 1))
		_:
			if id.contains("fish"):
				for j in 3:
					var f := PropFactory.sphere(parent, "Fish", pos + Vector3(-0.9 + j * 0.9, 0.3, 0), 0.4, col)
					f.scale = Vector3(1.5, 0.7, 0.6)
					PropFactory.box(parent, "FishTail", pos + Vector3(-0.9 + j * 0.9 - 0.65, 0.3, 0), Vector3(0.3, 0.5, 0.08), col.darkened(0.2))
			else:
				for j in 3:
					PropFactory.cylinder(parent, "Bowl", pos + Vector3(-0.9 + j * 0.9, 0.2, 0), 0.38, 0.4, Color(0.95, 0.3, 0.35))
					PropFactory.cylinder(parent, "Food", pos + Vector3(-0.9 + j * 0.9, 0.42, 0), 0.3, 0.1, col)


func _furnish_pet(root: Node3D, spots: Array) -> void:
	PropFactory.box(root, "ShelfToys", Vector3(-5, 0.6, -4.6), Vector3(4.5, 1.2, 1.6), Color(0.98, 0.85, 0.9), true)
	for j in 4:
		PropFactory.sphere(root, "Yarn", Vector3(-6.4 + j * 0.9, 1.4, -4.6), 0.3, [Color(0.95, 0.3, 0.6), Color(0.3, 0.7, 1), Color(1, 0.8, 0.2), Color(0.5, 0.9, 0.4)][j])
	PropFactory.sign_label(root, "TOYS & COLLARS", Vector3(-5, 2.6, -4.6), Color(1, 1, 1)).pixel_size = 0.0045
	_spot(root, spots, "shop_pet", Vector3(-5, 0, -2.9), 3.0, "Toys & Collars")
	PropFactory.box(root, "AdoptCounter", Vector3(5, 0.6, -4.6), Vector3(4.5, 1.2, 1.6), Color(0.6, 0.38, 0.2), true)
	for j in 3:
		var c := PropFactory.box(root, "Basket", Vector3(3.9 + j * 1.1, 1.3, -4.6), Vector3(0.9, 0.5, 0.9), Color(0.9, 0.7, 0.4))
		PropFactory.sphere(root, "KittenHead", c.position + Vector3(0, 0.5, 0), 0.32, GameConfig.COAT_COLORS[j])
	PropFactory.sign_label(root, "ADOPT A KITTEN", Vector3(5, 2.6, -4.6), Color(1, 0.9, 0.5)).pixel_size = 0.0045
	_spot(root, spots, "adopt", Vector3(5, 0, -2.9), 3.0, "Adopt a Kitten")


func _furnish_market(root: Node3D, spots: Array) -> void:
	PropFactory.box(root, "SellCounter", Vector3(0, 0.6, -4.4), Vector3(8, 1.2, 1.8), Color(0.25, 0.45, 0.85), true)
	PropFactory.sphere(root, "CoinPile1", Vector3(-2, 1.35, -4.4), 0.4, Color(1.0, 0.82, 0.1))
	PropFactory.sphere(root, "CoinPile2", Vector3(2, 1.35, -4.4), 0.3, Color(1.0, 0.82, 0.1))
	PropFactory.sign_label(root, "SELL YOUR ADULT CAT", Vector3(0, 2.8, -4.4), Color(1, 1, 1)).pixel_size = 0.0045
	_spot(root, spots, "market", Vector3(0, 0, -2.6), 3.2, "Sell a Cat")
	for sx in [-6.5, 6.5]:
		PropFactory.box(root, "Cage", Vector3(sx, 0.8, -2.0), Vector3(1.6, 1.6, 1.6), Color(0.8, 0.85, 0.95), true)


func _furnish_cozy(root: Node3D, bid: String, spots: Array) -> void:
	PropFactory.box(root, "Sofa", Vector3(-4, 0.5, -4.5), Vector3(4.0, 1.0, 1.4), Color(0.4, 0.7, 0.95), true)
	PropFactory.box(root, "Table", Vector3(3, 0.45, -3.5), Vector3(2.4, 0.9, 1.4), Color(0.65, 0.42, 0.22), true)
	PropFactory.cylinder(root, "Jar", Vector3(3, 1.1, -3.5), 0.4, 0.6, Color(0.8, 0.95, 1.0))
	PropFactory.sphere(root, "JarCoins", Vector3(3, 1.2, -3.5), 0.3, Color(1.0, 0.82, 0.1))
	PropFactory.sign_label(root, "COIN JAR", Vector3(3, 2.3, -3.5), Color(1, 0.9, 0.4)).pixel_size = 0.0045
	_spot(root, spots, "jar:" + bid, Vector3(3, 0, -2.2), 2.6, "Take coins")
	PropFactory.cylinder(root, "Plant", Vector3(7, 0.5, -4.5), 0.5, 1.0, Color(0.6, 0.35, 0.2))
	PropFactory.sphere(root, "PlantLeaves", Vector3(7, 1.5, -4.5), 0.8, Color(0.2, 0.8, 0.35))
