extends Node



signal chunk_ready(chunk_coords, map_definition)

var chunk_size := Vector2i(20, 15) 
var base_prompt: String = "A default fantasy world."

var _chunks: Dictionary = {}

func set_base_prompt(prompt: String) -> void:
	base_prompt = prompt

func get_chunk(chunk_coords: Vector2i) -> Dictionary:
	return _chunks.get(chunk_coords, {})

func has_chunk(chunk_coords: Vector2i) -> bool:
	return _chunks.has(chunk_coords)

func request_chunk(chunk_coords: Vector2i, callback: Callable = Callable()) -> void:
	if _chunks.has(chunk_coords):
		if callback.is_valid():
			
			callback.call(0, 200, [], JSON.stringify(_chunks[chunk_coords]).to_utf8_buffer())
		emit_signal("chunk_ready", chunk_coords, _chunks[chunk_coords])
		return

	var backend_node: Node = get_node_or_null("/root/Backend")
	if backend_node == null:
		push_error("WorldManager: Backend autoload not found – cannot request chunk.")
		return

	var prompt_with_coords = "%s (region %d,%d)" % [base_prompt, chunk_coords.x, chunk_coords.y]


	var body_data: Dictionary = {"prompt": prompt_with_coords}

	var internal_cb = Callable(self, "_on_chunk_response").bind(chunk_coords, callback)
	backend_node.make_request("/generate-map-definition", body_data, internal_cb)

func _on_chunk_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray, chunk_coords: Vector2i, forwarded_cb: Callable) -> void:
	if response_code == 200:
		var map_definition = JSON.parse_string(body.get_string_from_utf8())
		if map_definition:
			_chunks[chunk_coords] = map_definition
			emit_signal("chunk_ready", chunk_coords, map_definition)
	if forwarded_cb.is_valid():
		forwarded_cb.call(result, response_code, headers, body) 
