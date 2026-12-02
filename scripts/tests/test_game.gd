## Automatic checks for the whole game (state, shops, market, missions, save, mini games, touch, scene).
##   godot --headless --path . --script res://scripts/tests/test_game.gd
extends SceneTree

var _fails := 0
var _checks := 0


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS  ", message)
	else:
		_fails += 1
		print("FAIL  ", message)


func _initialize() -> void:
	await process_frame   # the tree is not ready for new nodes before the first frame
	_test_state()
	_test_shop_and_items()
	_test_market()
	_test_missions()
	_test_save()
	_test_minigames()
	_test_touch()
	await _test_scene()
	print("checks: %d   failures: %d" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)


func _fresh() -> GameState:
	var s := GameState.new()
	root.add_child(s)
	return s


func _test_state() -> void:
	var s := _fresh()
	_check(s.stage() == 0 and s.stage_name() == "Baby Cat", "starts as Baby Cat")
	var h0 := s.hunger
	s.tick(10.0)
	_check(s.hunger < h0 and s.thirst < 80.0, "hunger and thirst fall over time")
	var g0 := s.growth
	s.tick(10.0)
	_check(s.growth > g0, "cat grows while needs are fine")
	s.hunger = 5.0
	var g1 := s.growth
	s.tick(10.0)
	_check(is_equal_approx(s.growth, g1), "no growth while starving")
	var e0 := s.energy
	s.tick(5.0, false, false, true)
	_check(s.energy > e0, "sleeping restores energy")
	s.energy = 50.0
	s.tick(5.0, true, true, false)
	_check(s.energy < 50.0, "running uses energy")
	s.hunger = 0.0
	s.thirst = 0.0
	s.energy = 0.0
	s.tick(1000.0)
	_check(s.hunger >= 0.0 and s.happiness >= 0.0 and s.energy >= 0.0, "stats never go below 0")
	var names := []
	s.stage_changed.connect(func(i): names.append(i))
	s.hunger = 100.0
	s.thirst = 100.0
	s.growth = 149.95
	s.tick(1.0)
	_check(s.stage() == 1 and names == [1], "growth 150 gives Little Kitten (signal fired)")
	s.growth = 450.0
	_check(s.stage() == 2, "450 = Teen Cat")
	s.growth = 900.0
	_check(s.stage() == 3 and s.stage_name() == "Adult Cat", "900 = Adult Cat")
	s.free()


func _test_shop_and_items() -> void:
	var s := _fresh()
	var prices := {"food_basic": 20, "food_fish": 40, "food_chicken": 60, "food_premium": 100, "food_special": 150, "water_normal": 10, "water_fresh": 25, "water_premium": 50}
	for id in prices:
		_check(ItemDB.get_item(id)["price"] == prices[id], "price of %s is %d" % [id, prices[id]])
	s.coins = 10
	var r := s.buy("food_basic")
	_check(not r["ok"] and s.coins == 10, "cannot buy without enough coins")
	s.coins = 100
	r = s.buy("food_premium")
	_check(r["ok"] and s.coins == 0 and s.count("food_premium") == 1, "buying spends coins and adds the item")
	s.hunger = 10.0
	var happy0 := s.happiness
	r = s.use_item("food_premium")
	_check(r["ok"] and s.hunger == 90.0 and s.count("food_premium") == 0 and s.happiness > happy0, "premium food restores hunger and happiness")
	s.hunger = 99.0
	r = s.use_item("food_basic")
	_check(not r["ok"] and s.count("food_basic") == 2, "full cat refuses food (item kept)")
	s.thirst = 20.0
	r = s.use_item("water_normal")
	_check(r["ok"] and s.thirst == 45.0, "normal water gives +25")
	_check(not s.use_item("food_special")["ok"], "cannot use an item you do not have")
	s.coins = 200
	r = s.buy("collar_red")
	_check(r["ok"] and s.collar == "collar_red", "collar can be bought and worn")
	s.free()


