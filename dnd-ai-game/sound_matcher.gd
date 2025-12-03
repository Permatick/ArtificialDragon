extends Node

class_name SoundMatcher

var sound_tags := {}

func _ready():
	load_sound_tags()

func load_sound_tags():
	var path := "res://assets/sound_tags.json"
	if not FileAccess.file_exists(path):
		push_error("sound_tags.json not found at %s" % path)
		return

	var file = FileAccess.open(path, FileAccess.READ)
	var content = file.get_as_text()
	var result = JSON.parse_string(content)
	if result is Dictionary:
		sound_tags = result
	else:
		push_error("Failed to parse sound_tags.json")

func match_sound(input_tag: String) -> String:
	var input_parts := []

	if input_tag.contains(":"):
		var cat = input_tag.get_slice(":", 0)
		input_parts.append(cat)
		input_parts.append_array(Array(input_tag.get_slice(":", 1).split("/")))
	else:
		input_parts = input_tag.split("/")

	var best_match := ""
	var best_score := -1

	for sound_path in sound_tags.keys():
		var tags: Array = sound_tags[sound_path]
		var score := 0

		for part in input_parts:
			for tag in tags:
				if tag == input_tag:
					score += 5
				elif tag.ends_with(part):
					score += 2
				elif part in tag:
					score += 1

		if score > best_score:
			best_score = score
			best_match = sound_path

	return best_match
