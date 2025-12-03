extends Node

signal interaction_triggered(interaction_id: String, player_id: String, data: Dictionary)
signal object_state_changed(object_id: String, new_state: Dictionary)
signal visual_update_required(object_id: String, visual_data: Dictionary)

var interaction_states: Dictionary = {}
var pending_interactions: Array[Dictionary] = []
var multiplayer_manager: MultiplayerManager = null

var visual_update_queue: Array[Dictionary] = []

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	if multiplayer_manager:
		multiplayer_manager.turn_changed.connect(_on_turn_changed)

func register_interactive_object(object_id: String, initial_state: Dictionary, interactions: Array) -> void:
	interaction_states[object_id] = {
		"state": initial_state.get("state", "default"),
		"visual_data": initial_state.get("visual_data", {}),
		"interactions": interactions,
		"last_modified_by": "",
		"modification_time": 0.0
	}

func trigger_interaction(object_id: String, interaction_type: String, player_id: String, interaction_data: Dictionary = {}) -> void:
	if object_id not in interaction_states:
		return
	
	var object_state = interaction_states[object_id]
	var valid_interactions = object_state.interactions
	
	var is_valid = false
	for interaction in valid_interactions:
		if interaction.get("type") == interaction_type and interaction.get("required_state") == object_state.state:
			is_valid = true
			break
	
	if not is_valid:
		return
	
	var interaction_result = _process_interaction(object_id, interaction_type, interaction_data)
	
	object_state.state = interaction_result.get("new_state", object_state.state)
	object_state.visual_data = interaction_result.get("visual_data", object_state.visual_data)
	object_state.last_modified_by = player_id
	object_state.modification_time = Time.get_unix_time_from_system()
	
	emit_signal("interaction_triggered", object_id, player_id, interaction_result)
	emit_signal("object_state_changed", object_id, object_state)
	emit_signal("visual_update_required", object_id, object_state.visual_data)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_interaction_to_backend(object_id, interaction_type, player_id, interaction_result)
	

func _process_interaction(object_id: String, interaction_type: String, data: Dictionary) -> Dictionary:
	var result = {"new_state": "default", "visual_data": {}, "effects": []}
	
	match interaction_type:
		"open":
			result.new_state = "opened"
			result.visual_data = {"sprite_variant": "opened", "animation": "open"}
			result.effects = ["reveal_contents"]
		
		"close":
			result.new_state = "closed"
			result.visual_data = {"sprite_variant": "closed", "animation": "close"}
			result.effects = ["hide_contents"]
		
		"break":
			result.new_state = "broken"
			result.visual_data = {"sprite_variant": "broken", "animation": "break", "particles": "debris"}
			result.effects = ["drop_items", "remove_interactions"]
		
		"activate":
			result.new_state = "active"
			result.visual_data = {"sprite_variant": "active", "animation": "activate", "glow": true}
			result.effects = ["trigger_mechanism"]
		
		"deactivate":
			result.new_state = "inactive"
			result.visual_data = {"sprite_variant": "inactive", "animation": "deactivate", "glow": false}
			result.effects = ["stop_mechanism"]
		
		"consume":
			result.new_state = "consumed"
			result.visual_data = {"sprite_variant": "consumed", "animation": "consume", "alpha": 0.3}
			result.effects = ["remove_object", "grant_benefits"]
		
		"damage":
			result.new_state = "damaged"
			result.visual_data = {"sprite_variant": "damaged", "animation": "damage", "cracks": true}
			result.effects = ["reduce_durability"]
		
		"repair":
			result.new_state = "repaired"
			result.visual_data = {"sprite_variant": "repaired", "animation": "repair", "cracks": false}
			result.effects = ["restore_durability"]
	
	return result

func _sync_interaction_to_backend(object_id: String, interaction_type: String, player_id: String, result: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"object_id": object_id,
		"interaction_type": interaction_type,
		"player_id": player_id,
		"result": result,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		player_id,
		"interaction",
		sync_data,
		Callable(self, "_on_interaction_sync_response")
	)

func _on_interaction_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func get_object_state(object_id: String) -> Dictionary:
	if object_id in interaction_states:
		return interaction_states[object_id]
	return {}

func get_available_interactions(object_id: String) -> Array:
	if object_id in interaction_states:
		var object_state = interaction_states[object_id]
		var available = []
		for interaction in object_state.interactions:
			if interaction.get("required_state") == object_state.state:
				available.append(interaction)
		return available
	return []

func update_object_visuals(object_id: String, visual_data: Dictionary) -> void:
	if object_id in interaction_states:
		interaction_states[object_id].visual_data = visual_data
		emit_signal("visual_update_required", object_id, visual_data)

func _on_turn_changed(current_player_id: String) -> void:
	pass

func apply_visual_changes_to_world_grid() -> void:
	var world_grid = get_node_or_null("/root/WorldGridInstance")
	if not world_grid:
		return
	
	for object_id in interaction_states:
		var object_state = interaction_states[object_id]
		var visual_data = object_state.visual_data
		
		if visual_data.has("sprite_variant"):
			_update_object_sprite(world_grid, object_id, visual_data.sprite_variant)
		
		if visual_data.has("animation"):
			_trigger_object_animation(world_grid, object_id, visual_data.animation)
		
		if visual_data.has("glow"):
			_set_object_glow(world_grid, object_id, visual_data.glow)
		
		if visual_data.has("alpha"):
			_set_object_alpha(world_grid, object_id, visual_data.alpha)

func _update_object_sprite(world_grid: Node, object_id: String, variant: String) -> void:

func _trigger_object_animation(world_grid: Node, object_id: String, animation: String) -> void:

func _set_object_glow(world_grid: Node, object_id: String, glow: bool) -> void:

func _set_object_alpha(world_grid: Node, object_id: String, alpha: float) -> void: