extends Node2D
class_name WorldGrid

@onready var tilemap: TileMap = $TileMap
@onready var image_manager: Node = get_node_or_null("/root/ImageManager")

var dynamic_feature_layer: Node2D

var map_def: Dictionary = {}
var map_width: int = 20
var map_height: int = 15

@export var TILE_SIZE: int = 128

var tile_data: Dictionary = {}

var dynamic_tile_source_ids: Dictionary = {}
var pending_tile_texture_requests: Dictionary = {}
var dynamic_atlas_sources: Dictionary = {}
const TILEMAP_LAYER = 0

var pending_features: Array[Dictionary] = []
var pending_default_tile_tag: String = ""

func _log_debug(message: String) -> void:
	if OS.is_debug_build():
		pass

func _ready() -> void:
	if tilemap == null:
		push_error("WorldGrid: TileMap node not found! Ensure a TileMap child node named 'TileMap' exists.")

	if image_manager:
		if not image_manager.is_connected("image_ready", Callable(self, "_on_image_manager_ready")):
			image_manager.image_ready.connect(_on_image_manager_ready)
	else:
		push_error("WorldGrid: CRITICAL - ImageManager autoload NOT FOUND.")
	
	var world_manager = get_node_or_null("/root/WorldManager")
	if world_manager:
		if not world_manager.is_connected("chunk_ready", Callable(self, "_on_chunk_ready")):
			world_manager.chunk_ready.connect(_on_chunk_ready)
	else:
		push_error("WorldGrid: CRITICAL - WorldManager autoload NOT FOUND.")

	dynamic_feature_layer = get_node_or_null("DynamicFeatureLayer")
	if not is_instance_valid(dynamic_feature_layer):
		dynamic_feature_layer = Node2D.new()
		dynamic_feature_layer.name = "DynamicFeatureLayer"
		add_child(dynamic_feature_layer)

	if tilemap.tile_set == null:
		tilemap.tile_set = TileSet.new()
		tilemap.tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)

