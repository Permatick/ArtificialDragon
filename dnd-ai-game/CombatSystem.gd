extends Node

signal combat_started(combatants: Array[Dictionary])
signal combat_ended(winner: String, combat_data: Dictionary)
signal turn_started(combatant_id: String)
signal turn_ended(combatant_id: String)
signal action_performed(combatant_id: String, action: String, target_id: String, result: Dictionary)
signal damage_dealt(attacker_id: String, target_id: String, damage: int, damage_type: String)
signal combatant_defeated(combatant_id: String)

var active_combats: Dictionary = {}
var combat_queue: Array[Dictionary] = []
var combat_turn_order: Array[String] = []
var current_turn_index: int = 0

enum CombatState { WAITING, IN_PROGRESS, ENDED }
var combat_state: CombatState = CombatState.WAITING

var combat_rules: Dictionary = {
	"initiative_bonus": 0,
	"critical_hit_threshold": 20,
	"critical_miss_threshold": 1,
	"max_combat_rounds": 50
}

var player_system: Node = null
var character_system: Node = null
var enemy_system: Node = null
var skill_system: Node = null
var magic_system: Node = null
var inventory_system: Node = null
var event_system: Node = null
var system_coordinator: Node = null

func _ready() -> void:
	system_coordinator = get_node_or_null("/root/SystemCoordinator")
	
	if system_coordinator:
		player_system = system_coordinator.get_system("player")
		character_system = system_coordinator.get_system("character")
		enemy_system = system_coordinator.get_system("enemy")
		skill_system = system_coordinator.get_system("skill")
		magic_system = system_coordinator.get_system("magic")
		inventory_system = system_coordinator.get_system("inventory")
		event_system = system_coordinator.get_system("events")
	else:
		player_system = get_node_or_null("/root/Player")
		character_system = get_node_or_null("/root/CharacterSystem")
		enemy_system = get_node_or_null("/root/EnemySystem")
		skill_system = get_node_or_null("/root/SkillSystem")
		magic_system = get_node_or_null("/root/MagicSystem")
		inventory_system = get_node_or_null("/root/InventorySystem")
		event_system = get_node_or_null("/root/EventSystem")

func start_combat(combatants: Array[Dictionary]) -> String:
	var combat_id = "combat_" + str(Time.get_unix_time_from_system())
	
	var combat_data = {
		"id": combat_id,
		"combatants": combatants,
		"round": 1,
		"turn_order": [],
		"state": CombatState.IN_PROGRESS,
		"started_at": Time.get_unix_time_from_system()
	}
	
	_calculate_initiative(combat_data)
	
	active_combats[combat_id] = combat_data
	combat_turn_order = combat_data.turn_order.duplicate()
	current_turn_index = 0
	
	emit_signal("combat_started", combatants)
	
	_start_turn(combat_id)
	
	return combat_id

func _calculate_initiative(combat_data: Dictionary) -> void:
	var combatants = combat_data.combatants
	var initiative_rolls = []
	
	for combatant in combatants:
		var initiative = _roll_initiative(combatant)
		initiative_rolls.append({
			"id": combatant.id,
			"initiative": initiative,
			"data": combatant
		})
	
	initiative_rolls.sort_custom(func(a, b): return a.initiative > b.initiative)
	
	combat_data.turn_order = []
	for roll in initiative_rolls:
		combat_data.turn_order.append(roll.id)

func _roll_initiative(combatant: Dictionary) -> int:
	var base_roll = randi_range(1, 20)
	var dexterity_bonus = _get_ability_modifier(combatant.get("dexterity", 10))
	var initiative_bonus = combatant.get("initiative_bonus", 0)
	
	return base_roll + dexterity_bonus + initiative_bonus

func _get_ability_modifier(ability_score: int) -> int:
	return (ability_score - 10) / 2

func _start_turn(combat_id: String) -> void:
	if combat_id not in active_combats:
		return
	
	var combat_data = active_combats[combat_id]
	var current_combatant_id = combat_turn_order[current_turn_index]
	
	var current_combatant = null
	for combatant in combat_data.combatants:
		if combatant.id == current_combatant_id:
			current_combatant = combatant
			break
	
	if not current_combatant:
		_next_turn(combat_id)
		return
	
	emit_signal("turn_started", current_combatant_id)
	
	if current_combatant.get("is_ai", false):
		_handle_ai_turn(combat_id, current_combatant)
	else:
		_wait_for_player_action(combat_id, current_combatant)

