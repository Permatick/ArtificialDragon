extends Node

signal dialogue_started(npc_id: String, dialogue_data: Dictionary)
signal dialogue_ended(npc_id: String)
signal choice_selected(choice_id: String, choice_data: Dictionary)
signal dialogue_updated(current_node: String, dialogue_text: String)

var active_dialogues: Dictionary = {}  # {player_id: dialogue_data}
var dialogue_trees: Dictionary = {}
var npc_dialogues: Dictionary = {}  # {npc_id: dialogue_tree}

var current_dialogue: Dictionary = {}
var dialogue_history: Array[Dictionary] = []

var multiplayer_manager: MultiplayerManager = null
var backend: Node = null
var image_manager: Node = null
var quest_system: Node = null
var inventory_system: Node = null

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	backend = get_node_or_null("/root/Backend")
	image_manager = get_node_or_null("/root/ImageManager")
	
	_load_dialogue_templates()

func _load_dialogue_templates() -> void:
	"""Load predefined dialogue templates"""
	dialogue_trees = {
		"village_elder": {
			"npc_name": "Village Elder",
			"npc_description": "A wise old man with a long white beard",
			"start_node": "greeting",
			"nodes": {
				"greeting": {
					"text": "Welcome, traveler. What brings you to our village?",
					"choices": [
						{"id": "quest_help", "text": "I'm looking for work", "next_node": "quest_offer"},
						{"id": "trade", "text": "I'd like to trade", "next_node": "trade_menu"},
						{"id": "gossip", "text": "Tell me about the area", "next_node": "local_info"},
						{"id": "goodbye", "text": "Goodbye", "next_node": "farewell"}
					]
				},
				"quest_offer": {
					"text": "We could use help with the goblins in the nearby cave. Would you be interested?",
					"choices": [
						{"id": "accept_quest", "text": "I'll help you", "next_node": "quest_accepted"},
						{"id": "decline_quest", "text": "Not right now", "next_node": "quest_declined"}
					]
				},
				"quest_accepted": {
					"text": "Excellent! The goblins have been terrorizing our village. Please be careful.",
					"choices": [
						{"id": "quest_details", "text": "Tell me more", "next_node": "quest_info"},
						{"id": "goodbye", "text": "I'll get started", "next_node": "farewell"}
					]
				},
				"quest_info": {
					"text": "The cave is to the north. There are about 5 goblins. They've stolen our livestock.",
					"choices": [
						{"id": "goodbye", "text": "I understand", "next_node": "farewell"}
					]
				},
				"trade_menu": {
					"text": "I have some basic supplies. What do you need?",
					"choices": [
						{"id": "buy_health_potion", "text": "Health potion", "next_node": "health_potion_trade"},
						{"id": "buy_rope", "text": "Rope", "next_node": "rope_trade"},
						{"id": "back", "text": "Never mind", "next_node": "greeting"}
					]
				},
				"health_potion_trade": {
					"text": "A health potion costs 25 gold. Do you want to buy one?",
					"choices": [
						{"id": "buy_confirm", "text": "Yes, I'll buy it", "next_node": "purchase_success"},
						{"id": "buy_decline", "text": "Too expensive", "next_node": "trade_menu"}
					]
				},
				"purchase_success": {
					"text": "Thank you for your business!",
					"choices": [
						{"id": "goodbye", "text": "Goodbye", "next_node": "farewell"}
					]
				},
				"local_info": {
					"text": "This area has been peaceful until recently. The goblins appeared last week.",
					"choices": [
						{"id": "goodbye", "text": "Thank you", "next_node": "farewell"}
					]
				},
				"farewell": {
					"text": "Safe travels, traveler.",
					"choices": []
				}
			}
		},
		"merchant": {
			"npc_name": "Traveling Merchant",
			"npc_description": "A well-dressed trader with a cart full of goods",
			"start_node": "welcome",
			"nodes": {
				"welcome": {
					"text": "Greetings! I have the finest goods from across the realm. What interests you?",
					"choices": [
						{"id": "weapons", "text": "Show me weapons", "next_node": "weapon_shop"},
						{"id": "armor", "text": "Show me armor", "next_node": "armor_shop"},
						{"id": "potions", "text": "Show me potions", "next_node": "potion_shop"},
						{"id": "goodbye", "text": "Nothing today", "next_node": "farewell"}
					]
				},
				"weapon_shop": {
					"text": "I have iron swords, wooden clubs, and throwing knives. What catches your eye?",
					"choices": [
						{"id": "buy_sword", "text": "Iron sword (100 gold)", "next_node": "sword_purchase"},
						{"id": "buy_club", "text": "Wooden club (25 gold)", "next_node": "club_purchase"},
						{"id": "back", "text": "Back to main menu", "next_node": "welcome"}
					]
				},
				"sword_purchase": {
					"text": "An excellent choice! The iron sword is a reliable weapon.",
					"choices": [
						{"id": "confirm_buy", "text": "I'll take it", "next_node": "purchase_complete"},
						{"id": "cancel_buy", "text": "Actually, no", "next_node": "weapon_shop"}
					]
				},
				"purchase_complete": {
					"text": "Pleasure doing business with you!",
					"choices": [
						{"id": "goodbye", "text": "Thank you", "next_node": "farewell"}
					]
				},
				"farewell": {
					"text": "Come back anytime!",
					"choices": []
				}
			}
		}
	}