func generate_map_from_definition(map_data: Dictionary) -> void:
	if tilemap == null:
		push_error("WorldGrid: CRITICAL - TileMap node itself is missing. Cannot proceed.")
		return
	
	var is_new_theme = false
	var theme_tileset_def: Dictionary = map_data.get("theme_tileset", {})
	
	if self.map_def.is_empty() or not self.map_def.has("theme_tileset"):
		is_new_theme = true
	else:
		var existing_theme = self.map_def.get("theme_tileset", {})
		if existing_theme != theme_tileset_def:
			is_new_theme = true
	
	self.map_def = map_data
	
	if is_new_theme:
		if tilemap.tile_set == null:
			tilemap.tile_set = TileSet.new()
			tilemap.tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
		else:
			for i in range(tilemap.tile_set.get_source_count() -1, -1, -1):
				tilemap.tile_set.remove_source(tilemap.tile_set.get_source_id(i))
		
		_rebuild_tile_mappings_from_cache(theme_tileset_def)
		pending_tile_texture_requests.clear()
		pending_default_tile_tag = ""
	else:
		pass
	
	tilemap.clear_layer(TILEMAP_LAYER)
	tile_data.clear()
	
	if is_instance_valid(dynamic_feature_layer):
		for child in dynamic_feature_layer.get_children():
			child.queue_free()
	
	pending_features.clear()
	pass
	
	map_width = map_data.get("width", map_width)
	map_height = map_data.get("height", map_height)

	pass

	for tile_tag_key in theme_tileset_def:
		var source_info_str: String = theme_tileset_def[tile_tag_key]
		pass
		
		var cached_texture = image_manager.get_cached_texture(tile_tag_key)
		if is_instance_valid(cached_texture):
			pass
			var metadata = {"tile_tag_key": tile_tag_key, "original_source_info": source_info_str}
			_on_tileset_texture_ready(cached_texture, tile_tag_key, source_info_str, metadata)
		elif dynamic_tile_source_ids.has(tile_tag_key):
			pass
		elif source_info_str.begins_with("DALLE_PROMPT:"):
			var prompt = source_info_str.trim_prefix("DALLE_PROMPT:").strip_edges()
			pending_tile_texture_requests[tile_tag_key] = prompt
			var metadata = {"type": "tileset_texture", "style_type": "tile", "tile_tag_key": tile_tag_key, "original_source_info": source_info_str}
			image_manager.request_image(tile_tag_key, prompt, metadata)
		else:
			var texture = load(source_info_str) as Texture2D
			if is_instance_valid(texture):
				var metadata = {"tile_tag_key": tile_tag_key, "original_source_info": source_info_str}
				_on_tileset_texture_ready(texture, tile_tag_key, source_info_str, metadata)
			else:
				pass

	var default_tile_tag_from_def: String = map_data.get("theme_default_tile", "")
	pass
	if default_tile_tag_from_def.is_empty():
		pass
	else:
		var default_tile_source_id = get_tile_source_id_from_tag(default_tile_tag_from_def)
		if default_tile_source_id == -3:
			pass
		elif not theme_tileset_def.has(default_tile_tag_from_def):
			pass
			self.pending_default_tile_tag = default_tile_tag_from_def
		elif default_tile_source_id == -2:
			pass
			self.pending_default_tile_tag = default_tile_tag_from_def
		elif default_tile_source_id >=0:
			fill_map_with_default_tile(default_tile_tag_from_def)
		else:
			pass

	if is_instance_valid(dynamic_feature_layer):
		for child in dynamic_feature_layer.get_children():
			child.queue_free()
	else:
		push_warning("WorldGrid: dynamic_feature_layer was null when attempting to clear children. Sprites might not be cleared.")

	pass
	var features_list: Array = map_data.get("features", [])
	for feature_data_variant in features_list:
		if not feature_data_variant is Dictionary:
			pass
			continue
		var feature_data: Dictionary = feature_data_variant as Dictionary
		var feature_type: String = feature_data.get("type", "unknown_feature")
		
		var dalle_prompt_override = feature_data.get("dalle_prompt_override")
		var object_tag = feature_data.get("object_tag", feature_type)

		if dalle_prompt_override:
			pass
			var coord_array_sprite = feature_data.get("coords", [])
			if not coord_array_sprite.is_empty():
				var first_coord_pair_sprite = coord_array_sprite[0]
				if first_coord_pair_sprite is Array and first_coord_pair_sprite.size() == 2:
					var sprite_grid_pos = Vector2i(first_coord_pair_sprite[0], first_coord_pair_sprite[1])
					var sprite_metadata = {
						"type": "dynamic_sprite",
						"style_type": "object",
						"feature_type": feature_type,
						"coord": sprite_grid_pos,
						"original_feature_data": feature_data,
						"tag": object_tag
					}
					
					var cached_sprite_texture = image_manager.get_cached_texture(object_tag)
					if is_instance_valid(cached_sprite_texture):
						pass
						_on_dynamic_image_sprite_ready(cached_sprite_texture, object_tag, sprite_metadata)
					else:
						pass
						image_manager.request_image(object_tag, dalle_prompt_override, sprite_metadata)
				else:
					pass
			else:
				pass
		else:
			var tile_tag_for_feature: String = feature_data.get("tile_tag", "")
			var source_id = get_tile_source_id_from_tag(tile_tag_for_feature)
			pass
			
			if source_id == -2 or source_id == -3:
				pass
				pending_features.append(feature_data)
			elif source_id >=0 :
				pass
				place_tile_feature(feature_data, source_id, tile_tag_for_feature)
			else:
				pass
				
	pass

func get_tile_source_id_from_tag(tile_tag_key: String) -> int:
	pass
	if tile_tag_key.is_empty(): return -3

	if dynamic_tile_source_ids.has(tile_tag_key):
		var source_id = dynamic_tile_source_ids[tile_tag_key]
		pass
		return source_id

	if self.map_def.has("theme_tileset") and (self.map_def["theme_tileset"] as Dictionary).has(tile_tag_key):
		pass
		return -2

	pass
	return -3

func _on_image_manager_ready(texture: Texture2D, tag: String, metadata: Dictionary):
	var type = metadata.get("type")
	
	if type == "player_sprite":
		return
		
	if type == "tileset_texture":
		var tile_tag_key = metadata.get("tile_tag_key")
		var original_source_info = metadata.get("original_source_info")
		_on_tileset_texture_ready(texture, tile_tag_key, original_source_info, metadata)
	elif type == "dynamic_sprite":
		_on_dynamic_image_sprite_ready(texture, tag, metadata)
	else:
		pass

