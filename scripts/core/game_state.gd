## The "brain" of the game: cat needs, growth, coins, inventory, missions and saving.
## It has NO 3D or UI code, so it can be tested without a screen (see scripts/tests).
class_name GameState
extends Node

signal changed                      # anything visible changed (HUD refreshes)
signal message(text: String)        # short text to show to the player
signal stage_changed(stage: int)
signal mission_completed(text: String)

const MISSION_POOL := [
	{"id": "feed3", "text": "Feed your cat 3 times", "event": "feed", "target": 3, "reward": 50},
	{"id": "drink2", "text": "Give water 2 times", "event": "drink", "target": 2, "reward": 30},
	{"id": "ball10", "text": "Catch 10 balls in Ball Catching", "event": "ball_catch", "target": 10, "reward": 40},
	{"id": "fish2", "text": "Catch 2 fish", "event": "fish", "target": 2, "reward": 60},
	{"id": "treasure1", "text": "Find 1 treasure", "event": "treasure", "target": 1, "reward": 80},
	{"id": "sleep1", "text": "Let your cat sleep once", "event": "sleep", "target": 1, "reward": 30},
	{"id": "play2", "text": "Play with the toy box 2 times", "event": "play", "target": 2, "reward": 40},
	{"id": "coins10", "text": "Collect 10 gold coins in the world", "event": "coin_pickup", "target": 10, "reward": 40},
	{"id": "buy1", "text": "Buy something in a shop", "event": "buy", "target": 1, "reward": 20},
]

var hunger := 80.0
var thirst := 80.0
var energy := 90.0
var happiness := 80.0
var coins := 100
var inventory: Dictionary = {"food_basic": 2, "water_normal": 2}
var growth := 0.0
var coat := 0
var collar := ""
var cat_name := "Kitty"
var cats_sold := 0
var play_seconds := 0.0
var cat_position := Vector3(0, 0, 10)
var mission_date := ""
var missions: Array = []        # [{id,text,event,target,reward,progress,claimed}]
var last_stage := 0
var totals: Dictionary = {}     # how many times each event happened (feed, drink, buy ...), used by the guide
var tutorial_step := 0
var daily_date := ""
var age_seconds := 0.0           # how old the active cat is
var fed: Dictionary = {}         # item id -> times the active cat ate it
var others: Array = []           # the other cats you own: dictionaries with the same fields

# how fast things change (points per second)
const HUNGER_RATE := 0.30
const THIRST_RATE := 0.36
const ENERGY_RATE := 0.05
const RUN_ENERGY_RATE := 0.12
const HAPPY_RATE := 0.04


# ---------------------------------------------------------------- stats over time
## Call every frame. `moving`: walking, `running`: running, `sleeping`: cat is in bed.
func tick(delta: float, moving: bool = false, running: bool = false, sleeping: bool = false) -> void:
	play_seconds += delta
	hunger = clampf(hunger - HUNGER_RATE * delta, 0.0, 100.0)
	thirst = clampf(thirst - THIRST_RATE * delta, 0.0, 100.0)
	if sleeping:
		energy = clampf(energy + 7.0 * delta, 0.0, 100.0)
	elif running:
		energy = clampf(energy - RUN_ENERGY_RATE * delta, 0.0, 100.0)
	elif moving:
		energy = clampf(energy - ENERGY_RATE * 1.5 * delta, 0.0, 100.0)
	else:
		energy = clampf(energy - ENERGY_RATE * 0.5 * delta, 0.0, 100.0)
	# happiness falls faster when the cat is hungry, thirsty or tired
	var unhappy := 0.0
	for v in [hunger, thirst, energy]:
		if v < 25.0:
			unhappy += 0.08
	happiness = clampf(happiness - (HAPPY_RATE + unhappy) * delta, 0.0, 100.0)
	# the cat only grows while its basic needs are fine
	age_seconds += delta
	if hunger > 20.0 and thirst > 20.0:
		growth += delta * 0.08      # a tiny bit by itself; real growth comes from food
	tick_others(delta)
	var s := stage()
	if s != last_stage:
		last_stage = s
		stage_changed.emit(s)
		message.emit("Your cat grew into a %s!" % GameConfig.STAGE_NAMES[s])
	changed.emit()


func stage() -> int:
	return stage_for(growth)


static func stage_for(g: float) -> int:
	var s := 0
	for i in GameConfig.STAGE_THRESHOLDS.size():
		if g >= GameConfig.STAGE_THRESHOLDS[i]:
			s = i
	return s


