extends Node

# القصة وأفكار البطل والأصوات (كل الأصوات مصنوعة بالكود)
const RATE := 22050
var game: Node3D
var player: CharacterBody3D
var label: Label
var queue: Array = []
var wait := 0.0
var seen: Array = []
var step_time := 0.0
var laugh_time := 30.0
var sounds := {}


func _ready() -> void:
	game = get_parent()
	player = game.get_node("Player")
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	label = Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -200
	label.offset_bottom = -110
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)
	make_sounds()
	once("start", [
		"ياسين: أسبوع كامل وإلزابيث غائبة... قالوا في المدرسة إنها مريضة.",
		"ياسين: نحن أصدقاء منذ الطفولة، ولم تتجاهل رسائلي هكذا من قبل.",
		"ياسين: كانت ساذجة وطيبة القلب... لكنها تغيرت منذ عام.",
		"ياسين: سأدخل وأطمئن عليها، لا أكثر."])


func once(id: String, lines: Array) -> void:
	if id not in seen:
		seen.append(id)
		queue.append_array(lines)


func _process(delta: float) -> void:
	var p := player.position
	var inside: bool = abs(p.x) < 24 and abs(p.z) < 20
	if game.gate_open:
		once("gate", ["ياسين: البوابة انفتحت وحدها؟ ربما هي الرياح..."])
	if game.door_open:
		if "door" not in seen:
			play("music", -8)
			play("creak")
		once("door", ["ياسين: إلزابيث؟ الباب مفتوح... أنا ياسين!"])
	if game.trapped:
		once("trap", ["ياسين: لا! الباب لا ينفتح!", "ياسين: اهدأ... لا بد من وجود مفتاح في مكان ما.",
			"ياسين: البيت فارغ تماماً. أين أهلها؟"])
		laugh_time -= delta
		if laugh_time <= 0:
			laugh_time = randf_range(25, 45)
			play("laugh", -10)
			queue.append("ياسين: ما هذه الضحكة؟... إلزابيث؟")
	if inside and abs(p.x) > 10:
		once("room", ["ياسين: كل شيء مرتب، كأن أصحاب البيت اختفوا فجأة."])
	if inside and p.y > 5:
		once("up", ["ياسين: غرفتها في الأعلى على ما أذكر..."])
	if inside and p.y > 5 and abs(p.x) > 10:
		once("bed", ["ياسين: هنا كنا نلعب ونحن صغار.", "ياسين: قالت لي مرة: هناك من يوسوس في أذني. ظننتها تمزح..."])
	if game.hidden_now:
		once("hide", ["ياسين (همساً): لا تصدر صوتاً..."])

	# عرض الجمل واحدة بعد الأخرى
	wait -= delta
	if wait <= 0:
		label.text = queue.pop_front() if not queue.is_empty() else ""
		wait = 4.0 if label.text != "" else 0.0

	# خطوات الأقدام
	step_time -= delta
	if player.is_on_floor() and player.velocity.length() > 0.5 and step_time <= 0:
		step_time = 0.7 if player.crouching else 0.42
		play("step", -20 if player.crouching else -8)
	if Input.is_action_just_pressed("jump"):
		play("breath", -10)


func play(id: String, volume := 0.0) -> void:
	var speaker := AudioStreamPlayer.new()
	speaker.stream = sounds[id]
	speaker.volume_db = volume
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


func synth(seconds: float, wave: Callable, loop := false) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clamp(wave.call(float(i) / RATE), -1.0, 1.0) * 30000))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = data
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = count
	return sound


func make_sounds() -> void:
	sounds.step = synth(0.15, func(t): return (sin(TAU * 80 * t) + randf_range(-0.4, 0.4)) * exp(-35 * t))
	sounds.breath = synth(0.5, func(t): return randf_range(-0.3, 0.3) * sin(PI * t / 0.5))
	sounds.creak = synth(1.6, func(t): return sign(sin(TAU * (90 * t + 25 * t * t))) * 0.15 * sin(PI * t / 1.6) * abs(sin(17 * t)))
	# ضحكة: نبضات حادة تنخفض
	sounds.laugh = synth(2.0, func(t): return sin(TAU * (620 - 90 * t) * t + 3 * sin(TAU * 30 * t)) * max(sin(TAU * 4.5 * t), 0.0) * 0.5 * (1.0 - t / 2.0))
	# موسيقى: أزيز منخفض ونغمات متباعدة
	sounds.music = synth(8.0, music_wave, true)


func music_wave(t: float) -> float:
	var drone := 0.25 * sin(TAU * 55 * t) + 0.15 * sin(TAU * 58.25 * t)
	var notes := [440.0, 415.0, 523.0, 392.0]
	var note: float = notes[int(t / 2.0) % 4]
	var beat := fmod(t, 2.0)
	var bell := sin(TAU * note * t) * exp(-2.5 * beat) * minf(beat * 50.0, 1.0)
	return drone + 0.2 * bell
