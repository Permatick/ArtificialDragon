extends Control

@onready var narration_label: Label = $VBoxContainer/NarrationLabel
@onready var action_input: LineEdit = $VBoxContainer/ActionInput
@onready var send_button: Button = $VBoxContainer/SendButton
@onready var world_grid: Node = get_node_or_null("/root/WorldGridInstance")
@onready var vbox_container: VBoxContainer = $VBoxContainer

const PlayerScene = preload("res://Player.tscn")
const CharacterCreationScene = preload("res://CharacterCreation.tscn")
const PlayerUIScene = preload("res://PlayerUI.tscn")
const MultiplayerUIScene = preload("res://MultiplayerUI.tscn")
var player_node: Player = null
var player_initial_data: Dictionary = {}
var player_ui: PanelContainer = null
var multiplayer_ui: Control = null
var ui_layer: CanvasLayer = null

var multiplayer_manager: MultiplayerManager = null
var is_multiplayer_mode: bool = false

var interaction_system: Node = null
var enemy_system: Node = null
var shared_grid_system: Node = null

var history: Array[String] = []
var backend_ready_timer: Timer = null
var creation_scene_instance: Control = null

enum GamePhase { CHARACTER_CREATION, WORLD_GENERATION, GAMEPLAY }
var current_phase: GamePhase = GamePhase.CHARACTER_CREATION

var is_awaiting_interaction_input: bool = false
var interaction_context: Dictionary = {}

const MOCK_MAP_WIDTH := 20 
const MOCK_MAP_HEIGHT := 15

var base_world_prompt: String = ""
var current_chunk_coords: Vector2i = Vector2i.ZERO
var world_manager: Node = null

var pending_interaction: Dictionary = {}

var max_actions_per_turn: int = 3
var actions_left: int = 3

func _generate_attributes_if_needed() -> void:
	if not player_initial_data.get("manual_stats", false):
		var attrs = _roll_attribute_block()
		attrs = _bias_attributes_by_concept(attrs,
			str(player_initial_data.get("description", "")),
			str(player_initial_data.get("traits", ""))
		)
		player_initial_data["attributes"] = attrs

func _roll_4d6_drop_lowest() -> int:
	var rolls: Array = []
	for i in 4:
		rolls.append(randi_range(1, 6))
	rolls.sort()
	return int(rolls[1] + rolls[2] + rolls[3])

func _roll_attribute_block() -> Dictionary:
	return {
		"strength": _roll_4d6_drop_lowest(),
		"dexterity": _roll_4d6_drop_lowest(),
		"constitution": _roll_4d6_drop_lowest(),
		"intelligence": _roll_4d6_drop_lowest(),
		"wisdom": _roll_4d6_drop_lowest(),
		"charisma": _roll_4d6_drop_lowest()
	}

func _bias_attributes_by_concept(attrs: Dictionary, description: String, traits: String) -> Dictionary:
	var text = (description + " " + traits).to_lower()
	var primary := ""
	var secondary := ""
	if text.find("wizard") != -1 or text.find("mage") != -1 or text.find("sorcer") != -1:
		primary = "intelligence"; secondary = "wisdom"
	elif text.find("cleric") != -1 or text.find("priest") != -1 or text.find("paladin") != -1:
		primary = "wisdom"; secondary = "charisma"
	elif text.find("bard") != -1:
		primary = "charisma"; secondary = "dexterity"
	elif text.find("rogue") != -1 or text.find("thief") != -1 or text.find("assassin") != -1:
		primary = "dexterity"; secondary = "intelligence"
	elif text.find("barbarian") != -1 or text.find("fighter") != -1 or text.find("warrior") != -1:
		primary = "strength"; secondary = "constitution"
	elif text.find("ranger") != -1 or text.find("archer") != -1 or text.find("hunter") != -1:
		primary = "dexterity"; secondary = "wisdom"
	elif text.find("druid") != -1:
		primary = "wisdom"; secondary = "constitution"
	if text.find("brave") != -1:
		secondary = secondary if secondary != "" else "wisdom"
	if text.find("klepto") != -1 or text.find("nimble") != -1:
		primary = "dexterity" if primary == "" else primary
	if text.find("strong") != -1:
		primary = "strength" if primary == "" else primary
	if text.find("smart") != -1 or text.find("scholar") != -1:
		primary = "intelligence" if primary == "" else primary
	if primary == "":
		primary = "dexterity"
	if secondary == "":
		secondary = "constitution"
	attrs[primary] = min(18, int(attrs.get(primary, 10)) + 2)
	attrs[secondary] = min(18, int(attrs.get(secondary, 10)) + 1)
	for k in attrs.keys():
		attrs[k] = clamp(int(attrs[k]), 8, 18)
	return attrs

func _start_new_game_session() -> void:
	history.clear()
	base_world_prompt = ""
	current_chunk_coords = Vector2i.ZERO
	pending_interaction = {}
	
	if world_manager:
		world_manager._chunks.clear()
	
	if world_grid and world_grid.has_method("clear_map_and_objects"):
		world_grid.clear_map_and_objects()

