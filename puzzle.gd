extends Node

# الألغاز: أقفال وأخشاب وصناديق ومذكرة. رقم الغرفة = الطابق × 6 + ترتيبها
const LOCKS := {6: "مفتاح غرفة النوم", 14: "مفتاح المكتبة", 12: "المفتاح الملكي"}
const PLANKS := [2, 3]  # تحتاج العتلة
const NAMES := {"kitchen": "المطبخ", "toilet": "المرحاض", "dining": "قاعة الطعام", "bath": "الحمام",
	"salon": "الصالون", "bed": "غرفة النوم", "royal": "الجناح الملكي", "library": "المكتبة"}
# [رقم الغرفة، ما بداخله، الأداة اللازمة، هل معه ورقة]
const CHESTS := [
	[5, "العتلة", "", false], [2, "مفتاح غرفة النوم", "", true], [3, "المطرقة", "", true],
	[6, "مفتاح المكتبة", "المطرقة", false], [14, "المفتاح الملكي", "", true], [12, "المفتاح الرئيسي", "", true],
	[0, "", "", true], [4, "", "", true], [7, "", "", true]]
const PAGES := [
	"اليوم ضحكت معي صديقات المدرسة. ساعدت عجوزاً في الطريق، وقالت إن قلبي أبيض. أنا سعيدة.",
	"منذ أيام أسمع همساً في أذني ليلاً. يقول إن طيبتي تغيظه. أقول لنفسي إنه حلم.",
	"قال لي الصوت: كل من تحبينه سيموت أمامك. رأيت أمي تسقط... ثم وجدتها في المطبخ سالمة. هل أجن؟",
	"لم أعد أنا. أجد خدوشاً على يدي، وأمي تقول إني أضحك وأنا نائمة.",
	"أبعدت أهلي. قلت لهم اذهبوا ولا تعودوا. هو لا يشبع.",
	"ياسين، إن قرأت هذا فلا تبحث عني. حين يتمكن مني لن أعرفك.",
	"نقطة ضعفه أنه لا يحتمل ذكرى طيبة صادقة... أتذكر السوار الذي صنعته لي ونحن صغار؟"]

var game: Node3D
var player: CharacterBody3D
var story: Node
var items: Array = []
var chests: Array = []
var pages_found := 0
var reading := false
var panel: PanelContainer
var page_label: Label
var bag: Label


func _ready() -> void:
	game = get_parent()
	player = game.get_node("Player")
	for child in game.get_children():
		if child.has_method("make_sounds"):
			story = child
	build_doors()
	build_chests()
	build_ui()


func build_doors() -> void:
	var count := {}
	for index in game.doors.size():
		var door: Dictionary = game.doors[index]
		var room: String = game.ROOMS[index / 6][index % 6]
		count[room] = count.get(room, 0) + 1
		var sign_label := Label3D.new()
		sign_label.text = "%s %d" % [NAMES[room], count[room]]
		sign_label.font_size = 96
		sign_label.pixel_size = 0.004
		sign_label.modulate = Color(0.95, 0.8, 0.4)
		sign_label.position = door.center + Vector3(-0.25 * door.side, 4.3, 0)
		sign_label.rotation_degrees.y = -90.0 * door.side
		game.add_child(sign_label)
		door.lock = LOCKS.get(index, "")
		door.planks = []
		if index in PLANKS:
			for y in [-0.9, 0.0, 0.9]:
				var plank: Node3D = game.box(Vector3(-0.18 * door.side, y, 0), Vector3(0.1, 0.3, 2.6),
					Color(0.45, 0.3, 0.16), false, door.pivot.get_child(0))
				plank.rotation.x = y * 0.2
				door.planks.append(plank)


func build_chests() -> void:
	for data in CHESTS:
		var index: int = data[0]
		var side := -1 if index % 6 < 3 else 1
		var pos := Vector3(10 * side, (index / 6) * 6.0, [-13, 0, 13][index % 3] - 2.6)
		var glass: bool = data[2] == "المطرقة"
		var paper_only: bool = data[1] == ""
		var node: Node3D
		if paper_only:
			node = game.box(pos + Vector3(0, 0.02, 0), Vector3(0.35, 0.02, 0.5), Color(0.9, 0.85, 0.7), false)
		else:
			node = game.box(pos + Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 1.0), Color(0.35, 0.18, 0.07))
			var lid: Node3D = game.box(Vector3(0, 0.34, 0), Vector3(0.74, 0.1, 1.04),
				Color(0.5, 0.8, 0.9) if glass else game.GOLD, false, node)
			lid.name = "Lid"
		chests.append({"pos": pos, "node": node, "item": data[1], "needs": data[2], "page": data[3], "done": false})


