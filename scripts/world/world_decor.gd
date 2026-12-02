## Makes the world colourful and alive: candy trees, flower meadows, rainbow arches, balloons,
## awnings on shops, the cat's bowls / bed / toy box / bath, swaying trees and a day-night cycle.
class_name WorldDecor
extends Node3D

var world: Node3D
var sway_nodes: Array = []          # [{node, speed, amount, phase}]
var sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var environment: Environment
var time_of_day := 0.30             # 0..1: 0.25 sunrise, 0.5 noon, 0.75 sunset, 0/1 midnight
var _t := 0.0
var _rng := RandomNumberGenerator.new()

const CANDY := [Color(1.0, 0.55, 0.75), Color(1.0, 0.7, 0.2), Color(0.3, 0.85, 0.8), Color(0.65, 0.45, 1.0), Color(0.45, 0.9, 0.3)]
const RAINBOW := [Color(0.95, 0.2, 0.2), Color(1.0, 0.55, 0.1), Color(1.0, 0.9, 0.2), Color(0.3, 0.85, 0.3), Color(0.25, 0.6, 1.0), Color(0.35, 0.3, 0.9), Color(0.7, 0.3, 0.85)]


func build(world_node: Node3D) -> void:
	world = world_node
	name = "Decor"
	_rng.seed = 777
	sun = world.get_node_or_null("Sun") as DirectionalLight3D
	var we := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we:
		environment = we.environment
		environment.adjustment_enabled = true
		environment.adjustment_saturation = 1.3
		environment.adjustment_contrast = 1.06
		if environment.sky:
			sky_material = environment.sky.sky_material as ProceduralSkyMaterial
	_grass_patches()
	_meadow_flowers()
	_candy_trees()
	_rainbow_arch(Vector3(0, 0, 21), 0.0, 4.2)
	_rainbow_arch(Vector3(35, 0, 18), 0.0, 5.0)
	_balloons(Vector3(35, 0, 8))
	_awnings()
	_cat_spots()
	_sway_existing_trees()


# ---------------------------------------------------------------- colour
func _grass_patches() -> void:
	var g := Node3D.new()
	g.name = "GrassPatches"
	add_child(g)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 10
	disc.rings = 1
	var colors := [Color(0.55, 0.95, 0.35), Color(0.25, 0.75, 0.3), Color(0.7, 0.98, 0.45)]
	for c in colors:
		var tf: Array = []
		for i in 140:
			var p := Vector3(_rng.randf_range(-285, 285), 0.012, _rng.randf_range(-285, 285))
			if _on_road_or_house(p):
				continue
			var s := _rng.randf_range(3.0, 9.0)
			tf.append(Transform3D(Basis().scaled(Vector3(s, 1, s * _rng.randf_range(0.6, 1.0))), p))
		PropFactory.multi(g, "Patch_" + (c as Color).to_html(false), disc, c, tf)


func _on_road_or_house(p: Vector3) -> bool:
	if absf(p.z - 30.0) < 6.0:
		return true
	if absf(p.x) < 8.0 and p.z > -12.0 and p.z < 95.0:
		return true
	if p.distance_to(Vector3(-50, 0, -10)) < 18.0:
		return true
	if p.distance_to(Vector3(35, 0, 8)) < 12.0:
		return true
	if absf(p.x + 90.0) < 8.0:
		return true
	return false


func _meadow_flowers() -> void:
	var f := Node3D.new()
	f.name = "Meadow"
	add_child(f)
	var m := SphereMesh.new()
	m.radius = 0.2
	m.height = 0.4
	m.radial_segments = 6
	m.rings = 3
	var stem := CylinderMesh.new()
	stem.top_radius = 0.03
	stem.bottom_radius = 0.03
	stem.height = 0.4
	stem.radial_segments = 4
	stem.rings = 1
	var stems: Array = []
	for c in [Color(1, 0.3, 0.45), Color(1, 0.9, 0.2), Color(0.55, 0.45, 1), Color(1, 0.55, 0.15), Color(0.3, 0.8, 1), Color(1, 1, 1)]:
		var tf: Array = []
		for i in 20:
			var p := Vector3(_rng.randf_range(-285, 285), 0.45, _rng.randf_range(-285, 285))
			if _on_road_or_house(p) or p.distance_to(Vector3(55, 0, -35)) < 32.0:
				continue
			tf.append(Transform3D(Basis(), p))
			stems.append(Transform3D(Basis(), Vector3(p.x, 0.2, p.z)))
		PropFactory.multi(f, "Flowers_" + (c as Color).to_html(false), m, c, tf)
	PropFactory.multi(f, "Stems", stem, Color(0.15, 0.6, 0.2), stems)


func _candy_trees() -> void:
	var spots := [Vector3(-22, 0, 20), Vector3(22, 0, 22), Vector3(-30, 0, 5), Vector3(28, 0, -12), Vector3(-26, 0, -25), Vector3(12, 0, -28),
		Vector3(-40, 0, 40), Vector3(40, 0, 38), Vector3(-45, 0, 62), Vector3(45, 0, 64), Vector3(-60, 0, 25), Vector3(65, 0, 22)]
	var i := 0
	for s in spots:
		var t := Node3D.new()
		t.name = "CandyTree%d" % i
		t.position = s
		add_child(t)
		var h := _rng.randf_range(4.5, 6.5)
		var c: Color = CANDY[i % CANDY.size()]
		PropFactory.cylinder(t, "Trunk", Vector3(0, h * 0.25, 0), 0.35, h * 0.5, GameConfig.WOOD, true)
		PropFactory.sphere(t, "CrownLow", Vector3(0, h * 0.62, 0), h * 0.36, c)
		PropFactory.sphere(t, "CrownTop", Vector3(0, h * 0.88, 0), h * 0.25, c.lightened(0.25))
		sway_nodes.append({"node": t, "speed": _rng.randf_range(0.8, 1.4), "amount": 0.03, "phase": _rng.randf() * TAU})
		i += 1


func _rainbow_arch(pos: Vector3, yaw_deg: float, radius: float) -> void:
	var root := Node3D.new()
	root.name = "RainbowArch"
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	for i in RAINBOW.size():
		var torus := TorusMesh.new()
		var r := radius - i * 0.32
		torus.inner_radius = r - 0.16
		torus.outer_radius = r + 0.16
		torus.rings = 20
		torus.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.name = "Band%d" % i
		mi.mesh = torus
		mi.material_override = PropFactory.mat(RAINBOW[i])
		mi.rotation_degrees.x = 90.0
		root.add_child(mi)


func _balloons(centre: Vector3) -> void:
	for i in 8:
		var b := Node3D.new()
		b.name = "Balloon%d" % i
		var a := float(i) / 8.0 * TAU
		b.position = centre + Vector3(cos(a) * 7.0, 0, sin(a) * 6.0)
		add_child(b)
		PropFactory.cylinder(b, "String", Vector3(0, 1.5, 0), 0.015, 3.0, Color(0.9, 0.9, 0.9))
		var ball := PropFactory.sphere(b, "Ball", Vector3(0, 3.5, 0), 0.7, RAINBOW[i % RAINBOW.size()])
		ball.scale = Vector3(1, 1.2, 1)
		sway_nodes.append({"node": b, "speed": 1.2, "amount": 0.12, "phase": float(i)})


func _awnings() -> void:
	var town := world.get_node_or_null("Town")
	if town == null:
		return
	var defs := [
		{"pos": Vector3(-10.6, 3.2, 42), "yaw": 90.0, "cols": [Color(1, 0.3, 0.5), Color(1, 1, 1)]},
		{"pos": Vector3(10.6, 3.2, 42), "yaw": -90.0, "cols": [Color(1, 0.6, 0.1), Color(1, 1, 1)]},
		{"pos": Vector3(-10.1, 3.4, 78), "yaw": 90.0, "cols": [Color(0.25, 0.5, 0.95), Color(1, 1, 1)]},
	]
	for d in defs:
		var root := Node3D.new()
		root.name = "Awning"
		root.position = d["pos"]
		root.rotation_degrees.y = d["yaw"]
		town.add_child(root)
		for i in 8:
			var c: Color = d["cols"][i % 2]
			var stripe := PropFactory.box(root, "Stripe%d" % i, Vector3(-1.75 + i * 0.5, 0, 0.7), Vector3(0.5, 0.12, 1.4), c)
			stripe.rotation_degrees.x = 14.0


