extends Node
class_name ActionPerformer

@onready var sprite: Sprite2D
@onready var tween: Tween

func _ready():
	if not sprite or not tween:
		push_warning("Sprite or Tween not set.")

func perform_attack(from: Vector2, to: Vector2):
	var original = from
	sprite.look_at(to)
	tween.kill()
	tween.tween_property(sprite, "global_position", to, 0.1)
	tween.tween_property(sprite, "global_position", original, 0.1)

func perform_dodge(dir: Vector2 = Vector2.LEFT):
	var pos = sprite.global_position
	var target = pos + dir.normalized() * 48
	tween.kill()
	tween.tween_property(sprite, "global_position", target, 0.1)
	tween.tween_property(sprite, "global_position", pos, 0.1)
func perform_climb():
	tween.kill()
	tween.tween_property(sprite, "global_position", sprite.global_position + Vector2(0, -32), 0.3)

func perform_swim():
	tween.kill()
	tween.tween_property(sprite, "position:y", sprite.position.y - 6, 0.4)
	tween.tween_property(sprite, "position:y", sprite.position.y + 6, 0.4)
	tween.set_loops()

func perform_cast():
	tween.kill()
	tween.tween_property(sprite, "rotation_degrees", -15, 0.2)
	tween.tween_property(sprite, "rotation_degrees", 0, 0.2)

func perform_sit():
	tween.kill()
	tween.tween_property(sprite, "scale:y", 0.8, 0.3)

func perform_interact():
	tween.kill()
	tween.tween_property(sprite, "scale", Vector2(1.1, 1.1), 0.2)
	tween.tween_property(sprite, "scale", Vector2(1, 1), 0.2)

func perform_jump():
	tween.kill()
	tween.tween_property(sprite, "position:y", sprite.position.y - 40, 0.2)
	tween.tween_property(sprite, "position:y", sprite.position.y, 0.3)

func perform_fall():
	tween.kill()
	tween.tween_property(sprite, "position:y", sprite.position.y + 40, 0.3)

func perform_die():
	tween.kill()
	tween.tween_property(sprite, "rotation_degrees", 90, 0.3)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.8)

func perform_hover():
	tween.kill()
	tween.tween_property(sprite, "position:y", sprite.position.y - 8, 0.6)
	tween.tween_property(sprite, "position:y", sprite.position.y, 0.6)
	tween.set_loops()

func perform_block():
	tween.kill()
	tween.tween_property(sprite, "scale:x", 1.1, 0.2)
	tween.tween_property(sprite, "scale:x", 1.0, 0.2)
