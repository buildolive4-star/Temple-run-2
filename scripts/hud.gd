extends CanvasLayer

signal get_started_pressed
signal play_pressed
signal mode_selected_play(mode_id: int)
signal skip_intro_pressed
signal open_characters_pressed
signal open_dragon_pressed
signal open_upgrade_pressed
signal open_shop_pressed
signal open_profile_pressed
signal open_more_pressed
signal open_settings_pressed
signal back_to_home_pressed
signal character_selected(char_id: String)
signal character_animation_pressed(anim_name: String)
signal dragon_animation_pressed(anim_name: String)
signal dragon_fire_mode_pressed(mode: String)
signal dragon_pause_toggled
signal upgrade_hero_pressed(stat_key: String)
signal shop_buy_item(item_id: String, cost: int, currency: String)
signal claim_daily_reward
signal buy_currency_pressed
signal quality_changed(mode: int)
signal difficulty_changed(mode: int)
signal fps_toggled(show_fps: bool)
signal sound_toggled(enabled: bool)
signal music_toggled(enabled: bool)
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal revive_accepted
signal revive_declined

# Page containers
var page_welcome: Control
var page_loading: Control
var page_home: Control
var page_mode_select: Control
var page_characters: Control
var page_dragon: Control
var page_upgrade: Control
var page_shop: Control
var page_profile: Control
var page_more: Control
var page_settings: Control
var page_intro: Control
var page_playing: Control
var page_pause: Control
var page_revive: Control
var page_gameover: Control

# Shared branding textures
var tex_logo: Texture2D
var tex_welcome: Texture2D

# Welcome & Loading widgets
var welcome_start_btn: Button
var welcome_load_bar: ProgressBar
var welcome_status_label: Label
var load_bar: ProgressBar
var load_pct_label: Label
var load_status_label: Label

# Home widgets
var home_coins_label: Label
var home_diamonds_label: Label
var home_best_label: Label
var home_status_label: Label
var home_play_btn: Button
var home_anim_bar: PanelContainer
var home_anim_row: HBoxContainer
var _world_ready: bool = false
var _load_pct: int = 0

# Mode select widgets
var _mode_cards: Array[Button] = []
var _mode_diff_btns: Array[Button] = []
var _selected_mode_id: int = 0
var mode_coins_label: Label
var mode_diamonds_label: Label

# Character select widgets (Hero Boy = Main Stunt Hero + Soldier + Fantasy Hero + Explorer!)
var char_name_label: Label
var char_sub_label: Label
var char_coins_label: Label
var char_diamonds_label: Label
var char_anim_bar: PanelContainer
var char_anim_row: HBoxContainer
var _char_buttons: Dictionary = {}
var _char_catalog: Array[Dictionary] = []
var _char_order: Array[String] = ["hero_boy", "soldier", "fantasy_warrior", "explorer"]
var _selected_char_id: String = "hero_boy"
var _anim_catalog: Array[Dictionary] = []
var _active_anim_name: String = "run"
var _anim_buttons_home: Dictionary = {}
var _anim_buttons_char: Dictionary = {}
var _cached_hero_anim_sig: String = ""
var _styled_hero_anim: String = ""
var _btn_style_cache: Dictionary = {}

# Dedicated Dragon Showcase widgets (Completely separate from Character!)
var dragon_coins_label: Label
var dragon_diamonds_label: Label
var dragon_status_label: Label
var dragon_anim_bar: PanelContainer
var dragon_anim_row: HBoxContainer
var _dragon_anim_catalog: Array[Dictionary] = []
var _dragon_active_anim: String = "Hover"
var _dragon_fire_mode: String = "auto"
var _dragon_paused: bool = false
var _dragon_buttons: Dictionary = {}
var _dragon_fire_btns: Dictionary = {}
var _dragon_pause_btn: Button
var _styled_dragon_anim: String = ""
var _styled_dragon_fire: String = ""
var _styled_dragon_pause: int = -1

# Upgrade widgets
var upg_coins_label: Label
var upg_hero_label: Label
var upg_level_label: Label
var upg_health_bar: ProgressBar
var upg_speed_bar: ProgressBar
var upg_defense_bar: ProgressBar
var upg_health_lbl: Label
var upg_speed_lbl: Label
var upg_defense_lbl: Label

# Shop widgets
var shop_coins_label: Label
var shop_diamonds_label: Label
var _shop_tab_btns: Array[Button] = []
var _shop_grid: GridContainer
var _shop_active_tab: int = 0
var _shop_owned: Dictionary = {}
var _shop_eq_skin: String = "skin_classic"
var _shop_eq_weapon: String = "weapon_none"
var _shop_eq_char: String = "hero_boy"

# Profile & Leaderboard widgets
var prof_name_label: Label
var prof_level_label: Label
var prof_xp_bar: ProgressBar
var prof_stats_label: Label
var prof_lb_box: VBoxContainer

# More dashboard widgets
var more_daily_btn: Button
var more_missions_lbl: Label
var more_achieve_lbl: Label

# Settings widgets
var _quality_btns: Array[Button] = []
var _diff_btns: Array[Button] = []
var _fps_btn: Button
var _sound_btn: Button
var _music_btn: Button
var _quality_mode: int = 1
var _diff_mode: int = 1
var _show_fps: bool = false
var _sound_on: bool = true
var _music_on: bool = true

# Intro (Jungle Tour) & Playing HUD widgets
var intro_title_label: Label
var intro_sub_label: Label
var play_score_label: Label
var play_coin_label: Label
var play_fps_label: Label
var play_shield_pill: PanelContainer
var play_shield_label: Label
var play_magnet_pill: PanelContainer
var play_magnet_label: Label
var play_boost_pill: PanelContainer
var play_boost_label: Label
var play_mult_pill: PanelContainer
var play_mult_label: Label
var play_revive_pill: PanelContainer
var play_revive_label: Label
var hazard_panel: PanelContainer
var hazard_label: Label
var _hazard_timer: float = 0.0
var _last_score: int = -1
var _last_dist: int = -1
var _last_coins: int = -1
var _last_fps: int = -1

# Revive & Game Over widgets
var revive_sub_label: Label
var revive_desc_label: Label
var gameover_heading: Label
var gameover_stats_label: Label

# Toast banner
var toast_panel: PanelContainer
var toast_label: Label
var _toast_timer: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://assets/textures/game_logo.png"):
		var r1: Resource = load("res://assets/textures/game_logo.png")
		if r1 is Texture2D:
			tex_logo = r1 as Texture2D
	if ResourceLoader.exists("res://assets/textures/welcome_bg.png"):
		var r2: Resource = load("res://assets/textures/welcome_bg.png")
		if r2 is Texture2D:
			tex_welcome = r2 as Texture2D
	_build_all_pages()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and is_instance_valid(toast_panel):
			toast_panel.visible = false
	if _hazard_timer > 0.0:
		_hazard_timer -= delta
		if _hazard_timer <= 0.0 and is_instance_valid(hazard_panel):
			hazard_panel.visible = false

func _make_style(bg: Color, border: Color, radius: int = 18, border_w: int = 2, pad: int = 14, shadow: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w + (4 if shadow else 0)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
	return sb

func _get_cached_btn_style(key: String, bg: Color, border: Color, text_col: Color, font_px: int, radius: int, pad: int, shadow: bool) -> Dictionary:
	if _btn_style_cache.has(key):
		return _btn_style_cache[key] as Dictionary
	var st: Dictionary = {
		"font_px": font_px,
		"text_col": text_col,
		"normal": _make_style(bg, border, radius, 2, pad, shadow),
		"hover": _make_style(bg.lightened(0.12), border.lightened(0.14), radius, 2, pad, shadow),
		"pressed": _make_style(bg.darkened(0.14), border, radius, 2, pad, false),
		"focus": _make_style(bg, border, radius, 2, pad, shadow)
	}
	_btn_style_cache[key] = st
	return st

func _apply_cached_btn_style(btn: Button, st: Dictionary) -> void:
	if not is_instance_valid(btn):
		return
	var text_col: Color = st["text_col"]
	btn.add_theme_font_size_override("font_size", int(st["font_px"]))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_stylebox_override("normal", st["normal"])
	btn.add_theme_stylebox_override("hover", st["hover"])
	btn.add_theme_stylebox_override("pressed", st["pressed"])
	btn.add_theme_stylebox_override("focus", st["focus"])

func _style_button(btn: Button, bg: Color, border: Color, text_col: Color, font_px: int = 22, radius: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", font_px)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.74, 0.80, 0.88))
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, radius, 2, 10, true))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), border.lightened(0.14), radius, 2, 10, true))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.14), border, radius, 2, 10, false))
	btn.add_theme_stylebox_override("focus", _make_style(bg, border, radius, 2, 10, true))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.14, 0.17, 0.24, 0.92), Color(0.36, 0.44, 0.56, 0.70), radius, 2, 10, false))

func _make_label(txt: String, px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = true) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl

func _make_badge_chip(txt: String, bg: Color, border: Color, fg: Color, min_w: float = 34.0, h: float = 28.0, px: int = 13) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, h)
	p.add_theme_stylebox_override("panel", _make_style(bg, border, 10, 1, 4, false))
	p.add_child(_make_label(txt, px, fg, HORIZONTAL_ALIGNMENT_CENTER, false))
	return p

func _make_pill(text_val: String, col: Color, px: int = 18, min_w: float = 0.0, bg: Color = Color(0.05, 0.08, 0.16, 0.88), border: Color = Color(0.96, 0.78, 0.24, 0.82)) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(min_w, 46.0)
	panel.add_theme_stylebox_override("panel", _make_style(bg, border, 15, 2, 7, false))
	var lbl: Label = _make_label(text_val, px, col, HORIZONTAL_ALIGNMENT_CENTER, false)
	panel.add_child(lbl)
	return {"panel": panel, "label": lbl}

func _make_currency_bar() -> Dictionary:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)

	var c_pill: Dictionary = _make_pill("★ 1250", Color(1.0, 0.86, 0.24), 17, 104.0, Color(0.12, 0.09, 0.03, 0.92), Color(1.0, 0.82, 0.22))
	box.add_child(c_pill["panel"])

	var d_pill: Dictionary = _make_pill("♦ 50", Color(0.38, 0.92, 1.0), 17, 80.0, Color(0.04, 0.12, 0.22, 0.92), Color(0.32, 0.86, 1.0))
	box.add_child(d_pill["panel"])

	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(46, 46)
	_style_button(plus_btn, Color(0.12, 0.74, 0.28), Color(0.56, 1.0, 0.58), Color.WHITE, 23, 14)
	plus_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		buy_currency_pressed.emit()
	)
	box.add_child(plus_btn)
	return {"box": box, "coins": c_pill["label"], "diamonds": d_pill["label"]}

func _make_progress_bar(fill_col: Color, height_px: float = 18.0) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 10.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height_px)
	pb.add_theme_stylebox_override("background", _make_style(Color(0.06, 0.09, 0.16), Color(0.34, 0.44, 0.60), 10, 1, 2, false))
	pb.add_theme_stylebox_override("fill", _make_style(fill_col, fill_col.lightened(0.28), 8, 0, 0, false))
	return pb

func _build_all_pages() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_welcome_page(root)
	_build_loading_page(root)
	_build_home_page(root)
	_build_mode_select_page(root)
	_build_characters_page(root)
	_build_dragon_page(root)
	_build_upgrade_page(root)
	_build_shop_page(root)
	_build_profile_page(root)
	_build_more_page(root)
	_build_settings_page(root)
	_build_intro_page(root)
	_build_playing_hud(root)
	_build_pause_page(root)
	_build_revive_page(root)
	_build_gameover_page(root)
	_build_toast(root)
	_hide_all_pages()

func _build_toast(parent: Control) -> void:
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_panel.offset_left = 44
	toast_panel.offset_right = -44
	toast_panel.offset_top = 152
	toast_panel.offset_bottom = 204
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.12, 0.22, 0.96), Color(1.0, 0.84, 0.22), 18, 2, 10, true))
	toast_label = _make_label("", 18, Color(1.0, 0.94, 0.52), HORIZONTAL_ALIGNMENT_CENTER, false)
	toast_panel.add_child(toast_label)
	parent.add_child(toast_panel)

func show_toast(msg: String) -> void:
	if is_instance_valid(toast_panel) and is_instance_valid(toast_label):
		toast_label.text = msg
		toast_panel.visible = true
		_toast_timer = 2.2