func start_new_game() -> void:
	current_phase = GamePhase.CHARACTER_CREATION
	is_awaiting_interaction_input = false
	interaction_context = {}
	
	if player_node and is_instance_valid(player_node):
		player_node.queue_free()
		player_node = null
	
	if player_ui and is_instance_valid(player_ui):
		player_ui.queue_free()
		player_ui = null
	
	_start_new_game_session()
	
	action_input.visible = false
	send_button.visible = false
	narration_label.text = "Starting a new adventure..."
	
	_show_character_creation()

func _show_character_creation() -> void:
	if creation_scene_instance and is_instance_valid(creation_scene_instance):
		creation_scene_instance.queue_free()
	
	narration_label.visible = false
	action_input.visible = false
	send_button.visible = false
	
	creation_scene_instance = CharacterCreationScene.instantiate()
	add_child(creation_scene_instance)
	
	if creation_scene_instance.has_signal("character_created"):
		creation_scene_instance.character_created.connect(_on_character_created)

	if creation_scene_instance.has_signal("character_creation_cancelled"):
		creation_scene_instance.character_creation_cancelled.connect(_on_character_creation_cancelled)

func _on_character_created(character_data: Dictionary) -> void:
	player_initial_data = character_data
	_generate_attributes_if_needed()
	
	if creation_scene_instance and is_instance_valid(creation_scene_instance):
		creation_scene_instance.queue_free()
		creation_scene_instance = null
	
	current_phase = GamePhase.WORLD_GENERATION
	_generate_initial_world()

func _on_character_creation_cancelled() -> void:
	if creation_scene_instance and is_instance_valid(creation_scene_instance):
		creation_scene_instance.queue_free()
		creation_scene_instance = null
	
	narration_label.visible = true
	action_input.visible = true
	send_button.visible = true
	narration_label.text = "Character creation cancelled. What would you like to do?"

func _generate_initial_world() -> void:
	narration_label.visible = true
	narration_label.text = "Generating your world..."
	action_input.visible = false
	send_button.visible = false
	
	var world_prompt = _create_world_prompt()
	base_world_prompt = world_prompt
	
	if world_manager:
		world_manager.set_base_prompt(world_prompt)
		world_manager.request_chunk(current_chunk_coords, Callable(self, "_on_world_generated_with_retry").bind(0))
	else:
		narration_label.text = "Error: World generation system not available."
func _on_world_generated_with_retry(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray, attempt: int) -> void:
	if response_code == 200:
		_on_world_generated(result, response_code, headers, body)
		return
	if attempt < 2:
		await get_tree().create_timer(1.0).timeout
		var wm = world_manager
		if wm:
			wm.request_chunk(current_chunk_coords, Callable(self, "_on_world_generated_with_retry").bind(attempt + 1))
		return
	narration_label.text = "Error: Failed to generate world. Please try again."

func _create_world_prompt() -> String:
	var character_desc = player_initial_data.get("description", "a brave adventurer")
	var character_traits = player_initial_data.get("traits", "curious and determined")
	var world_theme = player_initial_data.get("world_theme", "A fantasy world with magic and adventure")
	
	return "Create a " + world_theme + " for a " + character_desc + " who is " + character_traits + ". " + \
		   "The world should be rich with adventure, mystery, and opportunities for exploration. " + \
		   "Include various biomes, creatures, and interesting locations to discover."

