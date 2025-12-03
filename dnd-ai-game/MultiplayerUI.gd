extends Control
class_name MultiplayerUI

@onready var session_id_input: LineEdit = $VBoxContainer/SessionIDInput
@onready var create_session_button: Button = $VBoxContainer/CreateSessionButton
@onready var join_session_button: Button = $VBoxContainer/JoinSessionButton
@onready var leave_session_button: Button = $VBoxContainer/LeaveSessionButton
@onready var players_list: VBoxContainer = $VBoxContainer/PlayersList
@onready var turn_info_label: Label = $VBoxContainer/TurnInfoLabel
@onready var end_turn_button: Button = $VBoxContainer/EndTurnButton
@onready var status_label: Label = $VBoxContainer/StatusLabel

var multiplayer_manager: MultiplayerManager = null
var main_scene: Node = null

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	main_scene = get_node_or_null("/root/Main")
	
	if multiplayer_manager:
		multiplayer_manager.player_joined.connect(_on_player_joined)
		multiplayer_manager.player_left.connect(_on_player_left)
		multiplayer_manager.turn_changed.connect(_on_turn_changed)
		multiplayer_manager.game_state_updated.connect(_on_game_state_updated)
	
	create_session_button.pressed.connect(_on_create_session_pressed)
	join_session_button.pressed.connect(_on_join_session_pressed)
	leave_session_button.pressed.connect(_on_leave_session_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	
	_update_ui_state()
	
	var update_timer = Timer.new()
	update_timer.wait_time = 1.0
	update_timer.timeout.connect(_update_turn_info)
	update_timer.autostart = true
	add_child(update_timer)

func _on_create_session_pressed() -> void:
	if not multiplayer_manager:
		status_label.text = "MultiplayerManager not found!"
		return
	
	multiplayer_manager.create_game_session()
	status_label.text = "Creating session..."
	_update_ui_state()

func _on_join_session_pressed() -> void:
	if not multiplayer_manager:
		status_label.text = "MultiplayerManager not found!"
		return
	
	var session_id = session_id_input.text.strip_edges()
	if session_id.is_empty():
		status_label.text = "Please enter a session ID"
		return
	
	multiplayer_manager.join_game_session(session_id)
	status_label.text = "Joining session..."
	_update_ui_state()

func _on_leave_session_pressed() -> void:
	if not multiplayer_manager:
		status_label.text = "MultiplayerManager not found!"
		return
	
	status_label.text = "Leaving session..."
	_update_ui_state()

func _on_end_turn_pressed() -> void:
	if not multiplayer_manager:
		status_label.text = "MultiplayerManager not found!"
		return
	
	if multiplayer_manager.is_my_turn():
		multiplayer_manager.end_turn()
		status_label.text = "Turn ended"
	else:
		status_label.text = "Not your turn!"

func _on_player_joined(player_id: String, player_data: Dictionary) -> void:
	_update_players_list()
	status_label.text = "Player joined: " + player_id

func _on_player_left(player_id: String) -> void:
	_update_players_list()
	status_label.text = "Player left: " + player_id

func _on_turn_changed(current_player_id: String) -> void:
	_update_turn_info()
	_update_ui_state()
	
	if current_player_id == multiplayer_manager.my_player_id:
		status_label.text = "Your turn!"
	else:
		status_label.text = "Waiting for " + current_player_id

func _on_game_state_updated(game_state: Dictionary) -> void:
	pass

func _update_players_list() -> void:
	for child in players_list.get_children():
		child.queue_free()
	
	if not multiplayer_manager:
		return
	
	for player_id in multiplayer_manager.players:
		var player_info = multiplayer_manager.players[player_id]
		var player_label = Label.new()
		player_label.text = player_id + " (Ready: " + str(player_info.is_ready) + ")"
		if player_id == multiplayer_manager.my_player_id:
			player_label.text += " [YOU]"
		players_list.add_child(player_label)

func _update_turn_info() -> void:
	if not multiplayer_manager:
		turn_info_label.text = "MultiplayerManager not found"
		return
	
	var turn_info = multiplayer_manager.get_turn_info()
	turn_info_label.text = "Current Turn: " + turn_info.current_player + "\n"
	turn_info_label.text += "Time Remaining: " + str(int(turn_info.time_remaining)) + "s\n"
	turn_info_label.text += "Is My Turn: " + str(turn_info.is_my_turn)

func _update_ui_state() -> void:
	if not multiplayer_manager:
		return
	
	var has_session = not multiplayer_manager.game_session_id.is_empty()
	var is_my_turn = multiplayer_manager.is_my_turn()
	
	create_session_button.disabled = has_session
	join_session_button.disabled = has_session
	leave_session_button.disabled = not has_session
	end_turn_button.disabled = not has_session or not is_my_turn
	
	session_id_input.editable = not has_session
	
	if has_session:
		status_label.text = "Connected to session: " + multiplayer_manager.game_session_id
	else:
		status_label.text = "Not connected to any session"

func show_multiplayer_ui() -> void:
	visible = true
	_update_ui_state()
	_update_players_list()
	_update_turn_info()

func hide_multiplayer_ui() -> void:
	visible = false