func _handle_ai_turn(combat_id: String, combatant: Dictionary) -> void:
	var available_actions = _get_available_actions(combat_id, combatant)
	
	if available_actions.is_empty():
		_next_turn(combat_id)
		return
	
	var chosen_action = _choose_ai_action(combatant, available_actions)
	if chosen_action:
		_perform_action(combat_id, combatant.id, chosen_action.action, chosen_action.target_id)

func _choose_ai_action(combatant: Dictionary, available_actions: Array) -> Dictionary:
	var ai_behavior = combatant.get("ai_behavior", "aggressive")
	
	match ai_behavior:
		"aggressive":
			return _choose_aggressive_action(combatant, available_actions)
		"defensive":
			return _choose_defensive_action(combatant, available_actions)
		"supportive":
			return _choose_supportive_action(combatant, available_actions)
		_:
			return _choose_random_action(available_actions)

func _choose_aggressive_action(combatant: Dictionary, available_actions: Array) -> Dictionary:
	for action in available_actions:
		if action.action == "attack":
			return action
	
	return _choose_random_action(available_actions)

func _choose_defensive_action(combatant: Dictionary, available_actions: Array) -> Dictionary:
	for action in available_actions:
		if action.action in ["defend", "heal", "buff"]:
			return action
	
	for action in available_actions:
		if action.action == "attack":
			return action
	
	return _choose_random_action(available_actions)

func _choose_supportive_action(combatant: Dictionary, available_actions: Array) -> Dictionary:
	for action in available_actions:
		if action.action in ["heal", "buff", "support"]:
			return action
	
	for action in available_actions:
		if action.action == "attack":
			return action
	
	return _choose_random_action(available_actions)

func _choose_random_action(available_actions: Array) -> Dictionary:
	if available_actions.is_empty():
		return {}
	
	return available_actions[randi() % available_actions.size()]

func _wait_for_player_action(combat_id: String, combatant: Dictionary) -> void:
	_next_turn(combat_id)

func _get_available_actions(combat_id: String, combatant: Dictionary) -> Array[Dictionary]:
	var actions = []
	var combat_data = active_combats[combat_id]
	
	var targets = _get_valid_targets(combat_id, combatant)
	
	for target in targets:
		actions.append({
			"action": "attack",
			"target_id": target.id,
			"description": "Attack " + target.name
		})
	
	actions.append({
		"action": "defend",
		"target_id": combatant.id,
		"description": "Defend"
	})
	
	var items = combatant.get("items", [])
	for item in items:
		if item.get("type") == "consumable":
			actions.append({
				"action": "use_item",
				"target_id": combatant.id,
				"item_id": item.id,
				"description": "Use " + item.name
			})
	
	return actions

func _get_valid_targets(combat_id: String, combatant: Dictionary) -> Array[Dictionary]:
	var targets = []
	var combat_data = active_combats[combat_id]
	
	for target in combat_data.combatants:
		if target.id != combatant.id and target.get("hp", 0) > 0:
			targets.append(target)
	
	return targets

func perform_action(combat_id: String, combatant_id: String, action: String, target_id: String, item_id: String = "") -> bool:
	if combat_id not in active_combats:
		return false
	
	var combat_data = active_combats[combat_id]
	
	if combat_turn_order[current_turn_index] != combatant_id:
		return false
	
	var result = _perform_action(combat_id, combatant_id, action, target_id, item_id)
	
	emit_signal("action_performed", combatant_id, action, target_id, result)
	
	_check_combat_end(combat_id)
	
	return result.get("success", false)

func _perform_action(combat_id: String, combatant_id: String, action: String, target_id: String, item_id: String = "") -> Dictionary:
	var result = {"success": false, "damage": 0, "healing": 0}
	
	match action:
		"attack":
			result = _perform_attack(combat_id, combatant_id, target_id)
		"defend":
			result = _perform_defend(combat_id, combatant_id)
		"use_item":
			result = _perform_use_item(combat_id, combatant_id, item_id)
		_:
	
	return result

func _perform_attack(combat_id: String, attacker_id: String, target_id: String) -> Dictionary:
	var combat_data = active_combats[combat_id]
	var attacker = _get_combatant(combat_data, attacker_id)
	var target = _get_combatant(combat_data, target_id)
	
	if not attacker or not target:
		return {"success": false}
	
	var attack_roll = randi_range(1, 20)
	var attack_bonus = _get_attack_bonus(attacker)
	var total_attack = attack_roll + attack_bonus
	
	var ac = target.get("armor_class", 10)
	var hit = total_attack >= ac
	
	if hit:
		var damage = _calculate_damage(attacker)
		
		target.hp = max(0, target.hp - damage)
		
		emit_signal("damage_dealt", attacker_id, target_id, damage, "physical")
		
		if target.hp <= 0:
			_handle_combatant_defeat(combat_id, target_id)
		
		return {"success": true, "damage": damage}
	else:
		return {"success": false, "damage": 0}

func _perform_defend(combat_id: String, combatant_id: String) -> Dictionary:
	var combat_data = active_combats[combat_id]
	var combatant = _get_combatant(combat_data, combatant_id)
	
	if not combatant:
		return {"success": false}
	
	combatant.defense_bonus = 2
	combatant.defense_rounds = 1
	
	return {"success": true}

func _perform_use_item(combat_id: String, combatant_id: String, item_id: String) -> Dictionary:
	var combat_data = active_combats[combat_id]
	var combatant = _get_combatant(combat_data, combatant_id)
	
	if not combatant:
		return {"success": false}
	
	var item = null
	for inv_item in combatant.get("items", []):
		if inv_item.id == item_id:
			item = inv_item
			break
	
	if not item:
		return {"success": false}
	
	var healing = item.get("healing", 0)
	if healing > 0:
		combatant.hp = min(combatant.max_hp, combatant.hp + healing)
		return {"success": true, "healing": healing}
	
	return {"success": false}

func _get_attack_bonus(combatant: Dictionary) -> int:
	var strength_bonus = _get_ability_modifier(combatant.get("strength", 10))
	var proficiency_bonus = combatant.get("proficiency_bonus", 2)
	return strength_bonus + proficiency_bonus

func _calculate_damage(attacker: Dictionary) -> int:
	var base_damage = attacker.get("damage", 1)
	var strength_bonus = _get_ability_modifier(attacker.get("strength", 10))
	var weapon_damage = attacker.get("weapon_damage", 0)
	
	return base_damage + strength_bonus + weapon_damage

func _get_combatant(combat_data: Dictionary, combatant_id: String) -> Dictionary:
	for combatant in combat_data.combatants:
		if combatant.id == combatant_id:
			return combatant
	return {}

func _handle_combatant_defeat(combat_id: String, combatant_id: String) -> void:
	emit_signal("combatant_defeated", combatant_id)
	
	if event_system:
		event_system.trigger_event("combatant_defeated", {
			"combat_id": combat_id,
			"combatant_id": combatant_id
		})

func _check_combat_end(combat_id: String) -> void:
	var combat_data = active_combats[combat_id]
	var alive_combatants = []
	
	for combatant in combat_data.combatants:
		if combatant.get("hp", 0) > 0:
			alive_combatants.append(combatant)
	
	if alive_combatants.size() <= 1:
		_end_combat(combat_id, alive_combatants[0].id if alive_combatants.size() == 1 else "")
	else:
		_next_turn(combat_id)

func _next_turn(combat_id: String) -> void:
	current_turn_index = (current_turn_index + 1) % combat_turn_order.size()
	
	if current_turn_index == 0:
		var combat_data = active_combats[combat_id]
		combat_data.round += 1
		
		if combat_data.round > combat_rules.max_combat_rounds:
			_end_combat(combat_id, "")
			return
	
	_start_turn(combat_id)

func _end_combat(combat_id: String, winner_id: String) -> void:
	var combat_data = active_combats[combat_id]
	combat_data.state = CombatState.ENDED
	combat_data.ended_at = Time.get_unix_time_from_system()
	combat_data.winner = winner_id
	
	emit_signal("combat_ended", winner_id, combat_data)
	
	if event_system:
		event_system.trigger_event("combat_ended", {
			"combat_id": combat_id,
			"winner_id": winner_id,
			"combat_data": combat_data
		})
	
	active_combats.erase(combat_id)

func get_combat_status(combat_id: String) -> Dictionary:
	if combat_id not in active_combats:
		return {}
	
	var combat_data = active_combats[combat_id]
	return {
		"round": combat_data.round,
		"current_turn": combat_turn_order[current_turn_index] if current_turn_index < combat_turn_order.size() else "",
		"combatants": combat_data.combatants,
		"state": combat_data.state
	}

func is_combat_active(combat_id: String) -> bool:
	return combat_id in active_combats and active_combats[combat_id].state == CombatState.IN_PROGRESS