# ---------------------------------------------------------------------------
# 1. WELCOME PAGE (User's Welcome Artwork + Glossy GET STARTED CTA)
# ---------------------------------------------------------------------------
func _build_welcome_page(parent: Control) -> void:
	page_welcome = Control.new()
	page_welcome.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_welcome)

	if tex_welcome != null:
		var bg := TextureRect.new()
		bg.texture = tex_welcome
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		page_welcome.add_child(bg)
	else:
		var cr := ColorRect.new()
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		cr.color = Color(0.07, 0.12, 0.22)
		page_welcome.add_child(cr)

	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 24
	dock.offset_right = -24
	dock.offset_top = -248
	dock.offset_bottom = -36
	dock.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.07, 0.15, 0.90), Color(1.0, 0.82, 0.24, 0.94), 26, 3, 18, true))
	page_welcome.add_child(dock)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dock.add_child(v)

	welcome_start_btn = Button.new()
	welcome_start_btn.text = "⏳  LOADING GAME... 0%"
	welcome_start_btn.custom_minimum_size = Vector2(0, 74)
	_style_button(welcome_start_btn, Color(0.14, 0.44, 0.86), Color(0.54, 0.88, 1.0), Color.WHITE, 25, 20)
	welcome_start_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		get_started_pressed.emit()
	)
	v.add_child(welcome_start_btn)

	welcome_load_bar = _make_progress_bar(Color(0.16, 0.88, 0.40), 16.0)
	welcome_load_bar.value = 8.0
	v.add_child(welcome_load_bar)

	welcome_status_label = _make_label("Preparing 3D Hero, World & Music • Please Wait...", 14, Color(1.0, 0.92, 0.64), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(welcome_status_label)

# ---------------------------------------------------------------------------
# 2. LOADING SCREEN (Preloads ALL 3D GLB Models 0% -> 100%)
# ---------------------------------------------------------------------------
func _build_loading_page(parent: Control) -> void:
	page_loading = Control.new()
	page_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_loading)

	if tex_welcome != null:
		var bg := TextureRect.new()
		bg.texture = tex_welcome
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(0.42, 0.46, 0.58, 1.0)
		page_loading.add_child(bg)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -310
	card.offset_right = 310
	card.offset_top = -274
	card.offset_bottom = 274
	card.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.94), Color(1.0, 0.82, 0.24), 28, 3, 24, true))
	page_loading.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	card.add_child(v)

	if tex_logo != null:
		var logo_box := CenterContainer.new()
		var logo_frame := PanelContainer.new()
		logo_frame.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.10, 0.04), Color(1.0, 0.82, 0.24), 24, 3, 6, true))
		var logo_rect := TextureRect.new()
		logo_rect.texture = tex_logo
		logo_rect.custom_minimum_size = Vector2(142, 142)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		logo_frame.add_child(logo_rect)
		logo_box.add_child(logo_frame)
		v.add_child(logo_box)

	v.add_child(_make_label("INSTA RUN ADVENTURE", 30, Color(1.0, 0.84, 0.24), HORIZONTAL_ALIGNMENT_CENTER))
	load_status_label = _make_label("Preparing 3D Temple Models...", 17, Color(0.86, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(load_status_label)

	load_bar = _make_progress_bar(Color(0.16, 0.86, 0.36), 24.0)
	v.add_child(load_bar)

	load_pct_label = _make_label("⏳ LOADING... 0%", 22, Color(1.0, 0.90, 0.44), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(load_pct_label)

	var tip_box := PanelContainer.new()
	tip_box.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.13, 0.24, 0.92), Color(0.28, 0.86, 1.0, 0.72), 16, 1, 10, false))
	tip_box.add_child(_make_label("★ TIP: Grab Glowing Stickers for Speed, 2X Coins, Shield & Rare Diamond Revival!", 14, Color(0.86, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(tip_box)

# ---------------------------------------------------------------------------
# 3. AAA 3D HOME SCREEN (Logo, Currencies, Live 3D Hero, 4 Glossy Buttons)
# ---------------------------------------------------------------------------
func _build_home_page(parent: Control) -> void:
	page_home = Control.new()
	page_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_home)

	# Top Bar: Logo + Title Left, Currency Dashboard Right
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14
	top_bar.offset_top = 42
	top_bar.offset_right = -14
	top_bar.offset_bottom = 116
	top_bar.add_theme_constant_override("separation", 8)
	page_home.add_child(top_bar)

	var brand_box := HBoxContainer.new()
	brand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_box.add_theme_constant_override("separation", 8)
	if tex_logo != null:
		var logo_holder := PanelContainer.new()
		logo_holder.custom_minimum_size = Vector2(64, 64)
		logo_holder.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.09, 0.04), Color(1.0, 0.82, 0.22), 16, 2, 3, true))
		var lr := TextureRect.new()
		lr.texture = tex_logo
		lr.custom_minimum_size = Vector2(56, 56)
		lr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		logo_holder.add_child(lr)
		brand_box.add_child(logo_holder)
	var title_v := VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 0)
	title_v.add_child(_make_label("INSTA RUN", 24, Color(1.0, 0.84, 0.22), HORIZONTAL_ALIGNMENT_LEFT, false))
	title_v.add_child(_make_label("ADVENTURE", 15, Color(0.96, 0.94, 0.84), HORIZONTAL_ALIGNMENT_LEFT, false))
	brand_box.add_child(title_v)
	top_bar.add_child(brand_box)

	var curr: Dictionary = _make_currency_bar()
	home_coins_label = curr["coins"]
	home_diamonds_label = curr["diamonds"]
	top_bar.add_child(curr["box"])

	# Compact Best Score pill tucked cleanly top-left (no crowded full-width status bar!)
	var best_p: Dictionary = _make_pill("★ BEST 0", Color(1.0, 0.88, 0.30), 15, 132.0)
	home_best_label = best_p["label"]
	var best_panel: Control = best_p["panel"]
	best_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	best_panel.offset_left = 16
	best_panel.offset_top = 118
	best_panel.offset_right = 162
	best_panel.offset_bottom = 158
	page_home.add_child(best_panel)

	home_status_label = _make_label("", 12, Color(0.36, 0.96, 0.82))
	home_status_label.visible = false
	page_home.add_child(home_status_label)

	# Sleek Right-Side 4 Glossy Buttons (leaves wide clear view of the 3D Hero & Temple!)
	var right_menu := VBoxContainer.new()
	right_menu.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right_menu.offset_left = -212
	right_menu.offset_right = -14
	right_menu.offset_top = -112
	right_menu.offset_bottom = 196
	right_menu.add_theme_constant_override("separation", 11)
	page_home.add_child(right_menu)

	home_play_btn = Button.new()
	home_play_btn.text = "▶  PLAY"
	home_play_btn.custom_minimum_size = Vector2(198, 66)
	_style_button(home_play_btn, Color(0.12, 0.74, 0.26), Color(0.64, 1.0, 0.56), Color.WHITE, 24, 18)
	home_play_btn.pressed.connect(func() -> void:
		if not _world_ready:
			return
		AudioManager.play_click()
		play_pressed.emit()
	)
	right_menu.add_child(home_play_btn)

	var shop_btn := Button.new()
	shop_btn.text = "★  SHOP"
	shop_btn.custom_minimum_size = Vector2(198, 56)
	_style_button(shop_btn, Color(0.94, 0.48, 0.08), Color(1.0, 0.84, 0.36), Color.WHITE, 20, 16)
	shop_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_shop_pressed.emit()
	)
	right_menu.add_child(shop_btn)

	var set_btn := Button.new()
	set_btn.text = "≡  SETTINGS"
	set_btn.custom_minimum_size = Vector2(198, 56)
	_style_button(set_btn, Color(0.50, 0.22, 0.84), Color(0.84, 0.64, 1.0), Color.WHITE, 19, 16)
	set_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_settings_pressed.emit()
	)
	right_menu.add_child(set_btn)

	var more_btn := Button.new()
	more_btn.text = "❖  MORE"
	more_btn.custom_minimum_size = Vector2(198, 56)
	_style_button(more_btn, Color(0.12, 0.48, 0.90), Color(0.56, 0.88, 1.0), Color.WHITE, 20, 16)
	more_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_more_pressed.emit()
	)
	right_menu.add_child(more_btn)

	# Scrollable Animation Action Bar directly below the 3D Hero on Home Screen (Hero ONLY!)
	home_anim_bar = _make_anim_strip_panel(true)
	home_anim_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	home_anim_bar.offset_left = 16
	home_anim_bar.offset_right = -16
	home_anim_bar.offset_top = -172
	home_anim_bar.offset_bottom = -114
	home_anim_bar.visible = false
	page_home.add_child(home_anim_bar)

	# Bottom Quick-Navigation Bar (HEROES | DRAGON | UPGRADE | PROFILE)
	var bottom_dock := PanelContainer.new()
	bottom_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_dock.offset_left = 14
	bottom_dock.offset_right = -14
	bottom_dock.offset_top = -106
	bottom_dock.offset_bottom = -26
	bottom_dock.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.90), Color(1.0, 0.80, 0.22, 0.82), 22, 2, 10, true))
	page_home.add_child(bottom_dock)

	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 6)
	bottom_dock.add_child(b_row)

	var hero_btn := Button.new()
	hero_btn.text = "★ HEROES"
	hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(hero_btn, Color(0.10, 0.30, 0.46), Color(0.38, 0.88, 1.0), Color.WHITE, 15, 14)
	hero_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_characters_pressed.emit()
	)
	b_row.add_child(hero_btn)

	var dragon_btn := Button.new()
	dragon_btn.text = "🐉 DRAGON"
	dragon_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dragon_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(dragon_btn, Color(0.56, 0.18, 0.06), Color(1.0, 0.58, 0.18), Color(1.0, 0.94, 0.78), 15, 14)
	dragon_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_dragon_pressed.emit()
	)
	b_row.add_child(dragon_btn)

	var upg_btn := Button.new()
	upg_btn.text = "▲ UPGRADE"
	upg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upg_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(upg_btn, Color(0.14, 0.40, 0.18), Color(0.48, 0.98, 0.50), Color.WHITE, 15, 14)
	upg_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_upgrade_pressed.emit()
	)
	b_row.add_child(upg_btn)

	var prof_btn := Button.new()
	prof_btn.text = "♦ PROFILE"
	prof_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prof_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(prof_btn, Color(0.40, 0.26, 0.06), Color(1.0, 0.84, 0.28), Color.WHITE, 15, 14)
	prof_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_profile_pressed.emit()
	)
	b_row.add_child(prof_btn)

# ---------------------------------------------------------------------------
# 4. GAME MODE SELECTION SCREEN (Temple Run / Jungle Run / Sky Run)
# ---------------------------------------------------------------------------
func _build_mode_select_page(parent: Control) -> void:
	page_mode_select = Control.new()
	page_mode_select.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_mode_select)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.11, 0.72)
	page_mode_select.add_child(dim)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 44
	top.offset_right = -16
	top.offset_bottom = 98
	top.add_theme_constant_override("separation", 10)
	page_mode_select.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "◀ BACK"
	back_btn.custom_minimum_size = Vector2(108, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 17, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var curr: Dictionary = _make_currency_bar()
	mode_coins_label = curr["coins"]
	mode_diamonds_label = curr["diamonds"]
	top.add_child(curr["box"])

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -326
	panel.offset_right = 326
	panel.offset_top = -432
	panel.offset_bottom = 442
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.92), Color(0.42, 0.86, 1.0, 0.88), 26, 2, 16, true))
	page_mode_select.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	box.add_child(_make_label("SELECT ADVENTURE MODE", 28, Color(1.0, 0.86, 0.24), HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_make_label("Choose World & Difficulty (Easy / Medium / Hard)", 14, Color(0.84, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER))

	var modes: Array[Dictionary] = [
		{"id": 0, "title": "★  TEMPLE RUN", "desc": "Golden Sunrise • Sacred Mandirs • Demon Gates", "bg": Color(0.30, 0.20, 0.05, 0.95), "border": Color(1.0, 0.82, 0.22)},
		{"id": 1, "title": "♦  JUNGLE RUN", "desc": "Lush Emerald Forest • Ancient Trees & Bamboo", "bg": Color(0.06, 0.28, 0.14, 0.95), "border": Color(0.28, 0.96, 0.46)},
		{"id": 2, "title": "⚡  SKY RUN", "desc": "Radiant Celestial Horizon • Bright Azure Path", "bg": Color(0.06, 0.22, 0.40, 0.95), "border": Color(0.34, 0.86, 1.0)},
		{"id": 3, "title": "❄  ICE KINGDOM  [NEW]", "desc": "Snowy Peaks • Ice Bridge, Crystals & Ice Dragons", "bg": Color(0.08, 0.28, 0.56, 0.96), "border": Color(0.46, 0.94, 1.0)}
	]
	_mode_cards.clear()
	for m: Dictionary in modes:
		var mid: int = int(m["id"])
		var card_btn := Button.new()
		card_btn.text = "%s\n%s" % [String(m["title"]), String(m["desc"])]
		card_btn.custom_minimum_size = Vector2(0, 86)
		_style_button(card_btn, m["bg"], m["border"], Color.WHITE, 18, 16)
		card_btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_selected_mode_id = mid
			_refresh_mode_cards()
		)
		box.add_child(card_btn)
		_mode_cards.append(card_btn)

	box.add_child(_make_label("DIFFICULTY LEVEL", 15, Color(1.0, 0.90, 0.48), HORIZONTAL_ALIGNMENT_CENTER))
	var md_row := HBoxContainer.new()
	md_row.add_theme_constant_override("separation", 10)
	box.add_child(md_row)
	_mode_diff_btns.clear()
	var md_labels: Array[String] = ["EASY\nCalm", "MEDIUM\nBalanced", "HARD\n+60% Score"]
	for di: int in range(3):
		var mdb := Button.new()
		mdb.text = md_labels[di]
		mdb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mdb.custom_minimum_size = Vector2(0, 54)
		var d_idx: int = di
		mdb.pressed.connect(func() -> void:
			AudioManager.play_click()
			_diff_mode = d_idx
			_refresh_settings_buttons()
			difficulty_changed.emit(d_idx)
		)
		md_row.add_child(mdb)
		_mode_diff_btns.append(mdb)

	var play_mode_btn := Button.new()
	play_mode_btn.text = "▶  START TOUR & PLAY"
	play_mode_btn.custom_minimum_size = Vector2(0, 66)
	_style_button(play_mode_btn, Color(0.12, 0.74, 0.26), Color(0.64, 1.0, 0.56), Color.WHITE, 23, 18)
	play_mode_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		mode_selected_play.emit(_selected_mode_id)
	)
	box.add_child(play_mode_btn)

func _refresh_mode_cards() -> void:
	var colors: Array[Array] = [
		[Color(0.30, 0.20, 0.05, 0.95), Color(1.0, 0.82, 0.22)],
		[Color(0.06, 0.28, 0.14, 0.95), Color(0.28, 0.96, 0.46)],
		[Color(0.06, 0.22, 0.40, 0.95), Color(0.34, 0.86, 1.0)],
		[Color(0.08, 0.28, 0.56, 0.96), Color(0.46, 0.94, 1.0)]
	]
	for i: int in range(_mode_cards.size()):
		var bg: Color = colors[i][0]
		var bd: Color = colors[i][1]
		if i == _selected_mode_id:
			_style_button(_mode_cards[i], bg.lightened(0.14), Color(1.0, 0.94, 0.44), Color(1.0, 0.98, 0.82), 19, 16)
		else:
			_style_button(_mode_cards[i], bg.darkened(0.20), bd.darkened(0.25), Color(0.84, 0.90, 0.96), 17, 16)

# ---------------------------------------------------------------------------
# 5. 3D CHARACTER SELECTION SCREEN (Explorer & Soldier ONLY — No Fox Hero!)
# ---------------------------------------------------------------------------
func _build_characters_page(parent: Control) -> void:
	page_characters = Control.new()
	page_characters.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_characters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_characters)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 44
	top.offset_right = -16
	top.offset_bottom = 98
	top.add_theme_constant_override("separation", 10)
	page_characters.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "◀ HOME"
	back_btn.custom_minimum_size = Vector2(108, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 17, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var curr: Dictionary = _make_currency_bar()
	char_coins_label = curr["coins"]
	char_diamonds_label = curr["diamonds"]
	top.add_child(curr["box"])

	# Large Yellow Left & Right Navigation Arrows
	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	prev_btn.offset_left = 16
	prev_btn.offset_right = 88
	prev_btn.offset_top = -170
	prev_btn.offset_bottom = -90
	_style_button(prev_btn, Color(0.96, 0.76, 0.10), Color(1.0, 0.94, 0.56), Color(0.12, 0.08, 0.02), 34, 22)
	prev_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_cycle_character(-1)
	)
	page_characters.add_child(prev_btn)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	next_btn.offset_left = -88
	next_btn.offset_right = -16
	next_btn.offset_top = -170
	next_btn.offset_bottom = -90
	_style_button(next_btn, Color(0.96, 0.76, 0.10), Color(1.0, 0.94, 0.56), Color(0.12, 0.08, 0.02), 34, 22)
	next_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_cycle_character(1)
	)
	page_characters.add_child(next_btn)

	# Scrollable Animation Action Bar directly below the 3D Hero on Pedestal (Character ONLY!)
	char_anim_bar = _make_anim_strip_panel(false)
	char_anim_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	char_anim_bar.offset_left = 18
	char_anim_bar.offset_right = -18
	char_anim_bar.offset_top = -372
	char_anim_bar.offset_bottom = -314
	char_anim_bar.visible = false
	page_characters.add_child(char_anim_bar)

	# Bottom Hero Nameplate + 4 Sleek Hero Cards + Upgrade & Play
	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 18
	dock.offset_right = -18
	dock.offset_top = -308
	dock.offset_bottom = -26
	dock.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.92), Color(1.0, 0.80, 0.22), 26, 3, 16, true))
	page_characters.add_child(dock)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	dock.add_child(dv)

	char_name_label = _make_label("HERO BOY", 28, Color(1.0, 0.86, 0.28), HORIZONTAL_ALIGNMENT_CENTER)
	dv.add_child(char_name_label)
	char_sub_label = _make_label("Main Stunt Runner • 3D Rigged Model", 15, Color(0.86, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	dv.add_child(char_sub_label)

	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 6)
	dv.add_child(cards_row)

	for item: Dictionary in [
		{"id": "hero_boy", "label": "HERO BOY\nMain"},
		{"id": "soldier", "label": "SOLDIER\nHero"},
		{"id": "fantasy_warrior", "label": "FANTASY\nMythic"},
		{"id": "explorer", "label": "EXPLORER\nScout"}
	]:
		var cid: String = String(item["id"])
		var btn := Button.new()
		btn.text = String(item["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 76)
		_style_button(btn, Color(0.10, 0.14, 0.22), Color(0.45, 0.54, 0.68), Color.WHITE, 14, 15)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_selected_char_id = cid
			_refresh_character_buttons()
			character_selected.emit(cid)
		)
		cards_row.add_child(btn)
		_char_buttons[cid] = btn

	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 12)
	dv.add_child(acts)

	var upg_btn := Button.new()
	upg_btn.text = "▲ UPGRADE"
	upg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upg_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(upg_btn, Color(0.14, 0.52, 0.92), Color(0.56, 0.88, 1.0), Color.WHITE, 20, 16)
	upg_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_upgrade_pressed.emit()
	)
	acts.add_child(upg_btn)

	var play_btn := Button.new()
	play_btn.text = "▶ PLAY"
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(play_btn, Color(0.12, 0.74, 0.26), Color(0.62, 1.0, 0.56), Color.WHITE, 22, 16)
	play_btn.pressed.connect(func() -> void:
		if not _world_ready:
			return
		AudioManager.play_click()
		play_pressed.emit()
	)
	acts.add_child(play_btn)

func _make_anim_strip_panel(is_home: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.09, 0.18, 0.92), Color(0.38, 0.88, 1.0, 0.86), 18, 2, 6, true))
	var row_wrap := HBoxContainer.new()
	row_wrap.add_theme_constant_override("separation", 6)
	panel.add_child(row_wrap)

	row_wrap.add_child(_make_badge_chip("ACTIONS", Color(0.12, 0.24, 0.42), Color(0.42, 0.90, 1.0), Color(0.84, 0.96, 1.0), 74.0, 40.0, 11))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row_wrap.add_child(scroll)

	var btn_row := HBoxContainer.new()
	btn_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn_row.add_theme_constant_override("separation", 7)
	scroll.add_child(btn_row)

	if is_home:
		home_anim_row = btn_row
	else:
		char_anim_row = btn_row
	return panel

func _style_compact_button(btn: Button, bg: Color, border: Color, text_col: Color, font_px: int = 13, radius: int = 12) -> void:
	btn.add_theme_font_size_override("font_size", font_px)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, radius, 2, 5, false))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), border.lightened(0.14), radius, 2, 5, false))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.14), border, radius, 2, 5, false))
	btn.add_theme_stylebox_override("focus", _make_style(bg, border, radius, 2, 5, false))

# ---------------------------------------------------------------------------
# 5B. DEDICATED FIRE DRAGON SHOWCASE SCREEN (Solo Giant Dragon + 19 Anims!)
# ---------------------------------------------------------------------------
func _build_dragon_page(parent: Control) -> void:
	page_dragon = Control.new()
	page_dragon.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_dragon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_dragon)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 44
	top.offset_right = -16
	top.offset_bottom = 98
	top.add_theme_constant_override("separation", 8)
	page_dragon.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "◀ HOME"
	back_btn.custom_minimum_size = Vector2(108, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 17, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var curr: Dictionary = _make_currency_bar()
	dragon_coins_label = curr["coins"]
	dragon_diamonds_label = curr["diamonds"]
	top.add_child(curr["box"])

	var title_card := PanelContainer.new()
	title_card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_card.offset_left = 36
	title_card.offset_right = -36
	title_card.offset_top = 112
	title_card.offset_bottom = 178
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.07, 0.14, 0.86), Color(1.0, 0.48, 0.14, 0.92), 20, 2, 10, true))
	page_dragon.add_child(title_card)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	title_card.add_child(tv)
	tv.add_child(_make_label("🐉  FIRE DRAGON STUDIO", 22, Color(1.0, 0.72, 0.24), HORIZONTAL_ALIGNMENT_CENTER, false))
	dragon_status_label = _make_label("Animation: Hover • Fire: Auto", 14, Color(0.92, 0.94, 0.98), HORIZONTAL_ALIGNMENT_CENTER, false)
	tv.add_child(dragon_status_label)

	dragon_anim_bar = _make_dragon_panel()
	dragon_anim_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dragon_anim_bar.offset_left = 16
	dragon_anim_bar.offset_right = -16
	dragon_anim_bar.offset_top = -238
	dragon_anim_bar.offset_bottom = -26
	page_dragon.add_child(dragon_anim_bar)

func _make_dragon_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.07, 0.14, 0.94), Color(1.0, 0.48, 0.14, 0.92), 24, 3, 14, true))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	# Row 1: Fire mode controls (Auto / Hamesha ON / OFF) + Pause/Play
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 6)
	v.add_child(ctrl_row)

	ctrl_row.add_child(_make_label("Fire:", 15, Color(1.0, 0.86, 0.54), HORIZONTAL_ALIGNMENT_LEFT, false))

	_dragon_fire_btns.clear()
	for fspec: Array in [["auto", "🔥 Auto"], ["on", "Hamesha ON"], ["off", "OFF"]]:
		var fmode: String = String(fspec[0])
		var flbl: String = String(fspec[1])
		var fb := Button.new()
		fb.text = flbl
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0, 48)
		fb.pressed.connect(func() -> void:
			AudioManager.play_click()
			_dragon_fire_mode = fmode
			_refresh_dragon_controls_styles()
			dragon_fire_mode_pressed.emit(fmode)
		)
		ctrl_row.add_child(fb)
		_dragon_fire_btns[fmode] = fb

	_dragon_pause_btn = Button.new()
	_dragon_pause_btn.text = "⏸ Pause"
	_dragon_pause_btn.custom_minimum_size = Vector2(114, 48)
	_dragon_pause_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_dragon_paused = not _dragon_paused
		_refresh_dragon_controls_styles()
		dragon_pause_toggled.emit()
	)
	ctrl_row.add_child(_dragon_pause_btn)

	# Row 2: Scrollable all 19 Dragon Animations
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 56)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	dragon_anim_row = HBoxContainer.new()
	dragon_anim_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dragon_anim_row.add_theme_constant_override("separation", 8)
	scroll.add_child(dragon_anim_row)

	# Row 3: Quick actions (Back to Heroes / Play Run)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 10)
	v.add_child(acts)

	var heroes_btn := Button.new()
	heroes_btn.text = "★ HEROES"
	heroes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heroes_btn.custom_minimum_size = Vector2(0, 52)
	_style_button(heroes_btn, Color(0.14, 0.44, 0.86), Color(0.54, 0.88, 1.0), Color.WHITE, 18, 15)
	heroes_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_characters_pressed.emit()
	)
	acts.add_child(heroes_btn)

	var play_btn := Button.new()
	play_btn.text = "▶ PLAY"
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.custom_minimum_size = Vector2(0, 52)
	_style_button(play_btn, Color(0.12, 0.74, 0.26), Color(0.62, 1.0, 0.56), Color.WHITE, 20, 15)
	play_btn.pressed.connect(func() -> void:
		if not _world_ready:
			return
		AudioManager.play_click()
		play_pressed.emit()
	)
	acts.add_child(play_btn)

	return panel

func _cycle_character(step: int) -> void:
	var idx: int = _char_order.find(_selected_char_id)
	if idx == -1:
		idx = 0
	idx = (idx + step + _char_order.size()) % _char_order.size()
	_selected_char_id = _char_order[idx]
	_refresh_character_buttons()
	character_selected.emit(_selected_char_id)

# ---------------------------------------------------------------------------
# 6. CHARACTER UPGRADE SCREEN (Health ♥ / Speed ⚡ / Defense ♦ + 500 Coins)
# ---------------------------------------------------------------------------
func _build_upgrade_page(parent: Control) -> void:
	page_upgrade = Control.new()
	page_upgrade.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_upgrade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_upgrade)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 44
	top.offset_right = -16
	top.offset_bottom = 98
	top.add_theme_constant_override("separation", 10)
	page_upgrade.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "◀ BACK"
	back_btn.custom_minimum_size = Vector2(108, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 17, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var coin_p: Dictionary = _make_pill("★ 1250", Color(1.0, 0.86, 0.24), 19, 138.0, Color(0.12, 0.09, 0.03, 0.92), Color(1.0, 0.82, 0.22))
	upg_coins_label = coin_p["label"]
	top.add_child(coin_p["panel"])

	var dash := PanelContainer.new()
	dash.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dash.offset_left = 18
	dash.offset_right = -18
	dash.offset_top = -428
	dash.offset_bottom = -26
	dash.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.17, 0.94), Color(1.0, 0.80, 0.22), 26, 3, 20, true))
	page_upgrade.add_child(dash)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	dash.add_child(v)

	var hdr := HBoxContainer.new()
	upg_hero_label = _make_label("EXPLORER UPGRADE", 24, Color(1.0, 0.86, 0.26), HORIZONTAL_ALIGNMENT_LEFT)
	upg_hero_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(upg_hero_label)
	upg_level_label = _make_label("Lv. 1 -> Lv. 2", 18, Color(0.36, 0.96, 0.56), HORIZONTAL_ALIGNMENT_RIGHT, false)
	hdr.add_child(upg_level_label)
	v.add_child(hdr)

	var h_row := _make_stat_upgrade_row("♥  HEALTH (Score & 2X Duration)", Color(0.98, 0.34, 0.40), "health")
	upg_health_lbl = h_row["lvl"]
	upg_health_bar = h_row["bar"]
	v.add_child(h_row["box"])

	var s_row := _make_stat_upgrade_row("⚡  SPEED (Turbo & Magnet Power)", Color(1.0, 0.86, 0.22), "speed")
	upg_speed_lbl = s_row["lvl"]
	upg_speed_bar = s_row["bar"]
	v.add_child(s_row["box"])

	var d_row := _make_stat_upgrade_row("♦  DEFENSE (Shield Duration)", Color(0.32, 0.82, 1.0), "defense")
	upg_defense_lbl = d_row["lvl"]
	upg_defense_bar = d_row["bar"]
	v.add_child(d_row["box"])

	var main_upg_btn := Button.new()
	main_upg_btn.text = "▲  UPGRADE HERO  (★ 500 COINS)"
	main_upg_btn.custom_minimum_size = Vector2(0, 68)
	_style_button(main_upg_btn, Color(0.12, 0.74, 0.26), Color(0.64, 1.0, 0.56), Color.WHITE, 21, 18)
	main_upg_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		upgrade_hero_pressed.emit("auto")
	)
	v.add_child(main_upg_btn)

func _make_stat_upgrade_row(title: String, col: Color, stat_key: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	var t_lbl := _make_label(title, 16, col, HORIZONTAL_ALIGNMENT_LEFT, false)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(t_lbl)
	var lvl_lbl := _make_label("Lv. 1/10", 15, Color(0.92, 0.96, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, false)
	top_r.add_child(lvl_lbl)
	var plus_b := Button.new()
	plus_b.text = "+500"
	plus_b.custom_minimum_size = Vector2(74, 34)
	_style_button(plus_b, Color(0.12, 0.46, 0.24), Color(0.46, 0.98, 0.54), Color.WHITE, 14, 10)
	plus_b.pressed.connect(func() -> void:
		AudioManager.play_click()
		upgrade_hero_pressed.emit(stat_key)
	)
	top_r.add_child(plus_b)
	box.add_child(top_r)
	var bar := _make_progress_bar(Color(0.22, 0.88, 0.38), 16.0)
	box.add_child(bar)
	return {"box": box, "lvl": lvl_lbl, "bar": bar}

# ---------------------------------------------------------------------------
# 7. IN-GAME SHOP SCREEN (Heroes / Skins / Gear / Coins — Zero Fox Hero!)
# ---------------------------------------------------------------------------
func _build_shop_page(parent: Control) -> void:
	page_shop = Control.new()
	page_shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_shop)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.11, 0.80)
	page_shop.add_child(dim)

	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.offset_left = 18
	wrap.offset_top = 44
	wrap.offset_right = -18
	wrap.offset_bottom = -28
	wrap.add_theme_constant_override("separation", 14)
	page_shop.add_child(wrap)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var back_btn := Button.new()
	back_btn.text = "◀"
	back_btn.custom_minimum_size = Vector2(54, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 22, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)
	var ttl := _make_label("ADVENTURE SHOP", 25, Color(1.0, 0.86, 0.24), HORIZONTAL_ALIGNMENT_LEFT, false)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ttl)
	var curr: Dictionary = _make_currency_bar()
	shop_coins_label = curr["coins"]
	shop_diamonds_label = curr["diamonds"]
	top.add_child(curr["box"])
	wrap.add_child(top)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	var tabs: Array[String] = ["HEROES", "SKINS", "GEAR", "COINS"]
	_shop_tab_btns.clear()
	for ti: int in range(tabs.size()):
		var tb := Button.new()
		tb.text = tabs[ti]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 50)
		var tab_i: int = ti
		tb.pressed.connect(func() -> void:
			AudioManager.play_click()
			_shop_active_tab = tab_i
			_rebuild_shop_cards()
		)
		tab_row.add_child(tb)
		_shop_tab_btns.append(tb)
	wrap.add_child(tab_row)

	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.90), Color(1.0, 0.80, 0.22, 0.78), 24, 2, 16, true))
	wrap.add_child(grid_panel)

	_shop_grid = GridContainer.new()
	_shop_grid.columns = 2
	_shop_grid.add_theme_constant_override("h_separation", 14)
	_shop_grid.add_theme_constant_override("v_separation", 14)
	grid_panel.add_child(_shop_grid)

func _get_shop_items_for_tab(tab_idx: int) -> Array[Dictionary]:
	match tab_idx:
		0:
			return [
				{"id": "char_hero_boy", "tag": "MAIN", "name": "Hero Boy", "desc": "11-Anim Stunt Runner", "cost": 0, "curr": "coins"},
				{"id": "char_soldier", "tag": "HERO", "name": "Tactical Soldier", "desc": "Commando Runner", "cost": 0, "curr": "coins"},
				{"id": "char_fantasy_warrior", "tag": "NEW", "name": "Fantasy Hero", "desc": "Mythic 3D Warrior", "cost": 0, "curr": "coins"},
				{"id": "char_explorer", "tag": "HERO", "name": "Explorer Hero", "desc": "Classic Temple Adventurer", "cost": 0, "curr": "coins"}
			]
		1:
			return [
				{"id": "skin_classic", "tag": "STYLE", "name": "Adventure Leather", "desc": "Original Hero Jacket", "cost": 0, "curr": "coins"},
				{"id": "skin_temple_gold", "tag": "GOLD", "name": "Golden Temple Aura", "desc": "Radiant Relic Shine", "cost": 600, "curr": "coins"},
				{"id": "skin_jungle_jade", "tag": "JADE", "name": "Emerald Ranger", "desc": "Forest Spirit Style", "cost": 900, "curr": "coins"},
				{"id": "skin_sky_nova", "tag": "SKY", "name": "Sky Legend Aura", "desc": "Celestial Trail FX", "cost": 25, "curr": "diamonds"}
			]
		2:
			return [
				{"id": "weapon_none", "tag": "BASE", "name": "Standard Pack", "desc": "Balanced Adventure Gear", "cost": 0, "curr": "coins"},
				{"id": "weapon_shield_start", "tag": "SHIELD", "name": "Aegis Start Shield", "desc": "Begin Every Run w/ Shield", "cost": 750, "curr": "coins"},
				{"id": "weapon_magnet_start", "tag": "MAGNET", "name": "Golden Magnet Charm", "desc": "Begin Every Run w/ Magnet", "cost": 850, "curr": "coins"},
				{"id": "weapon_coin_boost", "tag": "2X", "name": "2X Relic Multiplier", "desc": "Double Coins Collected!", "cost": 30, "curr": "diamonds"}
			]
		_:
			return [
				{"id": "pack_free", "tag": "FREE", "name": "Adventure Gift", "desc": "+250 Coins & +10 Gems", "cost": 0, "curr": "free_bonus"},
				{"id": "pack_1000", "tag": "COINS", "name": "1,000 Gold Coins", "desc": "Exchange 15 Diamonds", "cost": 15, "curr": "coins_pack"},
				{"id": "pack_3000", "tag": "MEGA", "name": "3,000 Gold Coins", "desc": "Exchange 35 Diamonds", "cost": 35, "curr": "coins_pack"},
				{"id": "pack_vip", "tag": "BONUS", "name": "Hero Supply Box", "desc": "+250 Coins & +10 Gems", "cost": 0, "curr": "free_bonus"}
			]

