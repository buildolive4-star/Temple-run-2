extends Node

signal telemetry_updated(fps: float, frame_ms: float, draw_calls: int, ram_mb: float)

@export var target_fps: float = 60.0
@export var low_fps_threshold: float = 52.0
@export var recover_fps_threshold: float = 58.0

var current_quality_tier: int = 2
var _sample_timer: float = 0.0

func _process(delta: float) -> void:
	_sample_timer += delta
	if _sample_timer < 0.75:
		return
	_sample_timer = 0.0

	var fps: float = float(Engine.get_frames_per_second())
	var frame_ms: float = 1000.0 / maxf(fps, 1.0)
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var ram_mb: float = float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	telemetry_updated.emit(fps, frame_ms, draw_calls, ram_mb)

	if fps < low_fps_threshold and current_quality_tier > 0:
		current_quality_tier -= 1
		_apply_tier(current_quality_tier)
	elif fps >= recover_fps_threshold and current_quality_tier < 2:
		current_quality_tier += 1
		_apply_tier(current_quality_tier)

func _apply_tier(tier: int) -> void:
	match tier:
		2:
			LODManager.set_performance_bias(1.0)
			QualityManager.set_shadow_distance(85.0)
		1:
			LODManager.set_performance_bias(0.8)
			QualityManager.set_shadow_distance(55.0)
		0:
			LODManager.set_performance_bias(0.62)
			QualityManager.set_shadow_distance(32.0)
