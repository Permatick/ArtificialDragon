extends Node

signal performance_warning(metric: String, value: float, threshold: float)
signal performance_critical(metric: String, value: float, threshold: float)
signal performance_report(report: Dictionary)

var frame_times: Array[float] = []
var memory_usage: Array[int] = []
var cpu_usage: Array[float] = []
var gpu_usage: Array[float] = []

var thresholds: Dictionary = {
	"fps": {"warning": 30.0, "critical": 15.0},
	"memory": {"warning": 500.0, "critical": 800.0},
	"cpu": {"warning": 80.0, "critical": 95.0},
	"gpu": {"warning": 85.0, "critical": 95.0}
}

var max_history: int = 60
var monitoring_enabled: bool = true
var report_interval: float = 5.0
var last_report_time: float = 0.0

var stats: Dictionary = {
	"fps": {"current": 0.0, "average": 0.0, "min": 0.0, "max": 0.0},
	"memory": {"current": 0.0, "average": 0.0, "min": 0.0, "max": 0.0},
	"cpu": {"current": 0.0, "average": 0.0, "min": 0.0, "max": 0.0},
	"gpu": {"current": 0.0, "average": 0.0, "min": 0.0, "max": 0.0}
}

var optimization_enabled: bool = true
var auto_optimization: bool = true
var optimization_level: int = 0

func _ready() -> void:
	var timer = Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_update_performance_metrics)
	timer.autostart = true
	add_child(timer)
	

func _process(delta: float) -> void:
	if not monitoring_enabled:
		return
	
	frame_times.append(delta)
	if frame_times.size() > max_history:
		frame_times.pop_front()
	
	var memory = OS.get_static_memory_usage() / 1024.0 / 1024.0
	memory_usage.append(memory)
	if memory_usage.size() > max_history:
		memory_usage.pop_front()
	
	var cpu = _get_cpu_usage()
	cpu_usage.append(cpu)
	if cpu_usage.size() > max_history:
		cpu_usage.pop_front()
	
	var gpu = _get_gpu_usage()
	gpu_usage.append(gpu)
	if gpu_usage.size() > max_history:
		gpu_usage.pop_front()
	
	_check_performance_thresholds()
	
	_generate_performance_report()

func _update_performance_metrics() -> void:
	if not monitoring_enabled:
		return
	
	var fps = 1.0 / (frame_times[-1] if frame_times.size() > 0 else 1.0)
	stats.fps.current = fps
	stats.fps.average = _calculate_average(frame_times)
	stats.fps.min = _calculate_min(frame_times)
	stats.fps.max = _calculate_max(frame_times)
	
	var memory = memory_usage[-1] if memory_usage.size() > 0 else 0.0
	stats.memory.current = memory
	stats.memory.average = _calculate_average(memory_usage)
	stats.memory.min = _calculate_min(memory_usage)
	stats.memory.max = _calculate_max(memory_usage)
	
	var cpu = cpu_usage[-1] if cpu_usage.size() > 0 else 0.0
	stats.cpu.current = cpu
	stats.cpu.average = _calculate_average(cpu_usage)
	stats.cpu.min = _calculate_min(cpu_usage)
	stats.cpu.max = _calculate_max(cpu_usage)
	
	var gpu = gpu_usage[-1] if gpu_usage.size() > 0 else 0.0
	stats.gpu.current = gpu
	stats.gpu.average = _calculate_average(gpu_usage)
	stats.gpu.min = _calculate_min(gpu_usage)
	stats.gpu.max = _calculate_max(gpu_usage)

func _check_performance_thresholds() -> void:
	var fps = stats.fps.current
	if fps < thresholds.fps.critical:
		emit_signal("performance_critical", "fps", fps, thresholds.fps.critical)
	elif fps < thresholds.fps.warning:
		emit_signal("performance_warning", "fps", fps, thresholds.fps.warning)
	
	var memory = stats.memory.current
	if memory > thresholds.memory.critical:
		emit_signal("performance_critical", "memory", memory, thresholds.memory.critical)
	elif memory > thresholds.memory.warning:
		emit_signal("performance_warning", "memory", memory, thresholds.memory.warning)
	
	var cpu = stats.cpu.current
	if cpu > thresholds.cpu.critical:
		emit_signal("performance_critical", "cpu", cpu, thresholds.cpu.critical)
	elif cpu > thresholds.cpu.warning:
		emit_signal("performance_warning", "cpu", cpu, thresholds.cpu.warning)
	
	var gpu = stats.gpu.current
	if gpu > thresholds.gpu.critical:
		emit_signal("performance_critical", "gpu", gpu, thresholds.gpu.critical)
	elif gpu > thresholds.gpu.warning:
		emit_signal("performance_warning", "gpu", gpu, thresholds.gpu.warning)

func _generate_performance_report() -> void:
	var current_time = Time.get_unix_time_from_system()
	if current_time - last_report_time < report_interval:
		return
	
	last_report_time = current_time
	
	var report = {
		"timestamp": current_time,
		"fps": stats.fps.duplicate(),
		"memory": stats.memory.duplicate(),
		"cpu": stats.cpu.duplicate(),
		"gpu": stats.gpu.duplicate(),
		"optimization_level": optimization_level
	}
	
	emit_signal("performance_report", report)
	
	if auto_optimization:
		_auto_optimize_performance()

func _auto_optimize_performance() -> void:
	if not optimization_enabled:
		return
	
	var fps = stats.fps.current
	var memory = stats.memory.current
	var cpu = stats.cpu.current
	
	var new_level = 0
	
	if fps < 20 or memory > 600 or cpu > 90:
		new_level = 3
	elif fps < 30 or memory > 400 or cpu > 80:
		new_level = 2
	elif fps < 45 or memory > 300 or cpu > 70:
		new_level = 1
	
	if new_level != optimization_level:
		optimization_level = new_level
		_apply_optimization_level(optimization_level)

func _apply_optimization_level(level: int) -> void:
	match level:
		0:
			_remove_all_optimizations()
		
		1:
			_apply_light_optimization()
		
		2:
			_apply_medium_optimization()
		
		3:
			_apply_heavy_optimization()

func _remove_all_optimizations() -> void:
	Engine.physics_ticks_per_second = 60
	
	AudioServer.set_bus_volume_db(0, 0.0)

func _apply_light_optimization() -> void:
	Engine.physics_ticks_per_second = 45
	
	AudioServer.set_bus_volume_db(0, -2.0)

func _apply_medium_optimization() -> void:
	Engine.physics_ticks_per_second = 30
	
	AudioServer.set_bus_volume_db(0, -5.0)

func _apply_heavy_optimization() -> void:
	Engine.physics_ticks_per_second = 20
	
	AudioServer.set_bus_volume_db(0, -10.0)

func _get_cpu_usage() -> float:
	var frame_time = frame_times[-1] if frame_times.size() > 0 else 1.0
	var target_frame_time = 1.0 / 60.0
	return min(100.0, (frame_time / target_frame_time) * 100.0)

func _get_gpu_usage() -> float:
	var memory = memory_usage[-1] if memory_usage.size() > 0 else 0.0
	return min(100.0, (memory / 1000.0) * 100.0)

func _calculate_average(array: Array) -> float:
	if array.is_empty():
		return 0.0
	
	var sum = 0.0
	for value in array:
		sum += value
	
	return sum / array.size()

func _calculate_min(array: Array) -> float:
	if array.is_empty():
		return 0.0
	
	var min_value = array[0]
	for value in array:
		min_value = min(min_value, value)
	
	return min_value

func _calculate_max(array: Array) -> float:
	if array.is_empty():
		return 0.0
	
	var max_value = array[0]
	for value in array:
		max_value = max(max_value, value)
	
	return max_value

func get_performance_stats() -> Dictionary:
	return stats.duplicate()

func get_performance_history() -> Dictionary:
	return {
		"frame_times": frame_times.duplicate(),
		"memory_usage": memory_usage.duplicate(),
		"cpu_usage": cpu_usage.duplicate(),
		"gpu_usage": gpu_usage.duplicate()
	}

func set_monitoring_enabled(enabled: bool) -> void:
	monitoring_enabled = enabled

func set_optimization_enabled(enabled: bool) -> void:
	optimization_enabled = enabled

func set_auto_optimization(enabled: bool) -> void:
	auto_optimization = enabled

func set_optimization_level(level: int) -> void:
	optimization_level = clamp(level, 0, 3)
	_apply_optimization_level(optimization_level)

func set_threshold(metric: String, warning: float, critical: float) -> void:
	if metric in thresholds:
		thresholds[metric].warning = warning
		thresholds[metric].critical = critical

func get_thresholds() -> Dictionary:
	return thresholds.duplicate()

func clear_history() -> void:
	frame_times.clear()
	memory_usage.clear()
	cpu_usage.clear()
	gpu_usage.clear()

func export_performance_report() -> Dictionary:
	var report = {
		"timestamp": Time.get_unix_time_from_system(),
		"stats": stats.duplicate(),
		"history": get_performance_history(),
		"thresholds": thresholds.duplicate(),
		"optimization_level": optimization_level,
		"monitoring_enabled": monitoring_enabled,
		"optimization_enabled": optimization_enabled,
		"auto_optimization": auto_optimization
	}
	
	return report