func _rebuild_shop_cards() -> void:
	for ti: int in range(_shop_tab_btns.size()):
		if ti == _shop_active_tab:
			_style_button(_shop_tab_btns[ti], Color(0.96, 0.76, 0.12), Color(1.0, 0.94, 0.56), Color(0.10, 0.06, 0.02), 16, 14)
		else:
			_style_button(_shop_tab_btns[ti], Color(0.10, 0.14, 0.24), Color(0.36, 0.46, 0.62), Color(0.88, 0.92, 0.98), 15, 14)

	for ch: Node in _shop_grid.get_children():
		_shop_grid.remove_child(ch)
		ch.queue_free()

	for item: Dictionary in _get_shop_items_for_tab(_shop_active_tab):
		var iid: String = String(item["id"])
		var cost: int = int(item["cost"])
		var curr: String = String(item["curr"])
		var is_owned: bool = bool(_shop_owned.get(iid, false))
		var is_equipped: bool = (
			iid == _shop_eq_skin or iid == _shop_eq_weapon or iid == ("char_" + _shop_eq_char)
		)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var border_col: Color = Color(1.0, 0.86, 0.24) if is_equipped else Color(0.56, 0.64, 0.80, 0.65)
		card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.22, 0.95), border_col, 20, 2, 14, true))

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		var tag_center := CenterContainer.new()
		tag_center.add_child(_make_badge_chip(String(item["tag"]), Color(0.20, 0.16, 0.05), Color(1.0, 0.82, 0.24), Color(1.0, 0.92, 0.54), 76.0, 26.0, 12))
		cv.add_child(tag_center)

		cv.add_child(_make_label(String(item["name"]), 19, Color(1.0, 0.88, 0.36), HORIZONTAL_ALIGNMENT_CENTER))
		var d_lbl := _make_label(String(item["desc"]), 14, Color(0.86, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
		d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d_lbl)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(0, 50)
		if curr == "free_bonus":
			buy_btn.text = "★ CLAIM FREE"
			_style_button(buy_btn, Color(0.12, 0.74, 0.28), Color(0.62, 1.0, 0.58), Color.WHITE, 16, 14)
		elif curr == "coins_pack":
			buy_btn.text = "♦ %d GEMS" % cost
			_style_button(buy_btn, Color(0.14, 0.52, 0.92), Color(0.56, 0.88, 1.0), Color.WHITE, 17, 14)
		elif is_equipped:
			buy_btn.text = "✓ EQUIPPED"
			_style_button(buy_btn, Color(0.14, 0.44, 0.24), Color(0.46, 0.98, 0.56), Color.WHITE, 16, 14)
		elif is_owned:
			buy_btn.text = "EQUIP"
			_style_button(buy_btn, Color(0.14, 0.48, 0.86), Color(0.54, 0.86, 1.0), Color.WHITE, 16, 14)
		else:
			buy_btn.text = ("★ %d" % cost) if curr == "coins" else ("♦ %d" % cost)
			_style_button(buy_btn, Color(0.94, 0.50, 0.08), Color(1.0, 0.86, 0.36), Color.WHITE, 17, 14)

		buy_btn.pressed.connect(func() -> void:
			shop_buy_item.emit(iid, cost, curr)
		)
		cv.add_child(buy_btn)
		_shop_grid.add_child(card)

# ---------------------------------------------------------------------------
# 8. PROFILE & LEADERBOARD SCREEN
# ---------------------------------------------------------------------------
func _build_profile_page(parent: Control) -> void:
	page_profile = Control.new()
	page_profile.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_profile)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.11, 0.80)
	page_profile.add_child(dim)

	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.offset_left = 18
	wrap.offset_top = 44
	wrap.offset_right = -18
	wrap.offset_bottom = -28
	wrap.add_theme_constant_override("separation", 14)
	page_profile.add_child(wrap)

	var top := HBoxContainer.new()
	var back_btn := Button.new()
	back_btn.text = "◀ HOME"
	back_btn.custom_minimum_size = Vector2(108, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 17, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)
	var ttl := _make_label("PROFILE & LEADERBOARD", 23, Color(1.0, 0.86, 0.24), HORIZONTAL_ALIGNMENT_CENTER, false)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ttl)
	wrap.add_child(top)

	var prof_panel := PanelContainer.new()
	prof_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.10, 0.19, 0.94), Color(1.0, 0.80, 0.22), 24, 2, 16, true))
	wrap.add_child(prof_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	prof_panel.add_child(pv)

	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 14)
	if tex_logo != null:
		var av_frame := PanelContainer.new()
		av_frame.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.09, 0.04), Color(1.0, 0.82, 0.24), 16, 2, 3, false))
		var av := TextureRect.new()
		av.texture = tex_logo
		av.custom_minimum_size = Vector2(78, 78)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		av_frame.add_child(av)
		ph.add_child(av_frame)
	var pinfo := VBoxContainer.new()
	pinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prof_name_label = _make_label("Player123", 26, Color(1.0, 0.88, 0.36))
	pinfo.add_child(prof_name_label)
	prof_level_label = _make_label("Level 1 • XP 120 / 500", 17, Color(0.42, 0.94, 0.76))
	pinfo.add_child(prof_level_label)
	prof_xp_bar = _make_progress_bar(Color(0.24, 0.84, 1.0), 15.0)
	pinfo.add_child(prof_xp_bar)
	ph.add_child(pinfo)
	pv.add_child(ph)

	prof_stats_label = _make_label("Runs: 0  |  Best: 0  |  Gold: ★ 1250", 16, Color(0.92, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	pv.add_child(prof_stats_label)

	var lb_panel := PanelContainer.new()
	lb_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lb_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.10, 0.19, 0.94), Color(1.0, 0.80, 0.22), 24, 2, 16, true))
	wrap.add_child(lb_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lb_panel.add_child(lv)
	lv.add_child(_make_label("★  GLOBAL LEADERBOARD  ★", 24, Color(1.0, 0.86, 0.24), HORIZONTAL_ALIGNMENT_CENTER))
	prof_lb_box = VBoxContainer.new()
	prof_lb_box.add_theme_constant_override("separation", 8)
	lv.add_child(prof_lb_box)

# ---------------------------------------------------------------------------
# 9. EXTRA FEATURES ("MORE") DASHBOARD
# ---------------------------------------------------------------------------
func _build_more_page(parent: Control) -> void:
	page_more = Control.new()
	page_more.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_more)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.11, 0.80)
	page_more.add_child(dim)

	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.offset_left = 18
	wrap.offset_top = 44
	wrap.offset_right = -18
	wrap.offset_bottom = -28
	wrap.add_theme_constant_override("separation", 14)
	page_more.add_child(wrap)

	var top := HBoxContainer.new()
	var back_btn := Button.new()
	back_btn.text = "◀ HOME"
	back_btn.custom_minimum_size = Vector2(108, 48)
	_style_button(back_btn, Color(0.14, 0.18, 0.28), Color(0.76, 0.84, 0.96), Color.WHITE, 17, 14)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	top.add_child(back_btn)
	var ttl := _make_label("EXTRA FEATURES", 26, Color(1.0, 0.86, 0.24), HORIZONTAL_ALIGNMENT_CENTER, false)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ttl)
	wrap.add_child(top)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.18, 0.94), Color(1.0, 0.80, 0.22), 26, 2, 18, true))
	wrap.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	more_daily_btn = Button.new()
	more_daily_btn.text = "★  DAILY REWARD  —  CLAIM +300 COINS & +15 ♦"
	more_daily_btn.custom_minimum_size = Vector2(0, 68)
	_style_button(more_daily_btn, Color(0.12, 0.72, 0.26), Color(0.64, 1.0, 0.56), Color.WHITE, 18, 16)
	more_daily_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		claim_daily_reward.emit()
	)
	v.add_child(more_daily_btn)

	var m_card := PanelContainer.new()
	m_card.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.14, 0.24), Color(1.0, 0.80, 0.24, 0.72), 18, 2, 14, false))
	more_missions_lbl = _make_label("⚡ MISSIONS & CHALLENGES\nRun 500m & collect Shield, Magnet, Turbo & 2X!", 16, Color(0.94, 0.96, 1.0))
	m_card.add_child(more_missions_lbl)
	v.add_child(m_card)

	var a_card := PanelContainer.new()
	a_card.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.14, 0.24), Color(0.38, 0.88, 1.0, 0.72), 18, 2, 14, false))
	more_achieve_lbl = _make_label("★ ACHIEVEMENTS\nTemple Explorer • Coin Collector • Goblin Dodger", 16, Color(0.94, 0.96, 1.0))
	a_card.add_child(more_achieve_lbl)
	v.add_child(a_card)

	var s_btn := Button.new()
	s_btn.text = "≡  SETTINGS & SOUND CONTROLS"
	s_btn.custom_minimum_size = Vector2(0, 60)
	_style_button(s_btn, Color(0.50, 0.22, 0.82), Color(0.84, 0.64, 1.0), Color.WHITE, 19, 16)
	s_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_settings_pressed.emit()
	)
	v.add_child(s_btn)

	var vip_btn := Button.new()
	vip_btn.text = "♦  VIP ADVENTURE SHOP"
	vip_btn.custom_minimum_size = Vector2(0, 60)
	_style_button(vip_btn, Color(0.86, 0.50, 0.08), Color(1.0, 0.88, 0.38), Color.WHITE, 19, 16)
	vip_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_shop_pressed.emit()
	)
	v.add_child(vip_btn)

	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", _make_style(Color(0.76, 0.12, 0.14), Color(1.0, 0.82, 0.22), 18, 2, 14, true))
	banner.add_child(_make_label("★  Get Ready for the Ultimate Jungle Adventure!  ★", 19, Color(1.0, 0.94, 0.72), HORIZONTAL_ALIGNMENT_CENTER))
	wrap.add_child(banner)

# ---------------------------------------------------------------------------
# 10. SETTINGS PAGE
# ---------------------------------------------------------------------------
func _build_settings_page(parent: Control) -> void:
	page_settings = Control.new()
	page_settings.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_settings)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.11, 0.76)
	page_settings.add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -318
	card.offset_right = 318
	card.offset_top = -402
	card.offset_bottom = 402
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.17, 0.95), Color(1.0, 0.80, 0.24), 26, 3, 20, true))
	page_settings.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	card.add_child(v)

	v.add_child(_make_label("≡  SETTINGS & CONTROLS", 28, Color(1.0, 0.86, 0.24), HORIZONTAL_ALIGNMENT_CENTER))

	v.add_child(_make_label("Graphics & Smoothness (60 FPS Target)", 16, Color(0.84, 0.90, 0.98)))
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	v.add_child(q_row)
	var q_names: Array[String] = ["SMOOTH", "BALANCED", "HIGH"]
	for qi: int in range(3):
		var qb := Button.new()
		qb.text = q_names[qi]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 48)
		var q_idx: int = qi
		qb.pressed.connect(func() -> void:
			AudioManager.play_click()
			_quality_mode = q_idx
			_refresh_settings_buttons()
			quality_changed.emit(q_idx)
		)
		q_row.add_child(qb)
		_quality_btns.append(qb)

	v.add_child(_make_label("Run Speed / Difficulty", 16, Color(0.84, 0.90, 0.98)))
	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 8)
	v.add_child(d_row)
	var d_names: Array[String] = ["EASY", "MEDIUM", "HARD"]
	for di: int in range(3):
		var db := Button.new()
		db.text = d_names[di]
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 48)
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
	_sound_btn.custom_minimum_size = Vector2(0, 48)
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
	_music_btn.custom_minimum_size = Vector2(0, 48)
	_music_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_music_on = not _music_on
		_refresh_settings_buttons()
		music_toggled.emit(_music_on)
	)
	audio_row.add_child(_music_btn)

	_fps_btn = Button.new()
	_fps_btn.text = "LIVE FPS COUNTER: ON"
	_fps_btn.custom_minimum_size = Vector2(0, 48)
	_fps_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_show_fps = not _show_fps
		_refresh_settings_buttons()
		fps_toggled.emit(_show_fps)
	)
	v.add_child(_fps_btn)

	var tips := PanelContainer.new()
	tips.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.13, 0.22), Color(0.28, 0.86, 1.0, 0.55), 16, 1, 12, false))
	tips.add_child(_make_label(
		"GLOWING POWER STICKERS & CONTROLS:\n• Red-Orange RUNNING: Turbo Speed Boost + Invincible Rush\n• Royal Gold 2X: Double Coins & Score Multiplier\n• Electric Cyan SHIELD: Smash Obstacles • Purple MAGNET: Pull Coins\n• Sapphire Blue HEART (Every 4-5m): +1 Free Revival!",
		14, Color(0.90, 0.95, 1.0)
	))
	v.add_child(tips)

	var back_btn := Button.new()
	back_btn.text = "◀  BACK TO HOME"
	back_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(back_btn, Color(0.92, 0.52, 0.08), Color(1.0, 0.88, 0.42), Color.WHITE, 20, 16)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	v.add_child(back_btn)

	_refresh_settings_buttons()

# ---------------------------------------------------------------------------
# 11. JUNGLE TOUR INTRO RIBBON (with SKIP ▶ Button!) & PLAYING HUD (4 Powerups!)
# ---------------------------------------------------------------------------
func _build_intro_page(parent: Control) -> void:
	page_intro = Control.new()
	page_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_intro)

	var ribbon := PanelContainer.new()
	ribbon.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ribbon.offset_left = 26
	ribbon.offset_right = -26
	ribbon.offset_top = 56
	ribbon.offset_bottom = 160
	ribbon.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.84), Color(1.0, 0.84, 0.24), 24, 2, 14, true))
	page_intro.add_child(ribbon)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	ribbon.add_child(rv)

	intro_title_label = _make_label("JUNGLE & TEMPLE TOUR", 26, Color(1.0, 0.88, 0.28), HORIZONTAL_ALIGNMENT_CENTER)
	rv.add_child(intro_title_label)
	intro_sub_label = _make_label("Golden Sunrise • Sacred Mandirs & Ancient Forest", 15, Color(0.90, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	rv.add_child(intro_sub_label)

	var skip_btn := Button.new()
	skip_btn.text = "SKIP TOUR ▶"
	skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_btn.offset_left = -214
	skip_btn.offset_right = -22
	skip_btn.offset_top = -104
	skip_btn.offset_bottom = -42
	_style_button(skip_btn, Color(0.10, 0.14, 0.24, 0.90), Color(1.0, 0.84, 0.24), Color(1.0, 0.92, 0.56), 18, 18)
	skip_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		skip_intro_pressed.emit()
	)
	page_intro.add_child(skip_btn)

func _build_playing_hud(parent: Control) -> void:
	page_playing = Control.new()
	page_playing.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_playing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page_playing)

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14
	top_bar.offset_top = 40
	top_bar.offset_right = -14
	top_bar.offset_bottom = 86
	top_bar.add_theme_constant_override("separation", 8)
	page_playing.add_child(top_bar)

	var score_pill: Dictionary = _make_pill("0 (0m)", Color(0.98, 0.98, 1.0), 18, 140.0, Color(0.05, 0.08, 0.16, 0.78))
	play_score_label = score_pill["label"]
	(score_pill["panel"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(score_pill["panel"])

	var coin_pill: Dictionary = _make_pill("★ 0", Color(1.0, 0.86, 0.24), 17, 92.0, Color(0.12, 0.09, 0.03, 0.80), Color(1.0, 0.82, 0.22))
	play_coin_label = coin_pill["label"]
	top_bar.add_child(coin_pill["panel"])

	var fps_pill: Dictionary = _make_pill("60 FPS", Color(0.28, 0.96, 0.64), 14, 74.0, Color(0.05, 0.08, 0.16, 0.78))
	play_fps_label = fps_pill["label"]
	(fps_pill["panel"] as Control).visible = _show_fps
	top_bar.add_child(fps_pill["panel"])

	var p_btn := Button.new()
	p_btn.text = "II"
	p_btn.custom_minimum_size = Vector2(48, 44)
	_style_button(p_btn, Color(0.08, 0.11, 0.18, 0.84), Color(1.0, 0.80, 0.26), Color.WHITE, 17, 13)
	p_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		pause_pressed.emit()
	)
	top_bar.add_child(p_btn)

	# Compact Active Powerup Strip (exact color-matched to 3D glowing stickers & player auras!)
	var pwr_grid := HBoxContainer.new()
	pwr_grid.set_anchors_preset(Control.PRESET_TOP_WIDE)
	pwr_grid.offset_left = 14
	pwr_grid.offset_top = 92
	pwr_grid.offset_right = -14
	pwr_grid.offset_bottom = 136
	pwr_grid.add_theme_constant_override("separation", 6)
	page_playing.add_child(pwr_grid)

	var sh_p: Dictionary = _make_pill("♦ 8.0s", Color(0.18, 0.96, 1.0), 14, 88.0, Color(0.03, 0.16, 0.26, 0.86), Color(0.16, 0.95, 1.0))
	play_shield_pill = sh_p["panel"]
	play_shield_label = sh_p["label"]
	play_shield_pill.visible = false
	pwr_grid.add_child(play_shield_pill)

	var bs_p: Dictionary = _make_pill("⚡ 5.8s", Color(1.0, 0.42, 0.24), 14, 88.0, Color(0.28, 0.06, 0.04, 0.86), Color(1.0, 0.24, 0.12))
	play_boost_pill = bs_p["panel"]
	play_boost_label = bs_p["label"]
	play_boost_pill.visible = false
	pwr_grid.add_child(play_boost_pill)

	var mx_p: Dictionary = _make_pill("2X 11s", Color(1.0, 0.88, 0.22), 14, 88.0, Color(0.26, 0.18, 0.02, 0.86), Color(1.0, 0.84, 0.14))
	play_mult_pill = mx_p["panel"]
	play_mult_label = mx_p["label"]
	play_mult_pill.visible = false
	pwr_grid.add_child(play_mult_pill)

	var mg_p: Dictionary = _make_pill("★ 10s", Color(0.94, 0.42, 1.0), 14, 88.0, Color(0.22, 0.05, 0.28, 0.86), Color(0.88, 0.24, 1.0))
	play_magnet_pill = mg_p["panel"]
	play_magnet_label = mg_p["label"]
	play_magnet_pill.visible = false
	pwr_grid.add_child(play_magnet_pill)

	var rv_p: Dictionary = _make_pill("♥ x1", Color(0.46, 0.82, 1.0), 15, 76.0, Color(0.04, 0.14, 0.34, 0.90), Color(0.26, 0.64, 1.0))
	play_revive_pill = rv_p["panel"]
	play_revive_label = rv_p["label"]
	play_revive_pill.visible = false
	pwr_grid.add_child(play_revive_pill)

	# Upper-Center Hazard Warning & First-Time New-User Tutorial Guidance Banner (Non-blocking!)
	hazard_panel = PanelContainer.new()
	hazard_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hazard_panel.offset_left = 26
	hazard_panel.offset_right = -26
	hazard_panel.offset_top = 148
	hazard_panel.offset_bottom = 216
	hazard_panel.visible = false
	hazard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hazard_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.16, 0.92), Color(1.0, 0.42, 0.16), 20, 3, 10, true))
	hazard_label = _make_label("", 19, Color(1.0, 0.96, 0.82), HORIZONTAL_ALIGNMENT_CENTER, true)
	hazard_panel.add_child(hazard_label)
	page_playing.add_child(hazard_panel)

# ---------------------------------------------------------------------------
# 12. PAUSE MENU OVERLAY
# ---------------------------------------------------------------------------
func _build_pause_page(parent: Control) -> void:
	page_pause = Control.new()
	page_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_pause)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.10, 0.66)
	page_pause.add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -268
	card.offset_right = 268
	card.offset_top = -220
	card.offset_bottom = 220
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.10, 0.22, 0.95), Color(1.0, 0.82, 0.22), 28, 3, 24, true))
	page_pause.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	v.add_child(_make_label("PAUSED", 38, Color(1.0, 0.86, 0.20), HORIZONTAL_ALIGNMENT_CENTER))

	var res_btn := Button.new()
	res_btn.text = "▶  RESUME"
	res_btn.custom_minimum_size = Vector2(0, 64)
	_style_button(res_btn, Color(0.12, 0.74, 0.26), Color(0.62, 1.0, 0.56), Color.WHITE, 24, 18)
	res_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		resume_pressed.emit()
	)
	v.add_child(res_btn)

	var rst_btn := Button.new()
	rst_btn.text = "↻  RESTART"
	rst_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(rst_btn, Color(0.12, 0.48, 0.90), Color(0.56, 0.88, 1.0), Color.WHITE, 21, 18)
	rst_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		restart_pressed.emit()
	)
	v.add_child(rst_btn)

	var hm_btn := Button.new()
	hm_btn.text = "◀  HOME"
	hm_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(hm_btn, Color(0.92, 0.48, 0.08), Color(1.0, 0.84, 0.36), Color.WHITE, 21, 18)
	hm_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	v.add_child(hm_btn)

# ---------------------------------------------------------------------------
# 13. REVIVE SCREEN
# ---------------------------------------------------------------------------
func _build_revive_page(parent: Control) -> void:
	page_revive = Control.new()
	page_revive.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_revive)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.05, 0.14, 0.72)
	page_revive.add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -278
	card.offset_right = 278
	card.offset_top = -236
	card.offset_bottom = 236
	card.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.14, 0.28, 0.95), Color(1.0, 0.84, 0.24), 28, 3, 24, true))
	page_revive.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	v.add_child(_make_label("CONTINUE?", 38, Color(1.0, 0.86, 0.26), HORIZONTAL_ALIGNMENT_CENTER))
	revive_sub_label = _make_label("♥  +1 EXTRA LIFE  •  SHIELD  ♦", 24, Color(0.36, 0.82, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(revive_sub_label)
	revive_desc_label = _make_label("Revive instantly with a Protective Shield!", 17, Color(0.88, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(revive_desc_label)

	var rev_btn := Button.new()
	rev_btn.text = "▶  REVIVE NOW"
	rev_btn.custom_minimum_size = Vector2(0, 68)
	_style_button(rev_btn, Color(0.12, 0.74, 0.26), Color(0.64, 1.0, 0.56), Color.WHITE, 23, 18)
	rev_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		revive_accepted.emit()
	)
	v.add_child(rev_btn)

	var no_btn := Button.new()
	no_btn.text = "NO THANKS"
	no_btn.custom_minimum_size = Vector2(0, 56)
	_style_button(no_btn, Color(0.14, 0.42, 0.80), Color(0.56, 0.86, 1.0), Color.WHITE, 20, 16)
	no_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		revive_declined.emit()
	)
	v.add_child(no_btn)

# ---------------------------------------------------------------------------
# 14. GAME OVER SCREEN
# ---------------------------------------------------------------------------
func _build_gameover_page(parent: Control) -> void:
	page_gameover = Control.new()
	page_gameover.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_gameover)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.02, 0.04, 0.70)
	page_gameover.add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -290
	card.offset_right = 290
	card.offset_top = -266
	card.offset_bottom = 266
	card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.06, 0.13, 0.95), Color(1.0, 0.48, 0.18), 28, 3, 24, true))
	page_gameover.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)

	gameover_heading = _make_label("GAME OVER", 40, Color(1.0, 0.36, 0.26), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(gameover_heading)

	var stat_box := PanelContainer.new()
	stat_box.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.15, 0.92), Color(1.0, 0.82, 0.24, 0.78), 18, 2, 16, false))
	gameover_stats_label = _make_label("", 20, Color(0.96, 0.98, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	stat_box.add_child(gameover_stats_label)
	v.add_child(stat_box)

	var retry_btn := Button.new()
	retry_btn.text = "↻  PLAY AGAIN"
	retry_btn.custom_minimum_size = Vector2(0, 68)
	_style_button(retry_btn, Color(0.12, 0.74, 0.26), Color(0.64, 1.0, 0.56), Color.WHITE, 25, 18)
	retry_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		restart_pressed.emit()
	)
	v.add_child(retry_btn)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	v.add_child(bottom_row)

	var hm_btn := Button.new()
	hm_btn.text = "◀  HOME"
	hm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hm_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(hm_btn, Color(0.12, 0.48, 0.90), Color(0.56, 0.88, 1.0), Color.WHITE, 20, 16)
	hm_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		back_to_home_pressed.emit()
	)
	bottom_row.add_child(hm_btn)

	var ch_btn := Button.new()
	ch_btn.text = "★  HEROES"
	ch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_btn.custom_minimum_size = Vector2(0, 58)
	_style_button(ch_btn, Color(0.92, 0.48, 0.08), Color(1.0, 0.84, 0.36), Color.WHITE, 19, 16)
	ch_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		open_characters_pressed.emit()
	)
	bottom_row.add_child(ch_btn)

# ---------------------------------------------------------------------------
# PAGE VISIBILITY & DATA UPDATES
# ---------------------------------------------------------------------------
func _hide_all_pages() -> void:
	page_welcome.visible = false
	page_loading.visible = false
	page_home.visible = false
	page_mode_select.visible = false
	page_characters.visible = false
	page_dragon.visible = false
	page_upgrade.visible = false
	page_shop.visible = false
	page_profile.visible = false
	page_more.visible = false
	page_settings.visible = false
	page_intro.visible = false
	page_playing.visible = false
	page_pause.visible = false
	page_revive.visible = false
	page_gameover.visible = false

func set_world_ready(ready: bool, pct: int, status_text: String) -> void:
	_world_ready = ready
	_load_pct = clampi(pct, 0, 100)
	if is_instance_valid(home_status_label):
		home_status_label.text = status_text
	if is_instance_valid(home_play_btn):
		home_play_btn.disabled = not ready
		home_play_btn.text = "▶  PLAY" if ready else ("LOADING %d%%" % _load_pct)
	if is_instance_valid(welcome_load_bar):
		welcome_load_bar.value = float(maxi(_load_pct, 8))
	if is_instance_valid(welcome_status_label):
		welcome_status_label.text = "★ ALL 3D HEROES, BRIDGES & MUSIC READY • 60 FPS ★" if ready else status_text
	if is_instance_valid(welcome_start_btn):
		if ready:
			welcome_start_btn.text = "▶  PLAY NOW — GET STARTED!"
			_style_button(welcome_start_btn, Color(0.12, 0.74, 0.26), Color(0.66, 1.0, 0.58), Color.WHITE, 26, 20)
		else:
			welcome_start_btn.text = "⏳  LOADING GAME... %d%%" % _load_pct
			_style_button(welcome_start_btn, Color(0.14, 0.44, 0.86), Color(0.54, 0.88, 1.0), Color.WHITE, 24, 20)

func show_hazard_banner(msg: String, accent_col: Color, duration: float = 2.4) -> void:
	if is_instance_valid(hazard_panel) and is_instance_valid(hazard_label):
		hazard_label.text = msg
		hazard_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.16, 0.94), accent_col, 20, 3, 10, true))
		hazard_label.add_theme_color_override("font_color", accent_col.lightened(0.45))
		hazard_panel.visible = true
		_hazard_timer = duration

