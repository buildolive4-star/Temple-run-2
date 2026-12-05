extends CanvasLayer

signal start_pressed
signal restart_pressed
signal pause_toggled(paused: bool)

var top_bar: HBoxContainer
var score_label: Label
var coin_label: Label
var fps_label: Label
var pause_btn: Button

var title_panel: PanelContainer
var title_best_label: Label
var model_status_label: Label

var gameover_panel: PanelContainer
var gameover_stats_label: Label

var _is_paused: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	top_bar = HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20
	top_bar.offset_top = 44
	top_bar.offset_right = -20
	top_bar.offset_bottom = 110
	top_bar.add_theme_constant_override("separation", 14)
	root.add_child(top_bar)

	score_label = _make_label("0 (0m)", 26, Color(0.95, 0.97, 1.0))
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(score_label)

	coin_label = _make_label("★ 0", 22, Color(1.0, 0.80, 0.18))
	top_bar.add_child(coin_label)

	fps_label = _make_label("60 FPS", 18, Color(0.14, 0.86, 0.62))
	top_bar.add_child(fps_label)

	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(56, 52)
	pause_btn.pressed.connect(_on_pause_pressed)
	top_bar.add_child(pause_btn)

	title_panel = _make_center_card(root)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 16)
	title_panel.add_child(tv)

	tv.add_child(_make_label("TEMPLE RUN 2", 42, Color(1.0, 0.72, 0.16), HORIZONTAL_ALIGNMENT_CENTER))
	tv.add_child(_make_label("Swipe Left / Right to Dodge • Up to Jump • Down to Slide", 18, Color(0.84, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER))
	model_status_label = _make_label("Explorer Model: Ready", 16, Color(0.14, 0.84, 0.94), HORIZONTAL_ALIGNMENT_CENTER)
	tv.add_child(model_status_label)
	title_best_label = _make_label("BEST SCORE: 0", 22, Color(0.16, 0.88, 0.64), HORIZONTAL_ALIGNMENT_CENTER)
	tv.add_child(title_best_label)

	var play_btn := Button.new()
	play_btn.text = "TAP TO RUN"
	play_btn.custom_minimum_size = Vector2(260, 68)
	play_btn.add_theme_font_size_override("font_size", 26)
	play_btn.pressed.connect(func() -> void: start_pressed.emit())
	tv.add_child(play_btn)

	gameover_panel = _make_center_card(root)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 16)
	gameover_panel.add_child(gv)

	gv.add_child(_make_label("RUN ENDED", 38, Color(0.96, 0.34, 0.34), HORIZONTAL_ALIGNMENT_CENTER))
	gameover_stats_label = _make_label("", 22, Color(0.94, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	gv.add_child(gameover_stats_label)

	var retry_btn := Button.new()
	retry_btn.text = "RUN AGAIN"
	retry_btn.custom_minimum_size = Vector2(260, 68)
	retry_btn.add_theme_font_size_override("font_size", 26)
	retry_btn.pressed.connect(func() -> void: restart_pressed.emit())
	gv.add_child(retry_btn)

func _make_center_card(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -190
	panel.offset_bottom = 190
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.90)
	sb.border_color = Color(0.14, 0.82, 0.92, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(20)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)
	return panel

func _make_label(text_val: String, size_px: int, color_val: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.horizontal_alignment = align
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", color_val)
	return lbl

func _on_pause_pressed() -> void:
	_is_paused = not _is_paused
	pause_btn.text = ">" if _is_paused else "II"
	pause_toggled.emit(_is_paused)

func show_title(best: int, model_path: String) -> void:
	top_bar.visible = false
	gameover_panel.visible = false
	title_panel.visible = true
	title_best_label.text = "BEST SCORE: %d" % best
	model_status_label.text = "3D Model: %s" % model_path.get_file()

func show_playing() -> void:
	_is_paused = false
	pause_btn.text = "II"
	title_panel.visible = false
	gameover_panel.visible = false
	top_bar.visible = true

func show_game_over(score: int, best: int, dist: int, coins: int) -> void:
	top_bar.visible = false
	title_panel.visible = false
	gameover_panel.visible = true
	gameover_stats_label.text = "Score: %d  |  Best: %d\nDistance: %dm  |  Gold Coins: %d" % [score, best, dist, coins]

func update_score(score: int, dist: int, coins: int, _speed: float) -> void:
	score_label.text = "%d  (%dm)" % [score, dist]
	coin_label.text = "★ %d" % coins

func update_telemetry(fps: float, _frame_ms: float, _draw_calls: int, _ram_mb: float) -> void:
	fps_label.text = "%d FPS" % int(round(fps))
