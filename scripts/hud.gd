extends CanvasLayer

signal play_pressed
signal open_characters_pressed
signal open_settings_pressed
signal back_to_home_pressed
signal character_selected(char_id: String)
signal quality_changed(mode: int)
signal difficulty_changed(mode: int)
signal fps_toggled(show_fps: bool)
signal sound_toggled(enabled: bool)
signal music_toggled(enabled: bool)
signal pause_pressed
signal resume_pressed
signal restart_pressed

# Root page containers
var page_home: Control
var page_characters: Control
var page_settings: Control
var page_playing: Control
var page_pause: Control
var page_gameover: Control

# Home page widgets (with full-loading gate!)
var home_coins_label: Label
var home_best_label: Label
var home_status_label: Label
var home_play_btn: Button
var home_load_bar: ProgressBar
var _world_ready: bool = false
var _load_pct: int = 0

# Character select widgets
var char_title_label: Label
var char_sub_label: Label
var char_play_btn: Button
var _char_buttons: Dictionary = {}
var _char_catalog: Array[Dictionary] = []
var _selected_char_id: String = "explorer"
var _selected_char_name: String = "Explorer"

# Settings widgets
var _quality_btns: Array[Button] = []
var _diff_btns: Array[Button] = []
var _fps_btn: Button
var _sound_btn: Button
var _music_btn: Button
var _quality_mode: int = 1
var _diff_mode: int = 1
var _show_fps: bool = true
var _sound_on: bool = true
var _music_on: bool = true

# Playing HUD widgets
var play_score_label: Label
var play_coin_label: Label
var play_fps_label: Label
var _last_score: int = -1
var _last_dist: int = -1
var _last_coins: int = -1
var _last_fps: int = -1

# Game Over widgets
var gameover_heading: Label
var gameover_stats_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_all_pages()

func _make_style(bg: Color, border: Color, radius: int = 18, border_w: int = 2, pad: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb

func _style_button(btn: Button, bg: Color, border: Color, text_col: Color, font_px: int = 22, radius: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", font_px)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.80, 0.88))
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, radius, 2, 12))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.08), border.lightened(0.12), radius, 2, 12))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.12), border, radius, 2, 12))
	btn.add_theme_stylebox_override("focus", _make_style(bg, border, radius, 2, 12))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.14, 0.17, 0.24, 0.92), Color(0.32, 0.42, 0.56, 0.70), radius, 2, 12))

func _make_label(txt: String, px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = true) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl

func _make_pill(text_val: String, col: Color, px: int = 20, min_w: float = 0.0) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(min_w, 50.0)
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.13, 0.82), Color(0.95, 0.74, 0.28, 0.45), 14, 1, 8))
	var lbl: Label = _make_label(text_val, px, col, HORIZONTAL_ALIGNMENT_CENTER, false)
	panel.add_child(lbl)
	return {"panel": panel, "label": lbl}

func _build_all_pages() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_home_page(root)
	_build_characters_page(root)
	_build_settings_page(root)
	_build_playing_hud(root)
	_build_pause_page(root)
	_build_gameover_page(root)

func _build_home_page(parent: Control) -> void:
	page_home = Control.new()
	page_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_home)

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 18
	top_bar.offset_top = 44
	top_bar.offset_right = -18
	top_bar.offset_bottom = 98
	top_bar.add_theme_constant_override("separation", 10)
	page_home.add_child(top_bar)

	var coin_pill: Dictionary = _make_pill("★ 0", Color(1.0, 0.84, 0.22), 20, 108.0)
	home_coins_label = coin_pill["label"]
	top_bar.add_child(coin_pill["panel"])

	var best_pill: Dictionary = _make_pill("BEST 0", Color(0.24, 0.92, 0.72), 20, 130.0)
	home_best_label = best_pill["label"]
	(best_pill["panel"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(best_pill["panel"])

	var quick_set := Button.new()
	quick_set.text = "SET"
	quick_set.custom_minimum_size = Vector2(72, 50)
	_style_button(quick_set, Color(0.09, 0.12, 0.18, 0.88), Color(0.95, 0.72, 0.25, 0.65), Color(1.0, 0.92, 0.72), 18, 14)
	quick_set.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_settings_pressed.emit()
	)
	top_bar.add_child(quick_set)

	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_box.offset_left = 24
	title_box.offset_top = 116
	title_box.offset_right = -24
	title_box.offset_bottom = 256
	title_box.add_theme_constant_override("separation", 6)
	page_home.add_child(title_box)

	title_box.add_child(_make_label("TEMPLE RUN 2", 46, Color(1.0, 0.78, 0.20), HORIZONTAL_ALIGNMENT_CENTER))
	title_box.add_child(_make_label("ANCIENT CRYSTAL REALM", 18, Color(0.96, 0.90, 0.76), HORIZONTAL_ALIGNMENT_CENTER))
	home_status_label = _make_label("Loading 3D Temple World... 0%", 15, Color(0.24, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	title_box.add_child(home_status_label)

	# Bottom action dock with Loading Progress Bar + Gated Play Button
	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 20
	dock.offset_right = -20
	dock.offset_top = -254
	dock.offset_bottom = -32
	dock.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.12, 0.88), Color(0.95, 0.72, 0.22, 0.55), 24, 2, 18))
	page_home.add_child(dock)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 12)
	dock.add_child(dv)

	home_load_bar = ProgressBar.new()
	home_load_bar.min_value = 0.0
	home_load_bar.max_value = 100.0
	home_load_bar.value = 0.0
	home_load_bar.show_percentage = false
	home_load_bar.custom_minimum_size = Vector2(0, 14)
	home_load_bar.add_theme_stylebox_override("background", _make_style(Color(0.10, 0.14, 0.22), Color(0.24, 0.34, 0.48), 8, 1, 2))
	home_load_bar.add_theme_stylebox_override("fill", _make_style(Color(0.96, 0.64, 0.12), Color(1.0, 0.88, 0.42), 7, 0, 0))
	dv.add_child(home_load_bar)

	home_play_btn = Button.new()
	home_play_btn.text = "LOADING WORLD... 0%"
	home_play_btn.disabled = true
	home_play_btn.custom_minimum_size = Vector2(0, 72)
	_style_button(home_play_btn, Color(0.92, 0.56, 0.10), Color(1.0, 0.88, 0.42), Color(0.06, 0.04, 0.02), 26, 18)
	home_play_btn.pressed.connect(func() -> void:
		if not _world_ready:
			return
		AudioManager.play_click()
		play_pressed.emit()
	)
	dv.add_child(home_play_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	dv.add_child(sub_row)

	var char_btn := Button.new()
	char_btn.text = "CHARACTERS"
	char_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(char_btn, Color(0.09, 0.24, 0.30, 0.95), Color(0.18, 0.84, 0.94, 0.85), Color(0.92, 0.98, 1.0), 19, 16)
	char_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_characters_pressed.emit()
	)
	sub_row.add_child(char_btn)

	var set_btn := Button.new()
	set_btn.text = "SETTINGS"
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(set_btn, Color(0.14, 0.16, 0.22, 0.95), Color(0.86, 0.68, 0.32, 0.75), Color(0.98, 0.94, 0.86), 19, 16)
	set_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_settings_pressed.emit()
	)
	sub_row.add_child(set_btn)

func _build_characters_page(parent: Control) -> void:
	page_characters = Control.new()
	page_characters.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_characters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_characters)

	var header := PanelContainer.new()
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 22
	header.offset_top = 48
	header.offset_right = -22
	header.offset_bottom = 178
	header.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.13, 0.84), Color(0.20, 0.84, 0.94, 0.55), 20, 2, 16))
	page_characters.add_child(header)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	header.add_child(hv)

	hv.add_child(_make_label("SELECT HERO", 16, Color(0.24, 0.86, 0.96), HORIZONTAL_ALIGNMENT_CENTER))
	char_title_label = _make_label("Explorer", 34, Color(1.0, 0.82, 0.26), HORIZONTAL_ALIGNMENT_CENTER)
	hv.add_child(char_title_label)
	char_sub_label = _make_label("Temple Adventurer • 3D Rigged", 17, Color(0.86, 0.90, 0.96), HORIZONTAL_ALIGNMENT_CENTER)
	hv.add_child(char_sub_label)

	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 20
	dock.offset_right = -20
	dock.offset_top = -275
	dock.offset_bottom = -32
	dock.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.12, 0.90), Color(0.95, 0.72, 0.24, 0.55), 24, 2, 18))
	page_characters.add_child(dock)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 14)
	dock.add_child(dv)

	var cards_row := HBoxContainer.new()
	cards_row.name = "CardsRow"
	cards_row.add_theme_constant_override("separation", 10)
	dv.add_child(cards_row)

	for item: Dictionary in [
		{"id": "explorer", "label": "Explorer\nAdventurer"},
		{"id": "soldier", "label": "Soldier\nCommando"},
		{"id": "werewolf", "label": "Werewolf\nBeast"}
	]:
		var cid: String = String(item["id"])
		var btn := Button.new()
		btn.text = String(item["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 92)
		_style_button(btn, Color(0.10, 0.13, 0.20), Color(0.45, 0.52, 0.64), Color(0.94, 0.96, 1.0), 18, 16)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_selected_char_id = cid
			_refresh_character_buttons()
			character_selected.emit(cid)
		)
		cards_row.add_child(btn)
		_char_buttons[cid] = btn

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	dv.add_child(actions)

	var back_btn := Button.new()
	back_btn.text = "HOME"
	back_btn.custom_minimum_size = Vector2(126, 64)
	_style_button(back_btn, Color(0.14, 0.16, 0.22), Color(0.60, 0.64, 0.72), Color(0.94, 0.96, 1.0), 20, 16)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	actions.add_child(back_btn)

	char_play_btn = Button.new()
	char_play_btn.text = "LOADING... 0%"
	char_play_btn.disabled = true
	char_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_play_btn.custom_minimum_size = Vector2(0, 64)
	_style_button(char_play_btn, Color(0.92, 0.56, 0.10), Color(1.0, 0.88, 0.42), Color(0.06, 0.04, 0.02), 22, 16)
	char_play_btn.pressed.connect(func() -> void:
		if not _world_ready:
			return
		AudioManager.play_click()
		play_pressed.emit()
	)
	actions.add_child(char_play_btn)

func _build_settings_page(parent: Control) -> void:
	page_settings = Control.new()
	page_settings.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_settings)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -316
	card.offset_right = 316
	card.offset_top = -390
	card.offset_bottom = 390
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.13, 0.94), Color(0.95, 0.74, 0.26, 0.65), 24, 2, 22))
	page_settings.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	v.add_child(_make_label("SETTINGS & CONTROLS", 28, Color(1.0, 0.80, 0.24), HORIZONTAL_ALIGNMENT_CENTER))

	v.add_child(_make_label("Graphics & Smoothness (No Lag)", 17, Color(0.84, 0.90, 0.98)))
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	v.add_child(q_row)
	var q_names: Array[String] = ["SMOOTH", "BALANCED", "HIGH"]
	for qi: int in range(3):
		var qb := Button.new()
		qb.text = q_names[qi]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 50)
		var q_idx: int = qi
		qb.pressed.connect(func() -> void:
			AudioManager.play_click()
			_quality_mode = q_idx
			_refresh_settings_buttons()
			quality_changed.emit(q_idx)
		)
		q_row.add_child(qb)
		_quality_btns.append(qb)

	v.add_child(_make_label("Game Difficulty / Speed", 17, Color(0.84, 0.90, 0.98)))
	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 8)
	v.add_child(d_row)
	var d_names: Array[String] = ["RELAXED", "NORMAL", "PRO"]
	for di: int in range(3):
		var db := Button.new()
		db.text = d_names[di]
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 50)
		var d_idx: int = di
		db.pressed.connect(func() -> void:
			AudioManager.play_click()
			_diff_mode = d_idx
			_refresh_settings_buttons()
			difficulty_changed.emit(d_idx)
		)
		d_row.add_child(db)
		_diff_btns.append(db)

	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 10)
	v.add_child(audio_row)

	_sound_btn = Button.new()
	_sound_btn.text = "SFX: ON"
	_sound_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sound_btn.custom_minimum_size = Vector2(0, 50)
	_sound_btn.pressed.connect(func() -> void:
		_sound_on = not _sound_on
		_refresh_settings_buttons()
		sound_toggled.emit(_sound_on)
		if _sound_on:
			AudioManager.play_click()
	)
	audio_row.add_child(_sound_btn)

	_music_btn = Button.new()
	_music_btn.text = "MUSIC: ON"
	_music_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_btn.custom_minimum_size = Vector2(0, 50)
	_music_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_music_on = not _music_on
		_refresh_settings_buttons()
		music_toggled.emit(_music_on)
	)
	audio_row.add_child(_music_btn)

	_fps_btn = Button.new()
	_fps_btn.text = "LIVE FPS COUNTER: ON"
	_fps_btn.custom_minimum_size = Vector2(0, 50)
	_fps_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_show_fps = not _show_fps
		_refresh_settings_buttons()
		fps_toggled.emit(_show_fps)
	)
	v.add_child(_fps_btn)

	var tips_panel := PanelContainer.new()
	tips_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.12, 0.19, 0.92), Color(0.20, 0.82, 0.92, 0.40), 16, 1, 14))
	v.add_child(tips_panel)
	tips_panel.add_child(_make_label(
		"HOW TO PLAY:\n• Swipe Left / Right: Dodge Fire, Torii Gates & Pink Crystals\n• Swipe Up: Jump Twisted Trees & Fallen Ancient Trees\n• Swipe Down: Slide Under Tree Arches",
		15,
		Color(0.88, 0.93, 0.98)
	))

	var back_btn := Button.new()
	back_btn.text = "BACK TO HOME"
	back_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(back_btn, Color(0.92, 0.56, 0.10), Color(1.0, 0.88, 0.42), Color(0.06, 0.04, 0.02), 21, 16)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	v.add_child(back_btn)

	_refresh_settings_buttons()

func _build_playing_hud(parent: Control) -> void:
	page_playing = Control.new()
	page_playing.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_playing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_playing)

	# Sleek non-wrapping top HUD bar!
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14
	top_bar.offset_top = 42
	top_bar.offset_right = -14
	top_bar.offset_bottom = 96
	top_bar.add_theme_constant_override("separation", 8)
	page_playing.add_child(top_bar)

	var score_pill: Dictionary = _make_pill("0 (0m)", Color(0.96, 0.98, 1.0), 20, 150.0)
	play_score_label = score_pill["label"]
	(score_pill["panel"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(score_pill["panel"])

	var coin_pill: Dictionary = _make_pill("★ 0", Color(1.0, 0.82, 0.18), 19, 98.0)
	play_coin_label = coin_pill["label"]
	top_bar.add_child(coin_pill["panel"])

	var fps_pill: Dictionary = _make_pill("60 FPS", Color(0.20, 0.90, 0.64), 16, 86.0)
	play_fps_label = fps_pill["label"]
	top_bar.add_child(fps_pill["panel"])

	var p_btn := Button.new()
	p_btn.text = "II"
	p_btn.custom_minimum_size = Vector2(54, 50)
	_style_button(p_btn, Color(0.08, 0.11, 0.16, 0.88), Color(0.95, 0.74, 0.28, 0.65), Color(1.0, 0.95, 0.82), 19, 14)
	p_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		pause_pressed.emit()
	)
	top_bar.add_child(p_btn)

func _build_pause_page(parent: Control) -> void:
	page_pause = Control.new()
	page_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_pause)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -260
	card.offset_right = 260
	card.offset_top = -205
	card.offset_bottom = 205
	card.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.12, 0.94), Color(0.20, 0.84, 0.94, 0.70), 24, 2, 24))
	page_pause.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	v.add_child(_make_label("GAME PAUSED", 34, Color(1.0, 0.82, 0.24), HORIZONTAL_ALIGNMENT_CENTER))

	var res_btn := Button.new()
	res_btn.text = "RESUME RUN"
	res_btn.custom_minimum_size = Vector2(0, 62)
	_style_button(res_btn, Color(0.92, 0.56, 0.10), Color(1.0, 0.88, 0.42), Color(0.06, 0.04, 0.02), 24, 16)
	res_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		resume_pressed.emit()
	)
	v.add_child(res_btn)

	var rst_btn := Button.new()
	rst_btn.text = "RESTART"
	rst_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(rst_btn, Color(0.10, 0.24, 0.30), Color(0.20, 0.84, 0.94), Color(0.94, 0.98, 1.0), 20, 16)
	rst_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		restart_pressed.emit()
	)
	v.add_child(rst_btn)

	var hm_btn := Button.new()
	hm_btn.text = "HOME MENU"
	hm_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(hm_btn, Color(0.14, 0.16, 0.22), Color(0.64, 0.68, 0.76), Color(0.94, 0.96, 1.0), 20, 16)
	hm_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	v.add_child(hm_btn)

func _build_gameover_page(parent: Control) -> void:
	page_gameover = Control.new()
	page_gameover.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_gameover)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -285
	card.offset_right = 285
	card.offset_top = -255
	card.offset_bottom = 255
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.13, 0.94), Color(0.96, 0.46, 0.24, 0.75), 24, 2, 24))
	page_gameover.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)

	gameover_heading = _make_label("RUN ENDED", 36, Color(0.98, 0.42, 0.34), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(gameover_heading)

	gameover_stats_label = _make_label("", 21, Color(0.94, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(gameover_stats_label)

	var retry_btn := Button.new()
	retry_btn.text = "RUN AGAIN"
	retry_btn.custom_minimum_size = Vector2(0, 68)
	_style_button(retry_btn, Color(0.92, 0.56, 0.10), Color(1.0, 0.88, 0.42), Color(0.06, 0.04, 0.02), 26, 18)
	retry_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		restart_pressed.emit()
	)
	v.add_child(retry_btn)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	v.add_child(bottom_row)

	var ch_btn := Button.new()
	ch_btn.text = "CHARACTERS"
	ch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(ch_btn, Color(0.10, 0.24, 0.30), Color(0.20, 0.84, 0.94), Color(0.94, 0.98, 1.0), 19, 16)
	ch_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_characters_pressed.emit()
	)
	bottom_row.add_child(ch_btn)

	var hm_btn := Button.new()
	hm_btn.text = "HOME"
	hm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hm_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(hm_btn, Color(0.14, 0.16, 0.22), Color(0.66, 0.70, 0.78), Color(0.94, 0.96, 1.0), 19, 16)
	hm_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	bottom_row.add_child(hm_btn)

func _hide_all_pages() -> void:
	page_home.visible = false
	page_characters.visible = false
	page_settings.visible = false
	page_playing.visible = false
	page_pause.visible = false
	page_gameover.visible = false

func set_world_ready(ready: bool, pct: int, status_text: String) -> void:
	_world_ready = ready
	_load_pct = clampi(pct, 0, 100)
	if is_instance_valid(home_status_label):
		home_status_label.text = status_text
	if is_instance_valid(home_load_bar):
		home_load_bar.value = float(_load_pct)
		home_load_bar.visible = not ready
	if is_instance_valid(home_play_btn):
		home_play_btn.disabled = not ready
		home_play_btn.text = "PLAY RUN" if ready else ("LOADING 3D WORLD... %d%%" % _load_pct)
	if is_instance_valid(char_play_btn):
		char_play_btn.disabled = not ready
		char_play_btn.text = ("PLAY AS " + _selected_char_name.to_upper()) if ready else ("LOADING... %d%%" % _load_pct)

func configure_catalog(catalog: Array[Dictionary], active_id: String) -> void:
	_char_catalog = catalog
	_selected_char_id = active_id
	_refresh_character_buttons()

func configure_settings(quality: int, difficulty: int, show_fps: bool, sound_on: bool = true, music_on: bool = true) -> void:
	_quality_mode = quality
	_diff_mode = difficulty
	_show_fps = show_fps
	_sound_on = sound_on
	_music_on = music_on
	_refresh_settings_buttons()

func _refresh_character_buttons() -> void:
	for entry: Dictionary in _char_catalog:
		var cid: String = String(entry["id"])
		var cname: String = String(entry["name"])
		var ctitle: String = String(entry["title"])
		var avail: bool = bool(entry["available"])
		var is_sel: bool = (cid == _selected_char_id)
		if _char_buttons.has(cid):
			var btn: Button = _char_buttons[cid]
			var tag: String = "READY" if avail else "CLASSIC"
			btn.text = "%s\n%s" % [cname, ("★ ACTIVE" if is_sel else tag)]
			if is_sel:
				_style_button(btn, Color(0.24, 0.18, 0.06), Color(1.0, 0.80, 0.22), Color(1.0, 0.92, 0.56), 18, 16)
			else:
				_style_button(btn, Color(0.09, 0.12, 0.18), Color(0.36, 0.44, 0.56), Color(0.88, 0.92, 0.98), 17, 16)
		if is_sel:
			_selected_char_name = cname
			char_title_label.text = cname
			char_sub_label.text = "%s • %s" % [ctitle, ("3D Rigged Model" if avail else "Standard Runner")]
			char_play_btn.text = ("PLAY AS " + cname.to_upper()) if _world_ready else ("LOADING... %d%%" % _load_pct)

func _refresh_settings_buttons() -> void:
	for i: int in range(_quality_btns.size()):
		if i == _quality_mode:
			_style_button(_quality_btns[i], Color(0.12, 0.34, 0.26), Color(0.22, 0.92, 0.64), Color(0.95, 1.0, 0.97), 16, 14)
		else:
			_style_button(_quality_btns[i], Color(0.10, 0.13, 0.19), Color(0.36, 0.42, 0.52), Color(0.84, 0.88, 0.94), 15, 14)
	for i: int in range(_diff_btns.size()):
		if i == _diff_mode:
			_style_button(_diff_btns[i], Color(0.32, 0.20, 0.06), Color(1.0, 0.78, 0.22), Color(1.0, 0.95, 0.78), 16, 14)
		else:
			_style_button(_diff_btns[i], Color(0.10, 0.13, 0.19), Color(0.36, 0.42, 0.52), Color(0.84, 0.88, 0.94), 15, 14)

	_sound_btn.text = "SFX: " + ("ON" if _sound_on else "OFF")
	if _sound_on:
		_style_button(_sound_btn, Color(0.12, 0.34, 0.26), Color(0.22, 0.92, 0.64), Color(0.95, 1.0, 0.97), 17, 14)
	else:
		_style_button(_sound_btn, Color(0.11, 0.13, 0.18), Color(0.42, 0.46, 0.54), Color(0.82, 0.86, 0.92), 17, 14)

	_music_btn.text = "MUSIC: " + ("ON" if _music_on else "OFF")
	if _music_on:
		_style_button(_music_btn, Color(0.12, 0.34, 0.26), Color(0.22, 0.92, 0.64), Color(0.95, 1.0, 0.97), 17, 14)
	else:
		_style_button(_music_btn, Color(0.11, 0.13, 0.18), Color(0.42, 0.46, 0.54), Color(0.82, 0.86, 0.92), 17, 14)

	_fps_btn.text = "LIVE FPS COUNTER: " + ("ON" if _show_fps else "OFF")
	if _show_fps:
		_style_button(_fps_btn, Color(0.09, 0.24, 0.30), Color(0.20, 0.84, 0.94), Color(0.94, 0.98, 1.0), 17, 14)
	else:
		_style_button(_fps_btn, Color(0.11, 0.13, 0.18), Color(0.42, 0.46, 0.54), Color(0.82, 0.86, 0.92), 17, 14)
	if is_instance_valid(play_fps_label) and play_fps_label.get_parent() is Control:
		(play_fps_label.get_parent() as Control).visible = _show_fps

func show_home(best: int, total_coins: int, status_text: String) -> void:
	_hide_all_pages()
	page_home.visible = true
	home_best_label.text = "BEST %d" % best
	home_coins_label.text = "★ %d" % total_coins
	home_status_label.text = status_text

func update_home_status(status_text: String) -> void:
	if is_instance_valid(home_status_label):
		home_status_label.text = status_text

func show_characters(active_id: String) -> void:
	_hide_all_pages()
	_selected_char_id = active_id
	_refresh_character_buttons()
	page_characters.visible = true

func show_settings() -> void:
	_hide_all_pages()
	_refresh_settings_buttons()
	page_settings.visible = true

func show_playing() -> void:
	_hide_all_pages()
	_last_score = -1
	_last_dist = -1
	_last_coins = -1
	page_playing.visible = true
	if is_instance_valid(play_fps_label) and play_fps_label.get_parent() is Control:
		(play_fps_label.get_parent() as Control).visible = _show_fps

func show_pause() -> void:
	page_pause.visible = true

func hide_pause() -> void:
	page_pause.visible = false

func show_game_over(score: int, best: int, is_new_best: bool, dist: int, run_coins: int, total_coins: int) -> void:
	_hide_all_pages()
	page_gameover.visible = true
	if is_new_best:
		gameover_heading.text = "NEW RECORD!"
		gameover_heading.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22))
	else:
		gameover_heading.text = "RUN ENDED"
		gameover_heading.add_theme_color_override("font_color", Color(0.98, 0.42, 0.34))
	gameover_stats_label.text = "Score: %d  |  Best: %d\nDistance: %dm  |  Run Coins: ★ %d\nTotal Bank: ★ %d" % [score, best, dist, run_coins, total_coins]

func update_score(score: int, dist: int, coins: int, _speed: float) -> void:
	if score != _last_score or dist != _last_dist:
		_last_score = score
		_last_dist = dist
		play_score_label.text = "%d (%dm)" % [score, dist]
	if coins != _last_coins:
		_last_coins = coins
		play_coin_label.text = "★ %d" % coins

func update_telemetry(fps: float, _frame_ms: float, _draw_calls: int, _ram_mb: float) -> void:
	var fps_int: int = int(round(fps))
	if fps_int != _last_fps and is_instance_valid(play_fps_label):
		_last_fps = fps_int
		play_fps_label.text = "%d FPS" % fps_int
