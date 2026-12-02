## Ties everything together: state, cat, camera, touch input, HUD, shops, market, mini games,
## missions and saving. Put this node next to the World node in main.tscn.
class_name Game
extends Node

## The guided tutorial. "done" is a counter name in state.totals (or "walk"); "target" is an interaction id.
const STEPS := [
	{"text": "STEP 1: Drag your finger on the LEFT side of the screen to walk", "target": "", "done": "walk"},
	{"text": "STEP 2: Kitty is hungry! Walk to the FOOD BOWL near the house", "near": "Press the orange FEED button, then give Basic Food", "target": "feed", "done": "feed"},
	{"text": "STEP 3: Kitty is thirsty! Walk to the WATER BOWL", "near": "Press the orange WATER button, then give water", "target": "drink", "done": "drink"},
	{"text": "STEP 4: Collect the shiny gold COINS while you walk!", "target": "coin", "done": "coin_pickup"},
	{"text": "STEP 5: Walk to the town and go inside the FOOD SHOP", "near": "Press ENTER, then walk to a shelf and buy food", "target": "enter:foodshop", "done": "buy"},
	{"text": "STEP 6: Earn coins! Go to the PLAYGROUND and play the Ball Game", "near": "Press BALL GAME, slide your finger to catch balls", "target": "ball", "done": "ball_played"},
	{"text": "STEP 7: Tired? Let Kitty sleep in the BED at home", "near": "Press SLEEP", "target": "sleep", "done": "sleep"},
]

var world: Node3D
var state: GameState
var cat: Cat
var cam: FollowCamera
var touch: TouchInput
var hud: Hud
var decor: WorldDecor

var interactables: Array = []        # {id, node, radius, label}
var current: Dictionary = {}         # the interactable the cat is standing next to (or {})
var treasure_active := false
var treasure_pos := Vector3.ZERO
var treasure_mound: Node3D
var overlay: CanvasLayer = null
var _rng := RandomNumberGenerator.new()
var _autosave := 0.0
var _hud_timer := 0.0
var _sleep_active := false
var _built_coat := -1
var _built_stage := -1
var _built_collar := "?"
var guide_arrow: Node3D
var jungle: Jungle
var interiors: Interiors
var inside_id := ""                  # id of the building the cat is in ("" = outdoors)
var outside_exit: Dictionary = {}    # building id -> where the cat appears when leaving
var door_spots: Dictionary = {}      # building id -> outdoor door position
var _return_cam_distance := 7.0
var npcs: Array = []                 # Cat nodes for the cats you are not playing with
var _npc_goal: Array = []
var guide_hint_target := ""
var guide_hint_until := 0.0
var _play_ready := 0.0
var _bath_ready := 0.0
var _map_timer := 0.0
var spot_labels: Array = []
var _jar_time: Dictionary = {}       # building id -> game time when the coin jar can be used again
var _walked := 0.0
var _last_pos := Vector3.ZERO
var _final_timer := 0.0
var _t := 0.0
var date_override := ""              # tests set this to get fixed missions


func _ready() -> void:
	# the parent node is still busy adding its children, so we finish setting up a moment later
	setup.call_deferred()


func setup() -> void:
	_rng.randomize()
	world = get_parent().get_node("World") as Node3D
	if world.get("area_nodes") != null and (world.area_nodes as Dictionary).is_empty():
		world.build()
	get_tree().set_quit_on_go_back(false)
	get_tree().set_auto_accept_quit(false)

	state = GameState.new()
	state.name = "State"
	add_child(state)
	state.load_game()
	state.refresh_missions(date_override if date_override != "" else Time.get_date_string_from_system())

	decor = WorldDecor.new()
	get_parent().add_child(decor)
	decor.build(world)
	jungle = Jungle.new()
	get_parent().add_child(jungle)
	jungle.build(GameConfig.WORLD_HALF_SIZE)
	interiors = Interiors.new()
	get_parent().add_child(interiors)
	interiors.build()

	cat = Cat.new()
	cat.setup(GameConfig.COAT_COLORS[state.coat])
	get_parent().add_child(cat)
	cat.global_position = state.cat_position + Vector3(0, 0.3, 0)
	_sync_cat_look()

	cam = FollowCamera.new()
	cam.name = "FollowCamera"
	cam.target = cat
	cam.yaw = PI
	get_parent().add_child(cam)
	cam.global_position = cat.global_position + Vector3(0, 1.0, 0)

	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)

	touch = TouchInput.new()
	touch.name = "Touch"
	touch.blocker = Callable(hud, "blocks_point")
	add_child(touch)
	touch.camera_rotated.connect(cam.rotate_by)
	touch.zoomed.connect(cam.zoom_by)
	touch.tapped.connect(func(_p: Vector2): do_action())

	hud.action_pressed.connect(do_action)
	hud.side_pressed.connect(side_button)
	hud.quick_action.connect(quick_action)
	hud.plus_pressed.connect(open_earn)
	hud.jump_pressed.connect(func(): cat.jump())
	hud.zoom_pressed.connect(func(dir: float): cam.zoom_by(dir * 2.0))
	state.message.connect(func(t: String): hud.toast(t))
	state.mission_completed.connect(func(t: String): hud.toast(t, 3.5))
	state.stage_changed.connect(func(_s: int): _sync_cat_look())

	_build_interactables()
	_rebuild_npcs()
	hud.update_from(state)
	_make_spot_labels()
	_make_arrow()
	_last_pos = cat.global_position
	if state.tutorial_step == 0 and int(state.totals.get("feed", 0)) == 0:
		open_howto(true)


