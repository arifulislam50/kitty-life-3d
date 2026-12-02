## The 3D cat, built from simple shapes, plus all its animations (done in code, no animation files).
## The cat looks along +Z. Call set_activity() to choose an animation and animate() every frame.
class_name CatModel
extends Node3D

enum Activity { IDLE, WALK, RUN, EAT, DRINK, SLEEP, PLAY }

var activity: int = Activity.IDLE
var coat_color := Color(1.0, 0.58, 0.18)
var speed_amount := 0.0          # 0..1 how fast the cat is moving (blends walk/run)

var rig: Node3D
var torso: Node3D
var head: Node3D
var tail_parts: Array = []
var legs: Array = []             # [front-left, front-right, back-left, back-right] pivots
var eyes: Array = []
var ears: Array = []
var collar_node: MeshInstance3D
var _t := 0.0
var _blink := 3.0
var _ear_twitch := 0.0


func build(coat: Color) -> void:
	coat_color = coat
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	var light := coat.lightened(0.55)
	var dark := coat.darkened(0.35)

	torso = Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0, 0.55, 0)
	rig.add_child(torso)
	var body := _mesh(torso, CapsuleMesh.new(), "Body", Vector3.ZERO, coat)
	(body.mesh as CapsuleMesh).radius = 0.36
	(body.mesh as CapsuleMesh).height = 1.0
	body.rotation_degrees.x = 90.0
	# belly / chest patch
	var chest := _mesh(torso, SphereMesh.new(), "Chest", Vector3(0, -0.08, 0.3), light)
	chest.scale = Vector3(0.9, 0.9, 0.9)
	(chest.mesh as SphereMesh).radius = 0.26
	(chest.mesh as SphereMesh).height = 0.52
	# stripes on the back
	for i in 3:
		var stripe := _mesh(torso, BoxMesh.new(), "Stripe%d" % i, Vector3(0, 0.285, -0.25 + i * 0.25), dark)
		(stripe.mesh as BoxMesh).size = Vector3(0.34, 0.04, 0.08)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.34, 0.52)
	torso.add_child(head)
	var skull := _mesh(head, SphereMesh.new(), "Skull", Vector3.ZERO, coat)
	(skull.mesh as SphereMesh).radius = 0.46
	(skull.mesh as SphereMesh).height = 0.92
	skull.scale = Vector3(1.12, 0.92, 1.0)
	for sx in [-1.0, 1.0]:
		var ear := Node3D.new()
		ear.name = "Ear"
		ear.position = Vector3(0.27 * sx, 0.34, -0.04)
		ear.rotation_degrees.z = -18.0 * sx
		head.add_child(ear)
		var cone := _mesh(ear, CylinderMesh.new(), "EarOuter", Vector3(0, 0.1, 0), coat)
		(cone.mesh as CylinderMesh).top_radius = 0.0
		(cone.mesh as CylinderMesh).bottom_radius = 0.17
		(cone.mesh as CylinderMesh).height = 0.34
		(cone.mesh as CylinderMesh).radial_segments = 6
		var inner := _mesh(ear, CylinderMesh.new(), "EarInner", Vector3(0, 0.09, 0.05), Color(1.0, 0.65, 0.75))
		(inner.mesh as CylinderMesh).top_radius = 0.0
		(inner.mesh as CylinderMesh).bottom_radius = 0.07
		(inner.mesh as CylinderMesh).height = 0.2
		(inner.mesh as CylinderMesh).radial_segments = 6
		ears.append(ear)
		# eyes: white + big pupil
		var eye := Node3D.new()
		eye.name = "Eye"
		eye.position = Vector3(0.19 * sx, 0.06, 0.38)
		head.add_child(eye)
		var white := _mesh(eye, SphereMesh.new(), "EyeWhite", Vector3.ZERO, Color(1, 1, 1))
		(white.mesh as SphereMesh).radius = 0.135
		(white.mesh as SphereMesh).height = 0.27
		var pupil := _mesh(eye, SphereMesh.new(), "Pupil", Vector3(0, 0, 0.06), Color(0.15, 0.55, 1.0))
		(pupil.mesh as SphereMesh).radius = 0.1
		(pupil.mesh as SphereMesh).height = 0.2
		var dark_pupil := _mesh(eye, SphereMesh.new(), "DarkPupil", Vector3(0, 0, 0.11), Color(0.05, 0.05, 0.1))
		(dark_pupil.mesh as SphereMesh).radius = 0.055
		(dark_pupil.mesh as SphereMesh).height = 0.11
		var shine := _mesh(eye, SphereMesh.new(), "Shine", Vector3(0.035, 0.04, 0.14), Color(1, 1, 1))
		(shine.mesh as SphereMesh).radius = 0.03
		(shine.mesh as SphereMesh).height = 0.06
		eyes.append(eye)
		# whiskers
		for k in 2:
			var w := _mesh(head, BoxMesh.new(), "Whisker", Vector3(0.36 * sx, -0.1 - k * 0.05, 0.36), Color(1, 1, 1))
			(w.mesh as BoxMesh).size = Vector3(0.28, 0.01, 0.01)
			w.rotation_degrees.z = (6.0 - k * 10.0) * sx
	var nose := _mesh(head, SphereMesh.new(), "Nose", Vector3(0, -0.06, 0.45), Color(1.0, 0.4, 0.55))
	(nose.mesh as SphereMesh).radius = 0.045
	(nose.mesh as SphereMesh).height = 0.09
	var muzzle := _mesh(head, SphereMesh.new(), "Muzzle", Vector3(0, -0.13, 0.36), light)
	(muzzle.mesh as SphereMesh).radius = 0.16
	(muzzle.mesh as SphereMesh).height = 0.32
	# collar (hidden until the player buys one)
	collar_node = _mesh(torso, TorusMesh.new(), "Collar", Vector3(0, 0.22, 0.46), Color(0.9, 0.2, 0.25))
	(collar_node.mesh as TorusMesh).inner_radius = 0.33
	(collar_node.mesh as TorusMesh).outer_radius = 0.43
	collar_node.rotation_degrees.x = 70.0
	var tag := _mesh(collar_node, SphereMesh.new(), "Tag", Vector3(0, 0.0, 0.0), Color(1.0, 0.82, 0.2))
	(tag.mesh as SphereMesh).radius = 0.07
	(tag.mesh as SphereMesh).height = 0.14
	tag.position = Vector3(0.0, 0.38, 0.0)
	collar_node.visible = false

	# legs: pivot at the hip so rotating swings the whole leg
	var leg_pos := [Vector3(-0.22, 0.32, 0.3), Vector3(0.22, 0.32, 0.3), Vector3(-0.22, 0.32, -0.3), Vector3(0.22, 0.32, -0.3)]
	for i in 4:
		var pivot := Node3D.new()
		pivot.name = "Leg%d" % i
		pivot.position = leg_pos[i] - Vector3(0, 0, 0)
		pivot.position.y = 0.32
		rig.add_child(pivot)
		var leg := _mesh(pivot, CapsuleMesh.new(), "Leg", Vector3(0, -0.14, 0), coat)
		(leg.mesh as CapsuleMesh).radius = 0.11
		(leg.mesh as CapsuleMesh).height = 0.36
		var paw := _mesh(pivot, SphereMesh.new(), "Paw", Vector3(0, -0.3, 0.03), light)
		(paw.mesh as SphereMesh).radius = 0.125
		(paw.mesh as SphereMesh).height = 0.25
		legs.append(pivot)

	# tail: three bending segments
	var parent: Node3D = torso
	var seg_pos := Vector3(0, 0.12, -0.5)
	for i in 3:
		var seg := Node3D.new()
		seg.name = "Tail%d" % i
		seg.position = seg_pos
		parent.add_child(seg)
		var m := _mesh(seg, CapsuleMesh.new(), "TailMesh", Vector3(0, 0.0, -0.12), coat if i < 2 else dark)
		(m.mesh as CapsuleMesh).radius = 0.07 - i * 0.01
		(m.mesh as CapsuleMesh).height = 0.34
		m.rotation_degrees.x = 90.0
		tail_parts.append(seg)
		parent = seg
		seg_pos = Vector3(0, 0.0, -0.28)
	tail_parts[0].rotation_degrees.x = 40.0   # tail held up


func _mesh(parent: Node, mesh: Mesh, node_name: String, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = PropFactory.mat(color)
	mi.position = pos
	if mesh is SphereMesh:
		(mesh as SphereMesh).radial_segments = 14
		(mesh as SphereMesh).rings = 8
	elif mesh is CapsuleMesh:
		(mesh as CapsuleMesh).radial_segments = 12
		(mesh as CapsuleMesh).rings = 4
	parent.add_child(mi)
	return mi


func set_collar(color: Color, show_it: bool) -> void:
	if collar_node:
		collar_node.material_override = PropFactory.mat(color)
		collar_node.visible = show_it


func set_activity(a: int) -> void:
	activity = a


# ---------------------------------------------------------------- animation
func animate(delta: float) -> void:
	if rig == null:
		return
	_t += delta
	var sleeping := activity == Activity.SLEEP
	var eating := activity == Activity.EAT or activity == Activity.DRINK
	var moving := activity == Activity.WALK or activity == Activity.RUN
	var freq := 8.0
	var amp := 0.55
	if activity == Activity.RUN:
		freq = 15.0
		amp = 0.95
	var phase := _t * freq

	# legs swing in diagonal pairs while moving; otherwise they settle back
	for i in 4:
		var leg: Node3D = legs[i]
		var target := 0.0
		if moving:
			var sign_ := 1.0 if (i == 0 or i == 3) else -1.0
			target = sin(phase) * amp * sign_
		if sleeping:
			target = 0.0
		leg.rotation.x = lerpf(leg.rotation.x, target, clampf(delta * 18.0, 0.0, 1.0))

	# body: bob, stretch when running, breathe when still, lie down when asleep
	var body_y := 0.55
	var body_pitch := 0.0
	var squash := 1.0
	if moving:
		body_y += absf(sin(phase)) * (0.05 if activity == Activity.WALK else 0.1)
		body_pitch = -0.05 if activity == Activity.RUN else 0.0
	elif sleeping:
		body_y = 0.34
		squash = 1.0 + sin(_t * 2.0) * 0.03
	elif activity == Activity.PLAY:
		body_y += absf(sin(_t * 7.0)) * 0.35
		rig.rotation.y = sin(_t * 7.0) * 0.5
	else:
		squash = 1.0 + sin(_t * 2.4) * 0.025
	if activity != Activity.PLAY:
		rig.rotation.y = lerpf(rig.rotation.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	torso.position.y = lerpf(torso.position.y, body_y, clampf(delta * 14.0, 0.0, 1.0))
	torso.rotation.x = lerpf(torso.rotation.x, body_pitch, clampf(delta * 10.0, 0.0, 1.0))
	torso.scale = Vector3(1.0, squash, 1.0)

	# head: dips to eat/drink, droops when asleep, looks around a little when idle
	var head_pitch := 0.0
	var head_yaw := 0.0
	var head_y := 0.34
	if eating:
		head_pitch = 0.75 + sin(_t * 9.0) * 0.12
		head_y = 0.14
	elif sleeping:
		head_pitch = 0.55
		head_y = 0.17
	elif activity == Activity.IDLE:
		head_yaw = sin(_t * 0.7) * 0.35
	head.rotation.x = lerpf(head.rotation.x, head_pitch, clampf(delta * 10.0, 0.0, 1.0))
	head.rotation.y = lerpf(head.rotation.y, head_yaw, clampf(delta * 4.0, 0.0, 1.0))
	head.position.y = lerpf(head.position.y, head_y, clampf(delta * 10.0, 0.0, 1.0))

	# eyes: blink now and then, closed while sleeping
	_blink -= delta
	var blink_close := 0.0
	if _blink < 0.0:
		blink_close = 1.0
		if _blink < -0.12:
			_blink = randf_range(2.0, 5.0)
	var eye_y := 0.08 if (sleeping or blink_close > 0.5) else 1.0
	for e in eyes:
		(e as Node3D).scale = Vector3(1, eye_y, 1)

	# ears twitch
	_ear_twitch -= delta
	if _ear_twitch < 0.0:
		_ear_twitch = randf_range(2.0, 6.0)
	for i in ears.size():
		var ear: Node3D = ears[i]
		var base := -18.0 * (-1.0 if i == 0 else 1.0)
		var twitch := 0.0
		if _ear_twitch > 5.6 or (_ear_twitch < 0.3 and i == 1):
			twitch = sin(_t * 40.0) * 8.0
		ear.rotation_degrees.z = base + twitch

	# tail: lazy sway when idle, high and quick when happy/running, still when asleep
	var wag := 0.35
	var wag_speed := 2.5
	if moving:
		wag = 0.25
		wag_speed = 9.0
	elif activity == Activity.PLAY:
		wag = 0.7
		wag_speed = 10.0
	elif sleeping:
		wag = 0.05
	for i in tail_parts.size():
		var seg: Node3D = tail_parts[i]
		seg.rotation.y = sin(_t * wag_speed - i * 0.7) * wag * (0.6 + i * 0.4)
		if i > 0:
			seg.rotation.x = lerpf(seg.rotation.x, 0.2, clampf(delta * 4.0, 0.0, 1.0))
