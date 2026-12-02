## The big jungle around the town: lots of colourful trees, bushes, flowers, mushrooms, rocks,
## butterflies, birds, and gold coins lying around to collect by walking over them.
class_name Jungle
extends Node3D

const COIN_VALUE := 5
const GEM_VALUE := 25
const COLLECT_RADIUS := 1.7
const RESPAWN_SECONDS := 150.0

var coins: Array = []            # {node, pos, value, active, timer}
var butterflies: Array = []      # {node, wl, wr, base, speed, phase, radius}
var birds: Array = []
var tree_count := 0
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _half := 300.0

const CROWN_COLORS := [Color(0.12, 0.72, 0.3), Color(0.5, 0.88, 0.15), Color(1.0, 0.5, 0.75), Color(1.0, 0.62, 0.15), Color(0.15, 0.75, 0.7)]
const FLOWER_COLORS := [Color(1, 0.3, 0.45), Color(1, 0.9, 0.2), Color(0.6, 0.4, 1), Color(1, 0.55, 0.15), Color(0.3, 0.8, 1), Color(1, 0.6, 0.85), Color(1, 1, 1)]


func build(half_size: float) -> void:
	name = "Jungle"
	_half = half_size
	_rng.seed = 4242
	_trees()
	_bushes_flowers()
	_rocks_mushrooms()
	_butterflies()
	_birds()
	_coins()


## True where we keep the ground free: home, town, roads, pond, river, playground.
func blocked(x: float, z: float) -> bool:
	if absf(x) < 32.0 and z > -28.0 and z < 34.0:
		return true
	if absf(x) < 64.0 and z > 20.0 and z < 112.0:
		return true
	if absf(z - 30.0) < 7.0 and absf(x) < 112.0:
		return true
	if Vector2(x + 50.0, z + 10.0).length() < 21.0:
		return true
	if absf(x + 90.0) < 12.0 and z > -40.0 and z < 70.0:
		return true
	if Vector2(x - 35.0, z - 8.0).length() < 15.0:
		return true
	if Vector2(x - 55.0, z + 35.0).length() < 34.0:
		return true
	return false


func _random_spot(margin: float = 14.0) -> Vector3:
	for i in 40:
		var x := _rng.randf_range(-_half + margin, _half - margin)
		var z := _rng.randf_range(-_half + margin, _half - margin)
		if not blocked(x, z):
			return Vector3(x, 0, z)
	return Vector3(_half - 20.0, 0, _half - 20.0)


func _trees() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.3
	trunk.bottom_radius = 0.5
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.3
	cone.height = 5.5
	cone.radial_segments = 8
	cone.rings = 1
	var blob := SphereMesh.new()
	blob.radius = 2.4
	blob.height = 4.4
	blob.radial_segments = 8
	blob.rings = 5
	var trunks: Array = []
	var crowns: Array = [[], [], [], [], []]    # 0 = pine cones (dark green), 1-4 = round crowns in colours
	var shapes: Array = []
	var n := 1300
	var tries := 0
	while tree_count < n and tries < 6000:
		tries += 1
		var p := _random_spot(6.0)
		var s := _rng.randf_range(0.8, 1.9)
		var b := Basis().scaled(Vector3.ONE * s)
		trunks.append(Transform3D(b, p + Vector3(0, 1.5 * s, 0)))
		var kind := _rng.randi() % 5
		if kind == 0:
			crowns[0].append(Transform3D(b, p + Vector3(0, 5.0 * s, 0)))
		else:
			crowns[kind].append(Transform3D(b, p + Vector3(0, 4.6 * s, 0)))
		if shapes.size() < 900 and p.length() < 190.0:
			shapes.append([p, s])
		tree_count += 1
	PropFactory.multi(self, "Trunks", trunk, GameConfig.WOOD, trunks)
	PropFactory.multi(self, "PineCrowns", cone, Color(0.08, 0.55, 0.3), crowns[0])
	for i in range(1, 5):
		PropFactory.multi(self, "Crowns%d" % i, blob, CROWN_COLORS[i], crowns[i])
	var body := StaticBody3D.new()
	body.name = "TreeColliders"
	add_child(body)
	for sp in shapes:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.55 * float(sp[1])
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = (sp[0] as Vector3) + Vector3(0, 2.0, 0)
		body.add_child(cs)


func _bushes_flowers() -> void:
	var bush := SphereMesh.new()
	bush.radius = 0.9
	bush.height = 1.4
	bush.radial_segments = 6
	bush.rings = 3
	for c in [Color(0.15, 0.7, 0.25), Color(0.3, 0.85, 0.3), Color(0.9, 0.35, 0.6)]:
		var tf: Array = []
		for i in 130:
			var p := _random_spot(8.0)
			tf.append(Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.7, 1.6)), p + Vector3(0, 0.5, 0)))
		PropFactory.multi(self, "Bushes_" + (c as Color).to_html(false), bush, c, tf)
	var petal := SphereMesh.new()
	petal.radius = 0.28
	petal.height = 0.5
	petal.radial_segments = 6
	petal.rings = 3
	var stem := CylinderMesh.new()
	stem.top_radius = 0.035
	stem.bottom_radius = 0.035
	stem.height = 0.7
	stem.radial_segments = 4
	stem.rings = 1
	var stems: Array = []
	for c in FLOWER_COLORS:
		var tf: Array = []
		for i in 170:
			var p := _random_spot(8.0)
			tf.append(Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.8, 1.5)), p + Vector3(0, 0.75, 0)))
			stems.append(Transform3D(Basis(), p + Vector3(0, 0.35, 0)))
		PropFactory.multi(self, "Flowers_" + (c as Color).to_html(false), petal, c, tf)
	PropFactory.multi(self, "FlowerStems", stem, Color(0.15, 0.6, 0.2), stems)


func _rocks_mushrooms() -> void:
	var rock := SphereMesh.new()
	rock.radius = 1.0
	rock.height = 1.4
	rock.radial_segments = 6
	rock.rings = 3
	var tf: Array = []
	for i in 140:
		var p := _random_spot(8.0)
		var s := _rng.randf_range(0.5, 2.2)
		tf.append(Transform3D(Basis().scaled(Vector3(s, s * 0.7, s)), p + Vector3(0, 0.3 * s, 0)))
	PropFactory.multi(self, "Rocks", rock, Color(0.62, 0.64, 0.7), tf)
	var cap := SphereMesh.new()
	cap.radius = 0.5
	cap.height = 0.5
	cap.radial_segments = 8
	cap.rings = 3
	var st := CylinderMesh.new()
	st.top_radius = 0.12
	st.bottom_radius = 0.16
	st.height = 0.5
	st.radial_segments = 6
	st.rings = 1
	var caps: Array = []
	var stems: Array = []
	for i in 90:
		var p := _random_spot(8.0)
		var s := _rng.randf_range(0.8, 1.8)
		caps.append(Transform3D(Basis().scaled(Vector3.ONE * s), p + Vector3(0, 0.55 * s, 0)))
		stems.append(Transform3D(Basis().scaled(Vector3.ONE * s), p + Vector3(0, 0.25 * s, 0)))
	PropFactory.multi(self, "MushroomCaps", cap, Color(1.0, 0.25, 0.3), caps)
	PropFactory.multi(self, "MushroomStems", st, Color(1.0, 0.95, 0.85), stems)


# ---------------------------------------------------------------- wildlife
func _butterflies() -> void:
	var cols := [Color(1, 0.5, 0.15), Color(0.4, 0.7, 1), Color(1, 0.4, 0.7), Color(1, 0.9, 0.2), Color(0.7, 0.5, 1)]
	for i in 70:
		var b := Node3D.new()
		b.name = "Butterfly%d" % i
		add_child(b)
		var col: Color = cols[i % cols.size()]
		var wl := PropFactory.box(b, "WingL", Vector3(-0.14, 0, 0), Vector3(0.28, 0.02, 0.22), col)
		var wr := PropFactory.box(b, "WingR", Vector3(0.14, 0, 0), Vector3(0.28, 0.02, 0.22), col.lightened(0.2))
		PropFactory.box(b, "Body", Vector3.ZERO, Vector3(0.05, 0.05, 0.2), Color(0.2, 0.15, 0.1))
		var base := Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-6, 20)) if i < 14 else _random_spot(10.0)
		butterflies.append({"node": b, "wl": wl, "wr": wr, "base": base, "speed": _rng.randf_range(0.3, 0.8), "phase": _rng.randf() * TAU, "radius": _rng.randf_range(3.0, 9.0)})


func _birds() -> void:
	for i in 24:
		var b := Node3D.new()
		b.name = "Bird%d" % i
		add_child(b)
		var col := Color(0.95, 0.25, 0.25) if i % 3 == 0 else (Color(0.25, 0.55, 1.0) if i % 3 == 1 else Color(1.0, 0.8, 0.15))
		var body := PropFactory.sphere(b, "Body", Vector3.ZERO, 0.35, col)
		body.scale = Vector3(0.8, 0.8, 1.3)
		PropFactory.sphere(b, "Head", Vector3(0, 0.15, 0.4), 0.22, col)
		PropFactory.cylinder(b, "Beak", Vector3(0, 0.12, 0.62), 0.05, 0.2, Color(1, 0.6, 0.1)).rotation_degrees.x = 90.0
		var wl := PropFactory.box(b, "WingL", Vector3(-0.55, 0.05, 0), Vector3(0.9, 0.04, 0.4), col.darkened(0.15))
		var wr := PropFactory.box(b, "WingR", Vector3(0.55, 0.05, 0), Vector3(0.9, 0.04, 0.4), col.darkened(0.15))
		var centre := Vector3(_rng.randf_range(-150, 150), 0, _rng.randf_range(-150, 150)) if i > 5 else Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-10, 30))
		birds.append({"node": b, "wl": wl, "wr": wr, "centre": centre, "radius": _rng.randf_range(12.0, 40.0), "speed": _rng.randf_range(0.15, 0.3) * (1.0 if i % 2 == 0 else -1.0), "phase": _rng.randf() * TAU, "height": _rng.randf_range(12.0, 28.0)})


# ---------------------------------------------------------------- coins
func _coins() -> void:
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.6
	coin_mesh.bottom_radius = 0.6
	coin_mesh.height = 0.14
	coin_mesh.radial_segments = 14
	coin_mesh.rings = 1
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.82, 0.1)
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gem_mesh := SphereMesh.new()
	gem_mesh.radius = 0.5
	gem_mesh.height = 1.0
	gem_mesh.radial_segments = 4
	gem_mesh.rings = 2
	var gem_mat := StandardMaterial3D.new()
	gem_mat.albedo_color = Color(0.3, 0.85, 1.0)
	gem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var positions: Array = []
	# a trail of coins from the garden gate to the main road and into the town, and a trail to the pond
	for i in 8:
		positions.append(Vector3(0, 0, 18.0 + i * 2.5))
	for i in 8:
		positions.append(Vector3(-4.0 - i * 5.0, 0, 29.0 - i * 4.5))
	for i in 10:
		positions.append(Vector3(6.0 + i * 5.0, 0, 15.0 - i * 3.0))
	for i in 230:
		positions.append(_random_spot(10.0))
	var idx := 0
	for p in positions:
		var is_gem := idx > 40 and idx % 12 == 0
		var n := MeshInstance3D.new()
		n.name = "Coin%d" % idx
		n.mesh = gem_mesh if is_gem else coin_mesh
		n.material_override = gem_mat if is_gem else gold
		n.position = (p as Vector3) + Vector3(0, 1.1, 0)
		if not is_gem:
			n.rotation_degrees.x = 90.0
		add_child(n)
		coins.append({"node": n, "pos": n.position, "value": GEM_VALUE if is_gem else COIN_VALUE, "active": true, "timer": 0.0, "gem": is_gem})
		idx += 1


## Collects coins near `cat_pos`. Returns the total value collected this frame.
func update(delta: float, cat_pos: Vector3) -> int:
	_t += delta
	var got := 0
	for c in coins:
		var n: MeshInstance3D = c["node"]
		if not c["active"]:
			c["timer"] = float(c["timer"]) - delta
			if c["timer"] <= 0.0:
				c["active"] = true
				n.visible = true
			continue
		var d := Vector2(cat_pos.x - c["pos"].x, cat_pos.z - c["pos"].z).length()
		if d < COLLECT_RADIUS:
			c["active"] = false
			c["timer"] = RESPAWN_SECONDS
			n.visible = false
			got += int(c["value"])
		elif d < 70.0:
			n.rotation.y = _t * 2.5
			n.position.y = c["pos"].y + sin(_t * 3.0 + c["pos"].x) * 0.15
	for b in butterflies:
		var k := float(b["speed"])
		var ph := float(b["phase"])
		var r := float(b["radius"])
		var base: Vector3 = b["base"]
		var node: Node3D = b["node"]
		node.position = base + Vector3(sin(_t * k + ph) * r, 1.6 + sin(_t * k * 2.3 + ph) * 0.6, cos(_t * k * 0.8 + ph) * r)
		node.rotation.y = _t * k + ph + PI * 0.5
		var flap := sin(_t * 18.0 + ph) * 0.9
		(b["wl"] as Node3D).rotation.z = flap
		(b["wr"] as Node3D).rotation.z = -flap
	for bd in birds:
		var ang := _t * float(bd["speed"]) + float(bd["phase"])
		var cen: Vector3 = bd["centre"]
		var rad := float(bd["radius"])
		var bn: Node3D = bd["node"]
		bn.position = cen + Vector3(cos(ang) * rad, float(bd["height"]) + sin(_t + ph_of(bd)) * 1.5, sin(ang) * rad)
		bn.rotation.y = -ang + (PI if float(bd["speed"]) > 0.0 else 0.0)
		var wing := sin(_t * 9.0 + float(bd["phase"])) * 0.7
		(bd["wl"] as Node3D).rotation.z = wing
		(bd["wr"] as Node3D).rotation.z = -wing
	return got


func ph_of(d: Dictionary) -> float:
	return float(d["phase"])


func active_coin_count() -> int:
	var n := 0
	for c in coins:
		if c["active"]:
			n += 1
	return n


## Position of the nearest coin that can still be collected (for the guide arrow).
func nearest_coin(from: Vector3) -> Variant:
	var best: Variant = null
	var best_d := 1e9
	for c in coins:
		if c["active"]:
			var d := Vector2(from.x - c["pos"].x, from.z - c["pos"].z).length()
			if d < best_d:
				best_d = d
				best = c["pos"]
	return best