# ---------------------------------------------------------------- interactions
func _add(id: String, node: Node3D, radius: float, label: String) -> void:
	if node:
		interactables.append({"id": id, "node": node, "radius": radius, "label": label})


func _building_door(node: Node3D, forward: float = 1.6) -> Array:
	var walls := node.get_node_or_null("Walls") as MeshInstance3D
	var depth := 7.0
	if walls and walls.mesh is BoxMesh:
		depth = (walls.mesh as BoxMesh).size.z
	var fwd := node.global_transform.basis * Vector3(0, 0, 1)
	var door := node.global_position + fwd * (depth * 0.5 + forward)
	door.y = 0
	return [door, door + fwd * 3.0]


func _add_building(bid: String, node: Node3D) -> void:
	var d := _building_door(node)
	var marker := Marker3D.new()
	marker.name = "Door_" + bid
	get_parent().add_child(marker)
	marker.global_position = d[0]
	door_spots[bid] = d[0]
	outside_exit[bid] = d[1]
	var nm: String = interiors.rooms[bid]["name"]
	_add("enter:" + bid, marker, 4.2, "Enter " + nm)


func _build_interactables() -> void:
	var h := world.get_node("House")
	_add("feed", h.get_node("FoodBowlSpot"), 3.5, "Feed")
	_add("drink", h.get_node("WaterBowlSpot"), 3.5, "Give Water")
	_add("sleep", h.get_node("CatBedSpot"), 3.5, "Sleep")
	_add("play", h.get_node("ToyBoxSpot"), 3.5, "Play")
	_add("bath", h.get_node("BathSpot"), 3.5, "Bath")
	var t := world.get_node("Town")
	_add_building("home", h.get_node("CatHouse"))
	_add_building("petshop", t.get_node("PetShop"))
	_add_building("foodshop", t.get_node("FoodShop"))
	_add_building("market", t.get_node("CatMarket"))
	var map := {"TownHouse1": "fishhouse", "TownHouse2": "chicken", "TownHouse3": "cafe", "TownHouse4": "neighbour1", "TownHouse5": "neighbour2", "TownHouse6": "neighbour3", "TownHouse7": "neighbour4"}
	for hn in map:
		_add_building(map[hn], t.get_node(hn))
	for bid in interiors.rooms:
		for sp in interiors.rooms[bid]["spots"]:
			sp["building"] = bid
			interactables.append(sp)
	_add("fish", world.get_node("Pond/FishingSpot"), 5.0, "Go Fishing")
	_add("ball", world.get_node("Playground/PlayArea"), 9.0, "Ball Game")
	_add("treasure_start", world.get_node("Forest/ForestClearing"), 9.0, "Treasure Hunt")


## Picks the closest thing the cat can use right now.
func find_current() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	if treasure_active:
		var dd := _flat_distance(cat.global_position, treasure_pos)
		if dd <= Treasure.DIG_RADIUS:
			return {"id": "dig", "label": "Dig!"}
	for it in interactables:
		if it["id"] == "treasure_start" and treasure_active:
			continue
		var d := _flat_distance(cat.global_position, (it["node"] as Node3D).global_position)
		if d <= float(it["radius"]) and d < best_d:
			best = it
			best_d = d
	return best


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func do_action() -> void:
	if overlay != null or hud.panel_open or current.is_empty():
		return
	var cid: String = current["id"]
	if cid.begins_with("enter:"):
		enter_building(cid.substr(6))
		return
	if cid.begins_with("shelf:"):
		open_shelf(cid.substr(6))
		return
	if cid.begins_with("jar:"):
		take_jar(cid.substr(4))
		return
	match cid:
		"feed": open_feed("food", "Feed your cat", "feed")
		"drink": open_feed("water", "Give water", "drink")
		"sleep": start_sleep()
		"play": play_toybox()
		"bath": take_bath()
		"shop_pet": open_shop("Toys & Collars", ["toy", "collar"])
		"market": open_market()
		"adopt": open_adopt()
		"exit": exit_building()
		"fish": start_fishing()
		"ball": start_ball_game()
		"treasure_start": start_treasure()
		"dig": dig_treasure()


func _spot_pos(id: String) -> Vector3:
	var best := cat.global_position
	var best_d := 1e9
	for it in interactables:
		if it["id"] == id:
			var p := (it["node"] as Node3D).global_position
			var same_side: bool = (p.x < 2000.0) == (cat.global_position.x < 2000.0)
			var d := _flat_distance(cat.global_position, p) + (0.0 if same_side else 100000.0)
			if d < best_d:
				best_d = d
				best = p
	return best