func growth_fraction() -> float:
	return clampf(growth / float(GameConfig.STAGE_THRESHOLDS[3]), 0.0, 1.0)


func weight_kg() -> float:
	return snappedf(lerpf(0.3, 4.5, growth_fraction()), 0.1)


func length_cm() -> int:
	return int(lerpf(18.0, 55.0, growth_fraction()))


func age_days() -> float:
	return snappedf(age_seconds / GameConfig.DAY_SECONDS_FOR_AGE, 0.1)


## Growth points still needed for the next stage (0 when fully grown).
func points_to_next() -> int:
	var st := stage()
	if st >= 3:
		return 0
	return int(ceil(float(GameConfig.STAGE_THRESHOLDS[st + 1]) - growth))


func stage_name() -> String:
	return GameConfig.STAGE_NAMES[stage()]


## 0..1 progress towards the next growth stage (1.0 when fully grown).
func stage_progress() -> float:
	var st := stage()
	if st >= 3:
		return 1.0
	var a: float = GameConfig.STAGE_THRESHOLDS[st]
	var b: float = GameConfig.STAGE_THRESHOLDS[st + 1]
	return clampf((growth - a) / (b - a), 0.0, 1.0)


func health() -> float:
	return (hunger + thirst + energy) / 3.0


# ---------------------------------------------------------------- coins and items
func add_coins(n: int) -> void:
	coins = maxi(0, coins + n)
	changed.emit()


func spend_coins(n: int) -> bool:
	if n > coins:
		return false
	coins -= n
	changed.emit()
	return true


func count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


## How many items of one kind (food / water / toy) the player owns.
func count_kind(kind: String) -> int:
	var n := 0
	for id in inventory:
		if ItemDB.get_item(id).get("kind", "") == kind:
			n += int(inventory[id])
	return n


func add_item(item_id: String, n: int = 1) -> void:
	inventory[item_id] = count(item_id) + n
	changed.emit()


func remove_item(item_id: String, n: int = 1) -> bool:
	if count(item_id) < n:
		return false
	inventory[item_id] = count(item_id) - n
	if inventory[item_id] <= 0:
		inventory.erase(item_id)
	changed.emit()
	return true


## Buy an item from a shop. Returns {"ok": bool, "msg": String}.
func buy(item_id: String) -> Dictionary:
	var item := ItemDB.get_item(item_id)
	if item.is_empty():
		return {"ok": false, "msg": "Unknown item"}
	var price: int = item["price"]
	if coins < price:
		return {"ok": false, "msg": "Not enough coins! You need %d." % price}
	if item["kind"] == "collar":
		if collar == item_id:
			return {"ok": false, "msg": "Your cat already wears this."}
		spend_coins(price)
		collar = item_id
		happiness = clampf(happiness + float(item["happy"]), 0.0, 100.0)
		notify_event("buy")
		return {"ok": true, "msg": "%s bought! Looks great!" % item["name"]}
	spend_coins(price)
	add_item(item_id)
	notify_event("buy")
	return {"ok": true, "msg": "Bought %s" % item["name"]}


## Give an owned food / water / toy item to the cat.
func use_item(item_id: String) -> Dictionary:
	var item := ItemDB.get_item(item_id)
	if item.is_empty() or count(item_id) <= 0:
		return {"ok": false, "msg": "You don't have that."}
	match item["kind"]:
		"food":
			if hunger >= 97.0:
				return {"ok": false, "msg": "Your cat is not hungry."}
			hunger = clampf(hunger + float(item["hunger"]), 0.0, 100.0)
			notify_event("feed")
		"water":
			if thirst >= 97.0:
				return {"ok": false, "msg": "Your cat is not thirsty."}
			thirst = clampf(thirst + float(item["thirst"]), 0.0, 100.0)
			notify_event("drink")
		"toy":
			notify_event("play")
		_:
			return {"ok": false, "msg": "You can't use that here."}
	happiness = clampf(happiness + float(item.get("happy", 0.0)), 0.0, 100.0)
	growth += float(item.get("growth", 0.0))
	if item["kind"] != "toy":
		fed[item_id] = int(fed.get(item_id, 0)) + 1
	remove_item(item_id)
	changed.emit()
	return {"ok": true, "msg": "Yum! %s used." % item["name"]}


func play_with_toybox() -> void:
	happiness = clampf(happiness + 15.0, 0.0, 100.0)
	energy = clampf(energy - 4.0, 0.0, 100.0)
	notify_event("play")
	changed.emit()


