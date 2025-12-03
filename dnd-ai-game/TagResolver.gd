extends Node


signal image_resource_ready(texture: Texture2D, original_tag_key: String, metadata: Dictionary)

var image_map: Dictionary = {}
var sound_map: Dictionary = {}
var sound_tags: Dictionary = {}

var http_request_node: HTTPRequest = null
var image_download_request_node: HTTPRequest = null

var _pending_generation_requests: Dictionary = {}
var _pending_download_requests: Dictionary = {}

const GENERATE_IMAGE_PREFIX = "GENERATE_IMAGE:"
const BACKEND_IMAGE_API_URL = "http://localhost:5000/generate-image"

func _ready() -> void:
	load_image_map()
	load_sound_map()
	load_sound_tags()
	
	image_download_request_node = HTTPRequest.new()
	add_child(image_download_request_node)
	if not image_download_request_node.is_connected("request_completed", Callable(self, "_on_image_download_completed")):
		image_download_request_node.request_completed.connect(Callable(self, "_on_image_download_completed"))

func set_http_request_node(node: HTTPRequest) -> void:
	if http_request_node != null and http_request_node.is_connected("request_completed", Callable(self, "_on_generate_image_api_response")):
		http_request_node.request_completed.disconnect(Callable(self, "_on_generate_image_api_response"))
		
	http_request_node = node
	if http_request_node != null and not http_request_node.is_connected("request_completed", Callable(self, "_on_generate_image_api_response")):
		http_request_node.request_completed.connect(Callable(self, "_on_generate_image_api_response"))
	elif http_request_node == null:
		push_error("TagResolver: HTTPRequest node from Main is null.")

func load_image_map() -> void:
	var file_path: String = "res://assets/image_map.json"
	if not FileAccess.file_exists(file_path):
		file_path = "res://dnd-ai-game/assets/image_map.json" 
		if not FileAccess.file_exists(file_path):
			push_error("TagResolver: image_map.json not found at res://assets/image_map.json or res://dnd-ai-game/assets/image_map.json")
			return

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if not file: 
		push_error("TagResolver: Could not open image_map.json at %s" % file_path)
		return
		
	var content: String = file.get_as_text()
	file.close()
	
	var json_parser := JSON.new() 
	var parse_error_code = json_parser.parse(content)
	var result: Variant = json_parser.get_data()

	if parse_error_code == OK and result is Dictionary:
		image_map = result as Dictionary
		pass
	elif parse_error_code != OK:
		push_error("TagResolver: Failed to parse image_map.json. Error: %s, Line: %s" % [json_parser.get_error_message(), json_parser.get_error_line()])
	else:
		push_error("TagResolver: Failed to parse image_map.json. Parsed result is not a Dictionary.")



func request_image_resource(tag_key: String, prompt_override: String = "", metadata: Dictionary = {}) -> void:
	if not image_map.has(tag_key):
		push_warning("TagResolver: Tag key '%s' not found in image_map." % tag_key)
		return

	var resource_path_or_prompt: String = image_map[tag_key]

	if resource_path_or_prompt.begins_with(GENERATE_IMAGE_PREFIX):
		var prompt: String = resource_path_or_prompt.substr(GENERATE_IMAGE_PREFIX.length()).strip_edges()
		if not prompt_override.is_empty():
			prompt = prompt_override
		
		if prompt.is_empty():
			push_error("TagResolver: Prompt for dynamic image generation is empty for tag '%s'." % tag_key)
			return
			
		_send_image_generation_request(prompt, tag_key, metadata)
	else:  
		var texture: Texture2D = load_local_image(resource_path_or_prompt)
		if texture:
			pass
			image_resource_ready.emit(texture, tag_key, metadata)
		else:
			push_warning("TagResolver: Failed to load local image for tag '%s' from '%s'." % [tag_key, resource_path_or_prompt])



func _send_image_generation_request(prompt: String, tag_key: String, metadata: Dictionary) -> void:
	if http_request_node == null:
		push_error("TagResolver: HTTPRequest node for API calls is not set. Cannot generate image.")
		return

	var headers = ["Content-Type: application/json"]
	var body_dict = {"prompt": prompt} 
	var body = JSON.stringify(body_dict)
	
	var request_identifier = prompt 
	_pending_generation_requests[request_identifier] = {"tag_key": tag_key, "metadata": metadata}

	pass
	var error_code = http_request_node.request(BACKEND_IMAGE_API_URL, headers, HTTPClient.METHOD_POST, body)
	
	if error_code != OK:
		push_error("TagResolver: HTTPRequest.request() call failed immediately for URL %s. Error Code: %s" % [BACKEND_IMAGE_API_URL, error_code])
		match error_code:
			ERR_UNCONFIGURED: push_error("TagResolver: Error - Request was unconfigured.")
			ERR_BUSY: push_error("TagResolver: Error - Request node was busy.")
			ERR_INVALID_PARAMETER: push_error("TagResolver: Error - Invalid parameter in request.")
		_pending_generation_requests.erase(request_identifier) 
	else:
		pass

func _on_generate_image_api_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var response_str := body.get_string_from_utf8()
	pass


	
	var json_data: Variant = JSON.parse_string(response_str)
	if not json_data is Dictionary:
		push_error("TagResolver: Failed to parse JSON from image generation API response: %s" % response_str)
		return

	var response_dict: Dictionary = json_data as Dictionary
	var image_url: String = response_dict.get("image_url", "")
	var status: String = response_dict.get("status", "") 

	var found_request_key = ""
	for key in _pending_generation_requests:
		found_request_key = key 
		break 
		
	if found_request_key.is_empty() and not _pending_generation_requests.is_empty():
		found_request_key = _pending_generation_requests.keys()[0]


	if found_request_key.is_empty() and not _pending_generation_requests.is_empty():
		push_warning("TagResolver: Received an image gen response but couldn't robustly map it to a pending request. Using the first available.")
		found_request_key = _pending_generation_requests.keys()[0]


	if not found_request_key.is_empty() and _pending_generation_requests.has(found_request_key) :
		var request_info = _pending_generation_requests[found_request_key] 
		_pending_generation_requests.erase(found_request_key) 

		var tag_key: String = request_info["tag_key"]
		var metadata: Dictionary = request_info["metadata"]

		if response_code == 200 and not image_url.is_empty():
			pass
			_send_image_download_request(image_url, tag_key, metadata)
		else:
			push_error("TagResolver: Image generation API request failed or no URL. Code: %s, Body: %s" % [response_code, response_str])
			image_resource_ready.emit(null, tag_key, metadata) 
	else:
		push_error("TagResolver: Received image generation response, but no matching pending request info found for key '%s'. Response: %s" % [found_request_key, response_str])


func _send_image_download_request(url: String, tag_key: String, metadata: Dictionary) -> void:
	if image_download_request_node == null:
		push_error("TagResolver: Image download HTTPRequest node is null.")
		return


	var request_identifier = url 
	_pending_download_requests[request_identifier] = {"tag_key": tag_key, "metadata": metadata}
	

	
	var error_code = image_download_request_node.request(url) 
	if error_code != OK:
		push_error("TagResolver: Error making image download request from %s. Code: %s" % [url, error_code])
		_pending_download_requests.erase(request_identifier) 
		image_resource_ready.emit(null, tag_key, metadata) 

func _on_image_download_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:

	
	var found_request_key = "" 
	if not _pending_download_requests.is_empty():
		found_request_key = _pending_download_requests.keys()[0] 

	if not found_request_key.is_empty() and _pending_download_requests.has(found_request_key):
		var request_info = _pending_download_requests[found_request_key] 
		_pending_download_requests.erase(found_request_key) 
		var tag_key: String = request_info["tag_key"]
		var metadata: Dictionary = request_info["metadata"]

		if response_code == 200 and not body.is_empty():
			var image = Image.new()
			var error_load = image.load_png_from_buffer(body) 
			if error_load == OK:
				var texture = ImageTexture.create_from_image(image)
				pass
				image_resource_ready.emit(texture, tag_key, metadata)
			else:
				push_error("TagResolver: Failed to load image from downloaded buffer for tag '%s'. Error: %s" % [tag_key, error_load])
				image_resource_ready.emit(null, tag_key, metadata) 
		else:
			push_error("TagResolver: Image download request failed or empty body for tag '%s'. Code: %s" % [tag_key, response_code])
			image_resource_ready.emit(null, tag_key, metadata) 
	else:
		push_error("TagResolver: Received image download response, but no matching pending request found for assumed URL '%s'." % found_request_key)


