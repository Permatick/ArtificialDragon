extends Node2D

@onready var tilemap := $Grid
@onready var save_button := $UI/SaveButton
@onready var tag_field := $UI/TagField
@onready var export_label := $UI/ExportLabel

var room_data := {}

func _ready():
	save_button.pressed.connect(_on_save_pressed)

func _unhandled_input(event):
	if event is InputEventMouseButton and event.pressed:
		var cell = tilemap.local_to_map(get_local_mouse_position())
		var tag = tag_field.text.strip_edges()
		if tag == "":
			export_label.text = "Please enter a tag."
			return

		tilemap.set_cell(0, cell, 0)
		room_data[Vector2i(cell)] = tag
		export_label.text = "Tagged (%s, %s) as '%s'" % [cell.x, cell.y, tag]

func _on_save_pressed():
	var json_data = {}
	for coord in room_data:
		json_data["%d,%d" % [coord.x, coord.y]] = room_data[coord]

	var path = "user://map1.json"  # Save to a writable path
	var file = FileAccess.open(path, FileAccess.WRITE)
	
	if file == null:
		export_label.text = "❌ Failed to open file for writing."
		return

	file.store_string(JSON.stringify(json_data, "\t"))
	export_label.text = "✅ Map saved to user folder!"