func bath() -> void:
	happiness = clampf(happiness + 10.0, 0.0, 100.0)
	changed.emit()


func finish_sleep() -> void:
	happiness = clampf(happiness + 5.0, 0.0, 100.0)
	notify_event("sleep")
	changed.emit()


# ---------------------------------------------------------------- cat market
func can_sell() -> bool:
	return stage() >= 3


## Price depends on health, happiness and growth (as the design asks).
func sale_price() -> int:
	var growth_bonus: float = clampf(growth - GameConfig.STAGE_THRESHOLDS[3], 0.0, 1800.0) / 18.0
	return int(round(200.0 + health() * 4.0 + happiness * 3.0 + growth_bonus))


## Sells the adult cat and starts a brand-new baby cat. Returns the price (0 if not allowed).
func sell_cat() -> int:
	if not can_sell():
		return 0
	var price := sale_price()
	add_coins(price)
	cats_sold += 1
	if others.size() > 0:
		load_cat(others.pop_front())
		last_stage = stage()
		stage_changed.emit(stage())
		changed.emit()
		return price
	age_seconds = 0.0
	fed = {}
	growth = 0.0
	last_stage = 0
	hunger = 80.0
	thirst = 80.0
	energy = 90.0
	happiness = 80.0
	coat = cats_sold % GameConfig.COAT_COLORS.size()
	collar = ""
	stage_changed.emit(0)
	changed.emit()
	return price


# ---------------------------------------------------------------- daily missions
## Builds today's 3 missions. The same date always gives the same missions.
func refresh_missions(date_string: String) -> void:
	if date_string == mission_date and missions.size() > 0:
		return
	mission_date = date_string
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(date_string)
	var pool := MISSION_POOL.duplicate()
	missions = []
	for i in 3:
		var idx := rng.randi_range(0, pool.size() - 1)
		var m: Dictionary = (pool[idx] as Dictionary).duplicate()
		m["progress"] = 0
		m["claimed"] = false
		missions.append(m)
		pool.remove_at(idx)
	changed.emit()


func notify_event(event_name: String, amount: int = 1) -> void:
	totals[event_name] = int(totals.get(event_name, 0)) + amount
	for m in missions:
		if m["event"] == event_name and not m["claimed"]:
			var before: int = m["progress"]
			m["progress"] = mini(int(m["target"]), before + amount)
			if before < int(m["target"]) and m["progress"] >= int(m["target"]):
				mission_completed.emit("Mission done: %s" % m["text"])


func mission_done(i: int) -> bool:
	return int(missions[i]["progress"]) >= int(missions[i]["target"])


func claim_mission(i: int) -> int:
	if i < 0 or i >= missions.size() or missions[i]["claimed"] or not mission_done(i):
		return 0
	missions[i]["claimed"] = true
	var reward: int = missions[i]["reward"]
	add_coins(reward)
	return reward


# ---------------------------------------------------------------- many cats
func cat_snapshot() -> Dictionary:
	return {"name": cat_name, "coat": coat, "collar": collar, "growth": growth, "age": age_seconds, "fed": fed.duplicate(),
		"hunger": hunger, "thirst": thirst, "energy": energy, "happiness": happiness}


func load_cat(d: Dictionary) -> void:
	cat_name = str(d.get("name", "Kitty"))
	coat = int(d.get("coat", 0)) % GameConfig.COAT_COLORS.size()
	collar = str(d.get("collar", ""))
	growth = float(d.get("growth", 0.0))
	age_seconds = float(d.get("age", 0.0))
	fed = {}
	var f: Dictionary = d.get("fed", {})
	for k in f:
		fed[str(k)] = int(f[k])
	hunger = float(d.get("hunger", 80.0))
	thirst = float(d.get("thirst", 80.0))
	energy = float(d.get("energy", 90.0))
	happiness = float(d.get("happiness", 80.0))


func cat_count() -> int:
	return 1 + others.size()


