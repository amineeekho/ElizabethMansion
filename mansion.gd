@tool
extends Node3D

# قصر أوروبي من ثلاثة طوابق. الأرقام بالمتر
const H := 6.0  # ارتفاع الطابق
const WALL := Color(0.62, 0.56, 0.47)
const MARBLE := Color(0.78, 0.76, 0.72)
const WOOD := Color(0.25, 0.12, 0.06)
const RED := Color(0.42, 0.03, 0.06)
const BLUE := Color(0.08, 0.12, 0.35)
const GOLD := Color(0.8, 0.6, 0.18)
const STEEL := Color(0.4, 0.43, 0.45)

# غرف كل طابق: ثلاث في اليسار ثم ثلاث في اليمين (من الخلف إلى الأمام)
const ROOMS := [
	["kitchen", "toilet", "dining", "kitchen", "bath", "salon"],
	["bed", "bath", "bed", "bed", "toilet", "bed"],
	["royal", "toilet", "library", "royal", "bath", "bed"],
]

var doors: Array = []
var hint: Label
var pictures: Array = []
var next_picture := 0
var closets: Array = []
var hidden_now := false
var hide_cam: Camera3D
var gray: ColorRect
var meter: VBoxContainer
var bar: ProgressBar
var mic: AudioStreamPlayer
var capture: AudioEffectCapture
var noise_level := 0.0  # من 0 إلى 100 (ستستعمله العجوز لاحقاً)


func _ready() -> void:
	setup_world()
	load_pictures()
	for level in 3:
		build_floor(level)
	build_windows()
	slab(18.0, 99.0)  # السقف
	build_closets()
	build_stairs(0, -4.0)
	build_stairs(1, 4.0)
	build_outside()
	if Engine.is_editor_hint():
		return
	$Player.position = Vector3(0, 0.1, 41)
	$Player/CameraPivot/SpringArm3D.spring_length = 3.5
	var layer := CanvasLayer.new()
	hint = Label.new()
	hint.position = Vector2(40, 40)
	hint.add_theme_font_size_override("font_size", 30)
	layer.add_child(hint)
	add_child(layer)
	setup_hiding()
	add_child(load("res://story.gd").new())
	add_child(load("res://puzzle.gd").new())
	add_child(load("res://villain.gd").new())
	add_child(load("res://touch.gd").new())
	add_child(load("res://menu.gd").new())


func build_floor(level: int) -> void:
	var y := level * H
	if level > 0:
		# فتحة الدرج: يسار للطابق الأول ويمين للثاني
		slab(y, -4.0 if level == 1 else 4.0)
	else:
		slab(0.0, 99.0)
	for side in [-1, 1]:
		for z in [-13, 0, 13]:
			wall(Vector3(24 * side, y + 2.75, z), Vector3(0.5, 5.5, 14 if z != 0 else 12))
		if level == 0:
			# فتحة المدخل الرئيسي
			wall(Vector3(13 * side, 2.75, 20), Vector3(22, 5.5, 0.5))
			wall(Vector3(side, 4.75, 20), Vector3(2, 1.5, 0.5))
		else:
			wall(Vector3(12 * side, y + 2.75, 20), Vector3(24, 5.5, 0.5))
		wall(Vector3(12 * side, y + 2.75, -20), Vector3(24, 5.5, 0.5))
		var x: float = 8.0 * side
		# جدار القاعة بين الأبواب
		for part in [[-17.1, 5.8], [-6.5, 10.6], [6.5, 10.6], [17.1, 5.8]]:
			wall(Vector3(x, y + 2.75, part[0]), Vector3(0.4, 5.5, part[1]))
		for i in 3:
			var z: float = [-13.0, 0.0, 13.0][i]
			box(Vector3(x, y + 4.5, z), Vector3(0.4, 2, 2.4), WALL)
			door(Vector3(x, y, z), side)
			var room: String = ROOMS[level][i + (0 if side < 0 else 3)]
			furnish(room, Vector3(16 * side, y, z), side)
			lamp(Vector3(16 * side, y + 4.6, z))
		for z in [-6, 6]:
			wall(Vector3(16 * side, y + 2.75, z), Vector3(16, 5.5, 0.3))
	lamp(Vector3(0, y + 4.6, -12))
	lamp(Vector3(0, y + 4.6, 12))
	for x in [-7, 7]:
		for z in [-7, 7]:
			box(Vector3(x, y + 2.75, z), Vector3(0.7, 5.5, 0.7), MARBLE)
	box(Vector3(0, y + 0.01, 13), Vector3(3, 0.02, 12), RED, false)
	decorate_hall(Vector3(0, y, 0))


