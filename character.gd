extends Node3D

# يحرك الذراعين والرجلين أثناء المشي والجري
var time := 0.0

@onready var body: CharacterBody3D = get_parent()


func _process(delta: float) -> void:
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var swing := 0.0
	if body.is_on_floor() and speed > 0.1:
		time += delta * speed * 2.0
		swing = sin(time) * min(speed * 0.1, 0.7)
	var weight := 15.0 * delta
	$LegL.rotation.x = lerp($LegL.rotation.x, swing * 0.6, weight)
	$LegR.rotation.x = lerp($LegR.rotation.x, -swing * 0.6, weight)
	$ArmL.rotation.x = lerp($ArmL.rotation.x, -swing, weight)
	$ArmR.rotation.x = lerp($ArmR.rotation.x, swing, weight)