func _on_world_generated(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:
		narration_label.text = "Error: Failed to generate world."
		return
	
	var response_text = body.get_string_from_utf8()
	var json = JSON.new()
	var parse_result = json.parse(response_text)
	
	if parse_result != OK:
		narration_label.text = "Error: Invalid world data received."
		return
	
	var world_data = json.data
	
	current_phase = GamePhase.GAMEPLAY
	_setup_gameplay()
	
	narration_label.text = "Welcome to your adventure! You find yourself in a new world. What would you like to do?"
	action_input.visible = true
	send_button.visible = true

func _setup_gameplay() -> void:
	_create_player()
	_setup_ui()
	_connect_systems()

func _create_player() -> void:
	if player_node and is_instance_valid(player_node):
		player_node.queue_free()
	
	player_node = PlayerScene.instantiate()
	add_child(player_node)
	
	_generate_attributes_if_needed()
	if player_node:
		var attrs = player_initial_data.get("attributes", {})
		if not player_initial_data.get("manual_stats", false):
			if attrs.is_empty():
				_generate_attributes_if_needed()
				attrs = player_initial_data.get("attributes", {})
			player_node.attributes = attrs
			player_node.emit_signal("stats_updated")

	if player_node.has_method("setup"):
		var start_pos = Vector2i(5, 5)
		player_node.setup(start_pos, world_grid, world_grid.TILE_SIZE if world_grid else 128)

	if player_node:
		if player_initial_data.has("description"):
			player_node.character_description = str(player_initial_data.get("description", ""))
		if player_initial_data.has("traits"):
			player_node.traits = str(player_initial_data.get("traits", ""))
	
	if player_node.has_method("set_initial_inventory"):
		var initial_inventory = player_initial_data.get("inventory", [])
		player_node.set_initial_inventory(initial_inventory)
	
	if player_node.has_method("generate_sprite_from_description"):
		player_node.generate_sprite_from_description()

	if player_node:
		player_node.emit_signal("stats_updated")

func _setup_ui() -> void:
	if player_ui and is_instance_valid(player_ui):
		player_ui.queue_free()
	
	player_ui = PlayerUIScene.instantiate()
	add_child(player_ui)
	
	if player_ui.has_method("setup"):
		player_ui.setup(player_node)
		if player_ui.has_method("update_stats") and player_node:
			player_ui.update_stats(player_node)

	var advance_btn := Button.new()
	advance_btn.text = "Advance Turn"
	advance_btn.custom_minimum_size = Vector2(0, 28)
	advance_btn.pressed.connect(_on_advance_turn_pressed)
	vbox_container.add_child(advance_btn)

	var sheet_btn := Button.new()
	sheet_btn.text = "Character Sheet"
	sheet_btn.custom_minimum_size = Vector2(0, 28)
	sheet_btn.pressed.connect(_on_toggle_character_sheet_pressed)
	vbox_container.add_child(sheet_btn)

func _connect_systems() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	interaction_system = get_node_or_null("/root/InteractionSystem")
	enemy_system = get_node_or_null("/root/EnemySystem")
	shared_grid_system = get_node_or_null("/root/SharedGridSystem")
	
	if multiplayer_manager:
		multiplayer_manager.turn_changed.connect(_on_turn_changed)
		if not multiplayer_manager.is_connected("round_completed", Callable(self, "_on_round_completed")):
			multiplayer_manager.round_completed.connect(_on_round_completed)
		multiplayer_manager.player_joined.connect(_on_player_joined)
		multiplayer_manager.player_left.connect(_on_player_left)
	
	var backend = get_node_or_null("/root/Backend")
	if backend:
		backend.game_ended.connect(_on_game_ended)
	
	if interaction_system:
		interaction_system.interaction_triggered.connect(_on_interaction_triggered)
		interaction_system.object_state_changed.connect(_on_object_state_changed)
	
	if enemy_system:
		enemy_system.enemy_spawned.connect(_on_enemy_spawned)
		enemy_system.enemy_died.connect(_on_enemy_died)
		enemy_system.enemy_attacked.connect(_on_enemy_attacked)
		enemy_system.enemy_moved.connect(_on_enemy_moved)
	
	if shared_grid_system:
		shared_grid_system.grid_state_updated.connect(_on_grid_updated)
	
	if player_node:
		player_node.movement_started.connect(_on_player_movement_started)
		player_node.movement_finished.connect(_on_player_movement_finished)
		player_node.action_animation_started.connect(_on_player_action_started)
		player_node.action_animation_finished.connect(_on_player_action_finished)
		player_node.inventory_updated.connect(_on_player_inventory_updated)
		player_node.stats_updated.connect(_on_player_stats_updated)
		if not player_node.is_connected("chunk_transition_requested", Callable(self, "_on_player_chunk_transition")):
			player_node.chunk_transition_requested.connect(_on_player_chunk_transition)
	
	if player_ui:
		pass

func _ready() -> void:
	randomize()
	world_manager = get_node_or_null("/root/WorldManager")
	
	if not world_manager:
		push_error("Main: WorldManager autoload not found!")
		return
	
	if send_button:
		send_button.pressed.connect(_on_send_button_pressed)

	backend_ready_timer = Timer.new()
	backend_ready_timer.wait_time = 1.0
	if has_method("_check_backend_status"):
		backend_ready_timer.timeout.connect(_check_backend_status)
	else:
		return
	add_child(backend_ready_timer)
	backend_ready_timer.start()
	
	_show_character_creation()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode == KEY_TAB and event.pressed):
		if player_ui and is_instance_valid(player_ui):
			player_ui.toggle_visibility()
		get_viewport().set_input_as_handled()

func _check_backend_status() -> void:
	var backend = get_node_or_null("/root/Backend")
	if backend and backend.is_ready:
		backend_ready_timer.stop()
		backend_ready_timer.queue_free()
		backend_ready_timer = null

func _on_send_button_pressed() -> void:
	var action_text = action_input.text.strip_edges()
	if action_text.is_empty():
		return

	action_input.text = ""
	if action_text.begins_with("/"):
		_process_action(action_text.substr(1))
		return
	var first = action_text.split(" ")[0].to_lower()
	if _is_known_command(first):
		_process_action(action_text)
	else:
		_handle_free_chat(action_text)

func _process_action(action_text: String) -> void:
	if is_awaiting_interaction_input:
		_handle_interaction_input(action_text)
		return

	if current_phase == GamePhase.GAMEPLAY:
		if actions_left <= 0:
			narration_label.text = "No actions left this turn. Click Advance Turn."
			return

	if current_phase == GamePhase.GAMEPLAY:
		_handle_gameplay_action(action_text)
	else:
		_handle_general_action(action_text)