# ---------------------------------------------------------------- care actions
func open_feed(kind: String, title: String, _what: String) -> void:
	var spot := _spot_pos("feed" if kind == "food" else "drink")
	if _flat_distance(spot, cat.global_position) > 12.0:
		spot = Vector3.ZERO
	hud.open_panel(title, func() -> Array:
		var rows: Array = []
		for id in ItemDB.ids_of_kind(kind):
			var n := state.count(id)
			if n > 0:
				var item := ItemDB.get_item(id)
				rows.append({"text": "%s  x%d" % [item["name"], n], "button": "Give", "cb": func():
					var r := state.use_item(id)
					hud.toast(r["msg"])
					if r["ok"]:
						hud.close_panel()
						cat.do_action(CatModel.Activity.EAT if kind == "food" else CatModel.Activity.DRINK, 2.8, spot)})
		if rows.is_empty():
			rows.append({"text": "You have no %s. Buy some at the Food Shop in town!" % kind})
		return rows)


func start_sleep() -> void:
	if state.energy > 92.0:
		hud.toast("Your cat is not sleepy.")
		return
	var bed := _spot_pos("sleep")
	if _flat_distance(bed, cat.global_position) < 6.0:
		cat.global_position = bed + Vector3(0, 0.35, 0)
	cat.velocity = Vector3.ZERO
	cat.do_action(CatModel.Activity.SLEEP, 8.0)
	_sleep_active = true
	hud.toast("Zzz... sleeping")


func play_toybox() -> void:
	if state.energy < 8.0:
		hud.toast("Your cat is too tired to play.")
		return
	state.play_with_toybox()
	var msg := "Your cat loves playing!"
	if state.count("toy_yarn") > 0:
		state.use_item("toy_yarn")
		msg = "Played with the Yarn Ball too! Extra happy!"
	cat.do_action(CatModel.Activity.PLAY, 3.0, _spot_pos("play"))
	hud.toast(msg)


func take_bath() -> void:
	state.bath()
	cat.do_action(CatModel.Activity.PLAY, 2.5, _spot_pos("bath"))
	hud.toast("Splash! Squeaky clean.")


# ---------------------------------------------------------------- shops and market
func open_shop(title: String, kinds: Array) -> void:
	hud.open_panel(title, func() -> Array:
		var rows: Array = [{"text": "You have %d coins" % state.coins, "text_color": Color(0.6, 0.4, 0.0), "font_size": 30}]
		for kind in kinds:
			for id in ItemDB.ids_of_kind(kind):
				var item := ItemDB.get_item(id)
				var owned := state.count(id)
				var label := "%s   %d coins" % [item["name"], item["price"]]
				if kind == "collar":
					label += "   (worn)" if state.collar == id else ""
				else:
					label += "   (have %d)" % owned
				rows.append({"text": label, "button": "Buy", "disabled": state.coins < int(item["price"]) or state.collar == id,
					"cb": func():
						var r := state.buy(id)
						hud.toast(r["msg"])
						_sync_cat_look()})
		return rows)


func open_market() -> void:
	hud.open_panel("Cat Market", func() -> Array:
		var rows: Array = []
		rows.append({"text": "%s the %s" % [state.cat_name, state.stage_name()], "font_size": 32})
		rows.append({"text": "Health %d%%   Happiness %d%%" % [int(state.health()), int(state.happiness)]})
		if state.can_sell():
			rows.append({"text": "Price offered: %d coins" % state.sale_price(), "text_color": Color(0.6, 0.4, 0.0), "font_size": 32,
				"button": "Sell cat", "color": Color(0.9, 0.5, 0.15), "cb": func(): open_sell_confirm()})
		else:
			rows.append({"text": "Only Adult Cats can be sold. Keep feeding and playing so your cat grows up! A healthy, happy cat sells for more."})
		return rows)


func open_sell_confirm() -> void:
	var price := state.sale_price()
	hud.open_panel("Are you sure?", func() -> Array:
		return [
			{"text": "Sell %s for %d coins?\nYou will get a new baby cat." % [state.cat_name, price], "font_size": 32},
			{"text": "", "button": "Yes, sell", "color": Color(0.85, 0.3, 0.3), "cb": func():
				var got := state.sell_cat()
				hud.close_panel()
				_sync_cat_look()
				hud.toast("Sold for %d coins! Here comes a new baby cat." % got, 4.0)},
			{"text": "", "button": "No, keep", "color": Color(0.3, 0.7, 0.4), "cb": func(): open_market()},
		])


# ---------------------------------------------------------------- side and quick buttons
func side_button(key: String) -> void:
	if overlay != null or hud.panel_open:
		return
	match key:
		"shop":
			guide_hint_target = "enter:foodshop"
			guide_hint_until = _t + 25.0
			hud.toast("Follow the yellow arrow to the Food Shop in town!", 3.5)
		"daily": claim_daily()
		"tasks": open_missions()
		"cats": open_cats()
		"bag": open_bag()
		"menu": open_menu()


func claim_daily() -> void:
	var today := date_override if date_override != "" else Time.get_date_string_from_system()
	if state.daily_date == today:
		hud.toast("You already took today's gift. Come back tomorrow!", 3.0)
		return
	state.daily_date = today
	state.add_coins(50)
	state.add_item("food_basic", 2)
	hud.toast("Daily gift: 50 coins + 2 Basic Food!", 3.5)


