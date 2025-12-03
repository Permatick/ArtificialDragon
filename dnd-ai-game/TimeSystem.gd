extends Node

signal time_changed(current_time: Dictionary)
signal day_changed(day: int)
signal season_changed(season: String)
signal time_period_changed(period: String)
signal time_speed_changed(speed: float)

var current_time: Dictionary = {
	"day": 1,
	"hour": 6,
	"minute": 0,
	"season": "spring",
	"year": 1
}

var time_speed: float = 1.0
var is_paused: bool = false

var time_periods: Dictionary = {
	"dawn": {"start": 5, "end": 7, "description": "Dawn"},
	"morning": {"start": 7, "end": 12, "description": "Morning"},
	"afternoon": {"start": 12, "end": 17, "description": "Afternoon"},
	"evening": {"start": 17, "end": 20, "description": "Evening"},
	"night": {"start": 20, "end": 5, "description": "Night"}
}

var seasons: Array[String] = ["spring", "summer", "autumn", "winter"]
var season_days: int = 30

var time_effects: Dictionary = {
	"dawn": {"light_level": 0.3, "temperature": 10, "mood_bonus": 0.1},
	"morning": {"light_level": 1.0, "temperature": 20, "mood_bonus": 0.2},
	"afternoon": {"light_level": 1.0, "temperature": 25, "mood_bonus": 0.1},
	"evening": {"light_level": 0.7, "temperature": 15, "mood_bonus": 0.0},
	"night": {"light_level": 0.1, "temperature": 5, "mood_bonus": -0.1}
}

var weather_system: Node = null
var event_system: Node = null
var world_system: Node = null
var system_coordinator: Node = null

func _ready() -> void:
	system_coordinator = get_node_or_null("/root/SystemCoordinator")
	
	if system_coordinator:
		weather_system = system_coordinator.get_system("weather")
		event_system = system_coordinator.get_system("events")
		world_system = system_coordinator.get_system("world")
	else:
		weather_system = get_node_or_null("/root/WeatherSystem")
		event_system = get_node_or_null("/root/EventSystem")
		world_system = get_node_or_null("/root/WorldGridInstance")
	
	_process_time()

func _process_time() -> void:
	if is_paused:
		return
	
	_advance_time()
	
	_check_time_events()
	
	await get_tree().create_timer(1.0 / time_speed).timeout
	_process_time()

func _advance_time() -> void:
	current_time.minute += 1
	
	if current_time.minute >= 60:
		current_time.minute = 0
		current_time.hour += 1
		
		if current_time.hour >= 24:
			current_time.hour = 0
			current_time.day += 1
			
			if current_time.day > season_days:
				current_time.day = 1
				_advance_season()
	
	emit_signal("time_changed", current_time)

func _advance_season() -> void:
	var current_season_index = seasons.find(current_time.season)
	var next_season_index = (current_season_index + 1) % seasons.size()
	
	current_time.season = seasons[next_season_index]
	
	emit_signal("season_changed", current_time.season)
	
	if event_system:
		event_system.trigger_event("season_changed", {
			"new_season": current_time.season,
			"day": current_time.day,
			"year": current_time.year
		})
	
	if weather_system:
		weather_system.change_season(current_time.season)

func _check_time_events() -> void:
	var current_period = get_current_time_period()
	var old_period = get_previous_time_period()
	
	if current_period != old_period:
		emit_signal("time_period_changed", current_period)
		
		if event_system:
			event_system.trigger_event("time_period_changed", {
				"new_period": current_period,
				"old_period": old_period,
				"time": current_time
			})
	
	if current_time.hour == 0 and current_time.minute == 0:
		emit_signal("day_changed", current_time.day)
		
		if event_system:
			event_system.trigger_event("day_changed", {
				"day": current_time.day,
				"season": current_time.season,
				"year": current_time.year
			})

func get_current_time_period() -> String:
	var hour = current_time.hour
	
	for period in time_periods:
		var period_data = time_periods[period]
		var start = period_data.start
		var end = period_data.end
		
		if period == "night":
			if hour >= start or hour < end:
				return period
		else:
			if hour >= start and hour < end:
				return period
	
	return "night"

func get_previous_time_period() -> String:
	var hour = current_time.hour
	var minute = current_time.minute
	
	var prev_hour = hour - 1
	if prev_hour < 0:
		prev_hour = 23
	
	for period in time_periods:
		var period_data = time_periods[period]
		var start = period_data.start
		var end = period_data.end
		
		if period == "night":
			if prev_hour >= start or prev_hour < end:
				return period
		else:
			if prev_hour >= start and prev_hour < end:
				return period
	
	return "night"

func get_time_effects() -> Dictionary:
	var period = get_current_time_period()
	var base_effects = time_effects.get(period, {})
	
	var season_modifiers = _get_season_modifiers()
	
	var final_effects = {}
	for effect in base_effects:
		final_effects[effect] = base_effects[effect] + season_modifiers.get(effect, 0)
	
	return final_effects

func _get_season_modifiers() -> Dictionary:
	var season = current_time.season
	var modifiers = {}
	
	match season:
		"spring":
			modifiers = {"temperature": 5, "mood_bonus": 0.1}
		"summer":
			modifiers = {"temperature": 10, "mood_bonus": 0.2}
		"autumn":
			modifiers = {"temperature": 0, "mood_bonus": 0.0}
		"winter":
			modifiers = {"temperature": -10, "mood_bonus": -0.1}
	
	return modifiers

func set_time_speed(speed: float) -> void:
	time_speed = max(0.1, speed)
	emit_signal("time_speed_changed", time_speed)

func pause_time() -> void:
	is_paused = true

func resume_time() -> void:
	is_paused = false

func set_time(day: int, hour: int, minute: int = 0) -> void:
	current_time.day = day
	current_time.hour = hour
	current_time.minute = minute
	
	emit_signal("time_changed", current_time)

func get_current_time() -> Dictionary:
	return current_time.duplicate()

func get_time_string() -> String:
	var hour_str = str(current_time.hour).pad_zeros(2)
	var minute_str = str(current_time.minute).pad_zeros(2)
	return "Day " + str(current_time.day) + ", " + hour_str + ":" + minute_str

func get_season() -> String:
	return current_time.season

func get_day() -> int:
	return current_time.day

func get_hour() -> int:
	return current_time.hour

func is_daytime() -> bool:
	var period = get_current_time_period()
	return period in ["morning", "afternoon"]

func is_nighttime() -> bool:
	var period = get_current_time_period()
	return period in ["night", "dawn", "evening"]

func get_light_level() -> float:
	var effects = get_time_effects()
	return effects.get("light_level", 0.5)

func get_temperature() -> float:
	var effects = get_time_effects()
	return effects.get("temperature", 20)

func get_mood_bonus() -> float:
	var effects = get_time_effects()
	return effects.get("mood_bonus", 0.0)

func get_time_until_period(period: String) -> int:
	var current_hour = current_time.hour
	var current_minute = current_time.minute
	var current_minutes = current_hour * 60 + current_minute
	
	var period_data = time_periods.get(period, {})
	if period_data.is_empty():
		return -1
	
	var period_start = period_data.start * 60
	var period_end = period_data.end * 60
	
	if period == "night":
		if current_minutes >= period_start or current_minutes < period_end:
			return 0
		else:
			return period_start - current_minutes
	else:
		if current_minutes >= period_start and current_minutes < period_end:
			return 0
		elif current_minutes < period_start:
			return period_start - current_minutes
		else:
			return (24 * 60) - current_minutes + period_start

func get_time_stats() -> Dictionary:
	return {
		"current_time": current_time,
		"time_speed": time_speed,
		"is_paused": is_paused,
		"current_period": get_current_time_period(),
		"light_level": get_light_level(),
		"temperature": get_temperature(),
		"mood_bonus": get_mood_bonus()
	}