func _handle_gameplay_action(action_text: String) -> void:
	var action_parts = action_text.split(" ")
	var action = action_parts[0].to_lower()
	
	match action:
		"move", "go", "walk":
			_handle_movement_action(action_parts)
		"interact":
			_handle_interact_action(action_parts)
			_consume_action_point()
		"look", "examine", "inspect":
			_handle_look_action(action_parts)
		"take", "get", "pick":
			var spent := _handle_take_action(action_parts)
			if spent:
				_consume_action_point()
		"use", "activate":
			_handle_use_action(action_parts)
			_consume_action_point()
		"talk", "speak":
			_handle_talk_action(action_parts)
			_consume_action_point()
		"attack", "fight":
			_handle_attack_action(action_parts)
			_consume_action_point()
		"inventory", "items":
			_handle_inventory_action()
		"help":
			_handle_help_action()
		_:
			_handle_unknown_action(action_text)

func _is_known_command(token: String) -> bool:
	var commands = [
		"move","go","walk",
		"look","examine","inspect",
		"take","get","pick",
		"use","activate",
		"talk","speak",
		"attack","fight",
		"inventory","items",
		"help",
		"interact"
	]
	return token in commands

func _handle_free_chat(message: String) -> void:
	if interaction_context.get("type", "") == "chat":
		_handle_interaction_input(message)
		return

	var allowed := true
	var denial := ""
	allowed = _validate_free_action(message, denial)
	if not allowed:
		narration_label.text = denial
		return
	if not world_grid or not player_node:
		narration_label.text = "There's nothing to interact with."
		return
	var targets := _find_interact_targets(player_node.current_grid_pos)
	if targets.is_empty():
		narration_label.text = "There's nothing notable to interact with here."
		return
	_trigger_interaction_for(targets[0])
	_handle_interaction_input(message)

func _validate_free_action(message: String, out_denial: String = "") -> bool:
	var text := message.strip_edges().to_lower()
	if text.begins_with("cast "):
		var parts = text.split(" ")
		if parts.size() >= 2:
			var tail: Array = []
			for i in range(1, parts.size()):
				tail.append(parts[i])
			var spell_name = " ".join(tail)
			return _validate_spell_cast(spell_name, out_denial)
	return true

func _validate_spell_cast(spell_name: String, out_denial: String = "") -> bool:
	if not player_node:
		return false
	var spell = spell_name.strip_edges()
	var abilities: Array = player_node.abilities
	var level: int = player_node.level
	var attrs: Dictionary = player_node.attributes
	var intel: int = int(attrs.get("intelligence", 10))
	var wis: int = int(attrs.get("wisdom", 10))
	var requirements := {
		"fireball": {"level": 3, "int": 12},
		"magic missile": {"level": 1, "int": 10},
		"heal": {"level": 1, "wis": 12},
		"lightning bolt": {"level": 3, "int": 12}
	}
	var key = spell
	if requirements.has(key):
		var req = requirements[key]
		if level < int(req.get("level", 1)):
			var msg = "You are not high enough level to cast " + spell + "."
			narration_label.text = msg
			return false
		if req.has("int") and intel < int(req["int"]):
			var msg2 = "Your Intelligence is too low to cast " + spell + "."
			narration_label.text = msg2
			return false
		if req.has("wis") and wis < int(req["wis"]):
			var msg3 = "Your Wisdom is too low to cast " + spell + "."
			narration_label.text = msg3
			return false
	var known := false
	for ab in abilities:
		if str(ab).to_lower() == spell:
			known = true
			break
	if not known:
		var msg4 = "You don't know the spell '" + spell + "'."
		narration_label.text = msg4
		return false
	return true

func _handle_movement_action(action_parts: Array) -> void:
	if action_parts.size() < 2:
		narration_label.text = "Move where? (north, south, east, west, up, down)"
		return

	var direction = action_parts[1].to_lower()
	var direction_map = {
		"north": Vector2i.UP,
		"south": Vector2i.DOWN,
		"east": Vector2i.RIGHT,
		"west": Vector2i.LEFT,
		"up": Vector2i.UP,
		"down": Vector2i.DOWN,
		"n": Vector2i.UP,
		"s": Vector2i.DOWN,
		"e": Vector2i.RIGHT,
		"w": Vector2i.LEFT
	}
	
	if direction in direction_map:
		var move_direction = direction_map[direction]
		var steps := 1
		if action_parts.size() >= 3:
			var maybe_num = int(action_parts[2]) if action_parts[2].is_valid_int() else 1
			steps = max(1, maybe_num)
		_move_player_with_steps(move_direction, steps)
	else:
		narration_label.text = "Invalid direction. Try: north, south, east, west, up, down"

func _move_player(direction: Vector2i) -> void:
	if not player_node:
		narration_label.text = "No player character found."
		return

	if player_node.has_method("move_on_grid"):
		var success = await player_node.move_on_grid(direction)
		if success:
			narration_label.text = "You move " + _get_direction_name(direction) + "."
			_check_location_events()
		else:
			narration_label.text = "You cannot move that way."
	else:
		narration_label.text = "Player movement system not available."

func _move_player_with_steps(direction: Vector2i, steps: int) -> void:
	if not player_node:
		narration_label.text = "No player character found."
		return

	if player_node.has_method("move_multiple"):
		var moved: int = await player_node.move_multiple(direction, steps)
		if moved > 0:
			var dir_name = _get_direction_name(direction)
			narration_label.text = "You move " + str(moved) + " tile(s) " + dir_name + "."
			_check_location_events()
		else:
			narration_label.text = "You cannot move that way."
	else:
		await _move_player(direction)

func _get_direction_name(direction: Vector2i) -> String:
	if direction == Vector2i.UP: return "north"
	elif direction == Vector2i.DOWN: return "south"
	elif direction == Vector2i.LEFT: return "west"
	elif direction == Vector2i.RIGHT: return "east"
	else: return "in that direction"

func _check_location_events() -> void:
	if not world_grid:
		return
	
	var player_pos = player_node.current_grid_pos if player_node else Vector2i.ZERO
	var tile_data = world_grid.get_tile_data_at(player_pos)
	
	if tile_data.has("interaction_prompt"):
		narration_label.text = tile_data.interaction_prompt
	elif tile_data.has("is_feature") and tile_data.is_feature:
		narration_label.text = "You see something interesting here."

func _handle_look_action(action_parts: Array) -> void:
	if not world_grid:
		narration_label.text = "You look around but see nothing special."
		return

	var player_pos = player_node.current_grid_pos if player_node else Vector2i.ZERO
	var tile_data = world_grid.get_tile_data_at(player_pos)
	
	if tile_data.has("interaction_prompt"):
		narration_label.text = tile_data.interaction_prompt
	else:
		narration_label.text = "You look around. " + _get_location_description(player_pos)

func _get_location_description(pos: Vector2i) -> String:
	if not world_grid:
		return "You see nothing special."
	
	var tile_data = world_grid.get_tile_data_at(pos)
	if tile_data.has("type"):
		return "You are in a " + tile_data.type + " area."
	else:
		return "You are in an unknown area."

func _handle_take_action(action_parts: Array) -> bool:
	if not world_grid or not player_node:
		narration_label.text = "There's nothing to take here."
		return false
	var pos = player_node.current_grid_pos
	var tile = world_grid.get_tile_data_at(pos)
	var items: Array = tile.get("items", []) if tile.has("items") else []
	var picked_item: String = ""
	if not items.is_empty():
		picked_item = str(items.pop_front())
		if tile is Dictionary:
			tile["items"] = items
			if world_grid.has_method("set_tile_data_at"):
				world_grid.set_tile_data_at(pos, tile)
	elif tile.has("item") and str(tile.item) != "":
		picked_item = str(tile.item)
		if tile is Dictionary:
			tile["item"] = ""
			if world_grid.has_method("set_tile_data_at"):
				world_grid.set_tile_data_at(pos, tile)

	if picked_item != "":
		var ok = false
		if player_node.has_method("add_to_inventory"):
			ok = player_node.add_to_inventory(picked_item)
		if ok:
			narration_label.text = "You pick up the " + picked_item + "."
		else:
			narration_label.text = "Your inventory is full."
		return true

	narration_label.text = "There's nothing to take here."
	return false

func _handle_use_action(action_parts: Array) -> void:
	narration_label.text = "There's nothing to use here."

func _handle_talk_action(action_parts: Array) -> void:
	narration_label.text = "There's no one to talk to here."

func _handle_attack_action(action_parts: Array) -> void:
	narration_label.text = "There's nothing to attack here."

func _handle_inventory_action() -> void:
	if not player_node:
		narration_label.text = "No player character found."
		return

	var inventory = player_node.inventory if player_node.has_method("get_inventory") else []
	if inventory.is_empty():
		narration_label.text = "Your inventory is empty."
	else:
		var inventory_text = "You are carrying: " + ", ".join(inventory)
		narration_label.text = inventory_text

func _handle_help_action() -> void:
	var help_text = "Available commands:\n"
	help_text += "- move/go [direction] [steps]: Move up to 4 tiles by default (north, south, east, west). Example: 'move north 3'\n"
	help_text += "- look/examine: Look around your current location\n"
	help_text += "- take/get [item]: Pick up an item\n"
	help_text += "- use [item]: Use an item\n"
	help_text += "- talk/speak [target]: Talk to someone\n"
	help_text += "- attack/fight [target]: Attack something\n"
	help_text += "- inventory/items: Check your inventory\n"
	help_text += "- help: Show this help message"
	
	narration_label.text = help_text

func _handle_unknown_action(action_text: String) -> void:
	narration_label.text = "I don't understand '" + action_text + "'. Type 'help' for available commands."

func _handle_interact_action(action_parts: Array) -> void:
	if not world_grid or not player_node:
		narration_label.text = "There's nothing to interact with."
		return

	var target_hint: String = action_parts[1].to_lower() if action_parts.size() > 1 else ""
	var targets := _find_interact_targets(player_node.current_grid_pos)
	if targets.is_empty():
		narration_label.text = "There's nothing notable to interact with here."
		return

	if not target_hint.is_empty():
		var matched = _match_target_with_hint(targets, target_hint)
		if matched:
			_trigger_interaction_for(matched)
			return

	if targets.size() == 1:
		_trigger_interaction_for(targets[0])
		return
	var options_text := "Multiple things here. Choose one by number or name:\n"
	for i in range(targets.size()):
		var t = targets[i]
		var label = t.get("label", t.get("object_id", "object"))
		var dir = t.get("direction", "")
		options_text += str(i + 1) + ") " + label + (" (" + dir + ")" if dir != "" else "") + "\n"
	
	narration_label.text = options_text
	is_awaiting_interaction_input = true
	interaction_context = {
		"type": "interact_selection",
		"options": targets
	}

func _find_interact_targets(center: Vector2i) -> Array:
	var results: Array = []
	var radius := 2
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c = Vector2i(center.x + dx, center.y + dy)
			var tile = world_grid.get_tile_data_at(c)
			if tile.has("is_sprite") and tile.get("is_sprite"):
				var object_id = tile.get("object_tag", "")
				var label = tile.get("type", object_id)
				var dir = _direction_name_from_offset(Vector2i(dx, dy))
				var dist = abs(dx) + abs(dy)
				results.append({
					"object_id": object_id,
					"coord": c,
					"prompt": tile.get("interaction_prompt", "You interact."),
					"direction": dir,
					"label": label,
					"distance": dist
				})
	var dyn_layer = world_grid.get_node_or_null("DynamicFeatureLayer") if world_grid else null
	if dyn_layer:
		for child in dyn_layer.get_children():
			if child is Sprite2D:
				var sprite: Sprite2D = child
				var gx = int(floor(sprite.position.x / world_grid.TILE_SIZE))
				var gy = int(floor(sprite.position.y / world_grid.TILE_SIZE))
				var offset = Vector2i(gx - center.x, gy - center.y)
				if abs(offset.x) <= radius and abs(offset.y) <= radius:
					var dir3 = _direction_name_from_offset(offset)
					var dist3 = abs(offset.x) + abs(offset.y)
					var tag = str(sprite.name)
					results.append({
						"object_id": tag,
						"coord": Vector2i(gx, gy),
						"prompt": "You examine the " + tag + ".",
						"direction": dir3,
						"label": tag,
						"distance": dist3
					})
				var enemy_system = get_node_or_null("/root/EnemySystem")
				if enemy_system and enemy_system.has_method("get_enemies_at_position"):
					var enemies_here: Array = enemy_system.get_enemies_at_position(Vector2i(gx, gy))
					var local_dir = _direction_name_from_offset(offset)
					var local_dist = abs(offset.x) + abs(offset.y)
					for enemy_id in enemies_here:
						var enemy_name := "enemy"
						if enemy_system.has_method("get_enemy_data"):
							var ed = enemy_system.get_enemy_data(enemy_id)
							enemy_name = str(ed.get("name", enemy_name))
						results.append({
							"object_id": enemy_id,
							"coord": Vector2i(gx, gy),
							"prompt": "You confront the " + enemy_name + ".",
							"direction": local_dir,
							"label": enemy_name,
							"distance": local_dist
						})
	var extra_sprites: Array = []
	_collect_sprites(world_grid, extra_sprites)
	for sprite in extra_sprites:
		if sprite is Sprite2D:
			var s: Sprite2D = sprite
			var gx2 = int(floor(s.position.x / world_grid.TILE_SIZE))
			var gy2 = int(floor(s.position.y / world_grid.TILE_SIZE))
			var off2 = Vector2i(gx2 - center.x, gy2 - center.y)
			if abs(off2.x) <= radius and abs(off2.y) <= radius:
				var dirx = _direction_name_from_offset(off2)
				var distx = abs(off2.x) + abs(off2.y)
				var tagx = str(s.name)
				results.append({
					"object_id": tagx,
					"coord": Vector2i(gx2, gy2),
					"prompt": "You examine the " + tagx + ".",
					"direction": dirx,
					"label": tagx,
					"distance": distx
				})
	results.sort_custom(func(a, b): return int(a.get("distance", 0)) < int(b.get("distance", 0)))
	return results

func _collect_sprites(node: Node, out: Array) -> void:
	if not node:
		return
	for child in node.get_children():
		if child is Sprite2D:
			out.append(child)
		if not (child is TileMap):
			_collect_sprites(child, out)

func _direction_name_from_offset(offset: Vector2i) -> String:
	if offset == Vector2i.ZERO:
		return "here"
	var parts: Array[String] = []
	if offset.y < 0:
		parts.append("north")
	elif offset.y > 0:
		parts.append("south")
	if offset.x < 0:
		parts.append("west")
	elif offset.x > 0:
		parts.append("east")
	return "-".join(parts)

func _match_target_with_hint(targets: Array, hint: String) -> Dictionary:
	for t in targets:
		if t.get("direction", "") == hint:
			return t
	for t in targets:
		var label: String = t.get("label", "")
		var oid: String = t.get("object_id", "")
		if label.to_lower().find(hint) != -1 or oid.to_lower().find(hint) != -1:
			return t
	return {}