func open_earn() -> void:
	hud.open_panel("How to earn coins", func() -> Array:
		return [
			{"text": "1. Walk around the jungle and collect gold coins (+5) and blue gems (+25).", "font_size": 25},
			{"text": "2. Play mini games: Ball Game (playground), Fishing (pond), Treasure Hunt (forest).", "font_size": 25},
			{"text": "3. Finish Daily Tasks and take the Daily Gift.", "font_size": 25},
			{"text": "4. Raise a cat to Adult and sell it at the Cat Market.", "font_size": 25},
		])


## The round buttons at the bottom work anywhere (using what you own).
func quick_action(key: String) -> void:
	if overlay != null or hud.panel_open or cat.is_busy():
		return
	match key:
		"feed": open_feed("food", "Feed your cat", "feed")
		"water": open_feed("water", "Give water", "drink")
		"play":
			if _t < _play_ready:
				hud.toast("Kitty is catching her breath...")
				return
			_play_ready = _t + 15.0
			state.play_with_toybox()
			cat.do_action(CatModel.Activity.PLAY, 3.0)
			hud.toast("Kitty plays happily!")
		"sleep": start_sleep()
		"bath":
			if _t < _bath_ready:
				hud.toast("Kitty is already clean!")
				return
			_bath_ready = _t + 30.0
			state.bath()
			cat.do_action(CatModel.Activity.PLAY, 2.5)
			hud.toast("Splash! Squeaky clean.")


func _update_minimap() -> void:
	var dots: Array = []
	if inside_id == "":
		for it in interactables:
			var p := (it["node"] as Node3D).global_position
			if p.x > 2000.0:
				continue
			var id: String = it["id"]
			var col := Color(1.0, 0.45, 0.7) if id.begins_with("enter:") else Color(0.4, 0.8, 1.0)
			if Vector2(p.x - cat.global_position.x, p.z - cat.global_position.z).length() < Hud.MAP_RANGE:
				dots.append({"pos": p, "color": col, "r": 5.0})
		for c in jungle.coins:
			if c["active"] and Vector2(c["pos"].x - cat.global_position.x, c["pos"].z - cat.global_position.z).length() < Hud.MAP_RANGE:
				dots.append({"pos": c["pos"], "color": Color(1.0, 0.9, 0.1), "r": 3.0})
		for n in npcs:
			dots.append({"pos": (n as Node3D).global_position, "color": Color(1, 1, 1), "r": 4.0})
	hud.set_minimap(cat.global_position, cam.yaw, dots)


# ---------------------------------------------------------------- buildings
func enter_building(bid: String) -> void:
	if inside_id != "" or not interiors.rooms.has(bid):
		return
	hud.fade(func():
		inside_id = bid
		_return_cam_distance = cam.distance
		var entry: Vector3 = interiors.rooms[bid]["entry"]
		cat.global_position = entry
		cat.velocity = Vector3.ZERO
		cat.rotation.y = PI
		cam.yaw = 0.0
		cam.pitch = -0.55
		cam.distance = clampf(cam.distance, 3.0, 7.0)
		cam.global_position = entry + Vector3(0, 1.0, 0)
		touch.reset()
		hud.toast("Welcome to %s!" % interiors.rooms[bid]["name"], 2.5))


func exit_building() -> void:
	if inside_id == "":
		return
	var bid := inside_id
	hud.fade(func():
		inside_id = ""
		var out: Vector3 = outside_exit.get(bid, Vector3(0, 0, 14))
		cat.global_position = out + Vector3(0, 0.3, 0)
		cat.velocity = Vector3.ZERO
		cam.distance = _return_cam_distance
		cam.yaw = atan2(-(out - door_spots[bid]).x, -(out - door_spots[bid]).z) + PI if door_spots.has(bid) else PI
		cam.global_position = cat.global_position + Vector3(0, 1.0, 0)
		touch.reset())


func open_shelf(item_id: String) -> void:
	var item := ItemDB.get_item(item_id)
	hud.open_panel(item["name"], func() -> Array:
		var rows: Array = []
		var effect := ""
		if item["kind"] == "food":
			effect = "Fills hunger +%d" % int(item["hunger"])
		else:
			effect = "Fills thirst +%d" % int(item["thirst"])
		rows.append({"text": "%s\nPrice: %d coins   You have: %d coins" % [effect, item["price"], state.coins], "font_size": 28})
		rows.append({"text": "Makes %s grow +%d   Happiness +%d" % [state.cat_name, int(item["growth"]), int(item.get("happy", 0))], "text_color": Color(0.5, 0.25, 0.7), "font_size": 26})
		rows.append({"text": "Buy and give it to %s right now" % state.cat_name, "button": "Buy & eat", "disabled": state.coins < int(item["price"]), "color": Color(0.95, 0.5, 0.15), "cb": func():
			var r := state.buy(item_id)
			if not r["ok"]:
				hud.toast(r["msg"])
				return
			var u := state.use_item(item_id)
			if u["ok"]:
				hud.close_panel()
				cat.do_action(CatModel.Activity.EAT if item["kind"] == "food" else CatModel.Activity.DRINK, 2.8, _spot_pos("shelf:" + item_id))
				hud.toast("%s enjoyed the %s!" % [state.cat_name, item["name"]], 3.0)
			else:
				hud.toast("%s Saved in your Bag." % u["msg"], 3.0)})
		rows.append({"text": "Buy it and keep it in your Bag for later", "button": "Buy to Bag", "disabled": state.coins < int(item["price"]), "cb": func():
			hud.toast(state.buy(item_id)["msg"])})
		return rows)