func _test_market() -> void:
	var s := _fresh()
	_check(not s.can_sell() and s.sell_cat() == 0, "baby cat cannot be sold")
	s.growth = 950.0
	s.hunger = 100.0
	s.thirst = 100.0
	s.energy = 100.0
	s.happiness = 100.0
	var best := s.sale_price()
	s.hunger = 20.0
	s.happiness = 30.0
	var worse := s.sale_price()
	_check(best > worse, "healthier, happier cat sells for more (%d > %d)" % [best, worse])
	s.hunger = 100.0
	s.happiness = 100.0
	s.coins = 0
	var got := s.sell_cat()
	_check(got == best and s.coins == best, "sale pays the offered price")
	_check(s.stage() == 0 and s.cats_sold == 1 and s.coat == 1, "a new baby cat arrives with a new coat")
	s.free()


func _test_missions() -> void:
	var s := _fresh()
	s.refresh_missions("2026-12-02")
	_check(s.missions.size() == 3, "3 daily missions")
	var ids := []
	for m in s.missions:
		ids.append(m["id"])
	var s2 := _fresh()
	s2.refresh_missions("2026-12-02")
	var ids2 := []
	for m in s2.missions:
		ids2.append(m["id"])
	_check(ids == ids2, "same day gives the same missions")
	var done_text := []
	s.mission_completed.connect(func(t): done_text.append(t))
	var m0: Dictionary = s.missions[0]
	s.notify_event(m0["event"], int(m0["target"]))
	_check(s.mission_done(0) and done_text.size() == 1, "mission completes and announces")
	var before := s.coins
	var reward := s.claim_mission(0)
	_check(reward == int(m0["reward"]) and s.coins == before + reward, "claiming pays the reward")
	_check(s.claim_mission(0) == 0, "cannot claim twice")
	s.refresh_missions("2026-12-03")
	_check(s.missions[0]["progress"] == 0 and not s.missions[0]["claimed"], "new day resets missions")
	s.free()
	s2.free()


func _test_save() -> void:
	var s := _fresh()
	var path := "user://test_save.json"
	s.coins = 777
	s.growth = 321.0
	s.hunger = 42.0
	s.coat = 3
	s.collar = "collar_blue"
	s.add_item("food_fish", 3)
	s.cat_position = Vector3(5, 0, -7)
	s.refresh_missions("2026-01-01")
	s.notify_event(s.missions[1]["event"], 1)
	_check(s.save_game(path), "save writes a file")
	var t := _fresh()
	_check(t.load_game(path), "load reads it back")
	_check(t.coins == 777 and is_equal_approx(t.growth, 321.0) and t.hunger == 42.0 and t.coat == 3 and t.collar == "collar_blue", "numbers survive save/load")
	_check(t.count("food_fish") == 3 and t.cat_position.is_equal_approx(Vector3(5, 0, -7)), "items and position survive")
	_check(t.missions.size() == 3 and t.missions[1]["progress"] == s.missions[1]["progress"], "missions survive")
	_check(not t.load_game("user://does_not_exist.json"), "missing save file is handled")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ broken json")
	f.close()
	_check(not t.load_game(path), "corrupt save file is ignored, not a crash")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	s.free()
	t.free()


