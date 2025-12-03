extends Node

signal enemy_spawned(enemy_id: String, enemy_data: Dictionary)
signal enemy_died(enemy_id: String, killer_id: String)
signal enemy_attacked(enemy_id: String, target_id: String, damage: int)
signal enemy_moved(enemy_id: String, from_pos: Vector2i, to_pos: Vector2i)

var active_enemies: Dictionary = {}
var enemy_spawn_points: Array[Vector2i] = []
var multiplayer_manager: MultiplayerManager = null
var world_grid: Node = null
var player_system: Node = null
var world_system: Node = null

var combat_queue: Array[Dictionary] = []
var damage_calculations: Dictionary = {}

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	world_grid = get_node_or_null("/root/WorldGridInstance")
	
	if multiplayer_manager:
		multiplayer_manager.turn_changed.connect(_on_turn_changed)

func spawn_enemy(enemy_type: String, position: Vector2i, enemy_data: Dictionary = {}) -> String:
	var enemy_id = _generate_enemy_id()
	
	var default_data = {
		"type": enemy_type,
		"name": enemy_type.capitalize(),
		"level": 1,
		"max_hp": 20,
		"current_hp": 20,
		"attack": 5,
		"defense": 2,
		"speed": 3,
		"ai_type": "aggressive",
		"loot_table": [],
		"experience_value": 10
	}
	
	var final_data = default_data
	for key in enemy_data:
		final_data[key] = enemy_data[key]
	
	var enemy_node = _create_enemy_node(enemy_id, final_data)
	if not enemy_node:
		return ""
	
	enemy_node.position = Vector2(position.x * 128 + 64, position.y * 128 + 64)
	
	if world_grid and world_grid.has_method("add_child"):
		world_grid.add_child(enemy_node)
	
	active_enemies[enemy_id] = {
		"data": final_data,
		"node": enemy_node,
		"position": position
	}
	
	emit_signal("enemy_spawned", enemy_id, final_data)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_enemy_spawn(enemy_id, position, final_data)
	
	return enemy_id

func _create_enemy_node(enemy_id: String, data: Dictionary) -> Node2D:
	var enemy_node = Node2D.new()
	enemy_node.name = "Enemy_" + enemy_id
	
	var sprite = Sprite2D.new()
	sprite.name = "Sprite"
	enemy_node.add_child(sprite)
	
	var health_bar = ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.size = Vector2(64, 8)
	health_bar.position = Vector2(-32, -40)
	health_bar.max_value = data.max_hp
	health_bar.value = data.current_hp
	enemy_node.add_child(health_bar)
	
	var collision = Area2D.new()
	collision.name = "Collision"
	var collision_shape = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(64, 64)
	collision_shape.shape = shape
	collision.add_child(collision_shape)
	enemy_node.add_child(collision)
	
	collision.area_entered.connect(_on_enemy_area_entered.bind(enemy_id))
	
	return enemy_node

func _generate_enemy_id() -> String:
	var timestamp = str(Time.get_unix_time_from_system())
	var random_part = str(randi() % 10000)
	return "enemy_" + timestamp + "_" + random_part