func _on_tileset_texture_ready(texture: Texture2D, tile_tag_key: String, original_source_info: String, metadata: Dictionary):
	pass

	if not is_instance_valid(texture):
		pass
		if pending_tile_texture_requests.has(tile_tag_key):
			pending_tile_texture_requests.erase(tile_tag_key)
		_try_place_pending_map_tiles()
		return

	var final_texture: Texture2D = texture
	var image: Image = texture.get_image()
	if image != null:
		pass
		image.resize(TILE_SIZE, TILE_SIZE, Image.INTERPOLATE_NEAREST)
		final_texture = ImageTexture.create_from_image(image)
	else:
		pass

	var tile_info = { "type": tile_tag_key, "walkable": true, "is_feature": false }
	if "lava" in tile_tag_key or "water" in tile_tag_key or "wall" in tile_tag_key:
		tile_info["walkable"] = false

	pass

	var atlas_source := TileSetAtlasSource.new()
	atlas_source.texture = final_texture
	atlas_source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	atlas_source.set_name(tile_tag_key) 
	atlas_source.create_tile(Vector2i.ZERO)

	var source_id = tilemap.tile_set.add_source(atlas_source)
	if source_id == -1:
		push_error("WorldGrid: Failed to add TileSetAtlasSource to TileSet for key: " + tile_tag_key)
		for i in range(tilemap.tile_set.get_source_count()):
			var existing_sid = tilemap.tile_set.get_source_id(i)
			var existing_source_node = tilemap.tile_set.get_source(existing_sid)
			if existing_source_node is TileSetAtlasSource and existing_source_node.get_name() == tile_tag_key:
				pass
				source_id = existing_sid
				var existing_atlas_source = existing_source_node as TileSetAtlasSource
				existing_atlas_source.texture = final_texture
				existing_atlas_source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
				if not existing_atlas_source.has_tile(Vector2i.ZERO):
					existing_atlas_source.create_tile(Vector2i.ZERO)
				break 
		if source_id == -1:
			pass
			if pending_tile_texture_requests.has(tile_tag_key):
				pending_tile_texture_requests.erase(tile_tag_key)
			_try_place_pending_map_tiles()
			return

	if source_id != -1:
		dynamic_tile_source_ids[tile_tag_key] = source_id
		atlas_source.set_meta("tile_info", tile_info)

	dynamic_tile_source_ids[tile_tag_key] = source_id
	dynamic_atlas_sources[source_id] = atlas_source

	if pending_tile_texture_requests.has(tile_tag_key):
		pending_tile_texture_requests.erase(tile_tag_key)

	_try_place_pending_map_tiles()

func _try_place_pending_map_tiles():
	if not pending_default_tile_tag.is_empty():
		var source_id = get_tile_source_id_from_tag(pending_default_tile_tag)
		if source_id >= 0:
			fill_map_with_default_tile(pending_default_tile_tag)
			pending_default_tile_tag = ""

	var remaining_pending_features: Array[Dictionary] = []
	for feature_data in pending_features:
		var tile_tag = feature_data.get("tile_tag")
		var source_id = get_tile_source_id_from_tag(tile_tag)
		if source_id >= 0:
			place_tile_feature(feature_data, source_id, tile_tag)
		else:
			remaining_pending_features.append(feature_data)
	pending_features = remaining_pending_features

func place_tile_feature(feature_data: Dictionary, source_id: int, tile_tag: String):
	pass
	var coords_array = feature_data.get("coords", [])
	
	var f_type: String = feature_data.get("type", tile_tag)

	var feature_tile_info = {
		"type": f_type,
		"walkable": feature_data.get("walkable", true),
		"is_feature": true,
		"interaction_prompt": feature_data.get("narration", "You see a " + f_type + ".")
	}

	if feature_data.has("walkable") == false:
		var lower_s := (f_type + " " + tile_tag).to_lower()
		var blocking_keywords = ["wall", "tree", "building", "skyscraper", "rock", "river", "water", "lava", "mountain", "cliff"]
		for kw in blocking_keywords:
			if kw in lower_s:
				feature_tile_info["walkable"] = false
				break

	for coord_pair in coords_array:
		if coord_pair is Array and coord_pair.size() == 2:
			var grid_pos = Vector2i(coord_pair[0], coord_pair[1])
			tilemap.set_cell(TILEMAP_LAYER, grid_pos, source_id, Vector2i.ZERO)
			tile_data[grid_pos] = feature_tile_info
		else:
			pass

func fill_map_with_default_tile(tile_tag: String):
	var source_id = get_tile_source_id_from_tag(tile_tag)
	if source_id < 0:
		pass
		return
	
	pass
	
	var default_tile_info = {
		"type": tile_tag,
		"walkable": true,
		"is_feature": false
	}
	if "lava" in tile_tag or "water" in tile_tag or "wall" in tile_tag:
		default_tile_info["walkable"] = false
		
	for x in range(map_width):
		for y in range(map_height):
			var grid_pos = Vector2i(x, y)
			if not tile_data.has(grid_pos):
				tilemap.set_cell(TILEMAP_LAYER, grid_pos, source_id, Vector2i.ZERO)
				tile_data[grid_pos] = default_tile_info
	
	pass

func _on_chunk_ready(chunk_coords: Vector2i, map_definition: Dictionary) -> void:
	_log_debug("Received chunk_ready signal for coords: " + str(chunk_coords))
	generate_map_from_definition(map_definition)

func _on_dynamic_image_sprite_ready(texture: Texture2D, tag: String, metadata: Dictionary):
	pass
	pass
	if is_instance_valid(texture):
		pass
	pass

	var feature_type = metadata.get("feature_type", "unknown_sprite_feature")
	var coord = metadata.get("coord")
	var original_feature_data = metadata.get("original_feature_data")

	var sprite_tile_info = {
		"type": feature_type,
		"walkable": original_feature_data.get("walkable", false),
		"is_feature": true,
		"is_sprite": true,
		"object_tag": tag,
		"interaction_prompt": original_feature_data.get("narration", "You see a " + feature_type + ".")
	}
	if is_instance_valid(coord):
		tile_data[coord] = sprite_tile_info
		pass

	
	var sprite_node = Sprite2D.new()
	sprite_node.texture = texture
	
	if is_instance_valid(texture):
		var texture_size = texture.get_size()
		if texture_size.x > 0 and texture_size.y > 0:
			var scale_factor = TILE_SIZE / max(texture_size.x, texture_size.y)
			sprite_node.scale = Vector2(scale_factor, scale_factor)
			
	sprite_node.position = Vector2(coord.x * TILE_SIZE + TILE_SIZE / 2.0, coord.y * TILE_SIZE + TILE_SIZE / 2.0)
	sprite_node.name = tag 

	dynamic_feature_layer.add_child(sprite_node)

func place_dynamic_object_on_tile(tile_coords: Vector2i, object_tag_key: String, feature_data: Dictionary):
	pass

func request_dynamic_sprite(tag_key: String, prompt_override: String = "", metadata: Dictionary = {}) -> void:
	if image_manager != null:
		image_manager.request_image(tag_key, prompt_override, metadata)
	else:
		push_error("WorldGrid: ImageManager not available for dynamic sprite request.")

func clear_map_and_objects() -> void:
	if tilemap:
		tilemap.clear_layer(TILEMAP_LAYER) 

	if is_instance_valid(dynamic_feature_layer):
		for i in range(dynamic_feature_layer.get_child_count() - 1, -1, -1):
			var child = dynamic_feature_layer.get_child(i)
			dynamic_feature_layer.remove_child(child)
			child.queue_free()
	else:

	dynamic_tile_source_ids.clear()
	pending_tile_texture_requests.clear()
	pending_features.clear()
	pending_default_tile_tag = ""
	self.map_def = {}


func get_tile_data_at(grid_pos: Vector2i) -> Dictionary:
	return tile_data.get(grid_pos, {})

func is_chunk_restoration() -> bool:
	return not dynamic_tile_source_ids.is_empty()

func _rebuild_tile_mappings_from_cache(theme_tileset_def: Dictionary) -> void:
	dynamic_tile_source_ids.clear()
	
	for tile_tag_key in theme_tileset_def:
		var cached_texture = image_manager.get_cached_texture(tile_tag_key)
		if is_instance_valid(cached_texture):
			var source_info_str = theme_tileset_def[tile_tag_key]
			var metadata = {"tile_tag_key": tile_tag_key, "original_source_info": source_info_str}
			_on_tileset_texture_ready(cached_texture, tile_tag_key, source_info_str, metadata)
		else: