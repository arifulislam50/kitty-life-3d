## Builds the whole 3D world when the game starts: ground, house and garden, roads, small town
## (with the Pet Shop and Food Shop), fishing pond, river with a bridge, forest, playground and lighting.
## Everything is created from code (see prop_factory.gd), so there are no 3D files to import.
## Each area is a child node with a clear name (House, Town, Pond ...) so later phases can find it.
class_name WorldBuilder
extends Node3D

## Places a viewer or later systems can jump to. Name -> position (x, y, z).
const ZONES := {
	"House": Vector3(0, 0, 0),
	"Garden": Vector3(0, 0, 8),
	"Town": Vector3(0, 0, 55),
	"Pet Shop": Vector3(-15, 0, 42),
	"Food Shop": Vector3(15, 0, 42),
	"Pond": Vector3(-50, 0, -10),
	"Forest": Vector3(55, 0, -35),
	"Playground": Vector3(35, 0, 8),
	"River": Vector3(-90, 0, 10),
}

var _rng := RandomNumberGenerator.new()
var area_nodes: Dictionary = {}  # area name -> Node3D, filled while building


func _ready() -> void:
	_rng.seed = 20241202  # fixed seed: the world looks the same every time
	Engine.max_fps = GameConfig.TARGET_FPS
	build()


## Builds everything. Safe to call once.
func build() -> void:
	_build_lighting()
	_build_ground()
	_build_house_and_garden()
	_build_roads()
	_build_town()
	_build_pond()
	_build_river()
	_build_forest()
	_build_playground()
	_build_world_borders()


func _area(area_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = area_name
	add_child(n)
	area_nodes[area_name] = n
	return n


# ---------------------------------------------------------------- lighting
func _build_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0   # short range keeps shadows cheap
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.62, 0.92)
	sky_mat.sky_horizon_color = Color(0.75, 0.9, 0.98)
	sky_mat.ground_horizon_color = Color(0.75, 0.9, 0.98)
	sky_mat.ground_bottom_color = Color(0.55, 0.75, 0.55)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.9, 0.96)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)


# ---------------------------------------------------------------- ground
func _build_ground() -> void:
	var g := _area("Ground")
	var size: float = GameConfig.WORLD_HALF_SIZE * 2.0 + 40.0
	PropFactory.box(g, "Grass", Vector3(0, -0.5, 0), Vector3(size, 1.0, size), GameConfig.GRASS, true)


# ---------------------------------------------------------------- house + garden
func _build_house_and_garden() -> void:
	var h := _area("House")
	PropFactory.house(h, "CatHouse", Vector3(0, 0, -2), Vector3(9, 4, 7), GameConfig.WALL_CREAM, GameConfig.ROOF_RED, 0.0)
	# stone path from the door to the gate
	PropFactory.box(h, "Path", Vector3(0, 0.03, 8), Vector3(2.2, 0.06, 12), GameConfig.SAND)
	PropFactory.sign_label(h, "HOME", Vector3(0, 6.2, 1.6), Color(1, 0.95, 0.7))

	# fence around a 30 x 30 m garden, with a 4 m gate gap in the middle of the front (+Z) side
	var half := 15.0
	var rail_y := 0.9
	var fence_color := Color(0.98, 0.98, 0.95)
	PropFactory.box(h, "FenceBack", Vector3(0, rail_y, -half), Vector3(half * 2.0, 0.25, 0.2), fence_color, true)
	PropFactory.box(h, "FenceLeft", Vector3(-half, rail_y, 0), Vector3(0.2, 0.25, half * 2.0), fence_color, true)
	PropFactory.box(h, "FenceRight", Vector3(half, rail_y, 0), Vector3(0.2, 0.25, half * 2.0), fence_color, true)
	PropFactory.box(h, "FenceFrontL", Vector3(-(half + 2.0) * 0.5, rail_y, half), Vector3(half - 2.0, 0.25, 0.2), fence_color, true)
	PropFactory.box(h, "FenceFrontR", Vector3((half + 2.0) * 0.5, rail_y, half), Vector3(half - 2.0, 0.25, 0.2), fence_color, true)
	var posts: Array = []
	var step := 3.0
	var x := -half
	while x <= half + 0.01:
		for z in [-half, half]:
			if z == half and absf(x) < 2.1:
				continue
			posts.append(Transform3D(Basis(), Vector3(x, 0.6, z)))
		x += step
	var zz := -half + step
	while zz < half - 0.01:
		posts.append(Transform3D(Basis(), Vector3(-half, 0.6, zz)))
		posts.append(Transform3D(Basis(), Vector3(half, 0.6, zz)))
		zz += step
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.25, 1.2, 0.25)
	PropFactory.multi(h, "FencePosts", post_mesh, fence_color, posts)

	# garden: flowers in several colours, plus a few trees
	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.22
	flower_mesh.height = 0.44
	flower_mesh.radial_segments = 6
	flower_mesh.rings = 3
	var palette := [Color(1, 0.45, 0.55), Color(1, 0.85, 0.25), Color(0.75, 0.55, 1), Color(1, 1, 1)]
	for c in palette:
		var tf: Array = []
		for i in 18:
			var p := Vector3(_rng.randf_range(-13.5, 13.5), 0.2, _rng.randf_range(-13.5, 13.5))
			if _inside_house_or_path(p):
				continue
			tf.append(Transform3D(Basis(), p))
		PropFactory.multi(h, "Flowers_" + (c as Color).to_html(false), flower_mesh, c, tf)
	PropFactory.tree(h, "GardenTree1", Vector3(-10, 0, -9), 5.0)
	PropFactory.tree(h, "GardenTree2", Vector3(11, 0, -10), 6.0)
	PropFactory.tree(h, "GardenTree3", Vector3(-11, 0, 9), 4.5)

	# spots the next phases will fill (food bowl, water bowl, bed, toys, bath)
	for spot_name in ["FoodBowlSpot", "WaterBowlSpot", "CatBedSpot", "ToyBoxSpot", "BathSpot"]:
		var m := Marker3D.new()
		m.name = spot_name
		h.add_child(m)
	(h.get_node("FoodBowlSpot") as Marker3D).position = Vector3(-5, 0, 3)
	(h.get_node("WaterBowlSpot") as Marker3D).position = Vector3(-3.5, 0, 3)
	(h.get_node("CatBedSpot") as Marker3D).position = Vector3(5, 0, 3)
	(h.get_node("ToyBoxSpot") as Marker3D).position = Vector3(7, 0, 5)
	(h.get_node("BathSpot") as Marker3D).position = Vector3(-7, 0, 6)


func _inside_house_or_path(p: Vector3) -> bool:
	var in_house := absf(p.x) < 6.0 and p.z > -7.0 and p.z < 3.0
	var on_path := absf(p.x) < 2.0 and p.z > 3.0
	var near_bowls := p.x > -9.0 and p.x < 9.0 and p.z > 1.5 and p.z < 8.5
	return in_house or on_path or near_bowls


# ---------------------------------------------------------------- roads
func _road(parent: Node, road_name: String, centre: Vector3, size_x: float, size_z: float) -> void:
	PropFactory.box(parent, road_name, Vector3(centre.x, 0.04, centre.z), Vector3(size_x, 0.08, size_z), GameConfig.ROAD)


func _build_roads() -> void:
	var r := _area("Roads")
	_road(r, "GateRoad", Vector3(0, 0, 22.5), 5.0, 15.0)       # from the garden gate to the main road
	_road(r, "MainRoad", Vector3(0, 0, 30), 214.0, 8.0)         # east-west road
	_road(r, "TownAvenue", Vector3(0, 0, 60), 8.0, 60.0)        # north-south road through the town
	_road(r, "TownCross", Vector3(0, 0, 62), 70.0, 6.0)         # cross street
	# dashed yellow centre lines (one draw call)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(2.0, 0.02, 0.25)
	var dashes: Array = []
	var x := -104.0
	while x < 104.0:
		dashes.append(Transform3D(Basis(), Vector3(x, 0.095, 30)))
		x += 5.0
	PropFactory.multi(r, "MainRoadDashes", dash_mesh, GameConfig.ROAD_LINE, dashes)
	var dash_mesh2 := BoxMesh.new()
	dash_mesh2.size = Vector3(0.25, 0.02, 2.0)
	var dashes2: Array = []
	var z := 34.0
	while z < 90.0:
		if absf(z - 62.0) > 4.0:
			dashes2.append(Transform3D(Basis(), Vector3(0, 0.095, z)))
		z += 5.0
	PropFactory.multi(r, "AvenueDashes", dash_mesh2, GameConfig.ROAD_LINE, dashes2)