func _trigger_interaction_for(target: Dictionary) -> void:
	var object_id = target.get("object_id", "")
	var prompt = target.get("prompt", "You interact.")
	if object_id == "":
		narration_label.text = "There's nothing to interact with."
		return
	if object_id.begins_with("enemy_"):
		var enemy_system = get_node_or_null("/root/EnemySystem")
		var mm = get_node_or_null("/root/MultiplayerManager")
		var pid = mm.my_player_id if mm else "local_player"
		narration_label.text = prompt
		if enemy_system and enemy_system.has_method("attack_player"):
			enemy_system.attack_player(object_id, pid)
		return
	narration_label.text = prompt + "\n(You can reply...)"
	is_awaiting_interaction_input = true
	interaction_context = {
		"type": "chat",
		"object_id": object_id,
		"history": [prompt]
	}
	var interaction = get_node_or_null("/root/InteractionSystem")
	var mm2 = get_node_or_null("/root/MultiplayerManager")
	var pid2 = mm2.my_player_id if mm2 else "local"
	if interaction and interaction.has_method("trigger_interaction"):
		interaction.trigger_interaction(object_id, "activate", pid2, {"prompt": prompt})

func _handle_general_action(action_text: String) -> void:
	narration_label.text = "Please complete character creation first."

func _handle_interaction_input(input_text: String) -> void:
	# If we have a custom pending handler, delegate
	if pending_interaction.has("handler"):
		var handler = pending_interaction.handler
		if handler.has_method("handle_interaction_input"):
			handler.handle_interaction_input(input_text)
		else:
			narration_label.text = "Interaction system error."
			is_awaiting_interaction_input = false
			pending_interaction = {}
	else:
		# Handle selection list for interactions
		if interaction_context.has("type") and interaction_context.get("type") == "interact_selection":
			var options: Array = interaction_context.get("options", [])
			var choice_text = input_text.strip_edges().to_lower()
			var chosen: Dictionary = {}
			if choice_text.is_valid_int():
				var idx = int(choice_text) - 1
				if idx >= 0 and idx < options.size():
					chosen = options[idx]
			else:
				# try match by direction or name
				chosen = _match_target_with_hint(options, choice_text)
			if chosen:
				_trigger_interaction_for(chosen)
				is_awaiting_interaction_input = false
				interaction_context = {}
			else:
				narration_label.text = "Please enter a valid option number, direction (north/south/east/west), or name."
		else:
			# Free-form chat with current interactive object
			if interaction_context.get("type", "") == "chat":
				var obj_id: String = interaction_context.get("object_id", "")
				var user_msg = input_text.strip_edges()
				if user_msg.is_empty():
					return
				# Append to on-screen narration and call backend AI
				var base = narration_label.text
				narration_label.text = base + "\n> " + user_msg
				var backend = get_node_or_null("/root/Backend")
				if backend:
					var payload = {
						"object_id": obj_id,
						"message": user_msg,
						"context": interaction_context
					}
					backend.make_request("/ai/interaction", payload, Callable(self, "_on_interaction_chat_reply"))
				else:
					# Fallback: simple echo
					narration_label.text += "\n(The wind whispers back...)"
			else:
				narration_label.text = "No active interaction."
				is_awaiting_interaction_input = false
				pending_interaction = {}

func _on_interaction_chat_reply(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:
		narration_label.text += "\n(The presence is silent.)"
		return
	var txt = body.get_string_from_utf8()
	var json = JSON.new()
	if json.parse(txt) != OK:
		narration_label.text += "\n(Unclear reply.)"
		return
	var reply: String = str(json.data.get("reply", "..."))
	narration_label.text += "\n" + reply

func _on_turn_changed(current_player_id: String) -> void:
	actions_left = max_actions_per_turn
	# Reset movement points on player
	if player_node and player_node.has_method("reset_movement_points"):
		player_node.reset_movement_points()
	# Ask backend AI for directives and apply them (works for solo too)
	var backend = get_node_or_null("/root/Backend")
	if backend:
		var snapshot = _build_world_snapshot()
		backend.make_request("/ai/turn-directives", snapshot, Callable(self, "_on_ai_directives_received"))

func _build_world_snapshot() -> Dictionary:
	var world_snapshot: Dictionary = {}
	world_snapshot["player"] = {
		"position": {"x": player_node.current_grid_pos.x, "y": player_node.current_grid_pos.y} if player_node else {"x": 0, "y": 0}
	}
	var enemy_system = get_node_or_null("/root/EnemySystem")
	if enemy_system and enemy_system.has_method("get_all_enemies"):
		world_snapshot["enemies"] = enemy_system.get_all_enemies()
	else:
		world_snapshot["enemies"] = {}
	var world_mgr = world_manager
	if world_mgr and world_mgr.has_method("get_chunk") and world_mgr.has_method("get_current_chunk"):
		var cc = world_mgr.get_current_chunk()
		world_snapshot["chunk"] = {"x": cc.x, "y": cc.y, "data": world_mgr.get_chunk(cc)}
	return world_snapshot

func _on_ai_directives_received(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:
		return
	var text = body.get_string_from_utf8()
	var json = JSON.new()
	if json.parse(text) != OK:
		return
	var directives: Array = json.data.get("directives", [])
	_apply_ai_directives(directives)
	# After AI acted, update narration with remaining actions
	_update_actions_ui()

func _apply_ai_directives(directives: Array) -> void:
	var enemy_system = get_node_or_null("/root/EnemySystem")
	for d in directives:
		var kind: String = d.get("type", "")
		match kind:
			"enemy_move":
				if enemy_system:
					enemy_system.move_enemy(d.get("enemy_id", ""), Vector2i(d.get("to_x", 0), d.get("to_y", 0)))
			"enemy_attack":
				if enemy_system:
					enemy_system.attack_player(d.get("enemy_id", ""), d.get("target_id", "local_player"))
			"spawn_enemy":
				if enemy_system:
					enemy_system.spawn_enemy(d.get("enemy_type", "goblin"), Vector2i(d.get("x", 0), d.get("y", 0)), d.get("data", {}))
			"random_event":
				var event_system = get_node_or_null("/root/EventSystem")
				if event_system and event_system.has_method("trigger_event"):
					event_system.trigger_event(d.get("event_id", "random_event"), d.get("payload", {}))

func _consume_action_point() -> void:
	if current_phase != GamePhase.GAMEPLAY:
		return
	actions_left = max(0, actions_left - 1)
	_update_actions_ui()
	if actions_left == 0:
		narration_label.text = (narration_label.text + "\nNo actions left this turn. Click Advance Turn.").strip_edges()

func _update_actions_ui() -> void:
	# Append actions left to narration footer
	var base = narration_label.text
	var moves_suffix = ""
	if player_node and player_node.has_method("get_remaining_movement_points"):
		moves_suffix = " | Moves left: " + str(player_node.get_remaining_movement_points())
	var suffix = "\nActions left: " + str(actions_left) + "/" + str(max_actions_per_turn) + moves_suffix
	narration_label.text = base.split("\nActions left:")[0] + suffix

func _on_advance_turn_pressed() -> void:
	if multiplayer_manager and multiplayer_manager.is_my_turn():
		multiplayer_manager.end_turn()
	else:
		_singleplayer_advance_turn()

func _singleplayer_advance_turn() -> void:
	# Simulate a turn change locally: AI acts, then reset AP
	_on_turn_changed("local_player")
	_on_round_completed(0)
	actions_left = max_actions_per_turn
	_update_actions_ui()

func _on_round_completed(round_idx: int) -> void:
	var backend = get_node_or_null("/root/Backend")
	if backend:
		var snapshot = _build_world_snapshot()
		backend.make_request("/ai/end-of-round", snapshot, Callable(self, "_on_end_of_round_actions"))

func _on_end_of_round_actions(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:
		return
	var text = body.get_string_from_utf8()
	var json = JSON.new()
	if json.parse(text) != OK:
		return
	var directives: Array = json.data.get("directives", [])
	_apply_ai_directives(directives)

func _on_toggle_character_sheet_pressed() -> void:
	if player_ui and is_instance_valid(player_ui):
		player_ui.toggle_visibility()

func _on_player_joined(player_id: String, player_data: Dictionary) -> void:
	pass

func _on_player_left(player_id: String) -> void:
	pass

func _on_game_ended(winner_id: String, game_data: Dictionary) -> void:
	pass

func _on_interaction_triggered(interaction_id: String, player_id: String, data: Dictionary) -> void:
	
	is_awaiting_interaction_input = true
	interaction_context = data
	
	if data.has("prompt"):
		narration_label.text = data.prompt
	else:
		narration_label.text = "An interaction has started. What would you like to do?"

func _on_object_state_changed(object_id: String, new_state: Dictionary) -> void:
	
	# Handle object state changes
	if new_state.has("interaction_ended"):
		is_awaiting_interaction_input = false
		interaction_context = {}
	
	narration_label.text = "The interaction has ended."

func _on_enemy_spawned(enemy_id: String, enemy_data: Dictionary) -> void:
	pass

func _on_enemy_died(enemy_id: String, killer_id: String) -> void:
	pass

func _on_enemy_attacked(enemy_id: String, target_id: String, damage: int) -> void:
	pass

func _on_enemy_moved(enemy_id: String, from_pos: Vector2i, to_pos: Vector2i) -> void:
	pass

func _on_grid_updated(grid_data: Dictionary) -> void:
	pass

func _on_player_movement_started() -> void:
	pass

func _on_player_movement_finished() -> void:
	pass

func _on_player_action_started() -> void:
	pass

func _on_player_action_finished() -> void:
	pass

func _on_player_chunk_transition(from_chunk: Vector2i, to_chunk: Vector2i, new_local_pos: Vector2i) -> void:
	if not world_manager:
		push_error("Main: WorldManager not available for chunk transition")
		return

	# Request new chunk; when ready, WorldGrid will rebuild itself via signal
	world_manager.request_chunk(to_chunk, Callable(self, "_on_chunk_transition_loaded").bind(to_chunk, new_local_pos))

func _on_chunk_transition_loaded(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray, to_chunk: Vector2i, new_local_pos: Vector2i) -> void:
	if response_code != 200:
		return
	if player_node and world_grid:
		player_node.set_grid_position(new_local_pos, world_grid.TILE_SIZE)
		narration_label.text = "You travel to a new region." 

func _on_player_inventory_updated(inventory: Array) -> void:
	pass

func _on_player_stats_updated() -> void:
	if player_ui and is_instance_valid(player_ui) and player_ui.has_method("update_stats") and player_node:
		player_ui.update_stats(player_node)
