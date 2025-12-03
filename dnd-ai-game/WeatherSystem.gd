extends Node

signal weather_changed(new_weather: String)
signal weather_effect_applied(effect: Dictionary)
signal weather_intensity_changed(intensity: float)

var current_weather: String = "clear"
var weather_intensity: float = 0.0
var weather_duration: float = 0.0
var weather_timer: Timer = null

var weather_effects: Dictionary = {}
var active_effects: Array[Dictionary] = []

var weather_types: Dictionary = {
	"clear": {
		"name": "Clear Sky",
		"description": "A beautiful, clear day",
		"effects": [],
		"visibility": 1.0,
		"movement_modifier": 1.0,
		"color_tint": Color.WHITE
	},
	"rain": {
		"name": "Light Rain",
		"description": "Gentle rain falls from the sky",
		"effects": [{"type": "wet", "intensity": 0.3}],
		"visibility": 0.8,
		"movement_modifier": 0.9,
		"color_tint": Color(0.8, 0.9, 1.0, 1.0)
	},
	"storm": {
		"name": "Thunderstorm",
		"description": "A fierce storm with lightning and thunder",
		"effects": [{"type": "wet", "intensity": 0.8}, {"type": "wind", "intensity": 0.6}],
		"visibility": 0.5,
		"movement_modifier": 0.7,
		"color_tint": Color(0.6, 0.7, 0.8, 1.0)
	},
	"fog": {
		"name": "Thick Fog",
		"description": "Dense fog limits visibility",
		"effects": [{"type": "obscured", "intensity": 0.9}],
		"visibility": 0.3,
		"movement_modifier": 0.8,
		"color_tint": Color(0.9, 0.9, 0.9, 1.0)
	},
	"snow": {
		"name": "Snowfall",
		"description": "Gentle snow falls from the sky",
		"effects": [{"type": "cold", "intensity": 0.4}],
		"visibility": 0.7,
		"movement_modifier": 0.8,
		"color_tint": Color(0.95, 0.95, 1.0, 1.0)
	},
	"blizzard": {
		"name": "Blizzard",
		"description": "A fierce snowstorm with strong winds",
		"effects": [{"type": "cold", "intensity": 0.9}, {"type": "wind", "intensity": 0.8}],
		"visibility": 0.2,
		"movement_modifier": 0.5,
		"color_tint": Color(0.8, 0.8, 1.0, 1.0)
	},
	"heat_wave": {
		"name": "Heat Wave",
		"description": "Extremely hot weather",
		"effects": [{"type": "heat", "intensity": 0.8}],
		"visibility": 0.9,
		"movement_modifier": 0.8,
		"color_tint": Color(1.0, 0.8, 0.6, 1.0)
	}
}

var weather_transitions: Dictionary = {
	"clear": ["rain", "fog", "heat_wave"],
	"rain": ["clear", "storm", "fog"],
	"storm": ["rain", "clear"],
	"fog": ["clear", "rain"],
	"snow": ["clear", "blizzard"],
	"blizzard": ["snow", "clear"],
	"heat_wave": ["clear", "rain"]
}

var world_grid: Node = null
var multiplayer_manager: MultiplayerManager = null
var backend: Node = null
var image_manager: Node = null
var world_system: Node = null

func _ready() -> void:
	world_grid = get_node_or_null("/root/WorldGridInstance")
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	backend = get_node_or_null("/root/Backend")
	image_manager = get_node_or_null("/root/ImageManager")
	
	weather_timer = Timer.new()
	weather_timer.timeout.connect(_on_weather_timer_timeout)
	weather_timer.one_shot = true
	add_child(weather_timer)
	
	change_weather("clear", 300.0)

func change_weather(new_weather: String, duration: float = 300.0) -> void:
	if new_weather not in weather_types:
		pass
		return
	
	_clear_weather_effects()
	
	current_weather = new_weather
	weather_duration = duration
	weather_intensity = 0.0
	
	var weather_data = weather_types[new_weather]
	
	pass
	emit_signal("weather_changed", new_weather)
	
	_apply_weather_effects(weather_data)
	
	_generate_weather_effects(new_weather, weather_data)
	
	weather_timer.wait_time = duration
	weather_timer.start()
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_weather_to_backend(new_weather, duration)

func _apply_weather_effects(weather_data: Dictionary) -> void:
	var effects = weather_data.get("effects", [])
	
	for effect in effects:
		_apply_weather_effect(effect)
		active_effects.append(effect)
	
	_apply_visual_effects(weather_data)
	
	_apply_movement_modifiers(weather_data)

func _apply_weather_effect(effect: Dictionary) -> void:
	var effect_type = effect.get("type", "")
	var intensity = effect.get("intensity", 0.0)
	
	match effect_type:
		"wet":
			_apply_wet_effect(intensity)
		
		"cold":
			_apply_cold_effect(intensity)
		
		"heat":
			_apply_heat_effect(intensity)
		
		"wind":
			_apply_wind_effect(intensity)
		
		"obscured":
			_apply_obscured_effect(intensity)
	
	emit_signal("weather_effect_applied", effect)

func _apply_wet_effect(intensity: float) -> void:
	pass

func _apply_cold_effect(intensity: float) -> void:
	pass

func _apply_heat_effect(intensity: float) -> void:
	pass

func _apply_wind_effect(intensity: float) -> void:
	pass

func _apply_obscured_effect(intensity: float) -> void:

func _apply_visual_effects(weather_data: Dictionary) -> void:
	var color_tint = weather_data.get("color_tint", Color.WHITE)
	var visibility = weather_data.get("visibility", 1.0)
	
	if world_grid:
		_apply_world_tint(color_tint)
	
	_apply_visibility_effects(visibility)

func _apply_world_tint(color: Color) -> void:

func _apply_visibility_effects(visibility: float) -> void:

func _apply_movement_modifiers(weather_data: Dictionary) -> void:
	var modifier = weather_data.get("movement_modifier", 1.0)

func _clear_weather_effects() -> void:
	active_effects.clear()

func _on_weather_timer_timeout() -> void:
	_transition_to_new_weather()

func _transition_to_new_weather() -> void:
	var possible_transitions = weather_transitions.get(current_weather, ["clear"])
	var new_weather = possible_transitions[randi() % possible_transitions.size()]
	var duration = randf_range(180.0, 600.0)
	
	change_weather(new_weather, duration)

func set_weather_intensity(intensity: float) -> void:
	weather_intensity = clamp(intensity, 0.0, 1.0)
	emit_signal("weather_intensity_changed", weather_intensity)
	
	_update_weather_effects_by_intensity()

func _update_weather_effects_by_intensity() -> void:
	for effect in active_effects:
		var base_intensity = effect.get("intensity", 0.0)
		var adjusted_intensity = base_intensity * weather_intensity
		effect["current_intensity"] = adjusted_intensity

func get_current_weather() -> String:
	return current_weather

func get_weather_data() -> Dictionary:
	return {
		"current_weather": current_weather,
		"intensity": weather_intensity,
		"duration": weather_duration,
		"time_remaining": weather_timer.time_left if weather_timer else 0.0,
		"active_effects": active_effects
	}

func get_weather_effects() -> Array[Dictionary]:
	return active_effects.duplicate()

func is_weather_active(weather_type: String) -> bool:
	return current_weather == weather_type

func get_weather_modifier(modifier_type: String) -> float:
	var weather_data = weather_types.get(current_weather, {})
	
	match modifier_type:
		"movement":
			return weather_data.get("movement_modifier", 1.0)
		"visibility":
			return weather_data.get("visibility", 1.0)
		_:
			return 1.0

func force_weather_change(new_weather: String, duration: float = 300.0) -> void:
	change_weather(new_weather, duration)

func stop_weather_timer() -> void:
	if weather_timer:
		weather_timer.stop()

func start_weather_timer() -> void:
	if weather_timer and weather_duration > 0:
		weather_timer.start()

func _sync_weather_to_backend(weather: String, duration: float) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"weather": weather,
		"duration": duration,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"weather_change",
		sync_data,
		Callable(self, "_on_weather_sync_response")
	)

func _on_weather_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func _generate_weather_effects(weather: String, weather_data: Dictionary) -> void:
	if not image_manager:
		return
	
	var weather_name = weather_data.get("name", weather)
	
	var overlay_prompt = _create_weather_overlay_prompt(weather, weather_data)
	var overlay_tag = "weather_" + weather + "_overlay"
	var overlay_metadata = {
		"type": "weather_overlay",
		"weather": weather,
		"weather_name": weather_name,
		"style_type": "tile"
	}
	image_manager.request_image(overlay_tag, overlay_prompt, overlay_metadata)
	
	var particles_prompt = _create_weather_particles_prompt(weather, weather_data)
	var particles_tag = "weather_" + weather + "_particles"
	var particles_metadata = {
		"type": "weather_particles",
		"weather": weather,
		"weather_name": weather_name,
		"style_type": "object"
	}
	image_manager.request_image(particles_tag, particles_prompt, particles_metadata)
	
	var icon_prompt = "A weather icon for " + weather_name + ", 2D sprite, game UI, weather symbol"
	var icon_tag = "weather_" + weather + "_icon"
	var icon_metadata = {
		"type": "weather_icon",
		"weather": weather,
		"weather_name": weather_name,
		"style_type": "object"
	}
	image_manager.request_image(icon_tag, icon_prompt, icon_metadata)

func _create_weather_overlay_prompt(weather: String, weather_data: Dictionary) -> String:
	match weather:
		"rain":
			return "Rain overlay texture, transparent raindrops, 2D seamless pattern, game weather effect"
		"storm":
			return "Storm overlay texture, dark clouds and rain, 2D seamless pattern, game weather effect"
		"fog":
			return "Fog overlay texture, misty atmosphere, 2D seamless pattern, game weather effect"
		"snow":
			return "Snow overlay texture, falling snowflakes, 2D seamless pattern, game weather effect"
		"blizzard":
			return "Blizzard overlay texture, heavy snow and wind, 2D seamless pattern, game weather effect"
		"heat_wave":
			return "Heat wave overlay texture, shimmering heat, 2D seamless pattern, game weather effect"
		_:
			return "Clear weather overlay, transparent, 2D seamless pattern, game weather effect"

func _create_weather_particles_prompt(weather: String, weather_data: Dictionary) -> String:
	match weather:
		"rain":
			return "Rain particles, individual raindrops, 2D sprite, game weather effect"
		"storm":
			return "Storm particles, heavy rain and wind, 2D sprite, game weather effect"
		"snow":
			return "Snow particles, individual snowflakes, 2D sprite, game weather effect"
		"blizzard":
			return "Blizzard particles, heavy snow and wind, 2D sprite, game weather effect"
		"heat_wave":
			return "Heat wave particles, shimmering heat waves, 2D sprite, game weather effect"
		_:
			return "Clear weather particles, transparent, 2D sprite, game weather effect"