# ---------------------------------------------------------------- town
func _build_town() -> void:
	var t := _area("Town")
	# Pet Shop and Food Shop face the avenue (door towards +X or -X, i.e. the road)
	var pet := PropFactory.house(t, "PetShop", Vector3(-15, 0, 42), Vector3(8, 4.5, 8), Color(1.0, 0.72, 0.82), Color(0.85, 0.3, 0.5), 90.0)
	PropFactory.sign_label(t, "PET SHOP", Vector3(-10.4, 6.4, 42), Color(1, 1, 1)).rotation_degrees.y = 90.0
	var food := PropFactory.house(t, "FoodShop", Vector3(15, 0, 42), Vector3(8, 4.5, 8), Color(1.0, 0.85, 0.55), Color(0.9, 0.5, 0.15), -90.0)
	PropFactory.sign_label(t, "FOOD SHOP", Vector3(10.4, 6.4, 42), Color(1, 1, 1)).rotation_degrees.y = -90.0
	var market := PropFactory.house(t, "CatMarket", Vector3(-15, 0, 78), Vector3(10, 5, 9), Color(0.7, 0.85, 1.0), Color(0.25, 0.45, 0.8), 90.0)
	PropFactory.sign_label(t, "CAT MARKET", Vector3(-10.0, 7.0, 78), Color(1, 1, 1)).rotation_degrees.y = 90.0
	# entrance markers: later phases open the shop screens when the cat reaches these
	_marker(t, "PetShopDoor", Vector3(-10.5, 0, 42))
	_marker(t, "FoodShopDoor", Vector3(10.5, 0, 42))
	_marker(t, "CatMarketDoor", Vector3(-9.5, 0, 78))

	var wall_colors := [Color(1.0, 0.9, 0.4), Color(0.6, 0.95, 0.75), Color(1.0, 0.7, 0.6), Color(0.7, 0.8, 1.0), Color(0.95, 0.75, 1.0)]
	var roof_colors := [Color(0.95, 0.25, 0.28), Color(0.2, 0.5, 0.95), Color(0.65, 0.3, 0.85), Color(0.1, 0.7, 0.55)]
	var slots := [Vector3(15, 0, 60), Vector3(15, 0, 76), Vector3(-15, 0, 60), Vector3(30, 0, 50), Vector3(-30, 0, 50), Vector3(30, 0, 72), Vector3(-30, 0, 72)]
	var i := 0
	for s in slots:
		var yaw := 90.0 if s.x < 0 else -90.0
		if absf(s.x) > 20.0:
			yaw = 180.0 if s.z > 62 else 0.0
		var sz := Vector3(7 + (i % 3), 4 + (i % 2), 7)
		PropFactory.house(t, "TownHouse%d" % (i + 1), s, sz, wall_colors[i % wall_colors.size()], roof_colors[i % roof_colors.size()], yaw)
		i += 1
	# street lamps along the avenue
	for lz in [38.0, 50.0, 70.0, 82.0]:
		for lx in [-5.5, 5.5]:
			PropFactory.cylinder(t, "LampPole", Vector3(lx, 2.2, lz), 0.12, 4.4, GameConfig.STONE)
			PropFactory.sphere(t, "LampLight", Vector3(lx, 4.6, lz), 0.35, Color(1.0, 0.95, 0.65))


