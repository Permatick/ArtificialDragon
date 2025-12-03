extends Node

func display_narration(text: String):
	$NarrationLabel.text = text

func handle_tags(tags: Array):
	for tag in tags:
		match tag:
			"fire":
				$Effects.play_fire_effect()
			"npc:dragon":
				$Scene.spawn_dragon()
			_:
				pass
