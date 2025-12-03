extends Node

signal spell_cast(spell_id: String, caster_id: String, target_id: String, result: Dictionary)
signal spell_learned(spell_id: String, caster_id: String)
signal mana_changed(caster_id: String, current_mana: int, max_mana: int)
signal spell_school_unlocked(school: String, caster_id: String)

var known_spells: Dictionary = {}
var spell_effects: Dictionary = {}
var active_spells: Dictionary = {}

var spell_schools: Dictionary = {
	"evocation": {"name": "Evocation", "description": "Energy and elemental magic"},
	"illusion": {"name": "Illusion", "description": "Deception and misdirection"},
	"enchantment": {"name": "Enchantment", "description": "Mind and emotion magic"},
	"divination": {"name": "Divination", "description": "Knowledge and foresight"},
	"abjuration": {"name": "Abjuration", "description": "Protection and warding"},
	"transmutation": {"name": "Transmutation", "description": "Transformation magic"},
	"necromancy": {"name": "Necromancy", "description": "Death and undeath magic"},
	"conjuration": {"name": "Conjuration", "description": "Summoning and teleportation"}
}

var spell_templates: Dictionary = {}

var player_system: Node = null
var character_system: Node = null
var skill_system: Node = null
var combat_system: Node = null
var event_system: Node = null
var system_coordinator: Node = null

func _ready() -> void:
	system_coordinator = get_node_or_null("/root/SystemCoordinator")
	
	if system_coordinator:
		player_system = system_coordinator.get_system("player")
		character_system = system_coordinator.get_system("character")
		skill_system = system_coordinator.get_system("skill")
		combat_system = system_coordinator.get_system("combat")
		event_system = system_coordinator.get_system("events")
	else:
		player_system = get_node_or_null("/root/Player")
		character_system = get_node_or_null("/root/CharacterSystem")
		skill_system = get_node_or_null("/root/SkillSystem")
		combat_system = get_node_or_null("/root/CombatSystem")
		event_system = get_node_or_null("/root/EventSystem")
	
	_load_spell_templates()

func _load_spell_templates() -> void:
	spell_templates = {
		"fire_ball": {
			"name": "Fire Ball",
			"description": "Launch a ball of fire at enemies",
			"school": "evocation",
			"level": 3,
			"mana_cost": 15,
			"range": 120,
			"area_of_effect": 20,
			"damage": 20,
			"damage_type": "fire",
			"casting_time": 1,
			"duration": 0,
			"requires_components": true,
			"components": ["bat_guano", "sulfur"],
			"requires_concentration": false
		},
		"heal": {
			"name": "Heal",
			"description": "Restore health to a target",
			"school": "evocation",
			"level": 1,
			"mana_cost": 5,
			"range": 60,
			"area_of_effect": 0,
			"healing": 10,
			"casting_time": 1,
			"duration": 0,
			"requires_components": false,
			"components": [],
			"requires_concentration": false
		},
		"magic_missile": {
			"name": "Magic Missile",
			"description": "Create magical projectiles that never miss",
			"school": "evocation",
			"level": 1,
			"mana_cost": 3,
			"range": 120,
			"area_of_effect": 0,
			"damage": 4,
			"damage_type": "force",
			"casting_time": 1,
			"duration": 0,
			"requires_components": false,
			"components": [],
			"requires_concentration": false
		},
		"invisibility": {
			"name": "Invisibility",
			"description": "Make a target invisible",
			"school": "illusion",
			"level": 2,
			"mana_cost": 8,
			"range": 60,
			"area_of_effect": 0,
			"casting_time": 1,
			"duration": 600,
			"requires_components": true,
			"components": ["eyelash", "gum_arabic"],
			"requires_concentration": true
		},
		"shield": {
			"name": "Shield",
			"description": "Create a protective barrier",
			"school": "abjuration",
			"level": 1,
			"mana_cost": 2,
			"range": 0,
			"area_of_effect": 0,
			"armor_bonus": 5,
			"casting_time": 1,
			"duration": 60,
			"requires_components": false,
			"components": [],
			"requires_concentration": true
		},
		"teleport": {
			"name": "Teleport",
			"description": "Instantly move to a known location",
			"school": "conjuration",
			"level": 5,
			"mana_cost": 25,
			"range": 0,
			"area_of_effect": 0,
			"casting_time": 3,
			"duration": 0,
			"requires_components": true,
			"components": ["teleportation_circle"],
			"requires_concentration": false
		}
	}

func learn_spell(caster_id: String, spell_id: String) -> bool:
	if not known_spells.has(caster_id):
		known_spells[caster_id] = []
	
	if spell_id in known_spells[caster_id]:
		return false
	
	if spell_id not in spell_templates:
		return false
	
	if not _check_spell_prerequisites(caster_id, spell_id):
		return false
	
	known_spells[caster_id].append(spell_id)
	
	emit_signal("spell_learned", spell_id, caster_id)
	
	if event_system:
		event_system.trigger_event("spell_learned", {
			"spell_id": spell_id,
			"caster_id": caster_id
		})
	
	return true

func _check_spell_prerequisites(caster_id: String, spell_id: String) -> bool:
	var spell = spell_templates[spell_id]
	
	var caster_level = _get_caster_level(caster_id)
	if caster_level < spell.level:
		return false
	
	if skill_system:
		var required_skill = spell.school + "_magic"
		var skill_level = skill_system.get_skill_level(required_skill)
		if skill_level < spell.level:
			return false
	
	return true