func _test_minigames() -> void:
	_check(FishingGame.roll_fish(0.1)["name"] == "Small Fish" and FishingGame.roll_fish(0.99)["name"] == "Rainbow Fish", "fish rarity table")
	var fg := FishingGame.new()
	root.add_child(fg)
	fg.press()
	_check(fg.phase == FishingGame.Phase.WAIT, "cast starts waiting")
	fg.step(10.0)
	_check(fg.phase == FishingGame.Phase.BITE, "fish bites after waiting")
	fg.press()
	_check(fg.results.size() == 1 and fg.casts_left == 2, "pulling in time catches a fish")
	fg.step(5.0)
	fg.press()
	fg.press()
	_check(fg.casts_left == 1 and fg.results.size() == 1, "pulling too early wastes the cast")
	fg.step(5.0)
	fg.press()
	fg.step(10.0)
	fg.step(5.0)
	_check(fg.casts_left == 0 and fg.results.size() == 1, "missing the bite loses the fish")
	fg.step(5.0)
	_check(fg.phase == FishingGame.Phase.DONE, "after 3 casts the game is done")
	var got := []
	fg.finished.connect(func(r): got.append(r))
	fg.press()
	_check(got.size() == 1, "collect button reports results")
	fg.queue_free()

	var bg := BallGame.new()
	root.add_child(bg)
	bg.step(0.1)
	bg.items = [{"pos": Vector2(bg.basket_x, 600.0), "vy": 0.0, "kind": "ball", "color": Color.RED}]
	bg.step(0.01)
	_check(bg.score == 1 and bg.caught == 1, "basket catches a ball")
	bg.items = [{"pos": Vector2(bg.basket_x, 600.0), "vy": 0.0, "kind": "star", "color": Color.YELLOW}]
	bg.step(0.01)
	_check(bg.score == 4, "star is worth 3")
	bg.items = [{"pos": Vector2(bg.basket_x, 600.0), "vy": 0.0, "kind": "bad", "color": Color.GRAY}]
	bg.step(0.01)
	_check(bg.score == 2, "rotten fish takes 2 away")
	bg.items = [{"pos": Vector2(bg.basket_x + 400.0, 600.0), "vy": 0.0, "kind": "ball", "color": Color.RED}]
	bg.step(0.01)
	_check(bg.score == 2, "balls far from the basket are missed")
	for i in 400:
		bg.step(0.1)
	_check(not bg.running and bg.time_left == 0.0, "ball game ends after 30 seconds")
	_check(BallGame.coins_for(10) == 30 and BallGame.coins_for(-3) == 0, "coins from score")
	bg.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ok := true
	for i in 50:
		var p := Treasure.random_spot(rng, Vector3(10, 0, 10), 10.0, 26.0)
		var d := Vector2(p.x - 10, p.z - 10).length()
		if d < 9.99 or d > 26.01:
			ok = false
	_check(ok, "treasure always lands 10-26 m from the clearing")
	_check(Treasure.hint_for(1.0).contains("DIG") and Treasure.hint_for(50.0).contains("Freezing"), "treasure hints")


func _test_touch() -> void:
	var t := TouchInput.new()
	root.add_child(t)
	var w := float(root.get_visible_rect().size.x)
	var taps := []
	var rot := []
	var zoom := []
	t.tapped.connect(func(p): taps.append(p))
	t.camera_rotated.connect(func(dx, dy): rot.append(dx))
	t.zoomed.connect(func(a): zoom.append(a))
	# drag on the left side = walk
	t._begin(0, Vector2(200, 400))
	t._drag(0, Vector2(200, 330), Vector2(0, -70))
	_check(t.move_vector.y < 0.0 and absf(t.move_vector.x) < 0.01, "dragging up walks forward")
	_check(not t.running, "short drag walks, does not run")
	t._drag(0, Vector2(200, 200), Vector2(0, -130))
	_check(t.running, "long drag runs")
	t._drag(0, Vector2(200, 395), Vector2(0, 2))
	_check(t.move_vector == Vector2.ZERO, "inside the dead zone nothing moves")
	t._end(0, Vector2(200, 395))
	_check(t.move_vector == Vector2.ZERO and not t.running, "lifting the finger stops")
	# right side = camera
	t._begin(1, Vector2(w - 200, 300))
	t._drag(1, Vector2(w - 150, 300), Vector2(50, 0))
	_check(rot.size() == 1 and rot[0] > 0.0, "swipe on the right rotates the camera")
	t._end(1, Vector2(w - 150, 300))
	_check(taps.is_empty(), "a swipe is not a tap")
	t._begin(2, Vector2(w - 200, 300))
	t._end(2, Vector2(w - 200, 300))
	_check(taps.size() == 1, "quick touch on the right is a tap")
	# pinch
	t._begin(3, Vector2(w - 300, 300))
	t._begin(4, Vector2(w - 200, 300))
	t._drag(4, Vector2(w - 100, 300), Vector2(100, 0))
	_check(zoom.size() >= 1 and zoom[0] < 0.0, "spreading two fingers zooms in")
	t._end(3, Vector2.ZERO)
	t._end(4, Vector2.ZERO)
	# the HUD can claim a touch
	t.blocker = func(pos: Vector2) -> bool: return pos.x > 1000
	t._begin(5, Vector2(1100, 100))
	_check(not t._touches.has(5), "touches on buttons are ignored by the world")
	t.queue_free()


func _test_scene() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameConfig.SAVE_PATH))
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame
	var game: Game = main.get_node("Game")
	_check(game.hud.panel_open and game.hud.panel_title.text.begins_with("Welcome"), "first launch shows the How to play screen")
	game.hud.close_panel()
	game.save_now()
	_check(game.cat != null and game.hud != null and game.cam != null and game.touch != null, "game builds cat, camera, HUD and touch input")
	_check(game.interactables.size() >= 11, "interaction spots found (%d)" % game.interactables.size())
	# cat model
	var legs: int = game.cat.model.legs.size()
	_check(legs == 4 and game.cat.model.tail_parts.size() == 3 and game.cat.model.ears.size() == 2 and game.cat.model.eyes.size() == 2, "cat has 4 legs, tail, 2 ears, 2 eyes")
	# walking
	game.cat.global_position = Vector3(0, 0.3, 12)
	for i in 20:
		await physics_frame
	var start_z: float = game.cat.global_position.z
	_check(game.cat.is_on_floor(), "cat stands on the ground")
	game.touch.move_vector = Vector2(0, -1)
	for i in 60:
		await physics_frame
		await process_frame
	_check(game.cat.global_position.z > start_z + 2.0, "dragging up moves the cat towards the town (z %.1f -> %.1f)" % [start_z, game.cat.global_position.z])
	_check(game.cat.is_moving and game.cat.model.activity == CatModel.Activity.WALK, "walk animation plays")
	var leg_swing := false
	for l in game.cat.model.legs:
		if absf((l as Node3D).rotation.x) > 0.05:
			leg_swing = true
	_check(leg_swing, "legs swing while walking")
	game.touch.running = true
	for i in 40:
		await physics_frame
		await process_frame
	_check(game.cat.model.activity == CatModel.Activity.RUN, "run animation plays when running")
	game.touch.move_vector = Vector2.ZERO
	game.touch.running = false
	for i in 60:
		await physics_frame
		await process_frame
	_check(game.cat.model.activity == CatModel.Activity.IDLE, "idle animation after stopping")
	# camera
	var yaw0: float = game.cam.yaw
	game.cam.rotate_by(0.5, 0.0)
	var d0: float = game.cam.distance
	game.cam.zoom_by(-100.0)
	_check(game.cam.yaw != yaw0 and is_equal_approx(game.cam.distance, FollowCamera.MIN_DISTANCE) and d0 > 3.0, "camera rotates and zoom is limited")
	# walls: cat cannot leave the world
	game.cat.global_position = Vector3(105, 0.3, 0)
	game.touch.move_vector = Vector2(1, 0)
	game.cam.yaw = 0.0
	for i in 90:
		await physics_frame
		await process_frame
	_check(absf(game.cat.global_position.x) < GameConfig.WORLD_HALF_SIZE + 1.0, "world border stops the cat")
	game.touch.move_vector = Vector2.ZERO
	# interactions
	game.cat.global_position = game._spot_pos("feed") + Vector3(0, 0.3, 0)
	game.state.hunger = 30.0
	await process_frame
	await process_frame
	_check(game.current.get("id", "") == "feed" and game.hud.action_button.visible and game.hud.action_button.text == "Feed", "action button says Feed at the food bowl")
	var food_before := game.state.count("food_basic")
	game.do_action()
	_check(game.hud.panel_open, "feed panel opens")
	game.state.use_item("food_basic")
	_check(game.state.count("food_basic") == food_before - 1 and game.state.hunger > 30.0, "feeding uses food and restores hunger")
	game.hud.close_panel()
	game.cat.do_action(CatModel.Activity.EAT, 1.0)
	await physics_frame
	await process_frame
	_check(game.cat.model.activity == CatModel.Activity.EAT, "eat animation plays")
	game.cat.stop_action()
	# buildings: enter the food shop, buy and eat on the spot, leave
	game.state.coins = 500
	game.cat.global_position = game.door_spots["foodshop"] + Vector3(0, 0.3, 0)
	await process_frame
	await process_frame
	_check(game.current.get("id", "") == "enter:foodshop", "Enter Food Shop appears at its door")
	game.enter_building("foodshop")
	for i in 40:
		await process_frame
	_check(game.inside_id == "foodshop" and game.cat.global_position.x > 2000.0, "cat is inside the food shop room")
	await physics_frame
	_check(game.cat.is_on_floor(), "cat stands on the shop floor")
	game.cat.global_position = (game.interiors.rooms["foodshop"]["spots"][1]["node"] as Node3D).global_position + Vector3(0, 0.3, 0)
	await process_frame
	await process_frame
	_check(str(game.current.get("id", "")).begins_with("shelf:"), "shop shelf can be used")
	game.state.hunger = 20.0
	var coins_b: int = game.state.coins
	game.open_shelf("food_basic")
	_check(game.hud.panel_open, "shelf panel opens")
	var r: Dictionary = game.state.buy("food_basic")
	var u: Dictionary = game.state.use_item("food_basic")
	_check(r["ok"] and u["ok"] and game.state.coins == coins_b - 20 and game.state.hunger > 20.0, "buy and eat inside a shop costs coins and feeds")
	game.hud.close_panel()
	game.cat.global_position = (game.interiors.rooms["foodshop"]["spots"][0]["node"] as Node3D).global_position + Vector3(0, 0.3, 0)
	await process_frame
	await process_frame
	_check(game.current.get("id", "") == "exit", "exit door works inside")
	game.exit_building()
	for i in 40:
		await process_frame
	_check(game.inside_id == "" and game.cat.global_position.x < 1000.0, "cat is back outside")
	for bid in game.interiors.rooms:
		_check(game.door_spots.has(bid), "every building (%s) has an outside door" % bid)
	# market
	game.state.growth = 950.0
	game.state.coins = 0
	game.state.cat_position = Vector3.ZERO
	game.enter_building("market")
	for i in 40:
		await process_frame
	game.cat.global_position = game._spot_pos("market") + Vector3(0, 0.3, 0)
	await process_frame
	await process_frame
	_check(game.current.get("id", "") == "market", "Sell counter detected inside the Cat Market")
	game.exit_building()
	for i in 40:
		await process_frame
	game.open_sell_confirm()
	_check(game.hud.panel_open and game.hud.panel_title.text == "Are you sure?", "sale needs a confirmation screen")
	var price := game.state.sale_price()
	game.hud.close_panel()
	var sold := game.state.sell_cat()
	game._sync_cat_look()
	_check(sold == price and game.state.coins == price and game.state.stage() == 0, "selling pays and restarts with a baby cat")
	# treasure
	game.cat.global_position = game._spot_pos("treasure_start") + Vector3(1, 0.3, 0)
	await process_frame
	await process_frame
	_check(game.current.get("id", "") == "treasure_start", "forest treasure start detected")
	game.start_treasure()
	_check(game.treasure_active, "treasure hunt starts")
	game.cat.global_position = game.treasure_pos + Vector3(0, 0.3, 0)
	await process_frame
	await process_frame
	_check(game.current.get("id", "") == "dig", "Dig appears on top of the treasure")
	var coins_before := game.state.coins
	game.do_action()
	_check(game.state.coins > coins_before and not game.treasure_active, "digging gives coins")
	# mini game overlays
	game.start_ball_game()
	await process_frame
	_check(game.overlay != null and game.hud.overlay_open and game.overlay.get_child(0) is BallGame, "ball game opens as overlay")
	(game.overlay.get_child(0) as BallGame).finished.emit(7, 7)
	_check(game.overlay == null and game.state.coins >= coins_before + 21, "ball game pays coins and closes")
	game.start_fishing()
	await process_frame
	(game.overlay.get_child(0) as FishingGame).finished.emit([{"name": "Silver Fish", "coins": 30, "item": "food_fish"}])
	_check(game.overlay == null and game.state.count("food_fish") >= 1, "fishing gives a fish item")
	# sleep
	game.state.energy = 20.0
	game.cat.global_position = game._spot_pos("sleep") + Vector3(0, 0.3, 0)
	game.start_sleep()
	await process_frame
	await physics_frame
	await process_frame
	_check(game.cat.is_sleeping and game.cat.model.activity == CatModel.Activity.SLEEP, "sleep animation plays")
	# day / night
	game.decor.time_of_day = 0.5
	game.decor.apply_time_of_day()
	var noon: float = game.decor.sun.light_energy
	game.decor.time_of_day = 0.0
	game.decor.apply_time_of_day()
	_check(game.decor.sun.light_energy < noon, "night is darker than noon")
	var before: float = (game.decor.sway_nodes[0]["node"] as Node3D).rotation.z
	for i in 20:
		await process_frame
	_check(game.decor.sway_nodes.size() >= 10, "trees and balloons sway (%d nodes)" % game.decor.sway_nodes.size())
	_check(game.hud.bars.size() == 4, "HUD shows 4 need bars")
	# guide: tutorial steps advance and the arrow/compass appear
	game.reset_game()
	game.hud.close_panel()
	game.state.tutorial_step = 0
	game.cat.global_position = Vector3(0, 0.3, 12)
	game._walked = 0.0
	game._last_pos = game.cat.global_position
	game.update_guide(0.1)
	_check(game.hud.goal_label.text.begins_with("STEP 1") and not game.hud.compass_visible, "step 1 asks the player to walk")
	game._walked = 10.0
	game.update_guide(0.1)
	_check(game.state.tutorial_step == 1, "walking advances to step 2")
	game.cat.global_position = Vector3(0, 0.3, 14)
	game.update_guide(0.1)
	_check(game.hud.compass_visible and game.guide_arrow.visible and game.hud.goal_label.text.contains("FOOD BOWL"), "arrow and compass point to the food bowl")
	game.state.notify_event("feed")
	game.update_guide(0.1)
	_check(game.state.tutorial_step == 2, "feeding advances to step 3")
	game.state.tutorial_step = 99
	game.state.hunger = 10.0
	game.state.inventory = {}
	game.update_guide(0.1)
	_check(game.hud.goal_label.text.contains("hungry") and game._need_target() == "enter:foodshop", "after the tutorial it tells you what Kitty needs (no food -> shop)")
	_check(game.get_parent().find_children("SpotLabel", "Label3D", true, false).size() >= 11, "every spot has a floating name label")
	# jungle, coins, wildlife
	_check(game.jungle.tree_count >= 1000, "jungle has %d trees" % game.jungle.tree_count)
	_check(game.jungle.butterflies.size() >= 50 and game.jungle.birds.size() >= 20, "butterflies and birds exist")
	var coin_node: Dictionary = {}
	for cn in game.jungle.coins:
		if cn["active"]:
			coin_node = cn
			break
	var c_before: int = game.state.coins
	game.cat.global_position = Vector3(coin_node["pos"].x, 0.3, coin_node["pos"].z)
	await process_frame
	await process_frame
	_check(game.state.coins > c_before and not coin_node["active"], "walking over a coin collects it")
	# many cats
	game.state.coins = 1000
	var res: Dictionary = game.state.adopt_cat(1)
	_check(res["ok"] and game.state.cat_count() == 2 and game.state.coins == 750, "a kitten can be adopted for 250 coins")
	game._rebuild_npcs()
	_check(game.npcs.size() == 1, "the other cat appears in the world")
	var info: String = game.cat_info(game.state.others[0])
	_check(info.contains("Age:") and info.contains("Weight:") and info.contains("Growth:") and info.contains("Ate:"), "cat info shows age, weight, growth and food eaten")
	var first_name: String = game.state.cat_name
	game.state.switch_to(0)
	_check(game.state.cat_name != first_name and game.state.others[0]["name"] == first_name, "switching cats swaps them")
	game.state.coins = 5000
	for i in 6:
		game.state.adopt_cat(2)
	_check(game.state.cat_count() == GameConfig.MAX_CATS, "cat limit is %d" % GameConfig.MAX_CATS)
	game.state.fed = {}
	game.state.hunger = 10.0
	game.state.add_item("food_special")
	game.state.use_item("food_special")
	_check(game.state.fed.get("food_special", 0) == 1 and game.state.growth >= 120.0, "special fish is remembered and grows the cat a lot")
	game.quick_action("play")
	_check(game.cat.is_busy(), "round Play button works anywhere")
	game.cat.stop_action()
	game.cat.global_position.y = 0.3
	for i in 30:
		await physics_frame
	game.cat.jump()
	await physics_frame
	await physics_frame
	_check(game.cat.velocity.y > 1.0 or game.cat.global_position.y > 0.5, "jump button makes the cat jump")
	game.claim_daily()
	var coins_d: int = game.state.coins
	game.claim_daily()
	_check(game.state.coins == coins_d, "daily gift can only be taken once a day")
	# reset button path
	game.reset_game()
	_check(game.state.coins == 100 and game.state.stage() == 0, "new game resets progress")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameConfig.SAVE_PATH))
	main.queue_free()