func start_dialogue(npc_id: String, player_id: String) -> void:
	"""Start a dialogue with an NPC"""
	if npc_id not in dialogue_trees:
		print("[DialogueSystem] Dialogue tree not found for NPC: ", npc_id)
		return
	
	var dialogue_tree = dialogue_trees[npc_id]
	var start_node = dialogue_tree.get("start_node", "start")
	
	var dialogue_data = {
		"npc_id": npc_id,
		"player_id": player_id,
		"current_node": start_node,
		"history": [],
		"started_at": Time.get_unix_time_from_system()
	}
	
	active_dialogues[player_id] = dialogue_data
	current_dialogue = dialogue_data
	
	print("[DialogueSystem] Started dialogue with ", npc_id, " for player ", player_id)
	emit_signal("dialogue_started", npc_id, dialogue_data)
	
	_generate_npc_portrait(npc_id, dialogue_tree)
	
	_update_dialogue_display(npc_id, start_node)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_dialogue_to_backend("start", npc_id, player_id, dialogue_data)

func _update_dialogue_display(npc_id: String, node_id: String) -> void:
	"""Update the dialogue display with current node"""
	var dialogue_tree = dialogue_trees[npc_id]
	var node_data = dialogue_tree.nodes.get(node_id, {})
	
	var dialogue_text = node_data.get("text", "")
	var choices = node_data.get("choices", [])
	
	print("[DialogueSystem] NPC: ", dialogue_text)
	for choice in choices:
		print("[DialogueSystem] Choice: ", choice.text)
	
	emit_signal("dialogue_updated", node_id, dialogue_text)

func select_choice(choice_id: String, player_id: String) -> void:
	"""Select a dialogue choice"""
	if player_id not in active_dialogues:
		print("[DialogueSystem] No active dialogue for player: ", player_id)
		return
	
	var dialogue_data = active_dialogues[player_id]
	var npc_id = dialogue_data.npc_id
	var current_node = dialogue_data.current_node
	
	var dialogue_tree = dialogue_trees[npc_id]
	var node_data = dialogue_tree.nodes.get(current_node, {})
	var choices = node_data.get("choices", [])
	var selected_choice = null
	for choice in choices:
		if choice.id == choice_id:
			selected_choice = choice
			break
	
	if not selected_choice:
		print("[DialogueSystem] Choice not found: ", choice_id)
		return
	
	dialogue_data.history.append({
		"node": current_node,
		"choice": selected_choice,
		"timestamp": Time.get_unix_time_from_system()
	})
	
	print("[DialogueSystem] Player selected: ", selected_choice.text)
	emit_signal("choice_selected", choice_id, selected_choice)
	
	_process_choice_effects(selected_choice, player_id)
	
	var next_node = selected_choice.get("next_node", "")
	if next_node:
		dialogue_data.current_node = next_node
		_update_dialogue_display(npc_id, next_node)
		
		var next_node_data = dialogue_tree.nodes.get(next_node, {})
		if next_node_data.get("choices", []).is_empty():
			end_dialogue(player_id)
	else:
		end_dialogue(player_id)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_dialogue_to_backend("choice", npc_id, player_id, selected_choice)

func _process_choice_effects(choice: Dictionary, player_id: String) -> void:
	"""Process effects of a dialogue choice"""
	var effects = choice.get("effects", [])
	
	for effect in effects:
		var effect_type = effect.get("type", "")
		match effect_type:
			"give_item":
				var item_id = effect.get("item_id", "")
				var count = effect.get("count", 1)
				_give_item_to_player(player_id, item_id, count)
			
			"give_gold":
				var amount = effect.get("amount", 0)
				_give_gold_to_player(player_id, amount)
			
			"give_quest":
				var quest_id = effect.get("quest_id", "")
				_give_quest_to_player(player_id, quest_id)
			
			"change_relationship":
				var npc_id = effect.get("npc_id", "")
				var change = effect.get("change", 0)
				_change_relationship(player_id, npc_id, change)

func _give_item_to_player(player_id: String, item_id: String, count: int) -> void:
	"""Give an item to a player"""
	print("[DialogueSystem] Giving ", count, "x ", item_id, " to player ", player_id)
	

func _give_gold_to_player(player_id: String, amount: int) -> void:
	"""Give gold to a player"""
	print("[DialogueSystem] Giving ", amount, " gold to player ", player_id)

func _give_quest_to_player(player_id: String, quest_id: String) -> void:
	"""Give a quest to a player"""
	print("[DialogueSystem] Giving quest ", quest_id, " to player ", player_id)