func _get_caster_level(caster_id: String) -> int:
	return 1

func cast_spell(caster_id: String, spell_id: String, target_id: String = "", position: Vector2 = Vector2.ZERO) -> Dictionary:
	if not known_spells.has(caster_id) or spell_id not in known_spells[caster_id]:
		return {"success": false, "error": "spell_not_known"}
	
	var spell = spell_templates[spell_id]
	
	if not _check_mana_cost(caster_id, spell.mana_cost):
		return {"success": false, "error": "insufficient_mana"}
	
	if not _check_spell_components(caster_id, spell):
		return {"success": false, "error": "missing_components"}
	
	var result = _execute_spell(caster_id, spell_id, target_id, position)
	
	_consume_mana(caster_id, spell.mana_cost)
	
	emit_signal("spell_cast", spell_id, caster_id, target_id, result)
	
	if event_system:
		event_system.trigger_event("spell_cast", {
			"spell_id": spell_id,
			"caster_id": caster_id,
			"target_id": target_id,
			"result": result
		})
	
	return result

func _check_mana_cost(caster_id: String, mana_cost: int) -> bool:
	var current_mana = _get_current_mana(caster_id)
	return current_mana >= mana_cost

func _get_current_mana(caster_id: String) -> int:
	return 100

func _check_spell_components(caster_id: String, spell: Dictionary) -> bool:
	if not spell.requires_components:
		return true
	
	return true

func _execute_spell(caster_id: String, spell_id: String, target_id: String, position: Vector2) -> Dictionary:
	var spell = spell_templates[spell_id]
	var result = {"success": true, "damage": 0, "healing": 0, "effects": []}
	
	match spell_id:
		"fire_ball":
			result = _execute_fire_ball(caster_id, target_id, position, spell)
		"heal":
			result = _execute_heal(caster_id, target_id, spell)
		"magic_missile":
			result = _execute_magic_missile(caster_id, target_id, spell)
		"invisibility":
			result = _execute_invisibility(caster_id, target_id, spell)
		"shield":
			result = _execute_shield(caster_id, spell)
		"teleport":
			result = _execute_teleport(caster_id, position, spell)
		_:
			result.success = false
	
	return result

func _execute_fire_ball(caster_id: String, target_id: String, position: Vector2, spell: Dictionary) -> Dictionary:
	var result = {"success": true, "damage": spell.damage, "area_of_effect": spell.area_of_effect}
	
	var targets = _find_targets_in_area(position, spell.area_of_effect)
	
	for target in targets:
		_apply_damage(target.id, spell.damage, spell.damage_type)
		result.damage += spell.damage
	
	return result

func _execute_heal(caster_id: String, target_id: String, spell: Dictionary) -> Dictionary:
	var result = {"success": true, "healing": spell.healing}
	
	_apply_healing(target_id, spell.healing)
	
	return result

func _execute_magic_missile(caster_id: String, target_id: String, spell: Dictionary) -> Dictionary:
	var result = {"success": true, "damage": spell.damage}
	
	_apply_damage(target_id, spell.damage, spell.damage_type)
	
	return result

func _execute_invisibility(caster_id: String, target_id: String, spell: Dictionary) -> Dictionary:
	var result = {"success": true, "duration": spell.duration}
	
	_apply_spell_effect(target_id, "invisibility", spell.duration)
	
	return result

func _execute_shield(caster_id: String, spell: Dictionary) -> Dictionary:
	var result = {"success": true, "armor_bonus": spell.armor_bonus, "duration": spell.duration}
	
	_apply_spell_effect(caster_id, "shield", spell.duration)
	
	return result

func _execute_teleport(caster_id: String, position: Vector2, spell: Dictionary) -> Dictionary:
	var result = {"success": true, "new_position": position}
	
	_teleport_caster(caster_id, position)
	
	return result

func _find_targets_in_area(position: Vector2, radius: float) -> Array[Dictionary]:
	var targets = []
	
	return targets

func _apply_damage(target_id: String, damage: int, damage_type: String) -> void:

func _apply_healing(target_id: String, healing: int) -> void:

func _apply_spell_effect(target_id: String, effect_type: String, duration: int) -> void:
	var effect_id = effect_type + "_" + target_id + "_" + str(Time.get_unix_time_from_system())
	
	active_spells[effect_id] = {
		"target_id": target_id,
		"effect_type": effect_type,
		"duration": duration,
		"started_at": Time.get_unix_time_from_system()
	}
	

func _teleport_caster(caster_id: String, position: Vector2) -> void:

func _consume_mana(caster_id: String, mana_cost: int) -> void:

func get_known_spells(caster_id: String) -> Array[String]:
	return known_spells.get(caster_id, [])

func get_spell_info(spell_id: String) -> Dictionary:
	return spell_templates.get(spell_id, {})

func can_cast_spell(caster_id: String, spell_id: String) -> bool:
	if not known_spells.has(caster_id) or spell_id not in known_spells[caster_id]:
		return false
	
	var spell = spell_templates[spell_id]
	return _check_mana_cost(caster_id, spell.mana_cost) and _check_spell_components(caster_id, spell)

func get_available_spells(caster_id: String) -> Array[Dictionary]:
	var available = []
	
	for spell_id in get_known_spells(caster_id):
		if can_cast_spell(caster_id, spell_id):
			var spell_info = get_spell_info(spell_id)
			available.append(spell_info)
	
	return available