func show_welcome() -> void:
	_hide_all_pages()
	page_welcome.visible = true

func show_loading(pct: int, status_text: String) -> void:
	_hide_all_pages()
	page_loading.visible = true
	update_loading_progress(pct, status_text)

func update_loading_progress(pct: int, status_text: String) -> void:
	var c: int = clampi(pct, 0, 100)
	if is_instance_valid(load_bar):
		load_bar.value = float(c)
	if is_instance_valid(load_pct_label):
		load_pct_label.text = ("✓ READY 100%" if c >= 100 else ("⏳ LOADING... %d%%" % c))
	if is_instance_valid(load_status_label):
		load_status_label.text = status_text

func show_home(coins: int, diamonds: int, best: int, status_text: String) -> void:
	_hide_all_pages()
	page_home.visible = true
	home_coins_label.text = "★ %d" % coins
	home_diamonds_label.text = "♦ %d" % diamonds
	home_best_label.text = "★ BEST %d" % best
	home_status_label.text = status_text

func show_mode_select(active_mode: int, coins: int, diamonds: int, active_diff: int = -1) -> void:
	_hide_all_pages()
	_selected_mode_id = active_mode
	if active_diff >= 0:
		_diff_mode = clampi(active_diff, 0, 2)
	mode_coins_label.text = "★ %d" % coins
	mode_diamonds_label.text = "♦ %d" % diamonds
	_refresh_mode_cards()
	_refresh_settings_buttons()
	page_mode_select.visible = true

func _is_valid_char(cid: String) -> bool:
	return cid == "hero_boy" or cid == "soldier" or cid == "fantasy_warrior" or cid == "explorer"

func configure_catalog(catalog: Array[Dictionary], active_id: String) -> void:
	_char_catalog = catalog
	_selected_char_id = active_id if _is_valid_char(active_id) else "hero_boy"
	_refresh_character_buttons()

func configure_character_animations(anims: Array[Dictionary], active_anim: String) -> void:
	var sig_parts := PackedStringArray()
	for entry: Dictionary in anims:
		sig_parts.append(String(entry.get("id", "")))
	var sig: String = "|".join(sig_parts)
	var has_anims: bool = not anims.is_empty()
	if is_instance_valid(home_anim_bar):
		home_anim_bar.visible = has_anims
	if is_instance_valid(char_anim_bar):
		char_anim_bar.visible = has_anims
	if sig != _cached_hero_anim_sig or _anim_buttons_home.size() != anims.size():
		_anim_catalog = anims
		_cached_hero_anim_sig = sig
		_styled_hero_anim = ""
		_rebuild_anim_strip(home_anim_row, _anim_buttons_home)
		_rebuild_anim_strip(char_anim_row, _anim_buttons_char)
	set_active_character_animation(active_anim)

func _rebuild_anim_strip(row: HBoxContainer, btn_map: Dictionary) -> void:
	btn_map.clear()
	if not is_instance_valid(row):
		return
	for ch: Node in row.get_children():
		row.remove_child(ch)
		ch.queue_free()
	var idle_st: Dictionary = _get_cached_btn_style(
		"hero_anim_idle",
		Color(0.10, 0.16, 0.28),
		Color(0.38, 0.64, 0.92),
		Color(0.88, 0.94, 1.0),
		13, 13, 10, false
	)
	for entry: Dictionary in _anim_catalog:
		var anim_id: String = String(entry["id"])
		var label_txt: String = String(entry["label"])
		var btn := Button.new()
		btn.text = label_txt
		btn.custom_minimum_size = Vector2(96, 42)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		_apply_cached_btn_style(btn, idle_st)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			set_active_character_animation(anim_id)
			character_animation_pressed.emit(anim_id)
		)
		row.add_child(btn)
		btn_map[anim_id] = btn

func set_active_character_animation(anim_name: String) -> void:
	_active_anim_name = anim_name
	if _styled_hero_anim == anim_name:
		return
	var idle_st: Dictionary = _get_cached_btn_style(
		"hero_anim_idle",
		Color(0.10, 0.16, 0.28),
		Color(0.38, 0.64, 0.92),
		Color(0.88, 0.94, 1.0),
		13, 13, 10, false
	)
	var active_st: Dictionary = _get_cached_btn_style(
		"hero_anim_active",
		Color(0.92, 0.42, 0.10),
		Color(1.0, 0.90, 0.36),
		Color.WHITE,
		14, 13, 10, false
	)
	for btn_map: Dictionary in [_anim_buttons_home, _anim_buttons_char]:
		if _styled_hero_anim != "" and btn_map.has(_styled_hero_anim):
			var prev_btn: Button = btn_map[_styled_hero_anim] as Button
			if is_instance_valid(prev_btn):
				_apply_cached_btn_style(prev_btn, idle_st)
		if anim_name != "" and btn_map.has(anim_name):
			var next_btn: Button = btn_map[anim_name] as Button
			if is_instance_valid(next_btn):
				_apply_cached_btn_style(next_btn, active_st)
	_styled_hero_anim = anim_name

func _refresh_anim_strip_styles() -> void:
	var cur: String = _active_anim_name
	_styled_hero_anim = ""
	set_active_character_animation(cur)

func configure_dragon_animations(anims: Array, active_anim: String, fire_mode: String = "auto", is_paused: bool = false) -> void:
	var typed_anims: Array[Dictionary] = []
	for item_var: Variant in anims:
		if item_var is Dictionary:
			typed_anims.append(item_var as Dictionary)
	var needs_rebuild: bool = (typed_anims.size() != _dragon_anim_catalog.size()) or _dragon_buttons.is_empty()
	_dragon_anim_catalog = typed_anims
	if needs_rebuild and not _dragon_anim_catalog.is_empty():
		_styled_dragon_anim = ""
		_styled_dragon_fire = ""
		_styled_dragon_pause = -1
		_rebuild_dragon_strip(dragon_anim_row, _dragon_buttons)
	set_dragon_ui_state(active_anim, fire_mode, is_paused)

func _rebuild_dragon_strip(row: HBoxContainer, btn_map: Dictionary) -> void:
	btn_map.clear()
	if not is_instance_valid(row):
		return
	for ch: Node in row.get_children():
		row.remove_child(ch)
		ch.queue_free()
	var d_idle_st: Dictionary = _get_cached_btn_style(
		"dragon_anim_idle",
		Color(0.10, 0.14, 0.24),
		Color(0.42, 0.54, 0.74),
		Color(0.88, 0.94, 1.0),
		13, 13, 5, false
	)
	for entry: Dictionary in _dragon_anim_catalog:
		var anim_id: String = String(entry["id"])
		var label_txt: String = String(entry["label"])
		var btn := Button.new()
		btn.text = label_txt
		btn.custom_minimum_size = Vector2(118, 48)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		_apply_cached_btn_style(btn, d_idle_st)
		btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			set_dragon_ui_state(anim_id, _dragon_fire_mode, false)
			dragon_animation_pressed.emit(anim_id)
		)
		row.add_child(btn)
		btn_map[anim_id] = btn

func set_dragon_ui_state(active_anim: String, fire_mode: String, is_paused: bool) -> void:
	_dragon_active_anim = active_anim
	_dragon_fire_mode = fire_mode
	_dragon_paused = is_paused

	if is_instance_valid(dragon_status_label):
		var fire_txt: String = "Auto" if _dragon_fire_mode == "auto" else ("Hamesha ON" if _dragon_fire_mode == "on" else "OFF")
		var pause_txt: String = " • PAUSED" if _dragon_paused else ""
		dragon_status_label.text = "Anim: %s • Fire: %s%s" % [_dragon_active_anim, fire_txt, pause_txt]

	if _styled_dragon_fire != _dragon_fire_mode:
		var f_idle_st: Dictionary = _get_cached_btn_style(
			"dragon_fire_idle",
			Color(0.11, 0.14, 0.22),
			Color(0.36, 0.44, 0.56),
			Color(0.84, 0.90, 0.96),
			13, 13, 5, false
		)
		for mode_var: Variant in _dragon_fire_btns.keys():
			var mode_k: String = String(mode_var)
			var fb_var: Variant = _dragon_fire_btns[mode_k]
			if not (fb_var is Button) or not is_instance_valid(fb_var):
				continue
			var fb: Button = fb_var as Button
			if mode_k == _dragon_fire_mode:
				var bg: Color = Color(0.92, 0.44, 0.08) if mode_k == "auto" else (Color(0.86, 0.22, 0.08) if mode_k == "on" else Color(0.32, 0.38, 0.48))
				var bd: Color = Color(1.0, 0.88, 0.34) if mode_k != "off" else Color(0.76, 0.84, 0.96)
				_apply_cached_btn_style(fb, _get_cached_btn_style("dragon_fire_act_" + mode_k, bg, bd, Color.WHITE, 14, 13, 5, false))
			elif _styled_dragon_fire == "" or mode_k == _styled_dragon_fire:
				_apply_cached_btn_style(fb, f_idle_st)
		_styled_dragon_fire = _dragon_fire_mode

	var p_int: int = 1 if _dragon_paused else 0
	if _styled_dragon_pause != p_int and is_instance_valid(_dragon_pause_btn):
		_dragon_pause_btn.text = "▶ Play" if _dragon_paused else "⏸ Pause"
		if _dragon_paused:
			_apply_cached_btn_style(_dragon_pause_btn, _get_cached_btn_style("dragon_pause_on", Color(0.14, 0.68, 0.28), Color(0.58, 1.0, 0.56), Color.WHITE, 14, 13, 5, false))
		else:
			_apply_cached_btn_style(_dragon_pause_btn, _get_cached_btn_style("dragon_pause_off", Color(0.16, 0.22, 0.34), Color(0.98, 0.72, 0.24), Color(1.0, 0.92, 0.52), 14, 13, 5, false))
		_styled_dragon_pause = p_int

	if _styled_dragon_anim != _dragon_active_anim:
		var d_idle_st: Dictionary = _get_cached_btn_style(
			"dragon_anim_idle",
			Color(0.10, 0.14, 0.24),
			Color(0.42, 0.54, 0.74),
			Color(0.88, 0.94, 1.0),
			13, 13, 5, false
		)
		var d_act_st: Dictionary = _get_cached_btn_style(
			"dragon_anim_active",
			Color(0.90, 0.34, 0.08),
			Color(1.0, 0.88, 0.34),
			Color.WHITE,
			14, 13, 5, false
		)
		if _styled_dragon_anim != "" and _dragon_buttons.has(_styled_dragon_anim):
			var prev_db: Variant = _dragon_buttons[_styled_dragon_anim]
			if prev_db is Button and is_instance_valid(prev_db):
				_apply_cached_btn_style(prev_db as Button, d_idle_st)
		if _dragon_active_anim != "" and _dragon_buttons.has(_dragon_active_anim):
			var next_db: Variant = _dragon_buttons[_dragon_active_anim]
			if next_db is Button and is_instance_valid(next_db):
				_apply_cached_btn_style(next_db as Button, d_act_st)
		_styled_dragon_anim = _dragon_active_anim

func _refresh_dragon_controls_styles() -> void:
	set_dragon_ui_state(_dragon_active_anim, _dragon_fire_mode, _dragon_paused)

func show_characters(active_id: String, coins: int, diamonds: int) -> void:
	_hide_all_pages()
	_selected_char_id = active_id if _is_valid_char(active_id) else "hero_boy"
	char_coins_label.text = "★ %d" % coins
	char_diamonds_label.text = "♦ %d" % diamonds
	_refresh_character_buttons()
	set_active_character_animation(_active_anim_name)
	page_characters.visible = true

func show_dragon(coins: int, diamonds: int) -> void:
	_hide_all_pages()
	dragon_coins_label.text = "★ %d" % coins
	dragon_diamonds_label.text = "♦ %d" % diamonds
	set_dragon_ui_state(_dragon_active_anim, _dragon_fire_mode, _dragon_paused)
	page_dragon.visible = true

func show_upgrade(hero_name: String, h_lvl: int, s_lvl: int, d_lvl: int, coins: int, _diamonds: int) -> void:
	_hide_all_pages()
	upg_coins_label.text = "★ %d" % coins
	upg_hero_label.text = hero_name.to_upper()
	var avg_lvl: int = (h_lvl + s_lvl + d_lvl) / 3
	upg_level_label.text = "Lv. %d -> Lv. %d" % [avg_lvl, mini(10, avg_lvl + 1)]
	upg_health_lbl.text = "Lv. %d/10" % h_lvl
	upg_health_bar.value = float(h_lvl) * 10.0
	upg_speed_lbl.text = "Lv. %d/10" % s_lvl
	upg_speed_bar.value = float(s_lvl) * 10.0
	upg_defense_lbl.text = "Lv. %d/10" % d_lvl
	upg_defense_bar.value = float(d_lvl) * 10.0
	page_upgrade.visible = true

func show_shop(coins: int, diamonds: int, owned: Dictionary, eq_skin: String, eq_weapon: String, eq_char: String, tab_idx: int) -> void:
	_hide_all_pages()
	_shop_active_tab = clampi(tab_idx, 0, 3)
	refresh_shop_state(coins, diamonds, owned, eq_skin, eq_weapon, eq_char)
	page_shop.visible = true

func refresh_shop_state(coins: int, diamonds: int, owned: Dictionary, eq_skin: String, eq_weapon: String, eq_char: String) -> void:
	shop_coins_label.text = "★ %d" % coins
	shop_diamonds_label.text = "♦ %d" % diamonds
	_shop_owned = owned
	_shop_eq_skin = eq_skin
	_shop_eq_weapon = eq_weapon
	_shop_eq_char = eq_char
	_rebuild_shop_cards()

func show_profile(pname: String, lvl: int, xp: int, runs: int, coins: int, best: int) -> void:
	_hide_all_pages()
	prof_name_label.text = pname
	var next_xp: int = lvl * 500
	prof_level_label.text = "Level %d  •  XP %d / %d" % [lvl, xp, next_xp]
	prof_xp_bar.value = clampf(float(xp) / maxf(float(next_xp), 1.0) * 100.0, 0.0, 100.0)
	prof_stats_label.text = "Runs: %d  |  Best: %d  |  Gold: ★ %d" % [runs, best, coins]

	for ch: Node in prof_lb_box.get_children():
		prof_lb_box.remove_child(ch)
		ch.queue_free()

	var entries: Array[Dictionary] = [
		{"name": "AaravKing", "score": 9850, "you": false},
		{"name": "TemplePro", "score": 6420, "you": false},
		{"name": "JungleHero", "score": 3900, "you": false},
		{"name": "SkyRunner", "score": 1850, "you": false},
		{"name": "You (%s)" % pname, "score": best, "you": true}
	]
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	var rank_colors: Array[Color] = [
		Color(1.0, 0.84, 0.20),
		Color(0.84, 0.88, 0.96),
		Color(0.92, 0.56, 0.24),
		Color(0.62, 0.72, 0.84),
		Color(0.56, 0.66, 0.78)
	]
	for i: int in range(entries.size()):
		var e: Dictionary = entries[i]
		var is_you: bool = bool(e["you"])
		var row_p := PanelContainer.new()
		var bg: Color = Color(0.24, 0.18, 0.05, 0.95) if is_you else Color(0.09, 0.13, 0.22, 0.90)
		var bd: Color = Color(1.0, 0.86, 0.22) if is_you else Color(0.32, 0.42, 0.58, 0.65)
		row_p.add_theme_stylebox_override("panel", _make_style(bg, bd, 14, 2, 10, false))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(_make_badge_chip("#%d" % (i + 1), Color(0.14, 0.16, 0.24), rank_colors[i], rank_colors[i], 44.0, 30.0, 15))
		var nm := _make_label(String(e["name"]), 19, Color(1.0, 0.96, 0.64) if is_you else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		h.add_child(_make_label(str(int(e["score"])), 20, Color(0.36, 0.96, 0.68), HORIZONTAL_ALIGNMENT_RIGHT, false))
		row_p.add_child(h)
		prof_lb_box.add_child(row_p)

	page_profile.visible = true

func show_more(can_claim_daily: bool, runs: int, best: int, coins: int) -> void:
	_hide_all_pages()
	if can_claim_daily:
		more_daily_btn.disabled = false
		more_daily_btn.text = "★  DAILY REWARD  —  CLAIM +300 COINS & +15 ♦"
	else:
		more_daily_btn.disabled = true
		more_daily_btn.text = "✓  DAILY REWARD CLAIMED TODAY"
	more_missions_lbl.text = "⚡ MISSIONS & CHALLENGES\nCompleted Runs: %d/5  •  Target Best: %d/2500" % [mini(runs, 5), mini(best, 2500)]
	more_achieve_lbl.text = "★ ACHIEVEMENTS\nGold Hoarder: %d/2000  •  Temple Survivor: %s" % [mini(coins, 2000), ("UNLOCKED!" if best >= 1000 else "In Progress")]
	page_more.visible = true

func show_settings() -> void:
	_hide_all_pages()
	_refresh_settings_buttons()
	page_settings.visible = true

func show_intro(mode_id: int) -> void:
	_hide_all_pages()
	var mnames: Array[String] = ["TEMPLE RUN TOUR", "JUNGLE RUN TOUR", "SKY RUN TOUR", "ICE KINGDOM TOUR"]
	var clean_id: int = clampi(mode_id, 0, 3)
	intro_title_label.text = mnames[clean_id]
	intro_sub_label.text = "Snowy Mountain Peaks • Crystal Sky & Frozen Bridge" if clean_id == 3 else "Golden Sunrise • Sacred Mandirs & Ancient Forest"
	page_intro.visible = true

func update_intro_caption(title: String, subtitle: String) -> void:
	if is_instance_valid(intro_title_label):
		intro_title_label.text = title
	if is_instance_valid(intro_sub_label):
		intro_sub_label.text = subtitle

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

func show_revive(heart_count: int = 0) -> void:
	_hide_all_pages()
	if is_instance_valid(hazard_panel):
		hazard_panel.visible = false
	if is_instance_valid(revive_sub_label):
		if heart_count > 0:
			revive_sub_label.text = "♥  DIAMOND HEART READY (x%d)  ♥" % heart_count
			revive_sub_label.add_theme_color_override("font_color", Color(0.36, 0.84, 1.0))
		else:
			revive_sub_label.text = "♥  +1 EXTRA LIFE  •  SHIELD  ♦"
			revive_sub_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.34))
	if is_instance_valid(revive_desc_label):
		revive_desc_label.text = "Use your collected Sapphire Diamond Heart for a Free Revive + Shield!" if heart_count > 0 else "Revive instantly with a Protective Shield!"
	page_revive.visible = true

func show_game_over(score: int, best: int, is_new_best: bool, dist: int, run_coins: int, total_coins: int) -> void:
	_hide_all_pages()
	if is_instance_valid(hazard_panel):
		hazard_panel.visible = false
	page_gameover.visible = true
	if is_new_best:
		gameover_heading.text = "★ NEW RECORD! ★"
		gameover_heading.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
	else:
		gameover_heading.text = "GAME OVER"
		gameover_heading.add_theme_color_override("font_color", Color(1.0, 0.36, 0.26))
	gameover_stats_label.text = "Your Score:  %d\n★ Best Score:  %d\nDistance:  %dm\nCoins Earned:  ★ +%d  (Bank: %d)" % [score, best, dist, run_coins, total_coins]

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
			btn.text = "%s\n%s" % [cname.to_upper(), ("★ ON" if is_sel else ("READY" if avail else "CLASSIC"))]
			if is_sel:
				_style_button(btn, Color(0.30, 0.21, 0.05), Color(1.0, 0.86, 0.22), Color(1.0, 0.96, 0.60), 14, 15)
			else:
				_style_button(btn, Color(0.09, 0.13, 0.22), Color(0.38, 0.48, 0.62), Color(0.88, 0.92, 0.98), 13, 15)
		if is_sel:
			char_name_label.text = cname.to_upper()
			char_sub_label.text = "%s • %s" % [ctitle, ("3D Rigged Model" if avail else "Classic Runner")]

func _refresh_settings_buttons() -> void:
	for i: int in range(_quality_btns.size()):
		if i == _quality_mode:
			_style_button(_quality_btns[i], Color(0.12, 0.54, 0.30), Color(0.40, 0.98, 0.62), Color.WHITE, 16, 14)
		else:
			_style_button(_quality_btns[i], Color(0.10, 0.14, 0.22), Color(0.36, 0.44, 0.56), Color(0.84, 0.88, 0.94), 15, 14)
	var diff_active_bg: Array[Color] = [Color(0.10, 0.46, 0.22), Color(0.48, 0.30, 0.06), Color(0.56, 0.12, 0.12)]
	var diff_active_bd: Array[Color] = [Color(0.36, 0.98, 0.52), Color(1.0, 0.84, 0.22), Color(1.0, 0.38, 0.28)]
	for i: int in range(_diff_btns.size()):
		if i == _diff_mode:
			_style_button(_diff_btns[i], diff_active_bg[i], diff_active_bd[i], Color.WHITE, 16, 14)
		else:
			_style_button(_diff_btns[i], Color(0.10, 0.14, 0.22), Color(0.36, 0.44, 0.56), Color(0.84, 0.88, 0.94), 15, 14)
	for i: int in range(_mode_diff_btns.size()):
		if i == _diff_mode:
			_style_button(_mode_diff_btns[i], diff_active_bg[i], diff_active_bd[i], Color.WHITE, 15, 14)
		else:
			_style_button(_mode_diff_btns[i], Color(0.10, 0.14, 0.22), Color(0.36, 0.44, 0.56), Color(0.84, 0.88, 0.94), 14, 14)

	_sound_btn.text = "SFX: " + ("ON" if _sound_on else "OFF")
	_style_button(_sound_btn, Color(0.12, 0.54, 0.30) if _sound_on else Color(0.12, 0.15, 0.22), Color(0.40, 0.98, 0.62) if _sound_on else Color(0.42, 0.46, 0.54), Color.WHITE, 17, 14)

	_music_btn.text = "MUSIC: " + ("ON" if _music_on else "OFF")
	_style_button(_music_btn, Color(0.12, 0.54, 0.30) if _music_on else Color(0.12, 0.15, 0.22), Color(0.40, 0.98, 0.62) if _music_on else Color(0.42, 0.46, 0.54), Color.WHITE, 17, 14)

	_fps_btn.text = "LIVE FPS COUNTER: " + ("ON" if _show_fps else "OFF")
	_style_button(_fps_btn, Color(0.10, 0.36, 0.54) if _show_fps else Color(0.12, 0.15, 0.22), Color(0.38, 0.90, 1.0) if _show_fps else Color(0.42, 0.46, 0.54), Color.WHITE, 17, 14)
	if is_instance_valid(play_fps_label) and play_fps_label.get_parent() is Control:
		(play_fps_label.get_parent() as Control).visible = _show_fps

func update_score(score: int, dist: int, coins: int, shield_left: float = 0.0, magnet_left: float = 0.0, boost_left: float = 0.0, mult_left: float = 0.0, revives_left: int = 0) -> void:
	if score != _last_score or dist != _last_dist:
		_last_score = score
		_last_dist = dist
		play_score_label.text = "%d (%dm)" % [score, dist]
	if coins != _last_coins:
		_last_coins = coins
		play_coin_label.text = "★ %d" % coins
	if is_instance_valid(play_shield_pill):
		play_shield_pill.visible = (shield_left > 0.0)
		if shield_left > 0.0:
			play_shield_label.text = "♦ %.1fs" % shield_left
	if is_instance_valid(play_magnet_pill):
		play_magnet_pill.visible = (magnet_left > 0.0)
		if magnet_left > 0.0:
			play_magnet_label.text = "★ %.1fs" % magnet_left
	if is_instance_valid(play_boost_pill):
		play_boost_pill.visible = (boost_left > 0.0)
		if boost_left > 0.0:
			play_boost_label.text = "⚡ %.1fs" % boost_left
	if is_instance_valid(play_mult_pill):
		play_mult_pill.visible = (mult_left > 0.0)
		if mult_left > 0.0:
			play_mult_label.text = "2X %.1fs" % mult_left
	if is_instance_valid(play_revive_pill):
		play_revive_pill.visible = (revives_left > 0)
		if revives_left > 0:
			play_revive_label.text = "♥ x%d" % revives_left

func update_telemetry(fps: float, _frame_ms: float, _draw_calls: int, _ram_mb: float) -> void:
	var fps_int: int = int(round(fps))
	if fps_int != _last_fps and is_instance_valid(play_fps_label):
		_last_fps = fps_int
		play_fps_label.text = "%d FPS" % fps_int
