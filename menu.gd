extends CanvasLayer

# الشاشة الرئيسية والإعدادات واللغة والنهاية
const CREATOR := "أمين المقداري"
const ACTIONS := {"move_forward": "إلى الأمام", "move_back": "إلى الخلف", "move_left": "يسار",
	"move_right": "يمين", "jump": "قفز", "crouch": "انحناء", "interact": "تفاعل"}

var lang := "ar"
var volume := 0.8
var waiting := ""
var labels: Array = []
var root: Control
var box: VBoxContainer


func _ready() -> void:
	name = "Menu"
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	labels = get_parent().find_children("*", "Label", true, false) + get_parent().find_children("*", "Label3D", true, false)
	get_tree().node_added.connect(func(n):
		if n is Label or n is Label3D:
			labels.append(n))
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	build_home()


func build_home() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var picture := ColorRect.new()
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float rect(vec2 p, vec2 c, vec2 h) { vec2 d = step(abs(p - c), h); return d.x * d.y; }
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	vec3 col = mix(vec3(0.09, 0.11, 0.17), vec3(0.01, 0.02, 0.05), p.y);
	col += vec3(0.6) * smoothstep(0.07, 0.06, length((p - vec2(0.82, 0.8)) * vec2(1.7, 1.0)));
	col += 0.05 * sin(p.x * 7.0 + TIME * 0.4 + sin(p.y * 9.0)) * p.y;
	float flash = step(0.92, rnd(vec2(floor(TIME * 0.7), 3.0))) * step(0.5, fract(TIME * 8.0));
	col += flash * 0.3;
	float house = rect(p, vec2(0.5, 0.25), vec2(0.26, 0.16)) + rect(p, vec2(0.25, 0.3), vec2(0.04, 0.24))
		+ rect(p, vec2(0.75, 0.3), vec2(0.04, 0.24)) + step(p.y, 0.56 - abs(p.x - 0.5) * 1.4) * step(0.3, p.y)
		+ step(p.y, 0.1) + step(p.y, 0.16) * step(0.7, fract(p.x * 70.0));
	col = mix(col, vec3(0.0), min(house, 1.0));
	vec2 w = vec2(fract(p.x * 16.0), fract(p.y * 11.0));
	float lit = rect(w, vec2(0.5), vec2(0.15, 0.25)) * rect(p, vec2(0.5, 0.25), vec2(0.23, 0.11));
	col += lit * step(0.6, rnd(floor(p * vec2(16.0, 11.0)))) * vec3(0.5, 0.3, 0.08);
	col += 0.14 * step(0.94, rnd(floor(vec2((p.x + p.y * 0.12) * 130.0, p.y * 9.0 + TIME * 11.0))));
	COLOR = vec4(col, 1.0);
}
"""
	picture.material = ShaderMaterial.new()
	picture.material.shader = shader
	root.add_child(picture)
	box = VBoxContainer.new()
	box.position = Vector2(440, 60)
	box.custom_minimum_size.x = 400
	root.add_child(box)
	show_main()


func clear() -> void:
	for child in box.get_children():
		child.queue_free()


func text(value: String, size := 24) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	box.add_child(label)
	return label


func button(value: String, action: Callable) -> void:
	var b := Button.new()
	b.text = translate(value)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(action)
	box.add_child(b)


func show_main() -> void:
	clear()
	text("قصر إلزابيث", 64)
	button("ابدأ", start)
	button("الإعدادات", show_settings)
	button("خروج", get_tree().quit)


func show_settings() -> void:
	clear()
	text("الإعدادات", 40)
	button("اللغة: العربية", func():
		lang = "en" if lang == "ar" else "ar"
		save_settings()
		show_settings())
	text("الصوت")
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = volume
	slider.value_changed.connect(func(v):
		volume = v
		apply_volume()
		save_settings())
	box.add_child(slider)
	for action in ACTIONS:
		var key := "..." if waiting == action else key_name(action)
		button(translate(ACTIONS[action]) + " : " + key, func():
			waiting = action
			show_settings())
	button("رجوع", func():
		waiting = ""
		show_main())


func _input(event: InputEvent) -> void:
	if waiting == "" or not (event is InputEventKey and event.pressed):
		return
	if event.physical_keycode != KEY_ESCAPE:
		var old := code_of(waiting)
		# إذا كان المفتاح مستعملاً نبدل المفتاحين
		for other in ACTIONS:
			if code_of(other) == event.physical_keycode:
				set_key(other, old)
		set_key(waiting, event.physical_keycode)
		save_settings()
	waiting = ""
	get_viewport().set_input_as_handled()
	show_settings()


func code_of(action: String) -> int:
	return InputMap.action_get_events(action)[0].physical_keycode


func key_name(action: String) -> String:
	return OS.get_keycode_string(code_of(action))


func set_key(action: String, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))


func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "lang", lang)
	file.set_value("game", "volume", volume)
	for action in ACTIONS:
		file.set_value("keys", action, code_of(action))
	file.save("user://settings.cfg")


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load("user://settings.cfg") == OK:
		lang = file.get_value("game", "lang", "ar")
		volume = file.get_value("game", "volume", 0.8)
		for action in ACTIONS:
			set_key(action, file.get_value("keys", action, code_of(action)))
	apply_volume()


func start() -> void:
	root.queue_free()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func translate(value: String) -> String:
	if lang == "ar":
		return value
	var keys := EN.keys()
	keys.sort_custom(func(a, b): return a.length() > b.length())
	for k in keys:
		value = value.replace(k, EN[k])
	return value


func _process(_delta: float) -> void:
	labels = labels.filter(func(l): return is_instance_valid(l))
	for label in labels:
		var value: String = label.text
		if value.begins_with("E : "):
			value = key_name("interact") + value.substr(1)
		value = value.replace("(E للإغلاق)", "(" + key_name("interact") + " للإغلاق)")
		value = translate(value)
		if value != label.text:
			label.text = value


func ending() -> void:
	if has_meta("ended"):
		return
	set_meta("ended", true)
	await get_tree().create_timer(3.0).timeout
	get_tree().paused = true
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	box = VBoxContainer.new()
	box.position = Vector2(340, 260)
	box.custom_minimum_size.x = 600
	black.add_child(box)
	text("النهاية", 140)
	await get_tree().create_timer(4.0).timeout
	clear()
	box.position.y = 720
	for line in ["قصر إلزابيث", " ", "صانع اللعبة", CREATOR, " ", "صاحب الفكرة", CREATOR, " ",
			"الشخصيات", "ياسين", "إلزابيث", " ", "شكراً على اللعب"]:
		text(line, 36)
	var roll := create_tween()
	roll.tween_property(box, "position:y", -750.0, 18.0)
	await roll.finished
	clear()
	box.position.y = 300
	button("خروج", get_tree().quit)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


const EN := {
	"إنها هي... يجب أن أهرب!": "It's her... I have to run!",
	"أمين المقداري": "Amine Elmakdari",
	"قصر إلزابيث": "Elizabeth's Mansion", "ابدأ": "Start", "الإعدادات": "Settings", "خروج": "Quit",
	"اللغة: العربية": "Language: English", "الصوت": "Volume", "رجوع": "Back",
	"إلى الأمام": "Forward", "إلى الخلف": "Backward", "يسار": "Left", "يمين": "Right", "قفز": "Jump", "انحناء": "Crouch", "تفاعل": "Interact",
	"النهاية": "THE END", "صانع اللعبة": "Game creator", "صاحب الفكرة": "Original idea", "الشخصيات": "Characters", "شكراً على اللعب": "Thanks for playing",
	"ياسين": "Yassine", "إلزابيث": "Elizabeth", "(همساً)": "(whispering)",
	"أسبوع كامل وإلزابيث غائبة... قالوا في المدرسة إنها مريضة.": "A whole week without Elizabeth... The school says she is sick.",
	"نحن أصدقاء منذ الطفولة، ولم تتجاهل رسائلي هكذا من قبل.": "We've been friends since childhood. She never ignored me like this.",
	"كانت ساذجة وطيبة القلب... لكنها تغيرت منذ عام.": "She was naive and kind... but she changed a year ago.",
	"سأدخل وأطمئن عليها، لا أكثر.": "I'll just go in and check on her.",
	"البوابة انفتحت وحدها؟ ربما هي الرياح...": "The gate opened by itself? Maybe the wind...",
	"إلزابيث؟ الباب مفتوح... أنا ياسين!": "Elizabeth? The door is open... It's Yassine!",
	"لا! الباب لا ينفتح!": "No! The door won't open!",
	"اهدأ... لا بد من وجود مفتاح في مكان ما.": "Calm down... There must be a key somewhere.",
	"البيت فارغ تماماً. أين أهلها؟": "The house is empty. Where is her family?",
	"ما هذه الضحكة؟... إلزابيث؟": "What is that laugh?... Elizabeth?",
	"كل شيء مرتب، كأن أصحاب البيت اختفوا فجأة.": "Everything is tidy, as if they vanished suddenly.",
	"غرفتها في الأعلى على ما أذكر...": "Her room is upstairs, I think...",
	"هنا كنا نلعب ونحن صغار.": "We used to play here as kids.",
	"قالت لي مرة: هناك من يوسوس في أذني. ظننتها تمزح...": "She once said someone whispers in her ear. I thought she was joking...",
	"لا تصدر صوتاً...": "Don't make a sound...",
	"انغلق الباب... لم يعد هناك مخرج": "The door slammed... there is no way out",
	"مستوى صوتك": "Your noise level", "اختبئ": "Hide", "اخرج من الخزانة": "Leave the closet",
	"افتح الباب": "Open door", "أغلق الباب": "Close door", "خذ الورقة": "Take the page", "افتح الصندوق": "Open box",
	"الباب الرئيسي": "Main door", "اكسر الأخشاب": "Break the planks", "باب مقفل": "Locked door",
	"مقفل بإحكام. أحتاج المفتاح الرئيسي.": "Locked tight. I need the main key.",
	"أخشاب مثبتة بالمسامير. أحتاج أداة لكسرها.": "Nailed planks. I need a tool.",
	"استعملت": "I used", "مقفل. أحتاج": "Locked. I need", "وجدت": "Found", "الحقيبة": "Inventory",
	"صندوق زجاجي مقفل. أحتاج": "A locked glass box. I need", "لكسره": "to break it",
	"من مذكرة إلزابيث": "From Elizabeth's diary", "للإغلاق": "to close",
	"العتلة": "the crowbar", "المطرقة": "the hammer", "مفتاح غرفة النوم": "the bedroom key", "مفتاح المكتبة": "the library key",
	"المفتاح الملكي": "the royal key", "المفتاح الرئيسي": "the main key",
	"المطبخ": "Kitchen", "المرحاض": "Toilet", "قاعة الطعام": "Dining hall", "الحمام": "Bathroom", "الصالون": "Salon",
	"غرفة النوم": "Bedroom", "الجناح الملكي": "Royal suite", "المكتبة": "Library",
	"اليوم ضحكت معي صديقات المدرسة. ساعدت عجوزاً في الطريق، وقالت إن قلبي أبيض. أنا سعيدة.": "Today my school friends laughed with me. I helped an old woman and she said my heart is pure. I'm happy.",
	"منذ أيام أسمع همساً في أذني ليلاً. يقول إن طيبتي تغيظه. أقول لنفسي إنه حلم.": "For days I've heard whispers at night. It says my kindness enrages it. I tell myself it's a dream.",
	"قال لي الصوت: كل من تحبينه سيموت أمامك. رأيت أمي تسقط... ثم وجدتها في المطبخ سالمة. هل أجن؟": "The voice said everyone I love will die before me. I saw Mum fall... then found her safe in the kitchen. Am I going mad?",
	"لم أعد أنا. أجد خدوشاً على يدي، وأمي تقول إني أضحك وأنا نائمة.": "I'm not myself. There are scratches on my hands, and Mum says I laugh in my sleep.",
	"أبعدت أهلي. قلت لهم اذهبوا ولا تعودوا. هو لا يشبع.": "I sent my family away. I told them not to come back. It is never full.",
	"ياسين، إن قرأت هذا فلا تبحث عني. حين يتمكن مني لن أعرفك.": "Yassine, if you read this, don't look for me. Once it takes me I won't know you.",
	"نقطة ضعفه أنه لا يحتمل ذكرى طيبة صادقة... أتذكر السوار الذي صنعته لي ونحن صغار؟": "Its weakness: it cannot bear a true, kind memory... Remember the bracelet you made me as kids?",
}