func take_jar(bid: String) -> void:
	var now := state.play_seconds
	var ready_at: float = _jar_time.get(bid, 0.0)
	if now < ready_at:
		hud.toast("The jar is empty. Come back in %d seconds." % int(ready_at - now))
		return
	_jar_time[bid] = now + 300.0
	state.add_coins(15)
	state.notify_event("coin_pickup", 3)
	hud.toast("You found 15 coins in the jar!", 3.0)


# ---------------------------------------------------------------- many cats
func _stage_of(d: Dictionary) -> int:
	return GameState.stage_for(float(d.get("growth", 0.0)))


func cat_info(d: Dictionary) -> String:
	var g := float(d.get("growth", 0.0))
	var top: float = GameConfig.STAGE_THRESHOLDS[3]
	var frac := clampf(g / top, 0.0, 1.0)
	var st := GameState.stage_for(g)
	var eaten := ""
	var f: Dictionary = d.get("fed", {})
	for id in f:
		eaten += "%s x%d, " % [ItemDB.get_item(id).get("name", id), f[id]]
	if eaten == "":
		eaten = "nothing yet"
	else:
		eaten = eaten.trim_suffix(", ")
	var nxt := "fully grown!" if st >= 3 else "%d more growth to become %s" % [int(ceil(float(GameConfig.STAGE_THRESHOLDS[st + 1]) - g)), GameConfig.STAGE_NAMES[st + 1]]
	return "%s - %s (%s)\nAge: %.1f days   Weight: %.1f kg   Length: %d cm\nGrowth: %d%%  -  %s\nAte: %s\nHunger %d  Thirst %d  Energy %d  Happy %d" % [
		d.get("name", "Cat"), GameConfig.STAGE_NAMES[st], GameConfig.COAT_NAMES[int(d.get("coat", 0))],
		float(d.get("age", 0.0)) / GameConfig.DAY_SECONDS_FOR_AGE, lerpf(0.3, 4.5, frac), int(lerpf(18.0, 55.0, frac)),
		int(frac * 100.0), nxt, eaten, int(d.get("hunger", 0)), int(d.get("thirst", 0)), int(d.get("energy", 0)), int(d.get("happiness", 0))]


func open_cats() -> void:
	if overlay != null:
		return
	hud.open_panel("My Cats (%d/%d)" % [state.cat_count(), GameConfig.MAX_CATS], func() -> Array:
		var rows: Array = []
		rows.append({"text": "PLAYING NOW:\n" + cat_info(state.cat_snapshot()), "font_size": 22, "text_color": Color(0.1, 0.4, 0.15)})
		for i in state.others.size():
			var idx := i
			rows.append({"text": cat_info(state.others[i]), "font_size": 22, "button": "Play as", "color": Color(0.3, 0.6, 0.95), "cb": func():
				state.switch_to(idx)
				_sync_cat_look()
				_rebuild_npcs()
				hud.toast("You are now playing with %s" % state.cat_name)})
		var guide := "WHAT MAKES YOUR CAT GROW:\n"
		for id in ItemDB.ids_of_kind("food") + ItemDB.ids_of_kind("water"):
			var it := ItemDB.get_item(id)
			guide += "%s: +%d growth (%d coins)\n" % [it["name"], int(it["growth"]), it["price"]]
		rows.append({"text": guide, "font_size": 21, "text_color": Color(0.5, 0.25, 0.7)})
		return rows)


func open_adopt() -> void:
	hud.open_panel("Adopt a Kitten", func() -> Array:
		var rows: Array = [{"text": "A baby kitten costs %d coins. You have %d coins.\nYou have %d of %d cats." % [GameConfig.ADOPT_PRICE, state.coins, state.cat_count(), GameConfig.MAX_CATS], "font_size": 24}]
		for i in GameConfig.COAT_COLORS.size():
			var ci := i
			rows.append({"text": "%s kitten" % GameConfig.COAT_NAMES[i], "button": "Adopt", "disabled": state.coins < GameConfig.ADOPT_PRICE or state.cat_count() >= GameConfig.MAX_CATS, "cb": func():
				var r := state.adopt_cat(ci)
				hud.toast(r["msg"], 3.5)
				_rebuild_npcs()})
		return rows)


func _rebuild_npcs() -> void:
	for n in npcs:
		(n as Node).queue_free()
	npcs = []
	_npc_goal = []
	var home := Vector3(0, 0.3, 11)
	for i in state.others.size():
		var d: Dictionary = state.others[i]
		var c := Cat.new()
		c.setup(GameConfig.COAT_COLORS[int(d["coat"])])
		get_parent().add_child(c)
		c.global_position = home + Vector3(-6 + i * 3.0, 0, float(i % 2) * 3.0)
		c.apply_stage(_stage_of(d))
		c.collision_layer = 2
		c.collision_mask = 1
		npcs.append(c)
		_npc_goal.append(c.global_position)


