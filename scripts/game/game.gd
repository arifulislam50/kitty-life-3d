## Ties everything together: state, cat, camera, touch input, HUD, shops, market, mini games,
## missions and saving. Put this node next to the World node in main.tscn.
class_name Game
extends Node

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
	hud.bag_pressed.connect(open_bag)
	hud.missions_pressed.connect(open_missions)
	hud.menu_pressed.connect(open_menu)
	state.message.connect(func(t: String): hud.toast(t))
	state.mission_completed.connect(func(t: String): hud.toast(t, 3.5))
	state.stage_changed.connect(func(_s: int): _sync_cat_look())

	_build_interactables()
	hud.update_from(state)
	hud.toast("Welcome to Kitty Life! Drag on the left to walk.", 4.0)


# ---------------------------------------------------------------- interactions
func _add(id: String, node: Node3D, radius: float, label: String) -> void:
	if node:
		interactables.append({"id": id, "node": node, "radius": radius, "label": label})


func _build_interactables() -> void:
	var h := world.get_node("House")
	_add("feed", h.get_node("FoodBowlSpot"), 3.5, "Feed")
	_add("drink", h.get_node("WaterBowlSpot"), 3.5, "Give Water")
	_add("sleep", h.get_node("CatBedSpot"), 3.5, "Sleep")
	_add("play", h.get_node("ToyBoxSpot"), 3.5, "Play")
	_add("bath", h.get_node("BathSpot"), 3.5, "Bath")
	var t := world.get_node("Town")
	_add("shop_pet", t.get_node("PetShopDoor"), 5.0, "Enter Pet Shop")
	_add("shop_food", t.get_node("FoodShopDoor"), 5.0, "Enter Food Shop")
	_add("market", t.get_node("CatMarketDoor"), 5.0, "Enter Cat Market")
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
	match current["id"]:
		"feed": open_feed("food", "Feed your cat", "feed")
		"drink": open_feed("water", "Give water", "drink")
		"sleep": start_sleep()
		"play": play_toybox()
		"bath": take_bath()
		"shop_food": open_shop("Food Shop", ["food", "water"])
		"shop_pet": open_shop("Pet Shop", ["toy", "collar"])
		"market": open_market()
		"fish": start_fishing()
		"ball": start_ball_game()
		"treasure_start": start_treasure()
		"dig": dig_treasure()


func _spot_pos(id: String) -> Vector3:
	for it in interactables:
		if it["id"] == id:
			return (it["node"] as Node3D).global_position
	return cat.global_position


# ---------------------------------------------------------------- care actions
func open_feed(kind: String, title: String, _what: String) -> void:
	var spot := _spot_pos("feed" if kind == "food" else "drink")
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
	cat.global_position = _spot_pos("sleep") + Vector3(0, 0.35, 0)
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
		hud.toast("Fishing finished: +%d coins" % coins, 3.5)
		_close_overlay())
	_open_overlay(g)


func start_ball_game() -> void:
	var g := BallGame.new()
	g.finished.connect(func(score: int, caught: int):
		var coins := BallGame.coins_for(score)
		state.add_coins(coins)
		state.notify_event("ball_catch", caught)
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

	current = find_current()
	if overlay == null and not hud.panel_open:
		hud.set_action(String(current.get("label", "")))
	_update_treasure()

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
			state.cat_position = cat.global_position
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