func _change_relationship(player_id: String, npc_id: String, change: int) -> void:
	"""Change relationship between player and NPC"""
	print("[DialogueSystem] Relationship with ", npc_id, " changed by ", change, " for player ", player_id)

func end_dialogue(player_id: String) -> void:
	"""End a dialogue"""
	if player_id not in active_dialogues:
		return
	
	var dialogue_data = active_dialogues[player_id]
	var npc_id = dialogue_data.npc_id
	
	dialogue_history.append(dialogue_data.duplicate())
	
	active_dialogues.erase(player_id)
	current_dialogue = {}
	
	print("[DialogueSystem] Dialogue ended with ", npc_id, " for player ", player_id)
	emit_signal("dialogue_ended", npc_id)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_dialogue_to_backend("end", npc_id, player_id, dialogue_data)

func get_dialogue_choices(player_id: String) -> Array[Dictionary]:
	"""Get available choices for a player's current dialogue"""
	if player_id not in active_dialogues:
		return []
	
	var dialogue_data = active_dialogues[player_id]
	var npc_id = dialogue_data.npc_id
	var current_node = dialogue_data.current_node
	
	var dialogue_tree = dialogue_trees[npc_id]
	var node_data = dialogue_tree.nodes.get(current_node, {})
	
	return node_data.get("choices", [])

func get_dialogue_text(player_id: String) -> String:
	"""Get current dialogue text for a player"""
	if player_id not in active_dialogues:
		return ""
	
	var dialogue_data = active_dialogues[player_id]
	var npc_id = dialogue_data.npc_id
	var current_node = dialogue_data.current_node
	
	var dialogue_tree = dialogue_trees[npc_id]
	var node_data = dialogue_tree.nodes.get(current_node, {})
	
	return node_data.get("text", "")

func is_dialogue_active(player_id: String) -> bool:
	"""Check if a player has an active dialogue"""
	return player_id in active_dialogues

func get_dialogue_history(player_id: String) -> Array[Dictionary]:
	"""Get dialogue history for a player"""
	var history = []
	for dialogue in dialogue_history:
		if dialogue.player_id == player_id:
			history.append(dialogue)
	return history

func create_custom_dialogue(npc_id: String, dialogue_tree: Dictionary) -> void:
	"""Create a custom dialogue tree for an NPC"""
	dialogue_trees[npc_id] = dialogue_tree
	print("[DialogueSystem] Created custom dialogue for NPC: ", npc_id)

func _sync_dialogue_to_backend(action: String, npc_id: String, player_id: String, data: Dictionary) -> void:
	"""Sync dialogue changes to backend for multiplayer"""
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"action": action,
		"npc_id": npc_id,
		"player_id": player_id,
		"data": data,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"dialogue_update",
		sync_data,
		Callable(self, "_on_dialogue_sync_response")
	)

func _on_dialogue_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	"""Handle response from dialogue sync"""
	if response_code != 200:
		print("[DialogueSystem] Failed to sync dialogue: ", response_code)

func _generate_npc_portrait(npc_id: String, dialogue_tree: Dictionary) -> void:
	"""Generate portrait image for an NPC"""
	if not image_manager:
		return
	
	var portrait_tag = "npc_" + npc_id + "_portrait"
	var cached_texture = image_manager.get_cached_texture(portrait_tag)
	if is_instance_valid(cached_texture):
		print("[DialogueSystem] NPC portrait already cached for: ", npc_id)
		return
	
	var npc_name = dialogue_tree.get("npc_name", npc_id)
	var npc_description = dialogue_tree.get("npc_description", "fantasy character")
	
	var portrait_prompt = "A portrait of " + npc_name + ", " + npc_description + ", 2D character sprite, game NPC, fantasy art"
	
	var metadata = {
		"type": "npc_portrait",
		"npc_id": npc_id,
		"npc_name": npc_name,
		"npc_description": npc_description,
		"style_type": "object"
	}
	
	image_manager.request_image(portrait_tag, portrait_prompt, metadata)
	
	_generate_npc_sprite(npc_id, dialogue_tree)

func _generate_npc_sprite(npc_id: String, dialogue_tree: Dictionary) -> void:
	"""Generate world sprite for an NPC"""
	if not image_manager:
		return
	
	var npc_name = dialogue_tree.get("npc_name", npc_id)
	var npc_description = dialogue_tree.get("npc_description", "fantasy character")
	
	var sprite_prompt = "A " + npc_name + ", " + npc_description + ", 2D top-down sprite, game character, fantasy NPC"
	
	var sprite_tag = "npc_" + npc_id + "_sprite"
	var sprite_metadata = {
		"type": "npc_sprite",
		"npc_id": npc_id,
		"npc_name": npc_name,
		"npc_description": npc_description,
		"style_type": "object"
	}
	
	image_manager.request_image(sprite_tag, sprite_prompt, sprite_metadata)
