extends Node

signal player_joined(player_id: String, player_data: Dictionary)
signal player_left(player_id: String)
signal turn_changed(current_player_id: String)
signal game_state_updated(game_state: Dictionary)
signal round_completed(round_index: int)

var players: Dictionary = {}
var current_turn_player_id: String = ""
var turn_order: Array[String] = []
var game_session_id: String = ""
var is_host: bool = false
var my_player_id: String = ""

var turn_timer: Timer
var turn_time_limit: float = 30.0
var is_turn_active: bool = false
var round_index: int = 0

var backend: Node = null

func _ready() -> void:
	my_player_id = _generate_player_id()
	
	turn_timer = Timer.new()
	turn_timer.wait_time = turn_time_limit
	turn_timer.timeout.connect(_on_turn_timeout)
	turn_timer.one_shot = true
	add_child(turn_timer)
	
	backend = get_node_or_null("/root/Backend")
	if not backend:
		push_error("[MultiplayerManager] Backend node not found!")

func _generate_player_id() -> String:
	var timestamp = str(Time.get_unix_time_from_system())
	var random_part = str(randi() % 10000)
	return "player_" + timestamp + "_" + random_part

func create_game_session() -> void:
	is_host = true
	game_session_id = _generate_session_id()
	players[my_player_id] = {
		"data": {},
		"node": null,
		"is_ready": false
	}
	
	if backend and backend.has_method("create_game_session"):
		backend.create_game_session(game_session_id, my_player_id, Callable(self, "_on_session_created"))

func join_game_session(session_id: String) -> void:
	game_session_id = session_id
	
	if backend and backend.has_method("join_game_session"):
		backend.join_game_session(session_id, my_player_id, Callable(self, "_on_session_joined"))

func _generate_session_id() -> String:
	var timestamp = str(Time.get_unix_time_from_system())
	var random_part = str(randi() % 10000)
	return "session_" + timestamp + "_" + random_part

func add_player(player_id: String, player_data: Dictionary) -> void:
	if player_id in players:
		return
	
	players[player_id] = {
		"data": player_data,
		"node": null,
		"is_ready": false
	}
	
	turn_order.append(player_id)
	
	emit_signal("player_joined", player_id, player_data)
	
	if turn_order.size() == 2 and is_host:
		start_game()

func remove_player(player_id: String) -> void:
	if player_id not in players:
		return
	
	var player_info = players[player_id]
	if player_info.node and is_instance_valid(player_info.node):
		player_info.node.queue_free()
	
	var turn_index = turn_order.find(player_id)
	if turn_index != -1:
		turn_order.remove_at(turn_index)
	
	players.erase(player_id)
	
	emit_signal("player_left", player_id)
	
	if current_turn_player_id == player_id:
		_next_turn()

func start_game() -> void:
	if turn_order.is_empty():
		push_error("[MultiplayerManager] Cannot start game with no players")
		return
	
	current_turn_player_id = turn_order[0]
	is_turn_active = true
	
	emit_signal("turn_changed", current_turn_player_id)
	
	_start_turn_timer()

func _start_turn_timer() -> void:
	if turn_timer:
		turn_timer.start()

func _next_turn() -> void:
	if turn_order.is_empty():
		push_error("[MultiplayerManager] No players in turn order")
		return
	
	var current_index = turn_order.find(current_turn_player_id)
	if current_index == -1:
		current_index = 0
	else:
		var prev_index = current_index
		current_index = (current_index + 1) % turn_order.size()
		if current_index == 0 and prev_index != 0:
			round_index += 1
			emit_signal("round_completed", round_index)
	
	current_turn_player_id = turn_order[current_index]
	is_turn_active = true
	
	emit_signal("turn_changed", current_turn_player_id)
	
	_start_turn_timer()

func _on_turn_timeout() -> void:
	_next_turn()

func end_turn() -> void:
	if not is_turn_active:
		return
	
	is_turn_active = false
	turn_timer.stop()
	
	_next_turn()

func is_my_turn() -> bool:
	return current_turn_player_id == my_player_id and is_turn_active

func get_current_player_data() -> Dictionary:
	if current_turn_player_id in players:
		return players[current_turn_player_id].data
	return {}

func get_all_players_data() -> Dictionary:
	var all_data = {}
	for player_id in players:
		all_data[player_id] = players[player_id].data
	return all_data

func update_player_data(player_id: String, new_data: Dictionary) -> void:
	if player_id in players:
		players[player_id].data = new_data
		
		if backend and backend.has_method("update_player_data"):
			backend.update_player_data(game_session_id, player_id, new_data)

func set_player_ready(player_id: String, ready: bool) -> void:
	if player_id in players:
		players[player_id].is_ready = ready

func are_all_players_ready() -> bool:
	for player_id in players:
		if not players[player_id].is_ready:
			return false
	return true

func get_turn_info() -> Dictionary:
	return {
		"current_player": current_turn_player_id,
		"turn_order": turn_order,
		"is_my_turn": is_my_turn(),
		"time_remaining": turn_timer.time_left if turn_timer else 0.0,
		"is_active": is_turn_active
	}

func _on_session_created(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code == 200:
	else:

func _on_session_joined(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code == 200:
		var json = JSON.parse_string(body.get_string_from_utf8())
		if json:
			var existing_players = json.get("players", {})
			for player_id in existing_players:
				if player_id != my_player_id:
					add_player(player_id, existing_players[player_id])
			
	else: