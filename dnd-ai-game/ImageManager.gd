extends Node

signal image_ready(texture: Texture2D, tag: String, metadata: Dictionary)

var image_cache: Dictionary = {}
var pending_requests: Dictionary = {}
var request_queue: Array[Dictionary] = []
var max_concurrent_requests: int = 3
var active_requests: int = 0

var base_url: String = "http://127.0.0.1:5000"
var request_timeout: float = 60.0

func _ready() -> void:
	_process_queue()

func _on_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray, tag: String) -> void:
	var response_text = body.get_string_from_utf8()
	
	if response_code != 200:
		_cleanup_request(tag)
		return
	
	var json = JSON.new()
	var parse_result = json.parse(response_text)
	
	if parse_result != OK:
		_cleanup_request(tag)
		return

	var response_data = json.data
	_handle_image_response(tag, response_data)

func _handle_image_response(tag: String, response_data: Dictionary) -> void:
	var image_b64 = response_data.get("image_b64", "")
	var image_url = response_data.get("image_url", "")
	var req: Dictionary = pending_requests.get(tag, {})
	var metadata: Dictionary = req.get("metadata", {})
	
	if image_b64 is String and not image_b64.is_empty():
		var bytes: PackedByteArray = Marshalls.base64_to_raw(image_b64)
		var image := Image.new()
		var err := image.load_png_from_buffer(bytes)
		if err != OK:
			err = image.load_jpg_from_buffer(bytes)
		if err != OK:
			err = image.load_webp_from_buffer(bytes)
		if err != OK:
			pass
			_cleanup_request(tag)
			return
		var texture := ImageTexture.create_from_image(image)
		image_cache[tag] = texture
		pass
		emit_signal("image_ready", texture, tag, metadata)
		_cleanup_request(tag)
		return
	
	if not image_url.is_empty():
		_download_image(image_url, tag, metadata)
		return
	
	pass
	_cleanup_request(tag)

func _download_image(image_url: String, tag: String, metadata: Dictionary) -> void:
	var download_request = HTTPRequest.new()
	download_request.timeout = request_timeout
	add_child(download_request)
	
	download_request.request_completed.connect(_on_image_downloaded.bind(tag, metadata))
	
	var error = download_request.request(image_url)
	if error != OK:
		pass
		_cleanup_request(tag)

func _on_image_downloaded(tag: String, metadata: Dictionary, result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:
		pass
		_cleanup_request(tag)
		return

	var image = Image.new()
	var error = image.load_png_from_buffer(body)
	
	if error != OK:
		error = image.load_jpg_from_buffer(body)
		if error != OK:
			pass
			_cleanup_request(tag)
			return
		
	var texture = ImageTexture.create_from_image(image)
	image_cache[tag] = texture
	
	pass
	emit_signal("image_ready", texture, tag, metadata)
	_cleanup_request(tag)

func _handle_request_failure() -> void:
	_handle_request_completion()

func _cleanup_request(tag: String) -> void:
	var entry: Dictionary = pending_requests.get(tag, {})
	if entry.has("node") and entry["node"] != null and is_instance_valid(entry["node"]):
		entry["node"].queue_free()
	pending_requests.erase(tag)
	_handle_request_completion()

func _handle_request_completion() -> void:
	active_requests = max(0, active_requests - 1)
	_process_queue()

func _process_queue() -> void:
	while not request_queue.is_empty() and active_requests < max_concurrent_requests:
		var request = request_queue.pop_front()
		_process_request(request)

func _process_request(request: Dictionary) -> void:
	var tag = request.get("tag", "")
	var prompt = request.get("prompt", "")
	var metadata = request.get("metadata", {})
	
	if tag.is_empty() or prompt.is_empty():
		return
	

	active_requests += 1
	
	var style_type: String = metadata.get("style_type", "object")
	var request_data = {
		"action": "generate_image",
		"prompt": prompt,
		"tag": tag,
		"style_type": style_type,
		"metadata": metadata
	}
	
	var url = base_url + "/generate-image"
	var json_string = JSON.stringify(request_data)
	var headers = ["Content-Type: application/json"]
	
	var req_node := HTTPRequest.new()
	req_node.timeout = request_timeout
	req_node.use_threads = true
	add_child(req_node)
	req_node.request_completed.connect(_on_request_completed.bind(tag))
	
	
	
	var error = req_node.request(url, headers, HTTPClient.METHOD_POST, json_string)
	if error != OK:
		req_node.queue_free()
		_cleanup_request(tag)
		return
	
	
	pending_requests[tag] = {
		"tag": tag,
		"prompt": prompt,
		"metadata": metadata,
		"node": req_node
	}

func request_image(tag: String, prompt: String, metadata: Dictionary = {}) -> void:
	if tag.is_empty() or prompt.is_empty():
		return
	
	if tag in image_cache:
		var cached_texture = image_cache[tag]
		if is_instance_valid(cached_texture):
			emit_signal("image_ready", cached_texture, tag, metadata)
			return
	
	if tag in pending_requests:
		return
	
	var request = {
		"tag": tag,
		"prompt": prompt,
		"metadata": metadata
	}
	
	request_queue.append(request)
	_process_queue()


func get_cached_texture(tag: String) -> Texture2D:
	return image_cache.get(tag, null)

func clear_cache() -> void:
	image_cache.clear()
	pending_requests.clear()
	request_queue.clear()
	active_requests = 0
	

func get_cache_size() -> int:
	return image_cache.size()

func get_pending_requests_count() -> int:
	return pending_requests.size()

func get_queue_size() -> int:
	return request_queue.size()

func set_base_url(url: String) -> void:
	base_url = url

func set_request_timeout(timeout: float) -> void:
	request_timeout = timeout

func set_max_concurrent_requests(max_requests: int) -> void:
	max_concurrent_requests = max_requests

func is_request_pending(tag: String) -> bool:
	return tag in pending_requests

func cancel_request(tag: String) -> bool:
	if tag in pending_requests:
		pending_requests.erase(tag)
		return true
	return false

func get_cache_info() -> Dictionary:
	return {
		"cache_size": image_cache.size(),
		"pending_requests": pending_requests.size(),
		"queue_size": request_queue.size(),
		"active_requests": active_requests,
		"max_concurrent_requests": max_concurrent_requests
	}