# الأرضية مقسمة إلى قطع حتى تعمل الإضاءة جيداً
func slab(y: float, hole_x: float) -> void:
	for xr in [[-24.0, -8.0], [-8.0, 8.0], [8.0, 24.0]]:
		for zr in [[-20.0, -6.0], [-6.0, 6.0], [6.0, 20.0]]:
			var parts := [xr]
			if hole_x < 90 and xr[0] == -8.0 and zr[0] == -6.0:
				parts = [[-8.0, hole_x - 1.5], [hole_x + 1.5, 8.0]]
			for p in parts:
				box(Vector3((p[0] + p[1]) / 2, y - 0.25, (zr[0] + zr[1]) / 2),
					Vector3(p[1] - p[0], 0.5, zr[1] - zr[0]), MARBLE.darkened(0.45))
	if hole_x < 90:
		# حاجز حول الفتحة
		for s in [-1.6, 1.6]:
			box(Vector3(hole_x + s, y + 0.55, 0), Vector3(0.15, 1.1, 12), GOLD)
		box(Vector3(hole_x, y + 0.55, 6.1), Vector3(3.3, 1.1, 0.15), GOLD)


func build_stairs(level: int, x: float) -> void:
	var y := level * H
	var angle := atan(0.5)
	# منحدر يمشي عليه اللاعب، وفوقه درجات للشكل
	var ramp := box(Vector3(x, y + 3.0 - 0.17, 0), Vector3(3, 0.3, 13.42), WOOD)
	ramp.rotation.x = angle
	for i in 24:
		box(Vector3(x, y + 0.25 * i, 5.75 - 0.5 * i), Vector3(3, 0.25, 0.5), RED, false)


func door(pos: Vector3, side: int) -> void:
	var pivot := Node3D.new()
	pivot.position = pos + Vector3(0, 0, -1.2)
	add_child(pivot)
	var body := box(Vector3(0, 1.75, 1.2), Vector3(0.18, 3.5, 2.36), WOOD, true, pivot)
	box(Vector3(0, -0.2, 0.9), Vector3(0.35, 0.12, 0.12), GOLD, false, body)
	doors.append({"pivot": pivot, "center": pos, "side": side, "open": false})


func furnish(room: String, c: Vector3, s: int) -> void:
	extras(room, c, s)
	match room:
		"bed", "royal":
			var cloth := RED if room == "royal" else BLUE
			item(c, 4 * s, 0.4, 0, Vector3(4, 0.8, 3.5), cloth)
			item(c, 6.2 * s, 1.6, 0, Vector3(0.3, 3.2, 3.8), GOLD if room == "royal" else WOOD)
			item(c, 3 * s, 1.75, -5, Vector3(3, 3.5, 1), WOOD)
		"kitchen":
			item(c, 6.8 * s, 0.55, 0, Vector3(1.2, 1.1, 11), STEEL)
			item(c, 1 * s, 0.5, 0, Vector3(4, 1, 2), WOOD)
		"dining":
			item(c, 1 * s, 0.9, 0, Vector3(9, 0.2, 2.4), WOOD)
			item(c, 1 * s, 0.4, 0, Vector3(1, 0.8, 1), WOOD)
			for x in [-3, -1, 1, 3, 5]:
				for z in [-2, 2]:
					item(c, x * s, 0.7, z, Vector3(0.8, 1.4, 0.8), RED)
		"bath":
			item(c, 4 * s, 0.45, -3, Vector3(3.5, 0.9, 1.8), MARBLE)
			item(c, 7 * s, 0.6, 2, Vector3(0.9, 1.2, 2), MARBLE)
		"toilet":
			for z in [-3, 0, 3]:
				item(c, 6.8 * s, 0.35, z, Vector3(0.9, 0.7, 0.7), MARBLE)
				item(c, 6 * s, 1.4, z + 1.5, Vector3(3, 2.8, 0.12), WOOD)
		"library":
			for x in [-3, 1, 5]:
				item(c, x * s, 2, -4, Vector3(3, 4, 0.8), WOOD)
				item(c, x * s, 2, 4, Vector3(3, 4, 0.8), WOOD)
		"salon":
			item(c, 2 * s, 0.02, 0, Vector3(9, 0.02, 7), RED)
			item(c, 2 * s, 0.6, -3, Vector3(5, 1.2, 1.4), BLUE)
			item(c, 2 * s, 0.6, 3, Vector3(5, 1.2, 1.4), BLUE)
			item(c, 7 * s, 1.2, 0, Vector3(0.8, 2.4, 3), MARBLE)


func item(c: Vector3, x: float, y: float, z: float, size: Vector3, color: Color) -> void:
	box(c + Vector3(x, y, z), size, color)


func _process(delta: float) -> void:
	if hint:
		update_entrance(delta)
	if hidden_now:
		update_meter(delta)
		hint.text = "E : اخرج من الخزانة"
	elif hint and not nearest_closet().is_empty():
		hint.text = "E : اختبئ"
	elif hint:
		var d := nearest_door()
		hint.text = "" if d.is_empty() else ("E : أغلق الباب" if d.open else "E : افتح الباب")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if hidden_now:
			set_hidden(false, {})
			return
		var closet := nearest_closet()
		if not closet.is_empty():
			set_hidden(true, closet)
			return
		var d := nearest_door()
		if not d.is_empty():
			d.open = not d.open
			var angle: float = deg_to_rad(95.0) * d.side if d.open else 0.0
			create_tween().tween_property(d.pivot, "rotation:y", angle, 0.6)


func nearest_door() -> Dictionary:
	for d in doors:
		if $Player.position.distance_to(d.center) < 2.8:
			return d
	return {}


func wall(pos: Vector3, size: Vector3) -> void:
	box(pos, size, WALL)


func box(pos: Vector3, size: Vector3, color: Color, solid := true, parent: Node = self) -> Node3D:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	node.position = pos
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	node.add_child(mesh)
	if solid:
		var collision := CollisionShape3D.new()
		collision.shape = BoxShape3D.new()
		collision.shape.size = size
		node.add_child(collision)
	parent.add_child(node)
	return node


func lamp(pos: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color(1.0, 0.72, 0.45)
	light.light_energy = 1.4
	light.omni_range = 13.0
	add_child(light)


func setup_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.045, 0.085)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.37, 0.55)
	env.ambient_light_energy = 0.6
	world.environment = env
	add_child(world)


# أثاث وزينة إضافية. عدّل الأرقام لتحريك القطع
func extras(room: String, c: Vector3, s: int) -> void:
	# ثريا ولوحتان في كل غرفة
	deco(c, 0, 5.2, 0, Vector3(0.08, 0.6, 0.08), GOLD)
	deco(c, 0, 4.9, 0, Vector3(1.6, 0.1, 0.2), GOLD)
	deco(c, 0, 4.9, 0, Vector3(0.2, 0.1, 1.6), GOLD)
	var wz := 6.72 if abs(c.z) > 1 else 5.82
	for z in [-wz, wz]:
		painting(c + Vector3(-2 * s, 3.9, z), 0.0 if z < 0 else 180.0)
	match room:
		"bed", "royal":
			deco(c, 3 * s, 0.02, 0, Vector3(7, 0.02, 6), RED.darkened(0.3))
			deco(c, 4 * s, 0.85, 0, Vector3(3, 0.15, 3.52), MARBLE)
			for z in [-1, 1]:
				deco(c, 5.4 * s, 0.95, z * 0.8, Vector3(0.7, 0.3, 1.1), MARBLE)
				item(c, 5.6 * s, 0.4, z * 2.5, Vector3(0.9, 0.8, 0.9), WOOD)
				deco(c, 5.6 * s, 1.05, z * 2.5, Vector3(0.25, 0.5, 0.25), GOLD)
			item(c, 1.2 * s, 0.35, 0, Vector3(0.8, 0.7, 2), WOOD)  # صندوق
			table(c, -3 * s, 4.6)
		"kitchen":
			for x in [-4, -2, 0, 2, 4]:
				item(c, x * s, 0.55, -5.3, Vector3(1.8, 1.1, 1), WOOD)
				deco(c, x * s, 1.35, -5.3, Vector3(0.6, 0.5, 0.6), STEEL)
			for x in [3, 4.2, 5.4]:
				item(c, x * s, 0.6, 5.2, Vector3(1, 1.2, 1), WOOD.lightened(0.15))  # براميل
		"dining":
			for x in [-2, 1, 4]:
				deco(c, x * s, 1.25, 0, Vector3(0.12, 0.5, 0.12), GOLD)
			item(c, 7.2 * s, 0.6, 0, Vector3(1, 1.2, 6), WOOD)
		"bath":
			for z in [-1, 1]:
				item(c, z * 2 * s, 0.5, 5.3, Vector3(1.2, 1, 0.8), MARBLE)
				deco(c, z * 2 * s, 2.1, 5.8, Vector3(1, 1.4, 0.06), STEEL.lightened(0.4))
			item(c, -3 * s, 1.2, -5.3, Vector3(2, 2.4, 0.8), WOOD)
		"toilet":
			for x in [-3, 0, 3]:
				item(c, x * s, 0.5, 5.3, Vector3(1.2, 1, 0.8), MARBLE)
				deco(c, x * s, 2.1, 5.8, Vector3(1, 1.4, 0.06), STEEL.lightened(0.4))
		"library":
			table(c, 1 * s, 0)
			item(c, 7.3 * s, 2, 0, Vector3(0.8, 4, 6), WOOD)
		"salon":
			table(c, 2 * s, 0)
			for x in [-2, 6]:
				item(c, x * s, 0.6, 0, Vector3(1.2, 1.2, 1.4), RED)
			item(c, -3 * s, 0.7, 4.8, Vector3(2.6, 1.4, 1.4), Color(0.03, 0.03, 0.03))  # بيانو


func decorate_hall(c: Vector3) -> void:
	for x in [-7.4, 7.4]:
		for z in [-4, 4]:
			item(c, x, 0.55, z, Vector3(0.8, 1.1, 2.4), WOOD)
			deco(c, x, 1.4, z, Vector3(0.4, 0.6, 0.4), BLUE)  # مزهرية
		for z in [-18.5, 18.5]:
			# تمثال فارس
			item(c, x, 0.9, z, Vector3(0.6, 1.8, 0.7), STEEL)
			deco(c, x, 2.05, z, Vector3(0.45, 0.45, 0.45), STEEL)
	item(c, -3, 1.6, -19.3, Vector3(1.2, 3.2, 0.7), WOOD)  # ساعة كبيرة
	deco(c, -3, 2.6, -18.9, Vector3(0.7, 0.7, 0.05), MARBLE)


func table(c: Vector3, x: float, z: float) -> void:
	item(c, x, 0.8, z, Vector3(2.2, 0.12, 1.3), WOOD)
	item(c, x, 0.4, z, Vector3(0.3, 0.7, 0.3), WOOD)
	item(c, x, 0.5, z - 1.1, Vector3(0.8, 1, 0.7), RED)


func deco(c: Vector3, x: float, y: float, z: float, size: Vector3, color: Color) -> void:
	box(c + Vector3(x, y, z), size, color, false)


# نوافذ على الجدران الخارجية. المنظر مرسوم بـ shader وليس عالماً حقيقياً
func build_windows() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;

float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x),
		mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y);
}
// خط يمثل غصناً
float branch(vec2 p, vec2 a, vec2 b, float w) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return step(length(p - a - ab * t), w * (1.0 - 0.6 * t));
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	vec3 col = mix(vec3(0.10, 0.12, 0.15), vec3(0.02, 0.03, 0.07), p.y);
	col += vec3(0.6, 0.65, 0.55) * smoothstep(0.11, 0.09, length(p - vec2(0.72, 0.78)));
	float cloud = noise(p * vec2(3.0, 6.0) + vec2(TIME * 0.15, 0.0));
	col = mix(col, vec3(0.08, 0.09, 0.11), smoothstep(0.35, 0.8, cloud) * 0.85);
	// البرق
	float flash = step(0.93, rnd(vec2(floor(TIME * 0.6), 1.0))) * step(0.5, fract(TIME * 7.0));
	col += flash * vec3(0.35, 0.4, 0.55);
	// الأشجار الميتة والأرض
	float tree = branch(p, vec2(0.22, 0.0), vec2(0.27, 0.55), 0.045);
	tree += branch(p, vec2(0.25, 0.35), vec2(0.05, 0.62), 0.018);
	tree += branch(p, vec2(0.26, 0.45), vec2(0.48, 0.68), 0.018);
	tree += branch(p, vec2(0.27, 0.53), vec2(0.20, 0.82), 0.015);
	tree += branch(p, vec2(0.85, 0.0), vec2(0.82, 0.34), 0.025);
	tree += branch(p, vec2(0.83, 0.22), vec2(0.96, 0.44), 0.01);
	tree += step(p.y, 0.08 + 0.05 * noise(vec2(p.x * 8.0, 0.0)));
	col = mix(col, vec3(0.004), min(tree, 1.0));
	// المطر
	vec2 r = vec2((p.x + p.y * 0.15) * 60.0, p.y * 6.0 + TIME * 9.0);
	col += 0.12 * step(0.93, rnd(floor(r)));
	ALBEDO = col;
}
"""
	var glass := ShaderMaterial.new()
	glass.shader = shader
	for level in 3:
		var y := level * H + 3.4
		# الجانبان
		for z in [-17, -9, -4, 4, 9, 17]:
			window(Vector3(-23.72, y, z), 90, glass)
			window(Vector3(23.72, y, z), -90, glass)
		# الأمام والخلف
		for x in [-20, -11, -5, 5, 11, 20]:
			window(Vector3(x, y, -19.72), 0, glass)
			window(Vector3(x, y, 19.72), 180, glass)


func window(pos: Vector3, turn: float, glass: Material) -> void:
	var frame := Node3D.new()
	frame.position = pos
	frame.rotation_degrees.y = turn
	add_child(frame)
	var view := MeshInstance3D.new()
	view.mesh = QuadMesh.new()
	view.mesh.size = Vector2(2.2, 2.8)
	view.material_override = glass
	frame.add_child(view)
	for x in [-1.15, 0.0, 1.15]:
		box(Vector3(x, 0, 0.04), Vector3(0.1, 2.9, 0.08), WOOD, false, frame)
	for y in [-1.45, 0.5, 1.45]:
		box(Vector3(0, y, 0.04), Vector3(2.4, 0.1, 0.08), WOOD, false, frame)
	# ستائر
	for x in [-1.4, 1.4]:
		box(Vector3(x, -0.1, 0.1), Vector3(0.4, 3.3, 0.1), RED.darkened(0.4), false, frame)


# يقرأ كل الصور الموجودة في مجلد paintings
func load_pictures() -> void:
	pictures.clear()
	next_picture = 0
	for file in ResourceLoader.list_directory("res://paintings"):
		if file.get_extension().to_lower() in ["jpg", "jpeg", "png", "webp"]:
			var picture = load("res://paintings/" + file)
			if picture is Texture2D:
				pictures.append(picture)
			else:
				push_warning("تعذرت قراءة الصورة: " + file)


func painting(pos: Vector3, turn: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = turn
	add_child(holder)
	var size := Vector2(2.2, 1.6)
	var texture: Texture2D = null
	if not pictures.is_empty():
		texture = pictures[next_picture % pictures.size()]
		next_picture += 1
		# نحافظ على أبعاد الصورة الأصلية
		var ratio := float(texture.get_width()) / texture.get_height()
		size = Vector2(min(2.4, 1.8 * ratio), min(1.8, 2.4 / ratio))
	box(Vector3.ZERO, Vector3(size.x + 0.2, size.y + 0.2, 0.08), GOLD, false, holder)
	var canvas := MeshInstance3D.new()
	canvas.mesh = QuadMesh.new()
	canvas.mesh.size = size
	canvas.position.z = 0.05
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	material.albedo_color = Color(0.65, 0.65, 0.65) if texture else BLUE
	canvas.material_override = material
	holder.add_child(canvas)


# ---------- الاختباء ----------
func build_closets() -> void:
	closets.clear()
	for level in 3:
		# غرفة خلفية يساراً وغرفة أمامية يميناً
		for side in [-1, 1]:
			var c := Vector3(16 * side, level * H, 13 * side)
			var toward: int = -side  # نحو الجدار الداخلي للغرفة
			var pos := c + Vector3(-6 * side, 1.6, 6.2 * toward)
			box(pos, Vector3(2, 3.2, 1.1), WOOD.darkened(0.35))
			# خط بين البابين ومقبضان
			box(pos + Vector3(0, 0, -0.57 * toward), Vector3(0.05, 3, 0.03), GOLD, false)
			for x in [-0.2, 0.2]:
				box(pos + Vector3(x, 0, -0.6 * toward), Vector3(0.08, 0.35, 0.08), GOLD, false)
			closets.append({
				"front": c + Vector3(-6 * side, 0, 4.9 * toward),
				"cam": c + Vector3(6 * side, 5.2, -5 * toward),
				"look": c + Vector3(-2 * side, 0.8, 1.5 * toward),
			})


func nearest_closet() -> Dictionary:
	for closet in closets:
		if $Player.position.distance_to(closet.front) < 1.6:
			return closet
	return {}


func setup_hiding() -> void:
	hide_cam = Camera3D.new()
	hide_cam.fov = 85.0
	add_child(hide_cam)

	# طبقة الأبيض والأسود
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
void fragment() {
	float g = dot(texture(screen, SCREEN_UV).rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(g), 1.0);
}
"""
	gray = ColorRect.new()
	gray.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gray.material = ShaderMaterial.new()
	gray.material.shader = shader
	gray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gray.visible = false
	layer.add_child(gray)

	# مقياس الصوت
	var top := CanvasLayer.new()
	top.layer = 2
	add_child(top)
	meter = VBoxContainer.new()
	meter.position = Vector2(440, 640)
	var title := Label.new()
	title.text = "مستوى صوتك"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meter.add_child(title)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(400, 24)
	bar.show_percentage = false
	meter.add_child(bar)
	meter.visible = false
	top.add_child(meter)

	# الميكروفون: قناة صامتة حتى لا تسمع صوتك
	var index := AudioServer.get_bus_index("Mic")
	if index == -1:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, "Mic")
		AudioServer.set_bus_mute(index, true)
		AudioServer.add_bus_effect(index, AudioEffectCapture.new())
	capture = AudioServer.get_bus_effect(index, 0)
	mic = AudioStreamPlayer.new()
	mic.stream = AudioStreamMicrophone.new()
	mic.bus = "Mic"
	add_child(mic)


func set_hidden(value: bool, closet: Dictionary) -> void:
	hidden_now = value
	var player: CharacterBody3D = $Player
	player.velocity = Vector3.ZERO
	player.visible = not value
	player.set_physics_process(not value)
	player.set_process_unhandled_input(not value)
	gray.visible = value
	meter.visible = value
	noise_level = 0.0
	bar.value = 0.0
	if value:
		hide_cam.look_at_from_position(closet.cam, closet.look)
		hide_cam.make_current()
		capture.clear_buffer()
		mic.play()
	else:
		mic.stop()
		$Player/CameraPivot/SpringArm3D/Camera3D.make_current()


func update_meter(delta: float) -> void:
	var loudness := 0.0
	var frames := capture.get_frames_available()
	if frames > 0:
		var sum := 0.0
		for sample in capture.get_buffer(frames):
			sum += sample.x * sample.x
		var db := linear_to_db(sqrt(sum / frames) + 0.00001)
		loudness = clamp((db + 60.0) / 50.0, 0.0, 1.0) * 100.0
	noise_level = lerp(noise_level, loudness, min(10.0 * delta, 1.0))
	bar.value = noise_level
	# أخضر = هادئ ، أحمر = صوتك مرتفع
	bar.modulate = Color.RED if noise_level > 60 else Color.GREEN


# ---------- الخارج: الحديقة والسياج والمدخل ----------
var gate_leaves: Array = []
var door_leaves: Array = []
var gate_open := false
var door_open := false
var trapped := false
var shake := 0.0


func outside(pos: Vector3, size: Vector3, color: Color, solid := false, parent: Node = self) -> Node3D:
	var node := box(pos, size, color, solid, parent)
	node.get_child(0).layers = 2  # ليضيئه القمر دون داخل القصر
	return node


