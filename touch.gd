extends CanvasLayer

# أزرار اللمس للهاتف. اجعل TEST := true لتجربتها على الحاسوب بالفأرة
const TEST := false
const STICK := Vector2(190, 520)
const BUTTONS := {"interact": Vector2(1140, 470), "jump": Vector2(1010, 590), "crouch": Vector2(1160, 620)}
const NAMES := {"interact": "E", "jump": "↑", "crouch": "C"}

var player: CharacterBody3D
var pad: Control
var stick_finger := -1
var look_finger := -1
var held := {}  # رقم الإصبع -> الزر


func _ready() -> void:
	if not (OS.has_feature("mobile") or TEST):
		queue_free()
		return
	layer = 2
	player = get_parent().get_node("Player")
	player.mouse_sensitivity = 0.0  # حتى لا يدير إصبع الحركة الكاميرا
	if OS.has_feature("android"):
		OS.request_permission("RECORD_AUDIO")
	pad = Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(draw_pad)
	add_child(pad)


# أماكن الأزرار تتبع حافة الشاشة مهما كان عرضها
func place(pos: Vector2) -> Vector2:
	var screen := get_viewport().get_visible_rect().size
	if pos.x > 640:
		pos.x += screen.x - 1280
	pos.y += screen.y - 720
	return pos


func draw_pad() -> void:
	pad.draw_circle(place(STICK), 110, Color(1, 1, 1, 0.15))
	var font := ThemeDB.fallback_font
	for action in BUTTONS:
		var at := place(BUTTONS[action])
		pad.draw_circle(at, 60, Color(1, 1, 1, 0.2))
		pad.draw_string(font, at + Vector2(-12, 14), NAMES[action], HORIZONTAL_ALIGNMENT_LEFT, -1, 40)


func send(action: String, strength: float) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = strength > 0.0
	event.strength = strength
	Input.parse_input_event(event)


func move_stick(pos: Vector2) -> void:
	var v := ((pos - place(STICK)) / 90.0).limit_length(1.0)
	send("move_right", maxf(v.x, 0.0))
	send("move_left", maxf(-v.x, 0.0))
	send("move_back", maxf(v.y, 0.0))
	send("move_forward", maxf(-v.y, 0.0))


func _input(event: InputEvent) -> void:
	var touch := event is InputEventScreenTouch
	var drag := event is InputEventScreenDrag
	if TEST:
		if event is InputEventMouseButton:
			touch = true
		elif event is InputEventMouseMotion and event.button_mask != 0:
			drag = true
	if not touch and not drag:
		return
	var finger: int = event.index if "index" in event else 0
	if touch and event.pressed:
		for action in BUTTONS:
			if event.position.distance_to(place(BUTTONS[action])) < 70:
				held[finger] = action
				send(action, 1.0)
				return
		if event.position.distance_to(place(STICK)) < 180:
			stick_finger = finger
			move_stick(event.position)
		else:
			look_finger = finger
	elif touch:
		if held.has(finger):
			send(held[finger], 0.0)
			held.erase(finger)
		if finger == stick_finger:
			stick_finger = -1
			move_stick(place(STICK))
		if finger == look_finger:
			look_finger = -1
	elif finger == stick_finger:
		move_stick(event.position)
	elif finger == look_finger:
		var pivot: Node3D = player.get_node("CameraPivot")
		pivot.rotation.y -= event.relative.x * 0.005
		pivot.rotation.x = clamp(pivot.rotation.x - event.relative.y * 0.005, deg_to_rad(-70), deg_to_rad(30))