func load_local_image(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		push_error("TagResolver: Local image file not found at: %s" % path)
		return null
	var texture: Texture2D = load(path) as Texture2D
	if not texture:
		push_error("TagResolver: Failed to load local image as Texture2D from: %s" % path)
	return texture

func load_sound_map() -> void:
	var file_path: String = "res://assets/sound_map.json"
	if not FileAccess.file_exists(file_path):
		file_path = "res://dnd-ai-game/assets/sound_map.json"
		if not FileAccess.file_exists(file_path):
			push_error("sound_map.json not found at res://assets/ or res://dnd-ai-game/assets/")
			return

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if not file:
		push_error("Could not open sound_map.json at %s" % file_path)
		return
	var content := file.get_as_text()
	file.close()
	
	var json_parser := JSON.new()
	var parse_error_code = json_parser.parse(content)
	var result: Variant = json_parser.get_data()

	if parse_error_code == OK and result is Dictionary:
		sound_map = result as Dictionary
	else:
		push_error("Failed to parse sound_map.json. Error: %s, Line: %s" % [json_parser.get_error_message(), json_parser.get_error_line()])


func load_sound_tags() -> void:
	var file_path: String = "res://assets/sound_tags.json"
	if not FileAccess.file_exists(file_path):
		file_path = "res://dnd-ai-game/assets/sound_tags.json"
		if not FileAccess.file_exists(file_path):
			push_error("sound_tags.json not found at res://assets/ or res://dnd-ai-game/assets/")
			return
	
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if not file:
		push_error("Could not open sound_tags.json at %s" % file_path)
		return
	var content := file.get_as_text()
	file.close()

	var json_parser := JSON.new() 
	var parse_error_code = json_parser.parse(content)
	var result: Variant = json_parser.get_data()

	if parse_error_code == OK and result is Dictionary:
		sound_tags = result as Dictionary
	else:
		push_error("Failed to parse sound_tags.json. Error: %s, Line: %s" % [json_parser.get_error_message(), json_parser.get_error_line()])

func resolve_local_image_path(tag_key: String) -> String:
	if image_map.has(tag_key):
		var path_or_prompt = image_map[tag_key]
		if not path_or_prompt.begins_with(GENERATE_IMAGE_PREFIX):
			return path_or_prompt 

	var base_type: String = tag_key.split(":")[0]
	var path_parts: Array = tag_key.get_slice(":", 1).split("/") if tag_key.contains(":") else [tag_key]
	
	while path_parts.size() > 0: 
		var current_tag_str_parts: Array = [base_type]
		current_tag_str_parts.append_array(path_parts)
		var reduced_tag_key: String = String(":").join(current_tag_str_parts) if current_tag_str_parts.size() > 1 else current_tag_str_parts[0]
		
		if not tag_key.contains(":"): 
			reduced_tag_key = String("/").join(path_parts) 
		elif path_parts.size() == tag_key.get_slice(":",1).split("/").size(): 
			reduced_tag_key = tag_key
		else: 
			reduced_tag_key = "%s:%s" % [base_type, String("/").join(path_parts)] 


		if image_map.has(reduced_tag_key):
			var path_or_prompt = image_map[reduced_tag_key]
			if not path_or_prompt.begins_with(GENERATE_IMAGE_PREFIX):
				return path_or_prompt
		
		if path_parts.is_empty(): break 
		path_parts.remove_at(path_parts.size() - 1)
		if path_parts.is_empty() and tag_key.contains(":"): 
			var default_base_tag = "%s:default" % base_type
			if image_map.has(default_base_tag):
				var default_path_or_prompt = image_map[default_base_tag]
				if not default_path_or_prompt.begins_with(GENERATE_IMAGE_PREFIX):
					return default_path_or_prompt
			break


	var overall_default_tag: String = "default:ground" 
	if image_map.has(overall_default_tag):
		var path_or_prompt = image_map[overall_default_tag]
		if not path_or_prompt.begins_with(GENERATE_IMAGE_PREFIX):
			return path_or_prompt
			
	return "" 


func resolve_sound(tag: String) -> String:
	if sound_map.has(tag):
		return sound_map[tag]

	var base_type: String = tag.split(":")[0]
	var path_parts: Array = tag.get_slice(":", 1).split("/") as Array

	while path_parts.size() > 1:
		path_parts.remove_at(path_parts.size() - 1)
		var reduced: String = "%s:%s" % [base_type, String("/").join(path_parts)] 
		if sound_map.has(reduced):
			return sound_map[reduced]

	var default_tag: String = "%s:default" % base_type
	var fallback: String = sound_map.get(default_tag, "")

	if fallback == "":
		fallback = match_sound(tag)

	return fallback

func match_sound(input_tag: String) -> String:
	var input_parts: Array = []

	if input_tag.contains(":"):
		input_parts.append(input_tag.get_slice(":", 0))
		input_parts.append_array(input_tag.get_slice(":", 1).split("/"))
	else:
		input_parts = input_tag.split("/")

	var best_match: String = ""
	var best_score: int = -1

	for sound_path in sound_tags.keys():
		var tags: Array = sound_tags[sound_path] as Array
		var score: int = 0

		for part in input_parts:
			for t in tags:
				if t == input_tag: 
					score += 10 
				elif t == part: 
					score += 5
				elif t.ends_with(part): 
					score += 2
				elif part in t: 
					score += 1
		
		for part in input_parts:
			if sound_path.to_lower().contains(part.to_lower()):
				score +=1

		if score > best_score:
			best_score = score
			best_match = sound_path
	
	if best_score > 0: 
		pass
		return best_match
	else:
		pass
		return ""