func _marker(parent: Node, marker_name: String, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = marker_name
	m.position = pos
	parent.add_child(m)
	return m


# ---------------------------------------------------------------- pond (fishing)
func _build_pond() -> void:
	var p := _area("Pond")
	p.position = Vector3(-50, 0, -10)
	var water := PropFactory.cylinder(p, "Water", Vector3(0, 0.05, 0), 14.0, 0.1, Color.WHITE)
	water.material_override = _water_material()
	PropFactory.cylinder(p, "Shore", Vector3(0, 0.02, 0), 15.6, 0.04, GameConfig.SAND)
	# wooden dock reaching into the pond
	PropFactory.box(p, "Dock", Vector3(11, 0.35, 0), Vector3(10, 0.2, 3), GameConfig.WOOD, true)
	for dx in [7.0, 11.0, 15.0]:
		PropFactory.cylinder(p, "DockPost", Vector3(dx, 0.2, 1.6), 0.15, 0.9, GameConfig.WOOD_DARK)
		PropFactory.cylinder(p, "DockPost", Vector3(dx, 0.2, -1.6), 0.15, 0.9, GameConfig.WOOD_DARK)
	_marker(p, "FishingSpot", Vector3(15.5, 0.5, 0))
	# rocks around the edge
	var rock := SphereMesh.new()
	rock.radius = 0.6
	rock.height = 0.8
	rock.radial_segments = 6
	rock.rings = 3
	var tf: Array = []
	for i in 14:
		var a := float(i) / 14.0 * TAU
		if a > 5.9 or a < 0.4:
			continue   # keep the dock side free
		tf.append(Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.7, 1.5)), Vector3(cos(a) * 14.8, 0.2, sin(a) * 14.8)))
	PropFactory.multi(p, "PondRocks", rock, GameConfig.STONE, tf)


func _water_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	return m


# ---------------------------------------------------------------- river
func _build_river() -> void:
	var r := _area("River")
	var water := PropFactory.box(r, "Water", Vector3(-90, 0.05, 0), Vector3(12, 0.1, 220), Color.WHITE)
	water.material_override = _water_material()
	PropFactory.box(r, "BankWest", Vector3(-97.5, 0.02, 0), Vector3(3, 0.04, 220), GameConfig.SAND)
	PropFactory.box(r, "BankEast", Vector3(-82.5, 0.02, 0), Vector3(3, 0.04, 220), GameConfig.SAND)
	# bridge on the main road (z = 30): planks with collision and rails
	PropFactory.box(r, "BridgeDeck", Vector3(-90, 0.4, 30), Vector3(16, 0.5, 8), GameConfig.WOOD, true)
	PropFactory.box(r, "BridgeRailN", Vector3(-90, 1.2, 33.8), Vector3(16, 0.9, 0.3), GameConfig.WOOD_DARK, true)
	PropFactory.box(r, "BridgeRailS", Vector3(-90, 1.2, 26.2), Vector3(16, 0.9, 0.3), GameConfig.WOOD_DARK, true)
	# gentle ramps so the cat can walk onto the bridge
	var rl := PropFactory.box(r, "RampEast", Vector3(-80.5, 0.2, 30), Vector3(4, 0.4, 8), GameConfig.WOOD, true)
	rl.rotation_degrees.z = 6.0
	var rw := PropFactory.box(r, "RampWest", Vector3(-99.5, 0.2, 30), Vector3(4, 0.4, 8), GameConfig.WOOD, true)
	rw.rotation_degrees.z = -6.0
	_marker(r, "RiverBank", Vector3(-80, 0, 10))


# ---------------------------------------------------------------- forest
func _build_forest() -> void:
	var f := _area("Forest")
	f.position = Vector3(55, 0, -35)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.3
	trunk.bottom_radius = 0.45
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var leaves := CylinderMesh.new()      # a cone made from a cylinder with top_radius 0
	leaves.top_radius = 0.0
	leaves.bottom_radius = 2.2
	leaves.height = 5.0
	leaves.radial_segments = 8
	leaves.rings = 1
	var trunks: Array = []
	var crowns_by_color: Array = [[], [], [], []]
	var count := 110
	var placed := 0
	var tries := 0
	while placed < count and tries < 2000:
		tries += 1
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * 30.0
		var local := Vector3(cos(a) * d, 0, sin(a) * d)
		if local.length() < 5.0:
			continue          # leave a clearing in the middle (treasure hunting later)
		var s := _rng.randf_range(0.8, 1.5)
		var b := Basis().scaled(Vector3(s, s, s))
		trunks.append(Transform3D(b, local + Vector3(0, 1.5 * s, 0)))
		crowns_by_color[placed % 4].append(Transform3D(b, local + Vector3(0, 5.0 * s, 0)))
		placed += 1
	PropFactory.multi(f, "ForestTrunks", trunk, GameConfig.WOOD, trunks)
	var crown_colors := [GameConfig.LEAF_DARK, Color(0.45, 0.85, 0.2), Color(0.15, 0.7, 0.6), Color(0.95, 0.5, 0.2)]
	for ci in 4:
		PropFactory.multi(f, "ForestLeaves%d" % ci, leaves, crown_colors[ci], crowns_by_color[ci])
	_marker(f, "ForestClearing", Vector3(0, 0, 0))


# ---------------------------------------------------------------- playground
func _build_playground() -> void:
	var p := _area("Playground")
	p.position = Vector3(35, 0, 8)
	PropFactory.box(p, "Sand", Vector3(0, 0.05, 0), Vector3(16, 0.1, 14), GameConfig.SAND)
	# swing set
	for sx in [-5.0, -1.0]:
		PropFactory.cylinder(p, "SwingLeg", Vector3(sx, 1.6, -4), 0.12, 3.2, Color(0.8, 0.25, 0.25), true)
		PropFactory.cylinder(p, "SwingLeg", Vector3(sx, 1.6, -2), 0.12, 3.2, Color(0.8, 0.25, 0.25), true)
	PropFactory.box(p, "SwingBar", Vector3(-3, 3.2, -3), Vector3(4.4, 0.15, 0.15), Color(0.8, 0.25, 0.25))
	PropFactory.box(p, "SwingSeat1", Vector3(-4, 0.9, -3), Vector3(0.7, 0.08, 0.35), GameConfig.WOOD)
	PropFactory.box(p, "SwingSeat2", Vector3(-2, 0.9, -3), Vector3(0.7, 0.08, 0.35), GameConfig.WOOD)
	# slide: platform + tilted ramp
	PropFactory.box(p, "SlidePlatform", Vector3(4, 1.5, -3), Vector3(2, 0.15, 2), Color(0.3, 0.6, 0.9), true)
	for lx in [3.1, 4.9]:
		PropFactory.cylinder(p, "SlideLeg", Vector3(lx, 0.75, -3.9), 0.1, 1.5, Color(0.3, 0.6, 0.9))
	var ramp := PropFactory.box(p, "SlideRamp", Vector3(4, 0.75, -0.6), Vector3(1.4, 0.1, 3.4), Color(1.0, 0.8, 0.2), true)
	ramp.rotation_degrees.x = -26.0
	# seesaw and merry-go-round
	PropFactory.box(p, "SeesawPlank", Vector3(-3, 0.6, 3), Vector3(5, 0.15, 0.7), Color(0.3, 0.8, 0.5), true).rotation_degrees.z = 10.0
	PropFactory.cylinder(p, "SeesawBase", Vector3(-3, 0.3, 3), 0.3, 0.6, GameConfig.STONE)
	PropFactory.cylinder(p, "MerryGoRound", Vector3(4, 0.3, 4), 1.8, 0.2, Color(0.95, 0.5, 0.2), true)
	_marker(p, "PlayArea", Vector3(0, 0, 0))


# ---------------------------------------------------------------- invisible walls
func _build_world_borders() -> void:
	var b := _area("Borders")
	var h := GameConfig.WORLD_HALF_SIZE
	var t := 2.0
	var tall := 12.0
	var walls := {
		"North": [Vector3(0, tall * 0.5, -h), Vector3(h * 2.0 + 8.0, tall, t)],
		"South": [Vector3(0, tall * 0.5, h), Vector3(h * 2.0 + 8.0, tall, t)],
		"West": [Vector3(-h, tall * 0.5, 0), Vector3(t, tall, h * 2.0)],
		"East": [Vector3(h, tall * 0.5, 0), Vector3(t, tall, h * 2.0)],
	}
	for wall_name in walls:
		var body := StaticBody3D.new()
		body.name = "Wall" + wall_name
		body.position = walls[wall_name][0]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = walls[wall_name][1]
		shape.shape = box
		body.add_child(shape)
		b.add_child(body)
