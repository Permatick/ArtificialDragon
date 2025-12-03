extends Node

signal game_state_updated(game_state: Dictionary)
signal player_joined(player_id: String, player_data: Dictionary)
signal player_left(player_id: String)
signal turn_changed(current_player_id: String)
signal game_ended(winner_id: String, game_data: Dictionary)
signal world_updated(world_data: Dictionary)
signal interaction_started(interaction_data: Dictionary)
signal interaction_ended(interaction_data: Dictionary)

var is_ready: bool = false
var game_session_id: String = ""
var my_player_id: String = ""
var current_turn_player_id: String = ""
var game_state: Dictionary = {}
var players: Dictionary = {}
var world_data: Dictionary = {}
var interaction_data: Dictionary = {}

var http_request: HTTPRequest = null
var base_url: String = "http://127.0.0.1:5000"
var request_timeout: float = 30.0
var current_callback: Callable = Callable()

func _ready() -> void:
	http_request = HTTPRequest.new()
	request_timeout = max(request_timeout, 60.0)
	http_request.timeout = request_timeout
	http_request.use_threads = true
	add_child(http_request)
	
	http_request.request_completed.connect(_on_request_completed)
	
	is_ready = true

func _on_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var response_text = body.get_string_from_utf8()
	if response_code != 200:
		return
	
	var json = JSON.new()
	var parse_result = json.parse(response_text)
	
	if parse_result != OK:
		return
	
	var response_data = json.data
	_handle_response(response_data)

func _handle_response(response_data: Dictionary) -> void:
	var response_type = response_data.get("type", "")
	
	if response_data.has("width") and response_data.has("height") and response_data.has("theme_name"):
		_handle_map_definition(response_data)
		return
	
	match response_type:
		"game_state_update":
			_handle_game_state_update(response_data)
		"player_joined":
			_handle_player_joined(response_data)
		"player_left":
			_handle_player_left(response_data)
		"turn_changed":
			_handle_turn_changed(response_data)
		"game_ended":
			_handle_game_ended(response_data)
		"world_updated":
			_handle_world_updated(response_data)
		"interaction_started":
			_handle_interaction_started(response_data)
		"interaction_ended":
			_handle_interaction_ended(response_data)
		_:

func _handle_game_state_update(response_data: Dictionary) -> void:
	game_state = response_data.get("game_state", {})
	emit_signal("game_state_updated", game_state)

func _handle_player_joined(response_data: Dictionary) -> void:
	var player_id = response_data.get("player_id", "")
	var player_data = response_data.get("player_data", {})
	
	players[player_id] = player_data
	emit_signal("player_joined", player_id, player_data)

func _handle_player_left(response_data: Dictionary) -> void:
	var player_id = response_data.get("player_id", "")
	
	if player_id in players:
		players.erase(player_id)
	
	emit_signal("player_left", player_id)

func _handle_turn_changed(response_data: Dictionary) -> void:
	current_turn_player_id = response_data.get("current_player_id", "")
	emit_signal("turn_changed", current_turn_player_id)

func _handle_game_ended(response_data: Dictionary) -> void:
	var winner_id = response_data.get("winner_id", "")
	var game_data = response_data.get("game_data", {})
	
	emit_signal("game_ended", winner_id, game_data)

func _handle_world_updated(response_data: Dictionary) -> void:
	world_data = response_data.get("world_data", {})
	emit_signal("world_updated", world_data)

func _handle_interaction_started(response_data: Dictionary) -> void:
	interaction_data = response_data.get("interaction_data", {})
	emit_signal("interaction_started", interaction_data)

func _handle_interaction_ended(response_data: Dictionary) -> void:
	interaction_data = response_data.get("interaction_data", {})
	emit_signal("interaction_ended", interaction_data)

func _handle_map_definition(response_data: Dictionary) -> void:
	pass

func create_game_session(game_name: String, max_players: int = 4) -> void:
	var request_data = {
		"action": "create_game",
		"game_name": game_name,
		"max_players": max_players
	}
	
	_send_request("/api/game/create", request_data)

func join_game_session(game_id: String, player_name: String) -> void:
	var request_data = {
		"action": "join_game",
		"game_id": game_id,
		"player_name": player_name
	}
	
	_send_request("/api/game/join", request_data)

func leave_game_session() -> void:
	if game_session_id.is_empty():
		return
	
	var request_data = {
		"action": "leave_game",
		"game_id": game_session_id,
		"player_id": my_player_id
	}
	
	_send_request("/api/game/leave", request_data)
	
	game_session_id = ""
	my_player_id = ""
	current_turn_player_id = ""

func send_turn_action(game_id: String, player_id: String, action_type: String, action_data: Dictionary, callback: Callable = Callable()) -> void:
	var request_data = {
		"action": "turn_action",
		"game_id": game_id,
		"player_id": player_id,
		"action_type": action_type,
		"action_data": action_data
	}
	
	_send_request("/api/game/turn_action", request_data, callback)

func send_world_update(world_data: Dictionary) -> void:
	var request_data = {
		"action": "world_update",
		"game_id": game_session_id,
		"world_data": world_data
	}
	
	_send_request("/api/game/world_update", request_data)

func send_interaction_start(interaction_data: Dictionary) -> void:
	var request_data = {
		"action": "interaction_start",
		"game_id": game_session_id,
		"interaction_data": interaction_data
	}
	
	_send_request("/api/game/interaction_start", request_data)

func send_interaction_end(interaction_data: Dictionary) -> void:
	var request_data = {
		"action": "interaction_end",
		"game_id": game_session_id,
		"interaction_data": interaction_data
	}
	
	_send_request("/api/game/interaction_end", request_data)

func _send_request(endpoint: String, data: Dictionary, callback: Callable = Callable()) -> void:
	var url = base_url + endpoint
	var json_string = JSON.stringify(data)
	
	var headers = ["Content-Type: application/json"]
	
	var error = http_request.request(url, headers, HTTPClient.METHOD_POST, json_string)
	
	if error != OK:
		return

func get_game_state() -> Dictionary:
	return game_state

func get_players() -> Dictionary:
	return players

func get_world_data() -> Dictionary:
	return world_data

func get_interaction_data() -> Dictionary:
	return interaction_data

func is_my_turn() -> bool:
	return current_turn_player_id == my_player_id

func get_current_turn_player() -> String:
	return current_turn_player_id

func set_base_url(url: String) -> void:
	base_url = url

func set_request_timeout(timeout: float) -> void:
	request_timeout = timeout
	if http_request:
		http_request.timeout = timeout

func make_request(endpoint: String, data: Dictionary, callback: Callable = Callable()) -> void:
	"""Public function to make HTTP requests with callback support"""
	var url = base_url + endpoint
	var json_string = JSON.stringify(data)
	
	var headers = ["Content-Type: application/json"]
	
	var error = http_request.request(url, headers, HTTPClient.METHOD_POST, json_string)
	
	if error != OK:
		if callback.is_valid():
			callback.call(0, 500, [], "".to_utf8_buffer())
		return
	
	if callback.is_valid():
		current_callback = callback
		http_request.request_completed.connect(_on_make_request_completed, CONNECT_ONE_SHOT)

func _on_make_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if current_callback.is_valid():
		current_callback.call(result, response_code, headers, body)
		current_callback = Callable()