## Buys a new baby cat. Returns {"ok", "msg"}.
func adopt_cat(coat_index: int, price: int = GameConfig.ADOPT_PRICE) -> Dictionary:
	if cat_count() >= GameConfig.MAX_CATS:
		return {"ok": false, "msg": "You already have %d cats. That is the maximum." % GameConfig.MAX_CATS}
	if coins < price:
		return {"ok": false, "msg": "Not enough coins! A kitten costs %d." % price}
	spend_coins(price)
	var nm: String = GameConfig.CAT_NAMES[(cats_sold * 3 + cat_count() * 5 + coat_index) % GameConfig.CAT_NAMES.size()]
	others.append({"name": nm, "coat": coat_index, "collar": "", "growth": 0.0, "age": 0.0, "fed": {}, "hunger": 80.0, "thirst": 80.0, "energy": 90.0, "happiness": 90.0})
	changed.emit()
	return {"ok": true, "msg": "Welcome %s! A new baby cat joined your family." % nm}


## Make the other cat number `i` (0-based in `others`) the one you play with.
func switch_to(i: int) -> void:
	if i < 0 or i >= others.size():
		return
	var old := cat_snapshot()
	load_cat(others[i])
	others[i] = old
	last_stage = stage()
	changed.emit()


## The cats you are not playing with get hungry too, but more slowly.
func tick_others(delta: float) -> void:
	for o in others:
		o["hunger"] = clampf(float(o["hunger"]) - HUNGER_RATE * 0.4 * delta, 0.0, 100.0)
		o["thirst"] = clampf(float(o["thirst"]) - THIRST_RATE * 0.4 * delta, 0.0, 100.0)
		o["age"] = float(o["age"]) + delta
		if float(o["hunger"]) > 20.0 and float(o["thirst"]) > 20.0:
			o["growth"] = float(o["growth"]) + delta * 0.04
		if float(o["hunger"]) < 25.0 or float(o["thirst"]) < 25.0:
			o["happiness"] = clampf(float(o["happiness"]) - 0.06 * delta, 0.0, 100.0)


# ---------------------------------------------------------------- saving
func to_dict() -> Dictionary:
	return {
		"version": 1, "hunger": hunger, "thirst": thirst, "energy": energy, "happiness": happiness,
		"coins": coins, "inventory": inventory, "growth": growth, "coat": coat, "collar": collar,
		"cat_name": cat_name, "cats_sold": cats_sold, "play_seconds": play_seconds,
		"pos": [cat_position.x, cat_position.y, cat_position.z],
		"mission_date": mission_date, "missions": missions,
		"totals": totals, "tutorial_step": tutorial_step, "daily_date": daily_date, "age": age_seconds, "fed": fed, "others": others,
	}


func from_dict(d: Dictionary) -> void:
	hunger = clampf(float(d.get("hunger", hunger)), 0.0, 100.0)
	thirst = clampf(float(d.get("thirst", thirst)), 0.0, 100.0)
	energy = clampf(float(d.get("energy", energy)), 0.0, 100.0)
	happiness = clampf(float(d.get("happiness", happiness)), 0.0, 100.0)
	coins = int(d.get("coins", coins))
	var inv: Dictionary = d.get("inventory", {})
	inventory = {}
	for k in inv:
		inventory[str(k)] = int(inv[k])
	growth = float(d.get("growth", growth))
	coat = int(d.get("coat", coat)) % GameConfig.COAT_COLORS.size()
	collar = str(d.get("collar", collar))
	cat_name = str(d.get("cat_name", cat_name))
	cats_sold = int(d.get("cats_sold", cats_sold))
	play_seconds = float(d.get("play_seconds", play_seconds))
	var p: Array = d.get("pos", [cat_position.x, cat_position.y, cat_position.z])
	if p.size() == 3:
		cat_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	tutorial_step = int(d.get("tutorial_step", 0))
	daily_date = str(d.get("daily_date", ""))
	age_seconds = float(d.get("age", 0.0))
	fed = {}
	var ff: Dictionary = d.get("fed", {})
	for k in ff:
		fed[str(k)] = int(ff[k])
	others = []
	for o in d.get("others", []):
		others.append((o as Dictionary).duplicate(true))
	totals = {}
	var tt: Dictionary = d.get("totals", {})
	for k in tt:
		totals[str(k)] = int(tt[k])
	mission_date = str(d.get("mission_date", ""))
	missions = []
	for m in d.get("missions", []):
		var mm: Dictionary = (m as Dictionary).duplicate()
		mm["target"] = int(mm.get("target", 1))
		mm["progress"] = int(mm.get("progress", 0))
		mm["reward"] = int(mm.get("reward", 0))
		mm["claimed"] = bool(mm.get("claimed", false))
		missions.append(mm)
	last_stage = stage()
	changed.emit()


func save_game(path: String = GameConfig.SAVE_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	return true


func load_game(path: String = GameConfig.SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed)
	return true
