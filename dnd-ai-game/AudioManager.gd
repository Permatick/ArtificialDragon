extends Node

signal sound_played(sound_id: String, system: String)
signal music_changed(track: String, system: String)
signal audio_effect_applied(effect: String, system: String)

var sound_players: Dictionary = {}  # {sound_id: AudioStreamPlayer}
var music_player: AudioStreamPlayer = null
var ambient_player: AudioStreamPlayer = null
var ui_player: AudioStreamPlayer = null

var sound_categories: Dictionary = {
	"combat": {"volume": 0.8, "priority": 3},
	"dialogue": {"volume": 0.9, "priority": 4},
	"crafting": {"volume": 0.7, "priority": 2},
	"quest": {"volume": 0.6, "priority": 2},
	"weather": {"volume": 0.5, "priority": 1},
	"ui": {"volume": 0.8, "priority": 3},
	"ambient": {"volume": 0.4, "priority": 1},
	"music": {"volume": 0.6, "priority": 2}
}

var sound_library: Dictionary = {
	"combat": {
		"sword_hit": "res://sounds/combat/sword_hit.ogg",
		"sword_miss": "res://sounds/combat/sword_miss.ogg",
		"enemy_death": "res://sounds/combat/enemy_death.ogg",
		"player_hit": "res://sounds/combat/player_hit.ogg",
		"critical_hit": "res://sounds/combat/critical_hit.ogg"
	},
	"dialogue": {
		"npc_talk": "res://sounds/dialogue/npc_talk.ogg",
		"dialogue_start": "res://sounds/dialogue/dialogue_start.ogg",
		"dialogue_end": "res://sounds/dialogue/dialogue_end.ogg",
		"choice_select": "res://sounds/dialogue/choice_select.ogg"
	},
	"crafting": {
		"forge_hit": "res://sounds/crafting/forge_hit.ogg",
		"crafting_success": "res://sounds/crafting/crafting_success.ogg",
		"crafting_fail": "res://sounds/crafting/crafting_fail.ogg",
		"material_add": "res://sounds/crafting/material_add.ogg"
	},
	"quest": {
		"quest_start": "res://sounds/quest/quest_start.ogg",
		"quest_complete": "res://sounds/quest/quest_complete.ogg",
		"quest_fail": "res://sounds/quest/quest_fail.ogg",
		"objective_update": "res://sounds/quest/objective_update.ogg"
	},
	"weather": {
		"rain": "res://sounds/weather/rain.ogg",
		"storm": "res://sounds/weather/storm.ogg",
		"wind": "res://sounds/weather/wind.ogg",
		"snow": "res://sounds/weather/snow.ogg"
	},
	"ui": {
		"button_click": "res://sounds/ui/button_click.ogg",
		"item_pickup": "res://sounds/ui/item_pickup.ogg",
		"inventory_open": "res://sounds/ui/inventory_open.ogg",
		"level_up": "res://sounds/ui/level_up.ogg"
	},
	"ambient": {
		"forest": "res://sounds/ambient/forest.ogg",
		"cave": "res://sounds/ambient/cave.ogg",
		"village": "res://sounds/ambient/village.ogg"
	},
	"music": {
		"main_theme": "res://sounds/music/main_theme.ogg",
		"combat_theme": "res://sounds/music/combat_theme.ogg",
		"exploration_theme": "res://sounds/music/exploration_theme.ogg"
	}
}

var systems: Dictionary = {}
var quest_system: Node = null
var inventory_system: Node = null
var weather_system: Node = null
var dialogue_system: Node = null
var crafting_system: Node = null
var skill_system: Node = null
var enemy_system: Node = null
var player_system: Node = null

func _ready() -> void:
	_setup_audio_players()
	
	_register_systems()
	
	_connect_system_signals()

func _setup_audio_players() -> void:
	"""Setup audio players for different sound categories"""
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	music_player.volume_db = -10.0  
	add_child(music_player)
	
	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "AmbientPlayer"
	ambient_player.volume_db = -15.0  
	add_child(ambient_player)
	
	ui_player = AudioStreamPlayer.new()
	ui_player.name = "UIPlayer"
	ui_player.volume_db = -5.0
	add_child(ui_player)

func _register_systems() -> void:
	"""Register all game systems for audio integration"""
	systems = {
		"quest": get_node_or_null("/root/QuestSystem"),
		"inventory": get_node_or_null("/root/InventorySystem"),
		"weather": get_node_or_null("/root/WeatherSystem"),
		"dialogue": get_node_or_null("/root/DialogueSystem"),
		"crafting": get_node_or_null("/root/CraftingSystem"),
		"skill": get_node_or_null("/root/SkillSystem"),
		"enemy": get_node_or_null("/root/EnemySystem"),
		"player": get_node_or_null("/root/Player")
	}

func _connect_system_signals() -> void:
	"""Connect to system signals for audio feedback"""
	if systems.quest:
		systems.quest.quest_started.connect(_on_quest_started)
		systems.quest.quest_completed.connect(_on_quest_completed)
		systems.quest.quest_failed.connect(_on_quest_failed)
	
	if systems.inventory:
		systems.inventory.item_added.connect(_on_item_added)
		systems.inventory.item_used.connect(_on_item_used)
	
	if systems.weather:
		systems.weather.weather_changed.connect(_on_weather_changed)
	
	if systems.dialogue:
		systems.dialogue.dialogue_started.connect(_on_dialogue_started)
		systems.dialogue.dialogue_ended.connect(_on_dialogue_ended)
		systems.dialogue.choice_selected.connect(_on_choice_selected)
	
	if systems.crafting:
		systems.crafting.crafting_started.connect(_on_crafting_started)
		systems.crafting.crafting_completed.connect(_on_crafting_completed)
	
	if systems.skill:
		systems.skill.skill_learned.connect(_on_skill_learned)
		systems.skill.skill_leveled_up.connect(_on_skill_leveled_up)