func _update_npcs(delta: float) -> void:
	for i in npcs.size():
		var c: Cat = npcs[i]
		var goal: Vector3 = _npc_goal[i]
		var to := goal - c.global_position
		to.y = 0
		if to.length() < 0.8 or _rng.randf() < delta * 0.1:
			_npc_goal[i] = Vector3(_rng.randf_range(-11, 11), 0.3, _rng.randf_range(6, 20))
			c.move_world = Vector3.ZERO
		else:
			c.move_world = to.normalized() * 0.4
		c.wants_run = false


# ---------------------------------------------------------------- guide (what to do next)
const SPOT_NAMES := {"feed": "FOOD BOWL", "drink": "WATER BOWL", "sleep": "BED", "play": "TOY BOX", "bath": "BATH",
	"shop_pet": "PET SHOP", "shop_food": "FOOD SHOP", "market": "CAT MARKET", "coin": "COIN", "fish": "FISHING", "ball": "BALL GAME", "treasure_start": "TREASURE HUNT"}


func open_howto(first_time: bool) -> void:
	hud.open_panel("Welcome to Kitty Life!" if first_time else "How to play", func() -> Array:
		return [
			{"text": "You have a baby cat! Take care of her until she is an Adult Cat, then you can sell her for coins and get a new baby cat.", "font_size": 25},
			{"text": "WALK: drag your finger on the LEFT side of the screen.\nLOOK AROUND: swipe on the RIGHT side. ZOOM: pinch with 2 fingers.", "font_size": 25},
			{"text": "Keep the 4 bars full: Hunger, Thirst, Energy, Happy. Use the bowls, bed and toys near your house.", "font_size": 25},
			{"text": "Earn coins with mini games (Playground, Pond, Forest) and Daily Tasks, then buy food in town.", "font_size": 25},
			{"text": "Follow the yellow arrow at the top of the screen. It always points to the next thing to do!", "font_size": 25, "text_color": Color(0.7, 0.35, 0.0)},
			{"text": "", "button": "Let's play!", "color": Color(0.95, 0.5, 0.15), "cb": func(): hud.close_panel()},
		])


func _make_spot_labels() -> void:
	for it in interactables:
		var iid: String = it["id"]
		var is_door := iid.begins_with("enter:")
		if not SPOT_NAMES.has(iid) and not is_door:
			continue
		var l := Label3D.new()
		l.name = "SpotLabel"
		l.text = String(interiors.rooms[iid.substr(6)]["name"]).to_upper() if is_door else SPOT_NAMES[iid]
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.012
		l.font_size = 64
		l.outline_size = 16
		l.modulate = Color(1, 0.95, 0.4)
		l.outline_modulate = Color(0.2, 0.1, 0.0)
		l.position = Vector3(0, 2.6, 0)
		(it["node"] as Node3D).add_child(l)
		l.visible = false
		spot_labels.append(l)


func _make_arrow() -> void:
	guide_arrow = Node3D.new()
	guide_arrow.name = "GuideArrow"
	get_parent().add_child(guide_arrow)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.9
	cone.bottom_radius = 0.0
	cone.height = 2.2
	cone.radial_segments = 8
	cone.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = PropFactory.mat(Color(1.0, 0.85, 0.1))
	guide_arrow.add_child(mi)
	guide_arrow.visible = false


func _target_position(id: String) -> Variant:
	if id == "coin":
		return jungle.nearest_coin(cat.global_position)
	if inside_id != "":
		return null
	for it in interactables:
		if it["id"] == id:
			return (it["node"] as Node3D).global_position
	return null


func _step_done(step: Dictionary) -> bool:
	var key: String = step["done"]
	if key == "walk":
		return _walked > 6.0
	return int(state.totals.get(key, 0)) >= 1


## Decides the current goal text, compass and 3D arrow. Called every frame.
func update_guide(delta: float) -> void:
	_t += delta
	var step_i := state.tutorial_step
	var target: Variant = null
	var goal := ""
	var near_text := ""
	var target_id := ""
	if step_i < STEPS.size():
		var step: Dictionary = STEPS[step_i]
		if _step_done(step):
			state.tutorial_step += 1
			hud.toast("Great job!", 1.5)
			return
		goal = step["text"]
		near_text = step.get("near", "")
		target_id = step["target"]
		if target_id != "":
			target = _target_position(target_id)
	elif step_i == STEPS.size():
		goal = "GOAL: Keep Kitty happy until she is an ADULT CAT, then sell her at the CAT MARKET. Check TASKS for daily coins!"
		_final_timer += delta
		if _final_timer > 12.0:
			state.tutorial_step += 1
	else:
		# after the tutorial: always show what Kitty needs most
		goal = _need_text()
		var nid := _need_target()
		if nid != "":
			target = _target_position(nid)
			target_id = nid
	if guide_hint_target != "" and _t < guide_hint_until:
		target_id = guide_hint_target
		target = _target_position(target_id)
	if treasure_active:
		goal = "Find the hidden treasure! " + Treasure.hint_for(_flat_distance(cat.global_position, treasure_pos))
		target = null
	var at_target: bool = target_id != "" and not current.is_empty() and str(current.get("id", "")) == target_id
	if at_target and near_text != "":
		goal = near_text
	hud.set_goal(goal)
	if target != null and not at_target:
		var tp: Vector3 = target
		var dir := tp - cat.global_position
		dir.y = 0
		var ang := atan2(dir.dot(cam.right_flat()), dir.dot(cam.forward_flat()))
		hud.set_compass(true, ang, "%s  %d m" % [SPOT_NAMES.get(target_id, ""), int(dir.length())])
		guide_arrow.visible = true
		guide_arrow.rotation.y = _t * 2.0
		guide_arrow.global_position = tp + Vector3(0, 4.2 + sin(_t * 4.0) * 0.4, 0)
		guide_arrow.rotation.x = PI      # tip points down
	else:
		hud.set_compass(false)
		guide_arrow.visible = false