func build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	bag = Label.new()
	bag.position = Vector2(40, 90)
	bag.add_theme_font_size_override("font_size", 22)
	layer.add_child(bag)
	panel = PanelContainer.new()
	panel.position = Vector2(290, 160)
	panel.custom_minimum_size = Vector2(700, 360)
	page_label = Label.new()
	page_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page_label.add_theme_font_size_override("font_size", 30)
	panel.add_child(page_label)
	panel.visible = false
	layer.add_child(panel)


func nearest_chest() -> Dictionary:
	for chest in chests:
		if not chest.done and player.position.distance_to(chest.pos) < 1.6:
			return chest
	return {}


func at_exit() -> bool:
	return game.trapped and not game.door_leaves.is_empty() and player.position.distance_to(Vector3(0, 0, 19)) < 2.5


# يعمل بعد mansion.gd فيغيّر العبارة الظاهرة
func _process(_delta: float) -> void:
	if reading or game.hidden_now:
		return
	var chest := nearest_chest()
	var door: Dictionary = game.nearest_door()
	if not chest.is_empty():
		game.hint.text = "E : خذ الورقة" if chest.item == "" else "E : افتح الصندوق"
	elif at_exit():
		game.hint.text = "E : الباب الرئيسي"
	elif not door.is_empty() and not door.planks.is_empty():
		game.hint.text = "E : اكسر الأخشاب"
	elif not door.is_empty() and door.lock != "":
		game.hint.text = "E : باب مقفل"


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("interact")):
		return
	if game.hidden_now:
		return
	if reading:
		set_reading(false)
		get_viewport().set_input_as_handled()
		return
	var chest := nearest_chest()
	var door: Dictionary = game.nearest_door()
	if not chest.is_empty():
		open_chest(chest)
	elif at_exit():
		if "المفتاح الرئيسي" in items:
			game.swing(game.door_leaves, true, 2.0)
			game.get_node("Menu").ending()
		else:
			say("مقفل بإحكام. أحتاج المفتاح الرئيسي.")
	elif not door.is_empty() and not door.planks.is_empty():
		if "العتلة" in items:
			for plank in door.planks:
				plank.queue_free()
			door.planks.clear()
			story.play("creak")
			story.play("step", 6)
		else:
			say("أخشاب مثبتة بالمسامير. أحتاج أداة لكسرها.")
	elif not door.is_empty() and door.lock != "":
		if door.lock in items:
			say("استعملت " + door.lock)
			door.lock = ""
			story.play("step", 0)
		else:
			say("مقفل. أحتاج " + door.lock)
	else:
		return  # باب عادي أو خزانة: يتولاه mansion.gd
	get_viewport().set_input_as_handled()


func open_chest(chest: Dictionary) -> void:
	if chest.needs != "" and chest.needs not in items:
		say("صندوق زجاجي مقفل. أحتاج " + chest.needs + " لكسره.")
		return
	chest.done = true
	story.play("creak", -6)
	if chest.item == "":
		chest.node.queue_free()
	else:
		chest.node.get_node("Lid").queue_free()
		items.append(chest.item)
		bag.text = "الحقيبة:\n" + "\n".join(items)
		say("وجدت: " + chest.item)
	if chest.page:
		show_text("من مذكرة إلزابيث (%d/%d)\n\n%s" % [pages_found + 1, PAGES.size(), PAGES[min(pages_found, PAGES.size() - 1)]])
		pages_found += 1


func say(text: String) -> void:
	story.queue.clear()
	story.queue.append("ياسين: " + text)
	story.wait = 0.0


func show_text(text: String) -> void:
	page_label.text = text + "\n\n(E للإغلاق)"
	set_reading(true)


func set_reading(value: bool) -> void:
	reading = value
	panel.visible = value
	player.velocity = Vector3.ZERO
	player.set_physics_process(not value)