func build_outside() -> void:
	gate_leaves.clear()
	door_leaves.clear()
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45, 30, 0)
	moon.light_color = Color(0.5, 0.6, 0.9)
	moon.light_energy = 0.7
	moon.light_cull_mask = 2
	add_child(moon)

	# العشب (قطع صغيرة) حول القصر
	for x in range(-45, 50, 10):
		for z in range(-40, 50, 10):
			# أخفض بقليل من أرضية القصر حتى لا يرتعش السطحان
			outside(Vector3(x, -0.52, z), Vector3(10, 1, 10), Color(0.07, 0.14, 0.08), true)
	outside(Vector3(0, 0.01, 33), Vector3(5, 0.02, 26), Color(0.3, 0.29, 0.28))  # الممر
	# حدود غير مرئية حتى لا تسقط
	for edge in [[Vector3(-50, 2, 5), Vector3(1, 4, 100)], [Vector3(50, 2, 5), Vector3(1, 4, 100)],
			[Vector3(0, 2, -45), Vector3(100, 4, 1)], [Vector3(0, 2, 50), Vector3(100, 4, 1)]]:
		box(edge[0], edge[1], Color.BLACK).get_child(0).visible = false

	build_fence()
	build_garden()

	# نوافذ خافتة من الخارج
	for y in [3.0, 9.0, 15.0]:
		for x in [-19, -13, -7, 7, 13, 19]:
			for z in [-20.28, 20.28]:
				outside(Vector3(x, y, z), Vector3(1.8, 2.6, 0.05), Color(0.45, 0.32, 0.1))
		for z in [-14, -5, 5, 14]:
			for x in [-24.28, 24.28]:
				outside(Vector3(x, y, z), Vector3(0.05, 2.6, 1.8), Color(0.45, 0.32, 0.1))
	for x in [-23, 23]:
		for z in [-19, 19]:
			outside(Vector3(x, 20.5, z), Vector3(3, 5, 3), Color(0.2, 0.18, 0.17))  # أبراج
			outside(Vector3(x, 23.8, z), Vector3(1.6, 1.8, 1.6), Color(0.1, 0.04, 0.04))

	# باب القصر بمصراعين
	for side in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(2 * side, 0, 20)
		add_child(pivot)
		var leaf := box(Vector3(-side, 2, 0), Vector3(1.98, 4, 0.25), WOOD, true, pivot)
		box(Vector3(-0.7 * side, 0, 0.18), Vector3(0.12, 0.5, 0.1), GOLD, false, leaf)
		door_leaves.append(pivot)
		lamp(Vector3(3.5 * side, 3.5, 22))