func _need_text() -> String:
	if state.can_sell():
		return "Kitty is an ADULT CAT! You can sell her at the CAT MARKET, or keep playing."
	if state.hunger < 35.0:
		return "Kitty is hungry! Go to the FOOD BOWL. No food? Buy some at the FOOD SHOP."
	if state.thirst < 35.0:
		return "Kitty is thirsty! Go to the WATER BOWL."
	if state.energy < 30.0:
		return "Kitty is tired. Let her sleep in the BED."
	if state.happiness < 35.0:
		return "Kitty is sad. Play with the TOY BOX or the mini games!"
	return "Kitty is doing great! Play mini games to earn coins. Growing: %d%%" % int(state.stage_progress() * 100.0)


func _need_target() -> String:
	if state.can_sell():
		return "enter:market"
	if state.hunger < 35.0:
		return "feed" if state.count_kind("food") > 0 else "enter:foodshop"
	if state.thirst < 35.0:
		return "drink" if state.count_kind("water") > 0 else "enter:foodshop"
	if state.energy < 30.0:
		return "sleep"
	if state.happiness < 35.0:
		return "play"
	return ""


# ---------------------------------------------------------------- bag, missions, menu
func open_bag() -> void:
	if overlay != null:
		return
	hud.open_panel("Bag", func() -> Array:
		var rows: Array = []
		var any := false
		for id in state.inventory:
			var item := ItemDB.get_item(id)
			rows.append({"text": "%s  x%d" % [item.get("name", id), state.inventory[id]]})
			any = true
		if not any:
			rows.append({"text": "Your bag is empty. Buy food and water in the Food Shop."})
		rows.append({"text": "Use food at the food bowl and water at the water bowl near your house.", "font_size": 22})
		return rows)


func open_missions() -> void:
	if overlay != null:
		return
	hud.open_panel("Daily Tasks", func() -> Array:
		var rows: Array = []
		for i in state.missions.size():
			var m: Dictionary = state.missions[i]
			var txt := "%s  (%d/%d)   +%d coins" % [m["text"], m["progress"], m["target"], m["reward"]]
			if m["claimed"]:
				rows.append({"text": txt + "  DONE", "text_color": Color(0.3, 0.6, 0.3)})
			elif state.mission_done(i):
				rows.append({"text": txt, "button": "Claim!", "color": Color(0.95, 0.6, 0.1), "cb": func():
					var got := state.claim_mission(i)
					hud.toast("+%d coins!" % got)})
			else:
				rows.append({"text": txt})
		return rows)


func open_menu() -> void:
	if overlay != null:
		return
	hud.open_panel("Menu", func() -> Array:
		return [
			{"text": "%s - %s\nCats sold: %d    Play time: %d min" % [state.cat_name, GameConfig.COAT_NAMES[state.coat], state.cats_sold, int(state.play_seconds / 60.0)]},
			{"text": "How to play", "button": "Help", "color": Color(0.3, 0.6, 0.95), "cb": func(): open_howto(false)},
			{"text": "Save your game", "button": "Save", "cb": func():
				save_now()
				hud.toast("Game saved!")},
			{"text": "Start over (erases save)", "button": "New game", "color": Color(0.85, 0.3, 0.3), "cb": func(): open_reset_confirm()},
		])


func open_reset_confirm() -> void:
	hud.open_panel("Start over?", func() -> Array:
		return [
			{"text": "This deletes your cat, coins and items. Are you sure?", "font_size": 30},
			{"text": "", "button": "Yes, erase", "color": Color(0.85, 0.3, 0.3), "cb": func():
				reset_game()
				hud.close_panel()},
			{"text": "", "button": "No", "color": Color(0.3, 0.7, 0.4), "cb": func(): open_menu()},
		])


func reset_game() -> void:
	var fresh := GameState.new()
	fresh.refresh_missions(state.mission_date)
	state.from_dict(fresh.to_dict())
	fresh.free()
	cat.global_position = Vector3(0, 0.5, 11)
	_sync_cat_look()
	save_now()
	hud.toast("New game started!")


# ---------------------------------------------------------------- mini games
func _open_overlay(node: Control) -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 20
	overlay.add_child(node)
	add_child(overlay)
	hud.overlay_open = true
	hud.set_action("")
	touch.reset()


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	hud.overlay_open = false


func start_fishing() -> void:
	var g := FishingGame.new()
	g.finished.connect(func(results: Array):
		var coins := 0
		for r in results:
			coins += int(r["coins"])
			if r["item"] != "":
				state.add_item(r["item"])
			state.notify_event("fish")
		state.add_coins(coins)
		state.notify_event("fish_played")
		hud.toast("Fishing finished: +%d coins" % coins, 3.5)
		_close_overlay())
	_open_overlay(g)


func start_ball_game() -> void:
	var g := BallGame.new()
	g.finished.connect(func(score: int, caught: int):
		var coins := BallGame.coins_for(score)
		state.add_coins(coins)
		state.notify_event("ball_catch", caught)
		state.notify_event("ball_played")
		hud.toast("Ball Catching: +%d coins" % coins, 3.5)
		_close_overlay())
	_open_overlay(g)


func start_treasure() -> void:
	var clearing := _spot_pos("treasure_start")
	treasure_pos = Treasure.random_spot(_rng, clearing, 10.0, 26.0)
	treasure_active = true
	if treasure_mound == null:
		treasure_mound = Node3D.new()
		treasure_mound.name = "TreasureMound"
		get_parent().add_child(treasure_mound)
		PropFactory.sphere(treasure_mound, "Mound", Vector3(0, 0.1, 0), 0.9, Color(0.55, 0.38, 0.2)).scale = Vector3(1, 0.3, 1)
		PropFactory.box(treasure_mound, "Chest", Vector3(0, 0.3, 0), Vector3(0.7, 0.45, 0.45), Color(1.0, 0.8, 0.15))
		PropFactory.sphere(treasure_mound, "Sparkle", Vector3(0, 1.2, 0), 0.15, Color(1, 1, 0.6))
	treasure_mound.global_position = treasure_pos
	treasure_mound.visible = false
	hud.toast("A treasure is hidden in the forest! Follow the hint.", 4.0)


func dig_treasure() -> void:
	var coins := Treasure.reward(_rng)
	state.add_coins(coins)
	state.notify_event("treasure")
	cat.do_action(CatModel.Activity.EAT, 2.0, treasure_pos)
	treasure_active = false
	treasure_mound.visible = false
	hud.set_hint("")
	hud.toast("You found the treasure! +%d coins" % coins, 4.0)


# ---------------------------------------------------------------- keeping the look in sync
func _sync_cat_look() -> void:
	if state.coat != _built_coat:
		cat.rebuild(GameConfig.COAT_COLORS[state.coat])
		_built_coat = state.coat
		_built_collar = "?"
		_built_stage = -1
	var stage := state.stage()
	if stage != _built_stage:
		cat.apply_stage(stage)
		_built_stage = stage
	if state.collar != _built_collar:
		_built_collar = state.collar
		if state.collar != "":
			cat.model.set_collar(ItemDB.get_item(state.collar)["color"], true)
		else:
			cat.model.set_collar(Color.WHITE, false)


# ---------------------------------------------------------------- every frame
func _keyboard_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	return v.normalized()


func _process(delta: float) -> void:
	if state == null or cat == null:
		return
	var blocked := overlay != null or hud.panel_open
	var v := touch.move_vector
	var run := touch.running
	if v == Vector2.ZERO:
		v = _keyboard_vector()
		run = Input.is_key_pressed(KEY_SHIFT)
	if blocked or cat.is_busy():
		v = Vector2.ZERO
		run = false
	cat.move_world = (cam.right_flat() * v.x + cam.forward_flat() * -v.y)
	cat.wants_run = run
	state.tick(delta, cat.is_moving, cat.is_running, cat.is_sleeping)
	if _sleep_active and not cat.is_sleeping:
		_sleep_active = false
		state.finish_sleep()
		hud.toast("What a nice nap!")
	state.cat_position = cat.global_position

	_walked += Vector2(cat.global_position.x - _last_pos.x, cat.global_position.z - _last_pos.z).length() if _last_pos != Vector3.ZERO else 0.0
	_last_pos = cat.global_position
	current = find_current()
	update_guide(delta)
	_update_npcs(delta)
	var got: int = jungle.update(delta, cat.global_position) if inside_id == "" else 0
	if got > 0:
		state.add_coins(got)
		state.notify_event("coin_pickup", maxi(1, got / Jungle.COIN_VALUE))
		hud.toast("+%d coins!" % got, 1.2)
	if overlay == null and not hud.panel_open:
		hud.set_action(String(current.get("label", "")))
	_update_treasure()

	_map_timer -= delta
	if _map_timer <= 0.0:
		_map_timer = 0.15
		_update_minimap()
		for l in spot_labels:
			var lp := (l as Label3D).global_position
			(l as Label3D).visible = inside_id == "" and Vector2(lp.x - cat.global_position.x, lp.z - cat.global_position.z).length() < 26.0
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = 0.1
		hud.update_from(state)
	_autosave += delta
	if _autosave >= 20.0:
		_autosave = 0.0
		save_now()


func _update_treasure() -> void:
	if not treasure_active:
		hud.set_hint("")
		return
	var d := _flat_distance(cat.global_position, treasure_pos)
	hud.set_hint("Treasure: " + Treasure.hint_for(d))
	if treasure_mound:
		treasure_mound.visible = d < 9.0


func save_now() -> void:
	if state:
		if cat:
			state.cat_position = cat.global_position if inside_id == "" else outside_exit.get(inside_id, Vector3(0, 0, 14))
		state.save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_now()
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if overlay != null:
			return
		if hud.panel_open:
			hud.close_panel()
		else:
			open_menu()
