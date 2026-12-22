extends CharacterBody3D

# هذه القيم تستطيع تغييرها من نافذة Inspector
@export var walk_speed := 4.0
@export var run_speed := 8.0
@export var jump_velocity := 5.0
@export var mouse_sensitivity := 0.003

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var model: Node3D = $Model
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D


func _ready() -> void:
	# تعريف أزرار التحكم
	add_key("move_forward", KEY_W)
	add_key("move_back", KEY_S)
	add_key("move_left", KEY_A)
	add_key("move_right", KEY_D)
	add_key("run", KEY_SHIFT)
	add_key("jump", KEY_SPACE)
	# حتى لا تصطدم الكاميرا بالشخصية نفسها
	spring_arm.add_excluded_object(get_rid())
	# إخفاء مؤشر الفأرة وحبسه داخل النافذة
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key  # يعمل حتى لو كانت لوحة المفاتيح بالعربية
	InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	# تدوير الكاميرا بالفأرة
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		camera_pivot.rotation.x -= event.relative.y * mouse_sensitivity
		camera_pivot.rotation.x = clamp(camera_pivot.rotation.x, deg_to_rad(-70), deg_to_rad(30))
	# Esc يحرر الفأرة، والنقر يعيد حبسها
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	# الجاذبية
	if not is_on_floor():
		velocity.y -= gravity * delta
	# القفز
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# اتجاه الحركة نسبةً إلى اتجاه الكاميرا
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_pivot.rotation.y)
	var speed := run_speed if Input.is_action_pressed("run") else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	# تدوير الشخصية بنعومة نحو اتجاه المشي
	if direction.length() > 0.1:
		var target := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, 12.0 * delta)

	move_and_slide()

	# إذا سقطت من الأرضية تعود إلى البداية
	if position.y < -10:
		position = Vector3(0, 1, 0)
		velocity = Vector3.ZERO
