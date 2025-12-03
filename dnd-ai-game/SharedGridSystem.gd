extends Node

signal grid_state_updated(grid_data: Dictionary)
signal chunk_changed(chunk_coords: Vector2i, chunk_data: Dictionary)
signal player_position_synced(player_id: String, position: Vector2i)
signal grid_interaction_synced(interaction_data: Dictionary)

var shared_grid_state: Dictionary = {}
var chunk_cache: Dictionary = {}
var player_positions: Dictionary = {}
var pending_syncs: Array[Dictionary] = []

var multiplayer_manager: MultiplayerManager = null
var world_grid: Node = null
var world_manager: Node = null
var interaction_system: Node = null
var enemy_system: Node = null

var sync_timer: Timer = null
var sync_interval: float = 1.0
var last_sync_time: float = 0.0

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	world_grid = get_node_or_null("/root/WorldGridInstance")
	world_manager = get_node_or_null("/root/WorldManager")
	interaction_system = get_node_or_null("/root/InteractionSystem")
	enemy_system = get_node_or_null("/root/EnemySystem")
	
	sync_timer = Timer.new()
	sync_timer.wait_time = sync_interval
	sync_timer.timeout.connect(_sync_grid_state)
	sync_timer.autostart = true
	add_child(sync_timer)
	
	if multiplayer_manager:
		multiplayer_manager.turn_changed.connect(_on_turn_changed)
		multiplayer_manager.player_joined.connect(_on_player_joined)
		multiplayer_manager.player_left.connect(_on_player_left)
	
	if world_grid:
		pass
	

func sync_grid_state() -> void:
	_sync_grid_state()

func _sync_grid_state() -> void:
	if not multiplayer_manager or multiplayer_manager.game_session_id.is_empty():
		return
	
	var current_time = Time.get_unix_time_from_system()
	if current_time - last_sync_time < sync_interval:
		return
	
	last_sync_time = current_time
	
	var grid_data = _collect_grid_state()
	
	_send_grid_state_to_backend(grid_data)
	
	emit_signal("grid_state_updated", grid_data)

func _collect_grid_state() -> Dictionary:
	var grid_data = {
		"timestamp": Time.get_unix_time_from_system(),
		"chunk_coords": _get_current_chunk_coords(),
		"player_positions": _get_all_player_positions(),
		"interactions": _get_all_interaction_states(),
		"enemies": _get_all_enemy_states(),
		"tile_data": _get_tile_data(),
		"dynamic_objects": _get_dynamic_objects()
	}
	
	return grid_data

func _get_current_chunk_coords() -> Vector2i:
	if world_manager and world_manager.has_method("get_current_chunk"):
		return world_manager.get_current_chunk()
	return Vector2i.ZERO

func _get_all_player_positions() -> Dictionary:
	var positions = {}
	
	var main_scene = get_node_or_null("/root/Main")
	if main_scene and main_scene.has_method("get_player_position"):
		var local_pos = main_scene.get_player_position()
		if multiplayer_manager:
			positions[multiplayer_manager.my_player_id] = local_pos
	
	if multiplayer_manager:
		for player_id in multiplayer_manager.players:
			if player_id != multiplayer_manager.my_player_id:
				positions[player_id] = player_positions.get(player_id, Vector2i.ZERO)
	
	return positions

func _get_all_interaction_states() -> Dictionary:
	if interaction_system and interaction_system.has_method("get_all_interaction_states"):
		return interaction_system.get_all_interaction_states()
	return {}

func _get_all_enemy_states() -> Dictionary:
	if enemy_system and enemy_system.has_method("get_all_enemy_states"):
		return enemy_system.get_all_enemy_states()
	return {}

func _get_tile_data() -> Dictionary:
	if world_grid and world_grid.has_method("get_tile_data"):
		return world_grid.get_tile_data()
	return {}

func _get_dynamic_objects() -> Array:
	if world_grid and world_grid.has_method("get_dynamic_objects"):
		return world_grid.get_dynamic_objects()
	return []

func _send_grid_state_to_backend(grid_data: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"sync_grid",
		grid_data,
		Callable(self, "_on_grid_sync_response")
	)

func _on_grid_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code == 200:
		var json = JSON.parse_string(body.get_string_from_utf8())
		if json and json.has("grid_updates"):
			_apply_grid_updates(json.grid_updates)
	else:

func _apply_grid_updates(updates: Array) -> void:
	for update in updates:
		match update.get("type"):
			"player_position":
				_apply_player_position_update(update)
			"interaction":
				_apply_interaction_update(update)
			"enemy_state":
				_apply_enemy_update(update)
			"chunk_change":
				_apply_chunk_change(update)

func _apply_player_position_update(update: Dictionary) -> void:
	var player_id = update.get("player_id")
	var position = Vector2i(update.get("x", 0), update.get("y", 0))
	
	player_positions[player_id] = position
	emit_signal("player_position_synced", player_id, position)
	

func _apply_interaction_update(update: Dictionary) -> void:
	if interaction_system:
		interaction_system.emit_signal("interaction_triggered", 
			update.get("object_id"), 
			update.get("player_id"), 
			update.get("data", {})
		)
	
	emit_signal("grid_interaction_synced", update)

func _apply_enemy_update(update: Dictionary) -> void:
	if enemy_system:
		pass

func _apply_chunk_change(update: Dictionary) -> void:
	var chunk_coords = Vector2i(update.get("x", 0), update.get("y", 0))
	var chunk_data = update.get("data", {})
	
	chunk_cache[chunk_coords] = chunk_data
	emit_signal("chunk_changed", chunk_coords, chunk_data)
	

func sync_player_position(position: Vector2i) -> void:
	if not multiplayer_manager or multiplayer_manager.game_session_id.is_empty():
		return
	
	var position_data = {
		"player_id": multiplayer_manager.my_player_id,
		"position": {"x": position.x, "y": position.y},
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"player_position",
		position_data,
		Callable(self, "_on_position_sync_response")
	)

func _on_position_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func sync_chunk_transition(from_chunk: Vector2i, to_chunk: Vector2i) -> void:
	if not multiplayer_manager or multiplayer_manager.game_session_id.is_empty():
		return
	
	var transition_data = {
		"from_chunk": {"x": from_chunk.x, "y": from_chunk.y},
		"to_chunk": {"x": to_chunk.x, "y": to_chunk.y},
		"player_id": multiplayer_manager.my_player_id,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"chunk_transition",
		transition_data,
		Callable(self, "_on_chunk_sync_response")
	)

func _on_chunk_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func get_player_position(player_id: String) -> Vector2i:
	return player_positions.get(player_id, Vector2i.ZERO)

func get_all_player_positions() -> Dictionary:
	return player_positions.duplicate()

func get_chunk_data(chunk_coords: Vector2i) -> Dictionary:
	return chunk_cache.get(chunk_coords, {})

func force_sync_all_players() -> void:
	if not multiplayer_manager or multiplayer_manager.game_session_id.is_empty():
		return
	
	multiplayer_manager.backend.get_game_state(
		multiplayer_manager.game_session_id,
		Callable(self, "_on_full_state_response")
	)

func _on_full_state_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code == 200:
		var json = JSON.parse_string(body.get_string_from_utf8())
		if json and json.has("game_state"):
			_apply_full_game_state(json.game_state)
	else:

func _apply_full_game_state(game_state: Dictionary) -> void:
	if game_state.has("player_positions"):
		player_positions = game_state.player_positions
	
	if game_state.has("chunk_data"):
		chunk_cache = game_state.chunk_data
	
	if interaction_system and game_state.has("interaction_states"):
		pass
	
	if enemy_system and game_state.has("enemy_states"):
		pass
	

func _on_turn_changed(current_player_id: String) -> void:
	_sync_grid_state()

func _on_player_joined(player_id: String, player_data: Dictionary) -> void:
	player_positions[player_id] = Vector2i.ZERO

func _on_player_left(player_id: String) -> void:
	player_positions.erase(player_id)