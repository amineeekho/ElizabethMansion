extends Node3D

# إلزابيث الممسوسة: تتجول وتسمع وتطاردك
var game: Node3D
var player: CharacterBody3D
var story: Node
var graph := AStar3D.new()
var rooms: Array = []  # [رقم الباب، نقطة داخل الغرفة]
var path := PackedVector3Array()
var active := false
var chasing := false
var delay := 20.0  # ثوانٍ قبل ظهورها بعد انغلاق الباب
var think := 0.0


func _ready() -> void:
	game = get_parent()
	player = game.get_node("Player")
	for child in game.get_children():
		if child.has_method("make_sounds"):
			story = child
	build_graph()
	visible = false
	var black := Color(0.015, 0.012, 0.012)
	var gown := Color(0.25, 0.27, 0.27)
	part(cylinder(0.18, 0.45, 1.45), gown, Vector3(0, 0.72, 0))
	part(ball(0.17), Color(0.35, 0.36, 0.36), Vector3(0, 1.62, 0))
	part(ball(0.2), black, Vector3(0, 1.67, 0.05))  # الشعر
	for x in [-0.17, 0.17]:
		part(cylinder(0.05, 0.09, 0.85), black, Vector3(x, 1.25, 0.02))
		part(cylinder(0.06, 0.04, 0.8), gown, Vector3(x * 1.7, 1.0, 0))
	var face := QuadMesh.new()
	face.size = Vector2(0.3, 0.45)
	var node := part(face, Color.WHITE, Vector3(0, 1.59, -0.19))
	node.rotation.y = PI
	var material: StandardMaterial3D = node.material_override
	material.albedo_texture = load("res://villain_face.png")
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return mesh


func ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	return mesh


func part(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	add_child(node)
	return node


func point(pos: Vector3, link := -1) -> int:
	var id := graph.get_point_count()
	graph.add_point(id, pos)
	if link >= 0:
		graph.connect_points(id, link)
	return id


func build_graph() -> void:
	var halls: Array = []
	for level in 3:
		var y := level * 6.0
		var spine: Array = []
		for z in [-13, -7, 0, 7, 13]:
			var last: int = spine[-1] if not spine.is_empty() else -1
			spine.append(point(Vector3(0, y, z), last))
		halls.append(spine)
		for side in [-1, 1]:
			for i in 3:
				var z: float = [-13.0, 0.0, 13.0][i]
				var hall: int = spine[[0, 2, 4][i]]
				var door_point := point(Vector3(7 * side, y, z), hall)
				var entry := point(Vector3(9.5 * side, y, z), door_point)
				var middle := point(Vector3(13 * side, y, z), entry)
				rooms.append([level * 6 + i + (0 if side < 0 else 3), graph.get_point_position(middle)])
	# الدرجان
	for level in 2:
		var x := -4.0 if level == 0 else 4.0
		var bottom := point(Vector3(x, level * 6.0, 7), halls[level][3])
		var top := point(Vector3(x, level * 6.0 + 6.0, -7), bottom)
		graph.connect_points(top, halls[level + 1][1])


func go_to(target: Vector3) -> void:
	path = graph.get_point_path(graph.get_closest_point(global_position), graph.get_closest_point(target))
	path.append(target)


func patrol() -> void:
	var room: Array = rooms.pick_random()
	var door: Dictionary = game.doors[room[0]]
	if door.lock == "" and door.planks.is_empty():
		go_to(room[1])


func sees_player() -> bool:
	if game.hidden_now:
		return false
	var to := player.global_position - global_position
	if to.length() > 22 or abs(to.y) > 4:
		return false
	# لا ترى خلف ظهرها إلا من قريب
	if to.length() > 4 and (-global_basis.z).dot(to.normalized()) < 0.2:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.6,
		player.global_position + Vector3.UP * (0.8 if player.crouching else 1.5))
	query.exclude = [player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _physics_process(delta: float) -> void:
	# تنتظر أثناء قراءة الأوراق
	var reading: bool = not player.is_physics_processing() and not game.hidden_now
	if not game.trapped or reading or player.position.z > 20:
		return
	if not active:
		delay -= delta
		if delay <= 0:
			appear()
		return
	var seen := sees_player()
	think -= delta
	if seen:
		if not chasing:
			story.play("laugh", -4)
			story.queue.push_front("ياسين: إنها هي... يجب أن أهرب!")
			story.wait = 0.0
		chasing = true
		if think <= 0:
			go_to(player.global_position)
			think = 0.4
	elif think <= 0:
		var distance := global_position.distance_to(player.global_position)
		var walking: bool = player.velocity.length() > 0.5 and not player.crouching
		if game.hidden_now and game.noise_level > 60 and distance < 16:
			go_to(player.global_position)  # سمعت صوتك في الخزانة
			chasing = true
			think = 1.0
		elif walking and distance < 8:
			go_to(player.global_position)  # سمعت خطواتك
			think = 1.0
		elif path.is_empty():
			chasing = false
			patrol()
			think = 1.0
	move(delta, seen)
	var gap := global_position.distance_to(player.global_position)
	var loud: bool = game.hidden_now and game.noise_level > 60
	if gap < (2.0 if loud else 1.1) and (not game.hidden_now or loud):
		catch_player()


func move(delta: float, seen: bool) -> void:
	var speed: float = player.walk_speed if chasing else 2.5
	var target := global_position
	if seen and abs(player.global_position.y - global_position.y) < 0.6:
		target = player.global_position  # تتجه إليك مباشرة
	elif not path.is_empty():
		target = path[0]
		if global_position.distance_to(target) < 0.3:
			path.remove_at(0)
	var flat := target - global_position
	if Vector2(flat.x, flat.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 10.0 * delta)
	global_position = global_position.move_toward(target, speed * delta)
	# تفتح الأبواب غير المقفلة
	for door in game.doors:
		if not door.open and door.lock == "" and door.planks.is_empty() and global_position.distance_to(door.center) < 1.8:
			door.open = true
			create_tween().tween_property(door.pivot, "rotation:y", deg_to_rad(95.0) * door.side, 0.3)
			story.play("creak", -12)


func appear() -> void:
	active = true
	visible = true
	chasing = false
	path.clear()
	global_position = Vector3(0, 12, -13)  # أعلى القصر


func catch_player() -> void:
	active = false
	visible = false
	delay = 10.0
	if game.hidden_now:
		game.set_hidden(false, {})
	var layer := CanvasLayer.new()
	layer.layer = 5
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var face := TextureRect.new()
	face.texture = load("res://villain_face.png")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(face)
	add_child(layer)
	var scream: AudioStreamWAV = story.synth(1.2, func(t): return (sin(TAU * (900 - 300 * t) * t + 5 * sin(TAU * 40 * t)) + randf_range(-0.5, 0.5)) * (1.0 - t / 1.2))
	story.sounds.scream = scream
	story.play("scream", 0)
	player.position = Vector3(0, 0.1, 12)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	await get_tree().create_timer(2.0).timeout
	player.set_physics_process(true)
	layer.queue_free()
