extends Node2D
class_name Tile

@onready var sprite := $Sprite2D

var tag: String = ""
var metadata: Dictionary = {}

func set_tag(new_tag: String, meta := {}):
	tag = new_tag
	metadata = meta
	update_visual()

func update_visual():
	var texture_path = TagResolver.resolve_tag(tag)
	if texture_path != "":
		sprite.texture = load(texture_path)
	else:
		sprite.texture = load("res://assets/tiles/default.png")
