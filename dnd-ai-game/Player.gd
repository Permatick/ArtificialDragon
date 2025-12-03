extends CharacterBody2D
class_name Player

signal movement_started
signal movement_finished
signal action_animation_started
signal action_animation_finished
signal inventory_updated
signal stats_updated
signal chunk_transition_requested(from_chunk: Vector2i, to_chunk: Vector2i, new_grid_pos: Vector2i)

@export var TILE_SIZE: int = 64
@export var move_duration: float = 0.3
@export var base_movement_points: int = 4

@onready var sprite: Sprite2D = $Sprite2D

var current_grid_pos: Vector2i = Vector2i.ZERO
var is_moving: bool = false
var is_performing_action: bool = false

var world_grid_ref: WeakRef
var image_manager: Node = null
var world_manager: Node = null
var current_chunk: Vector2i = Vector2i.ZERO

var character_description: String = ""
var traits: String = ""
var level: int = 1
var xp: int = 0
var xp_to_next_level: int = 100
var max_hp: int = 10
var current_hp: int = 10

var attributes: Dictionary = {
	"strength": 10,
	"dexterity": 10,
	"constitution": 10,
	"intelligence": 10,
	"wisdom": 10,
	"charisma": 10
}

var abilities: Array = []
var inventory: Array = []
const MAX_INVENTORY_SIZE = 3

var remaining_movement_points: int = 0

func _ready() -> void:
	if not sprite:
		push_error("Player: Sprite2D node not found.")
	image_manager = get_node_or_null("/root/ImageManager")
	world_manager = get_node_or_null("/root/WorldManager")
	if image_manager and not image_manager.is_connected("image_ready", Callable(self, "_on_sprite_texture_ready"):
		image_manager.image_ready.connect(_on_sprite_texture_ready)
	global_position = Vector2(current_grid_pos.x * TILE_SIZE, current_grid_pos.y * TILE_SIZE)
	reset_movement_points()

func set_grid_position(grid_pos: Vector2i, tile_size_from_world: int):
	current_grid_pos = grid_pos
	TILE_SIZE = tile_size_from_world
	global_position = Vector2(current_grid_pos.x * TILE_SIZE + TILE_SIZE / 2.0, current_grid_pos.y * TILE_SIZE + TILE_SIZE / 2.0)
	if world_manager and world_manager.has_method("get_current_chunk"):
		current_chunk = world_manager.get_current_chunk()
	emit_signal("stats_updated")

func generate_sprite_from_description() -> void:
	if not is_instance_valid(sprite.texture):
		var ph_image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
		ph_image.fill(Color(0.2, 0.6, 1.0, 1.0))
		var ph_texture := ImageTexture.create_from_image(ph_image)
		sprite.texture = ph_texture
		sprite.visible = true

	var prompt := character_description.strip_edges()
	if prompt.is_empty():
		prompt = "Fantasy top-down character sprite, simple readable silhouette"

	if image_manager:
		var cached_texture = image_manager.get_cached_texture("player_sprite")
		if is_instance_valid(cached_texture):
			var metadata = {"type": "player_sprite", "style_type": "object"}
			_on_sprite_texture_ready(cached_texture, "player_sprite", metadata)
		else:
			var metadata = {"type": "player_sprite", "style_type": "object"}
			image_manager.request_image("player_sprite", prompt, metadata)
	else:
		push_warning("Player: ImageManager not found; displaying placeholder sprite.")

func _on_sprite_texture_ready(texture: Texture2D, tag: String, metadata: Dictionary) -> void:
	if tag != "player_sprite":
		return
	if is_instance_valid(texture):
		sprite.texture = texture
		sprite.visible = true
		var texture_size = texture.get_size()
		if texture_size.x > 0 and texture_size.y > 0:
			var scale_factor = (TILE_SIZE * 0.9) / max(texture_size.x, texture_size.y)
			sprite.scale = Vector2(scale_factor, scale_factor)

func setup(start_grid_pos: Vector2i, world_grid_node: Node, tile_size_from_world: int) -> void:
	set_grid_position(start_grid_pos, tile_size_from_world)
	if world_grid_node is WorldGrid:
		world_grid_ref = weakref(world_grid_node)

func execute_action(action_name: String, details: Dictionary = {}) -> void:
	if is_moving or is_performing_action:
		return

	is_performing_action = true
	emit_signal("action_animation_started")

	var success = false

	if action_name.to_lower() == "move_right":
		success = await move_right()
	elif action_name.to_lower() == "move_left":
		success = await move_left()
	elif action_name.to_lower() == "move_up":
		success = await move_up()
	elif action_name.to_lower() == "move_down":
		success = await move_down()
	elif action_name.to_lower() == "attack":
		var target_pos = details.get("target_pos", global_position + Vector2.RIGHT * TILE_SIZE)
		await _animate_attack(global_position, target_pos)
		success = true
	elif action_name.to_lower() == "dodge":
		var dodge_dir = details.get("direction", Vector2.LEFT)
		await _animate_dodge(dodge_dir)
		success = true
	elif action_name.to_lower() == "climb":
		await _animate_climb()
		success = true
	elif action_name.to_lower() == "swim":
		_animate_swim()
		success = true
	elif action_name.to_lower() == "cast":
		await _animate_cast()
		success = true
	elif action_name.to_lower() == "sit":
		await _animate_sit()
		success = true
	elif action_name.to_lower() == "interact":
		await _animate_interact()
		success = true
	elif action_name.to_lower() == "jump":
		await _animate_jump()
		success = true
	elif action_name.to_lower() == "fall":
		await _animate_fall()
		success = true
	elif action_name.to_lower() == "die":
		await _animate_die()
		success = true
	elif action_name.to_lower() == "hover":
		_animate_hover()
		success = true
	elif action_name.to_lower() == "block":
		await _animate_block()
		success = true
	else:
		success = false

	is_performing_action = false
	if not success:
		emit_signal("action_animation_finished")

func move_on_grid(direction: Vector2i) -> bool:
	if is_moving:
		return false

	if remaining_movement_points <= 0:
		return false

	var target_grid_pos = current_grid_pos + direction
	var world_grid = world_grid_ref.get_ref() if world_grid_ref and world_grid_ref.get_ref() else null
	if not world_grid:
		return false

	if not (target_grid_pos.x >= 0 and target_grid_pos.x < world_grid.map_width and \
			target_grid_pos.y >= 0 and target_grid_pos.y < world_grid.map_height):
		var next_chunk: Vector2i = current_chunk
		var new_local: Vector2i = target_grid_pos
		if target_grid_pos.x < 0:
			next_chunk.x -= 1
			new_local.x = world_grid.map_width - 1
		elif target_grid_pos.x >= world_grid.map_width:
			next_chunk.x += 1
			new_local.x = 0
		if target_grid_pos.y < 0:
			next_chunk.y -= 1
			new_local.y = world_grid.map_height - 1
		elif target_grid_pos.y >= world_grid.map_height:
			next_chunk.y += 1
			new_local.y = 0
		emit_signal("chunk_transition_requested", current_chunk, next_chunk, new_local)
		return false

	var target_tile_data = world_grid.get_tile_data_at(target_grid_pos)
	if not target_tile_data.get("walkable", true):
		return false

	is_moving = true
	current_grid_pos = target_grid_pos
	var target_world_pos := Vector2(current_grid_pos.x * TILE_SIZE + TILE_SIZE / 2.0, current_grid_pos.y * TILE_SIZE + TILE_SIZE / 2.0)

	emit_signal("movement_started")
	var new_tween := create_tween()
	new_tween.set_parallel(true)
	new_tween.tween_property(self, "global_position", target_world_pos, move_duration).set_trans(Tween.TRANS_SINE)
	await new_tween.finished

	is_moving = false
	emit_signal("movement_finished")
	emit_signal("action_animation_finished")
	return true

func move_right() -> bool: return await move_on_grid(Vector2i.RIGHT)
func move_left() -> bool: return await move_on_grid(Vector2i.LEFT)
func move_up() -> bool: return await move_on_grid(Vector2i.UP)
func move_down() -> bool: return await move_on_grid(Vector2i.DOWN)

func get_bonus_movement_points() -> int:
	var bonus := 0
	for ability in abilities:
		if ability is Dictionary and ability.has("movement_bonus"):
			bonus += int(ability["movement_bonus"])
	return bonus

func get_total_movement_points() -> int:
	return max(0, base_movement_points + get_bonus_movement_points())

func move_multiple(direction: Vector2i, requested_steps: int) -> int:
	var max_steps = clamp(requested_steps, 0, remaining_movement_points)
	var moved := 0
	for i in max_steps:
		var step_ok := await move_on_grid(direction)
		if not step_ok:
			break
		moved += 1
		remaining_movement_points = max(0, remaining_movement_points - 1)
	return moved

func reset_movement_points() -> void:
	remaining_movement_points = get_total_movement_points()

func get_remaining_movement_points() -> int:
	return remaining_movement_points

func _animate_attack(current_pos: Vector2, target_pos: Vector2):
	if not sprite: return
	var original_sprite_pos = sprite.position
	var lunge_dir = (target_pos - global_position).normalized()
	var lunge_target = sprite.position + lunge_dir * (TILE_SIZE / 2.0)
	sprite.look_at(target_pos)
	var tween := create_tween()
	tween.tween_property(sprite, "position", lunge_target, 0.1)
	tween.tween_property(sprite, "position", original_sprite_pos, 0.1)
	await tween.finished

func _animate_dodge(direction: Vector2 = Vector2.LEFT):
	var original_pos = global_position
	var target_pos = original_pos + direction.normalized() * (TILE_SIZE / 2.0)
	var tween := create_tween()
	tween.tween_property(self, "global_position", target_pos, 0.1)
	tween.tween_property(self, "global_position", original_pos, 0.1)
	await tween.finished

func _animate_climb():
	var tween := create_tween()
	tween.tween_property(self, "global_position", global_position + Vector2(0, -TILE_SIZE * 0.5), 0.3)
	await tween.finished

func _animate_swim():
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", sprite.position.y - 6, 0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "position:y", sprite.position.y + 6, 0.4).set_trans(Tween.TRANS_SINE)

func _animate_cast():
	var tween := create_tween()
	tween.tween_property(sprite, "rotation_degrees", sprite.rotation_degrees - 15, 0.2)
	tween.tween_property(sprite, "rotation_degrees", sprite.rotation_degrees, 0.2)
	await tween.finished

func _animate_sit():
	var tween := create_tween()
	tween.tween_property(sprite, "scale:y", sprite.scale.y * 0.8, 0.3)
	await tween.finished

func _animate_interact():
	var original_scale = sprite.scale
	var tween := create_tween()
	tween.tween_property(sprite, "scale", original_scale * 1.1, 0.2)
	tween.tween_property(sprite, "scale", original_scale, 0.2)
	await tween.finished

func _animate_jump():
	var original_y = global_position.y
	var tween := create_tween()
	tween.tween_property(self, "global_position:y", original_y - TILE_SIZE * 0.75, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position:y", original_y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished

func _animate_fall():
	var tween := create_tween()
	tween.tween_property(self, "global_position:y", global_position.y + TILE_SIZE, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished

func _animate_die():
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "rotation_degrees", rotation_degrees + 90, 0.3)
	tween.tween_property(self, "modulate:a", 0.0, 0.8)
	await tween.finished

func _animate_hover():
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", sprite.position.y - 8, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "position:y", sprite.position.y, 0.6).set_trans(Tween.TRANS_SINE)

func _animate_block():
	var original_scale_x = sprite.scale.x
	var tween := create_tween()
	tween.tween_property(sprite, "scale:x", original_scale_x * 1.1, 0.2)
	tween.tween_property(sprite, "scale:x", original_scale_x, 0.2)
	await tween.finished

func set_initial_inventory(initial_items: Array) -> void:
	inventory = initial_items
	if image_manager:
		for item_name in inventory:
			var item_prompt = "A single " + item_name + ", fantasy item, magical, simple 2d icon"
			var item_tag = item_name.to_lower().replace(" ", "_")
			var metadata = {"type": "item_sprite", "style_type": "object", "item_name": item_name}
			
			var cached_texture = image_manager.get_cached_texture(item_tag)
			if is_instance_valid(cached_texture):
			else:
				image_manager.request_image(item_tag, item_prompt, metadata)

func add_to_inventory(item_name: String) -> bool:
	if inventory.size() < MAX_INVENTORY_SIZE:
		inventory.append(item_name)
		emit_signal("inventory_updated", inventory)
		
		if image_manager:
			var item_prompt = "A single " + item_name + ", fantasy item, magical, simple 2d icon"
			var item_tag = item_name.to_lower().replace(" ", "_")
			var metadata = {"type": "item_sprite", "style_type": "object", "item_name": item_name}
			
			var cached_texture = image_manager.get_cached_texture(item_tag)
			if is_instance_valid(cached_texture):
			else:
				image_manager.request_image(item_tag, item_prompt, metadata)
			
		return true
	else:
		return false

func remove_from_inventory(item_name: String) -> bool:
	var found_index = -1
	for i in range(inventory.size()):
		if inventory[i].to_lower() == item_name.to_lower():
			found_index = i
			break
	
	if found_index != -1:
		inventory.remove_at(found_index)
		emit_signal("inventory_updated", inventory)
		return true
		
	return false

func get_player_data() -> Dictionary:
	return {
		"level": level,
		"xp": xp,
		"xp_to_next_level": xp_to_next_level,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"attributes": attributes,
		"abilities": abilities,
		"inventory": inventory,
		"character_description": character_description,
		"traits": traits,
		"position": { "x": current_grid_pos.x, "y": current_grid_pos.y }
	}