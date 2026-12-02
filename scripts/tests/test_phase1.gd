## Automatic checks for Phase 1. Run from a terminal (no screen needed):
##   godot --headless --path . --script res://scripts/tests/test_phase1.gd
## Prints PASS/FAIL lines and exits with code 0 only if everything passed.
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
	var packed: PackedScene = load("res://scenes/main.tscn")
	_check(packed != null, "main.tscn loads")
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var world: WorldBuilder = main.get_node("World")
	_check(world != null, "World node exists")
	for area_name in ["Ground", "House", "Roads", "Town", "Pond", "River", "Forest", "Playground", "Borders"]:
		_check(world.has_node(area_name), "area '%s' was built" % area_name)

	# required buildings and spots
	_check(world.get_node("Town").has_node("PetShop"), "Pet Shop exists")
	_check(world.get_node("Town").has_node("FoodShop"), "Food Shop exists")
	_check(world.get_node("Town").has_node("CatMarket"), "Cat Market exists")
	_check(world.get_node("House").has_node("CatHouse"), "Cat house exists")
	for spot in ["FoodBowlSpot", "WaterBowlSpot", "CatBedSpot", "ToyBoxSpot", "BathSpot"]:
		_check(world.get_node("House").has_node(spot), "house spot %s exists" % spot)
	_check(world.get_node("Pond").has_node("FishingSpot"), "fishing spot exists")
	_check(world.get_node("Forest").has_node("ForestClearing"), "forest clearing exists")

	# trees in the forest
	var leaves: MultiMeshInstance3D = world.get_node("Forest/ForestLeaves")
	_check(leaves.multimesh.instance_count >= 100, "forest has %d trees" % leaves.multimesh.instance_count)

	# every zone the viewer can jump to is inside the world
	var half := GameConfig.WORLD_HALF_SIZE
	for zone_name in WorldBuilder.ZONES:
		var p: Vector3 = WorldBuilder.ZONES[zone_name]
		_check(absf(p.x) < half and absf(p.z) < half, "zone '%s' is inside the world borders" % zone_name)

	# collision shapes exist (the cat will need them in Phase 2/3)
	var colliders := _count_type(world, "CollisionShape3D")
	_check(colliders >= 25, "%d collision shapes found" % colliders)
	_check(_count_type(world, "MeshInstance3D") >= 100, "many mesh instances found")

	# no mesh without a material
	var bad := 0
	for n in _all_nodes(world):
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == null:
			bad += 1
	_check(bad == 0, "every mesh has a material (%d without)" % bad)

	# the water shader loads
	var shader: Shader = load("res://shaders/water.gdshader")
	_check(shader != null, "water shader loads")

	# lights and environment
	_check(world.has_node("Sun") and world.get_node("Sun") is DirectionalLight3D, "sun exists")
	_check(world.has_node("WorldEnvironment"), "world environment exists")

	# viewer: camera and zone buttons
	var viewer: Node = main.get_node("WorldViewer")
	var cam: OrbitCamera = viewer.camera
	_check(cam != null and cam.current, "viewer camera is current")
	_check(viewer.buttons.size() == WorldBuilder.ZONES.size(), "one button per zone")
	var before_yaw := cam.yaw
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.relative = Vector2(100, 0)
	drag.position = Vector2(300, 300)
	cam._unhandled_input(drag)
	_check(not is_equal_approx(cam.yaw, before_yaw), "dragging turns the camera")
	var before_d: float = cam._goal_distance
	cam.zoom_by(10.0)
	_check(cam._goal_distance > before_d, "zoom out works")
	cam.zoom_by(-1000.0)
	_check(is_equal_approx(cam._goal_distance, cam.min_distance), "zoom is limited at the minimum")
	(viewer.buttons["Town"] as Button).pressed.emit()
	for i in 120:
		await process_frame
	_check(cam.target.distance_to(WorldBuilder.ZONES["Town"] + Vector3(0, 1.5, 0)) < 3.0, "'Town' button moves the camera to the town")

	print("\nchecks: %d   failures: %d" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)


func _all_nodes(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all_nodes(c))
	return out


func _count_type(n: Node, type_name: String) -> int:
	var c := 0
	for x in _all_nodes(n):
		if x.is_class(type_name):
			c += 1
	return c