func build_fence() -> void:
	var iron := Color(0.02, 0.02, 0.025)
	var points: Array = []
	for i in range(-36, 37):
		points.append(Vector3(i, 0, -32))
		if abs(i) > 3:
			points.append(Vector3(i, 0, 34))
	for i in range(-31, 34):
		points.append(Vector3(-36, 0, i))
		points.append(Vector3(36, 0, i))
	# القضبان ورؤوسها المدببة (MultiMesh لتبقى اللعبة سريعة)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(0.09, 2.8, 0.09)
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.13
	tip_mesh.height = 0.35
	for part in [[bar_mesh, 1.4, iron], [tip_mesh, 2.95, GOLD]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = part[0]
		many.instance_count = points.size()
		for i in points.size():
			many.set_instance_transform(i, Transform3D(Basis(), points[i] + Vector3(0, part[1], 0)))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = many
		var material := StandardMaterial3D.new()
		material.albedo_color = part[2]
		instance.material_override = material
		instance.layers = 2
		add_child(instance)
	# عوارض أفقية صلبة
	for y in [0.3, 2.4]:
		outside(Vector3(0, y, -32), Vector3(72, 0.12, 0.12), iron)
		for x in [-36, 36]:
			outside(Vector3(x, y, 1), Vector3(0.12, 0.12, 66), iron)
		for x in [-19.5, 19.5]:
			outside(Vector3(x, y, 34), Vector3(33, 0.12, 0.12), iron)
	for wall_part in [[Vector3(0, 1.5, -32), Vector3(72, 3, 0.2)], [Vector3(-36, 1.5, 1), Vector3(0.2, 3, 66)],
			[Vector3(36, 1.5, 1), Vector3(0.2, 3, 66)], [Vector3(-19.5, 1.5, 34), Vector3(33, 3, 0.2)],
			[Vector3(19.5, 1.5, 34), Vector3(33, 3, 0.2)]]:
		box(wall_part[0], wall_part[1], iron).get_child(0).visible = false
	# البوابة
	for side in [-1, 1]:
		outside(Vector3(3.4 * side, 2, 34), Vector3(0.8, 4, 0.8), Color(0.35, 0.33, 0.3), true)
		lamp(Vector3(3.4 * side, 4.6, 34.8))
		var pivot := Node3D.new()
		pivot.position = Vector3(3 * side, 0, 34)
		add_child(pivot)
		var leaf := box(Vector3(-1.5 * side, 1.5, 0), Vector3(2.95, 3, 0.1), iron, true, pivot)
		leaf.get_child(0).visible = false
		for i in 8:
			outside(Vector3(-1.3 + i * 0.37, 0, 0), Vector3(0.08, 3 + 0.4 * sin(i * 0.45), 0.08), iron, false, leaf)
		for y in [-1.2, 0.0, 1.1]:
			outside(Vector3(0, y, 0), Vector3(2.9, 0.1, 0.12), GOLD, false, leaf)
		gate_leaves.append(pivot)


func build_garden() -> void:
	var hedge := Color(0.05, 0.18, 0.08)
	for side in [-1, 1]:
		for z in [23, 31]:
			outside(Vector3(14 * side, 0.5, z), Vector3(18, 1, 1), hedge, true)
		for z in [24.5, 29.5]:
			for x in [6, 9, 18, 21]:
				outside(Vector3(x * side, 0.25, z), Vector3(1.6, 0.5, 1.6), Color(0.25, 0.03, 0.08))  # أزهار
		# نافورة
		outside(Vector3(13 * side, 0.3, 27), Vector3(3.5, 0.6, 3.5), MARBLE, true)
		outside(Vector3(13 * side, 1.3, 27), Vector3(0.5, 1.6, 0.5), MARBLE)
		outside(Vector3(30 * side, 0.6, 0), Vector3(1.5, 1.2, 30), hedge, true)
		# أشجار
		for z in [-28, -16, -4, 8, 20, 30]:
			var x: float = 33.0 * side
			outside(Vector3(x, 1.5, z), Vector3(0.5, 3, 0.5), WOOD, true)
			outside(Vector3(x, 4, z), Vector3(2.6, 2.4, 2.6), hedge.darkened(0.3))
		for x in [6, 15, 24]:
			outside(Vector3(x * side, 0.6, -26), Vector3(5, 1.2, 1.5), hedge, true)
			outside(Vector3(x * side, 1, -29), Vector3(0.8, 2, 0.8), MARBLE, true)  # تماثيل


func swing(leaves: Array, open: bool, time: float) -> void:
	for i in 2:
		var side := -1 if i == 0 else 1
		var angle := deg_to_rad(-100.0 * side) if open else 0.0
		# نوقف الحركة السابقة حتى لا تعيد فتح الباب بعد إغلاقه
		if leaves[i].has_meta("tween"):
			leaves[i].get_meta("tween").kill()
		var tween := create_tween()
		tween.tween_property(leaves[i], "rotation:y", angle, time)
		leaves[i].set_meta("tween", tween)


func update_entrance(delta: float) -> void:
	var p: Vector3 = $Player.position
	if not gate_open and abs(p.x) < 4 and p.z < 39 and p.z > 30:
		gate_open = true
		swing(gate_leaves, true, 2.5)
	if not door_open and not trapped and abs(p.x) < 5 and p.z < 24 and p.z > 20:
		door_open = true
		swing(door_leaves, true, 1.8)
	# فقط داخل القاعة خلف الباب، وليس في الحديقة
	if not trapped and abs(p.x) < 6 and p.z > 12 and p.z < 17.5 and p.y < 3:
		trapped = true
		swing(door_leaves, false, 0.18)
		slam()
	var camera: Camera3D = $Player/CameraPivot/SpringArm3D/Camera3D
	shake = max(shake - delta, 0.0)
	camera.h_offset = randf_range(-1, 1) * shake * 0.25
	camera.v_offset = randf_range(-1, 1) * shake * 0.25


# صوت ارتطام نصنعه بالكود، مع اهتزاز ورسالة
func slam() -> void:
	await get_tree().create_timer(0.18).timeout
	var rate := 22050
	var data := PackedByteArray()
	data.resize(rate * 4)
	for i in rate * 2:
		var t := float(i) / rate
		var v := sin(TAU * 55.0 * t) * exp(-2.5 * t) + randf_range(-1, 1) * exp(-9.0 * t)
		data.encode_s16(i * 2, int(clamp(v * 0.8, -1.0, 1.0) * 32000))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = rate
	sound.data = data
	var speaker := AudioStreamPlayer.new()
	speaker.stream = sound
	add_child(speaker)
	speaker.play()
	shake = 1.0
	var layer := CanvasLayer.new()
	var text := Label.new()
	text.text = "انغلق الباب... لم يعد هناك مخرج"
	text.add_theme_font_size_override("font_size", 46)
	text.add_theme_color_override("font_color", Color(0.8, 0.05, 0.05))
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(text)
	add_child(layer)
	await get_tree().create_timer(4.0).timeout
	layer.queue_free()