func attack_player(enemy_id: String, player_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	var weapon_type = enemy_data.get("weapon_type", "claw")
	var damage = _calculate_damage(enemy_data.attack, 0, weapon_type)
	
	emit_signal("enemy_attacked", enemy_id, player_id, damage)
	
	_apply_damage_to_player(player_id, damage)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_enemy_attack(enemy_id, player_id, damage)

func _apply_damage_to_player(player_id: String, damage: int) -> void:

func damage_enemy(enemy_id: String, damage: int, attacker_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	enemy_data.current_hp = max(0, enemy_data.current_hp - damage)
	
	
	var enemy_node = active_enemies[enemy_id].node
	var health_bar = enemy_node.get_node_or_null("HealthBar")
	if health_bar:
		health_bar.value = enemy_data.current_hp
	
	if enemy_data.current_hp <= 0:
		kill_enemy(enemy_id, attacker_id)
	else:
		if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
			_sync_enemy_damage(enemy_id, damage, attacker_id)

func kill_enemy(enemy_id: String, killer_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	var enemy_node = active_enemies[enemy_id].node
	
	
	_handle_loot_drop(enemy_id, killer_id)
	_handle_experience_gain(enemy_id, killer_id)
	
	if enemy_node and is_instance_valid(enemy_node):
		enemy_node.queue_free()
	
	active_enemies.erase(enemy_id)
	
	emit_signal("enemy_died", enemy_id, killer_id)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_enemy_death(enemy_id, killer_id)

func _handle_loot_drop(enemy_id: String, killer_id: String) -> void:
	var enemy_data = active_enemies[enemy_id].data
	var loot_table = enemy_data.get("loot_table", [])
	
	for loot_item in loot_table:
		var drop_chance = loot_item.get("chance", 1.0)
		if randf() <= drop_chance:
			var item_name = loot_item.get("item", "Unknown Item")

func _handle_experience_gain(enemy_id: String, killer_id: String) -> void:
	var enemy_data = active_enemies[enemy_id].data
	var exp_value = enemy_data.get("experience_value", 0)
	
	if exp_value > 0:

func move_enemy(enemy_id: String, new_position: Vector2i) -> void:
	if enemy_id not in active_enemies:
		return
	
	var old_position = active_enemies[enemy_id].position
	active_enemies[enemy_id].position = new_position
	
	var enemy_node = active_enemies[enemy_id].node
	if enemy_node:
		enemy_node.position = Vector2(new_position.x * 128 + 64, new_position.y * 128 + 64)
	
	emit_signal("enemy_moved", enemy_id, old_position, new_position)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_enemy_movement(enemy_id, old_position, new_position)

func get_enemies_at_position(position: Vector2i) -> Array[String]:
	var enemies: Array[String] = []
	for enemy_id in active_enemies:
		if active_enemies[enemy_id].position == position:
			enemies.append(enemy_id)
	return enemies

func get_enemy_data(enemy_id: String) -> Dictionary:
	if enemy_id in active_enemies:
		return active_enemies[enemy_id].data
	return {}

func get_all_enemies() -> Dictionary:
	return active_enemies.duplicate()

func _on_enemy_area_entered(enemy_id: String, area: Area2D) -> void:

func _on_turn_changed(current_player_id: String) -> void:
	_process_enemy_ai()

func _process_enemy_ai() -> void:
	for enemy_id in active_enemies:
		var enemy_data = active_enemies[enemy_id].data
		var ai_type = enemy_data.get("ai_type", "passive")
		
		match ai_type:
			"aggressive":
				_process_aggressive_ai(enemy_id)
			"defensive":
				_process_defensive_ai(enemy_id)
			"patrol":
				_process_patrol_ai(enemy_id)
			"guard":
				_process_guard_ai(enemy_id)

func _process_aggressive_ai(enemy_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	var enemy_pos = active_enemies[enemy_id].position
	
	var nearest_player = _find_nearest_player(enemy_pos)
	if not nearest_player:
		return
	
	var distance = enemy_pos.distance_to(nearest_player.position)
	var attack_range = enemy_data.get("attack_range", 1)
	var detection_range = enemy_data.get("detection_range", 3)
	
	if distance <= attack_range:
		attack_player(enemy_id, nearest_player.id)
	elif distance <= detection_range:
		_move_towards_target(enemy_id, nearest_player.position)
	else:
		_random_patrol(enemy_id)

func _process_defensive_ai(enemy_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	var enemy_pos = active_enemies[enemy_id].position
	
	var recently_attacked = enemy_data.get("recently_attacked", false)
	if recently_attacked:
		var nearest_player = _find_nearest_player(enemy_pos)
		if nearest_player:
			var distance = enemy_pos.distance_to(nearest_player.position)
			if distance <= enemy_data.get("attack_range", 1):
				attack_player(enemy_id, nearest_player.id)
	else:
		_hold_position(enemy_id)

func _process_patrol_ai(enemy_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	var enemy_pos = active_enemies[enemy_id].position
	
	var patrol_route = enemy_data.get("patrol_route", [])
	if patrol_route.is_empty():
		_random_patrol(enemy_id)
		return
	
	var patrol_index = enemy_data.get("patrol_index", 0)
	var target_pos = patrol_route[patrol_index]
	
	if enemy_pos.distance_to(target_pos) <= 1:
		patrol_index = (patrol_index + 1) % patrol_route.size()
		enemy_data["patrol_index"] = patrol_index
		target_pos = patrol_route[patrol_index]
	
	_move_towards_position(enemy_id, target_pos)

func _process_guard_ai(enemy_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_data = active_enemies[enemy_id].data
	var enemy_pos = active_enemies[enemy_id].position
	
	var guard_area = enemy_data.get("guard_area", [])
	var guard_center = enemy_data.get("guard_center", enemy_pos)
	
	var nearest_player = _find_nearest_player(enemy_pos)
	if nearest_player:
		var distance = enemy_pos.distance_to(nearest_player.position)
		var guard_range = enemy_data.get("guard_range", 2)
		
		if distance <= guard_range:
			attack_player(enemy_id, nearest_player.id)
		elif distance <= enemy_data.get("detection_range", 4):
			_move_towards_target(enemy_id, nearest_player.position)
		else:
			_move_towards_position(enemy_id, guard_center)
	else:
		if enemy_pos.distance_to(guard_center) > 1:
			_move_towards_position(enemy_id, guard_center)

func _sync_enemy_spawn(enemy_id: String, position: Vector2i, data: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"enemy_id": enemy_id,
		"position": {"x": position.x, "y": position.y},
		"data": data,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"enemy_spawn",
		sync_data,
		Callable(self, "_on_enemy_sync_response")
	)

func _sync_enemy_attack(enemy_id: String, target_id: String, damage: int) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"enemy_id": enemy_id,
		"target_id": target_id,
		"damage": damage,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"enemy_attack",
		sync_data,
		Callable(self, "_on_enemy_sync_response")
	)

func _sync_enemy_damage(enemy_id: String, damage: int, attacker_id: String) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"enemy_id": enemy_id,
		"damage": damage,
		"attacker_id": attacker_id,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"enemy_damage",
		sync_data,
		Callable(self, "_on_enemy_sync_response")
	)

func _sync_enemy_death(enemy_id: String, killer_id: String) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"enemy_id": enemy_id,
		"killer_id": killer_id,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"enemy_death",
		sync_data,
		Callable(self, "_on_enemy_sync_response")
	)

func _sync_enemy_movement(enemy_id: String, from_pos: Vector2i, to_pos: Vector2i) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"enemy_id": enemy_id,
		"from_position": {"x": from_pos.x, "y": from_pos.y},
		"to_position": {"x": to_pos.x, "y": to_pos.y},
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"enemy_movement",
		sync_data,
		Callable(self, "_on_enemy_sync_response")
	)

func _on_enemy_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func _find_nearest_player(enemy_pos: Vector2i) -> Dictionary:
	var nearest_player = null
	var nearest_distance = INF
	
	var players = []
	if multiplayer_manager:
		players = multiplayer_manager.get_all_players_data()
	else:
		var main_scene = get_node_or_null("/root/Main")
		if main_scene and main_scene.has_method("get_player_position"):
			var player_pos = main_scene.get_player_position()
			players["local_player"] = {"position": player_pos, "id": "local_player"}
	
	for player_id in players:
		var player_data = players[player_id]
		if player_data.has("position"):
			var distance = enemy_pos.distance_to(player_data.position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_player = {"id": player_id, "position": player_data.position}
	
	return nearest_player

func _move_towards_target(enemy_id: String, target_pos: Vector2i) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_pos = active_enemies[enemy_id].position
	var direction = (target_pos - enemy_pos).sign()
	
	var new_pos = enemy_pos + direction
	if _is_position_clear(new_pos):
		move_enemy(enemy_id, new_pos)

func _move_towards_position(enemy_id: String, target_pos: Vector2i) -> void:
	_move_towards_target(enemy_id, target_pos)

func _random_patrol(enemy_id: String) -> void:
	if enemy_id not in active_enemies:
		return
	
	var enemy_pos = active_enemies[enemy_id].position
	var directions = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	var valid_directions = []
	
	for direction in directions:
		var new_pos = enemy_pos + direction
		if _is_position_clear(new_pos):
			valid_directions.append(direction)
	
	if not valid_directions.is_empty():
		var random_direction = valid_directions[randi() % valid_directions.size()]
		move_enemy(enemy_id, enemy_pos + random_direction)

func _hold_position(enemy_id: String) -> void:
	pass

func _is_position_clear(pos: Vector2i) -> bool:
	if not world_grid:
		return true
	
	if pos.x < 0 or pos.x >= world_grid.map_width or pos.y < 0 or pos.y >= world_grid.map_height:
		return false
	
	var tile_data = world_grid.get_tile_data_at(pos)
	return tile_data.get("walkable", true)

func _calculate_damage(attack_power: int, defense: int, weapon_type: String = "") -> int:
	var base_damage = max(1, attack_power - defense)
	var variance = randi() % 3 - 1
	var weapon_modifier = _get_weapon_modifier(weapon_type)
	return max(1, base_damage + variance + weapon_modifier)

func _get_weapon_modifier(weapon_type: String) -> int:
	match weapon_type:
		"sword": return 2
		"axe": return 3
		"spear": return 1
		"claw": return 1
		"bite": return 2
		_: return 0