func _on_quest_started(quest_id: String, quest_data: Dictionary) -> void:
	play_sound("quest_start", "quest")

func _on_quest_completed(quest_id: String, rewards: Array) -> void:
	play_sound("quest_complete", "quest")

func _on_quest_failed(quest_id: String, reason: String) -> void:
	play_sound("quest_fail", "quest")

func _on_item_added(item_id: String, item_data: Dictionary) -> void:
	play_sound("item_pickup", "ui")

func _on_item_used(item_id: String, item_data: Dictionary) -> void:
	play_sound("item_pickup", "ui")  

func _on_weather_changed(new_weather: String) -> void:
	play_ambient_sound(new_weather)

func _on_dialogue_started(npc_id: String, dialogue_data: Dictionary) -> void:
	play_sound("dialogue_start", "dialogue")

func _on_dialogue_ended(npc_id: String) -> void:
	play_sound("dialogue_end", "dialogue")

func _on_choice_selected(choice_id: String, choice_data: Dictionary) -> void:
	play_sound("choice_select", "dialogue")

func _on_crafting_started(recipe_id: String, duration: float) -> void:
	play_sound("forge_hit", "crafting")

func _on_crafting_completed(recipe_id: String, success: bool) -> void:
	if success:
		play_sound("crafting_success", "crafting")
	else:
		play_sound("crafting_fail", "crafting")

func _on_skill_learned(skill_id: String, skill_data: Dictionary) -> void:
	play_sound("level_up", "ui")

func _on_skill_leveled_up(skill_id: String, new_level: int) -> void:
	play_sound("level_up", "ui")

func play_sound(sound_id: String, category: String = "ui") -> void:
	"""Play a sound from the specified category"""
	var sound_path = sound_library.get(category, {}).get(sound_id, "")
	if sound_path.is_empty():
		print("[AudioManager] Sound not found: ", sound_id, " in category: ", category)
		return
	
	var player = _get_or_create_player(sound_id)
	if not player:
		return
	
	var sound = load(sound_path)
	if sound:
		player.stream = sound
		player.volume_db = _get_category_volume(category)
		player.play()
		
		print("[AudioManager] Playing sound: ", sound_id, " from category: ", category)
		emit_signal("sound_played", sound_id, category)
	else:
		print("[AudioManager] Failed to load sound: ", sound_path)

func play_music(track_id: String, fade_in: bool = true) -> void:
	"""Play background music"""
	var music_path = sound_library.get("music", {}).get(track_id, "")
	if music_path.is_empty():
		print("[AudioManager] Music track not found: ", track_id)
		return
	
	var music = load(music_path)
	if music:
		if fade_in and music_player.playing:
			_fade_out_music(1.0)
			await get_tree().create_timer(1.0).timeout
		
		music_player.stream = music
		music_player.play()
		
		print("[AudioManager] Playing music: ", track_id)
		emit_signal("music_changed", track_id, "music")

func play_ambient_sound(ambient_id: String) -> void:
	"""Play ambient sound"""
	var ambient_path = sound_library.get("ambient", {}).get(ambient_id, "")
	if ambient_path.is_empty():
		print("[AudioManager] Ambient sound not found: ", ambient_id)
		return
	
	var ambient = load(ambient_path)
	if ambient:
		ambient_player.stream = ambient
		ambient_player.play()
		
		print("[AudioManager] Playing ambient: ", ambient_id)

func stop_sound(sound_id: String) -> void:
	"""Stop a specific sound"""
	if sound_id in sound_players:
		sound_players[sound_id].stop()

func stop_all_sounds() -> void:
	"""Stop all sounds except music and ambient"""
	for player in sound_players.values():
		player.stop()

func stop_music(fade_out: bool = true) -> void:
	"""Stop background music"""
	if fade_out:
		_fade_out_music(2.0)
	else:
		music_player.stop()

func stop_ambient() -> void:
	"""Stop ambient sounds"""
	ambient_player.stop()

func _get_or_create_player(sound_id: String) -> AudioStreamPlayer:
	"""Get or create an AudioStreamPlayer for a sound"""
	if sound_id in sound_players:
		return sound_players[sound_id]
	
	var player = AudioStreamPlayer.new()
	player.name = "SoundPlayer_" + sound_id
	add_child(player)
	sound_players[sound_id] = player
	
	return player

func _get_category_volume(category: String) -> float:
	"""Get volume for a sound category"""
	var category_data = sound_categories.get(category, {})
	return category_data.get("volume", 0.8) * 20.0 - 20.0 

func _fade_out_music(duration: float) -> void:
	"""Fade out music over specified duration"""
	var tween = create_tween()
	tween.tween_property(music_player, "volume_db", -80.0, duration)
	tween.tween_callback(music_player.stop)

func set_master_volume(volume: float) -> void:
	"""Set master volume for all audio"""
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))

func set_category_volume(category: String, volume: float) -> void:
	"""Set volume for a specific category"""
	if category in sound_categories:
		sound_categories[category].volume = volume