# ---------------------------------------------------------------- the cat's things at home
func _cat_spots() -> void:
	var house := world.get_node_or_null("House")
	if house == null:
		return
	var food := house.get_node_or_null("FoodBowlSpot") as Node3D
	if food:
		PropFactory.cylinder(food, "FoodBowl", Vector3(0, 0.15, 0), 0.45, 0.3, Color(0.95, 0.3, 0.35))
		PropFactory.cylinder(food, "Kibble", Vector3(0, 0.32, 0), 0.36, 0.06, Color(0.65, 0.4, 0.2))
	var water := house.get_node_or_null("WaterBowlSpot") as Node3D
	if water:
		PropFactory.cylinder(water, "WaterBowl", Vector3(0, 0.15, 0), 0.45, 0.3, Color(0.3, 0.6, 1.0))
		PropFactory.cylinder(water, "WaterTop", Vector3(0, 0.32, 0), 0.36, 0.05, Color(0.6, 0.9, 1.0))
	var bed := house.get_node_or_null("CatBedSpot") as Node3D
	if bed:
		PropFactory.cylinder(bed, "BedBase", Vector3(0, 0.2, 0), 1.2, 0.4, Color(1.0, 0.55, 0.75))
		PropFactory.cylinder(bed, "BedCushion", Vector3(0, 0.42, 0), 0.9, 0.12, Color(1.0, 0.85, 0.9))
	var toy := house.get_node_or_null("ToyBoxSpot") as Node3D
	if toy:
		PropFactory.box(toy, "ToyBox", Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 1.0), Color(1.0, 0.85, 0.2), true)
		PropFactory.sphere(toy, "ToyBall", Vector3(-0.3, 1.05, 0), 0.22, Color(0.95, 0.25, 0.3))
		PropFactory.box(toy, "ToyBlock", Vector3(0.3, 1.0, 0.1), Vector3(0.3, 0.3, 0.3), Color(0.25, 0.6, 1.0))
		PropFactory.sphere(toy, "ToyBall2", Vector3(0.0, 1.0, -0.2), 0.18, Color(0.4, 0.9, 0.4))
	var bath := house.get_node_or_null("BathSpot") as Node3D
	if bath:
		PropFactory.box(bath, "Tub", Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 1.1), Color(1, 1, 1), true)
		PropFactory.box(bath, "TubWater", Vector3(0, 0.78, 0), Vector3(1.5, 0.06, 0.8), Color(0.55, 0.85, 1.0))
		PropFactory.sphere(bath, "Bubble1", Vector3(-0.3, 0.95, 0.1), 0.15, Color(1, 1, 1))
		PropFactory.sphere(bath, "Bubble2", Vector3(0.3, 1.0, -0.1), 0.2, Color(0.9, 0.97, 1))


func _sway_existing_trees() -> void:
	var house := world.get_node_or_null("House")
	if house == null:
		return
	for n in ["GardenTree1", "GardenTree2", "GardenTree3"]:
		var t := house.get_node_or_null(n)
		if t:
			sway_nodes.append({"node": t, "speed": 1.0, "amount": 0.03, "phase": _rng.randf() * TAU})


# ---------------------------------------------------------------- life
func _process(delta: float) -> void:
	_t += delta
	for s in sway_nodes:
		var n: Node3D = s["node"]
		n.rotation.z = sin(_t * float(s["speed"]) + float(s["phase"])) * float(s["amount"])
		n.rotation.x = cos(_t * float(s["speed"]) * 0.8 + float(s["phase"])) * float(s["amount"]) * 0.6
	time_of_day = fposmod(time_of_day + delta / GameConfig.DAY_LENGTH_SECONDS, 1.0)
	apply_time_of_day()


## Sets sun angle, light and sky colours for the current time_of_day.
func apply_time_of_day() -> void:
	var angle := (time_of_day - 0.25) * TAU          # 0 at sunrise, PI/2 at noon
	var height := sin(angle)                         # 1 noon, -1 midnight
	var day := clampf(height * 1.6 + 0.35, 0.0, 1.0) # 0 = night, 1 = full day
	if sun:
		sun.rotation = Vector3(-clampf(height, 0.12, 1.0) * 1.2 - 0.15, deg_to_rad(-30.0) + angle * 0.2, 0)
		sun.light_energy = lerpf(0.1, 0.8, day)
		var warm := clampf(1.0 - absf(height) * 2.5, 0.0, 1.0)
		sun.light_color = Color(1, 1, 1).lerp(Color(1.0, 0.6, 0.35), warm)
	var top := Color(0.02, 0.04, 0.16).lerp(Color(0.3, 0.6, 0.95), day)
	var horizon := Color(0.1, 0.12, 0.28).lerp(Color(0.75, 0.9, 0.98), day)
	var sunset := clampf(1.0 - absf(height) * 2.5, 0.0, 1.0)
	horizon = horizon.lerp(Color(1.0, 0.55, 0.4), sunset * 0.6)
	if sky_material:
		sky_material.sky_top_color = top
		sky_material.sky_horizon_color = horizon
		sky_material.ground_horizon_color = horizon
		sky_material.ground_bottom_color = Color(0.05, 0.08, 0.12).lerp(Color(0.55, 0.75, 0.55), day)
	if environment:
		environment.ambient_light_energy = lerpf(0.3, 0.62, day)
		environment.fog_light_color = horizon
