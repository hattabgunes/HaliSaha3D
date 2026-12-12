extends CanvasLayer
class_name MatchHUD

signal restart_requested
signal main_menu_requested
signal toggle_camera_requested

var _home_name_lbl: Label
var _away_name_lbl: Label
var _home_color_rect: ColorRect
var _away_color_rect: ColorRect
var _score_lbl: Label
var _timer_lbl: Label
var _mode_lbl: Label

var _player_name_lbl: Label
var _stamina_bar: ProgressBar
var _shot_bar: ProgressBar
var _hint_lbl: Label
var _camera_lbl: Label

var _goal_banner: PanelContainer
var _goal_title_lbl: Label
var _goal_sub_lbl: Label

var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _radar: PitchRadar
var _mute_lbl: Label
var _exit_top_btn: Button
var _is_menu_open: bool = false

var _pause_overlay: ColorRect
var _end_overlay: ColorRect
var _end_title_lbl: Label
var _end_score_lbl: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _make_panel_style(bg: Color, border: Color = Color(1, 1, 1, 0.14), radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- UST SKORBOARD ---
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.15, 0.88), Color(0.20, 0.82, 0.68, 0.55), 14))
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_top = 14
	top_panel.offset_left = -255
	top_panel.offset_right = 255
	top_panel.offset_bottom = 86
	root.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_panel.add_child(top_vbox)

	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 12)
	top_vbox.add_child(score_row)

	_home_color_rect = ColorRect.new()
	_home_color_rect.custom_minimum_size = Vector2(14, 24)
	score_row.add_child(_home_color_rect)

	_home_name_lbl = Label.new()
	_home_name_lbl.text = "TUR"
	_home_name_lbl.add_theme_font_size_override("font_size", 22)
	score_row.add_child(_home_name_lbl)

	_score_lbl = Label.new()
	_score_lbl.text = "0  -  0"
	_score_lbl.add_theme_font_size_override("font_size", 26)
	_score_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.30))
	score_row.add_child(_score_lbl)

	_away_name_lbl = Label.new()
	_away_name_lbl.text = "ENG"
	_away_name_lbl.add_theme_font_size_override("font_size", 22)
	score_row.add_child(_away_name_lbl)

	_away_color_rect = ColorRect.new()
	_away_color_rect.custom_minimum_size = Vector2(14, 24)
	score_row.add_child(_away_color_rect)

	var sep := Label.new()
	sep.text = " | "
	sep.add_theme_color_override("font_color", Color(0.6, 0.7, 0.8))
	score_row.add_child(sep)

	_timer_lbl = Label.new()
	_timer_lbl.text = "03:00"
	_timer_lbl.add_theme_font_size_override("font_size", 21)
	score_row.add_child(_timer_lbl)

	_mode_lbl = Label.new()
	_mode_lbl.text = "7v7 Hali Saha - Tek Karakter Kilidi"
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.add_theme_font_size_override("font_size", 12)
	_mode_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 0.82))
	top_vbox.add_child(_mode_lbl)

	# --- SAG UST: HER ZAMAN ERISILEBILIR MACTAN CIK BUTONU ---
	_exit_top_btn = Button.new()
	_exit_top_btn.text = "Mactan Cik"
	_exit_top_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_exit_top_btn.offset_right = -18
	_exit_top_btn.offset_top = 16
	_exit_top_btn.offset_left = -146
	_exit_top_btn.offset_bottom = 56
	_exit_top_btn.add_theme_font_size_override("font_size", 14)
	_exit_top_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.55, 0.14, 0.16, 0.88), Color(0.95, 0.42, 0.40, 0.85), 10))
	_exit_top_btn.pressed.connect(func():
		set_paused(false)
		main_menu_requested.emit()
	)
	root.add_child(_exit_top_btn)

	# --- SOL ALT: OYUNCU DURUMU (STAMINA + SUT GUCU) ---
	var bl_panel := PanelContainer.new()
	bl_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.15, 0.84), Color(1, 1, 1, 0.15), 12))
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.offset_left = 18
	bl_panel.offset_bottom = -18
	bl_panel.offset_right = 290
	bl_panel.offset_top = -145
	root.add_child(bl_panel)

	var bl_vbox := VBoxContainer.new()
	bl_vbox.add_theme_constant_override("separation", 6)
	bl_panel.add_child(bl_vbox)

	_player_name_lbl = Label.new()
	_player_name_lbl.text = "#10 Kaptan"
	_player_name_lbl.add_theme_font_size_override("font_size", 18)
	_player_name_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.62))
	bl_vbox.add_child(_player_name_lbl)

	var st_lbl := Label.new()
	st_lbl.text = "Enerji (Shift: Depar)"
	st_lbl.add_theme_font_size_override("font_size", 12)
	bl_vbox.add_child(st_lbl)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.min_value = 0.0
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	_stamina_bar.custom_minimum_size = Vector2(0, 12)
	bl_vbox.add_child(_stamina_bar)

	var sh_lbl := Label.new()
	sh_lbl.text = "Sut Gucu (Space basili tut)"
	sh_lbl.add_theme_font_size_override("font_size", 12)
	bl_vbox.add_child(sh_lbl)

	_shot_bar = ProgressBar.new()
	_shot_bar.min_value = 0.0
	_shot_bar.max_value = 100.0
	_shot_bar.value = 0.0
	_shot_bar.show_percentage = false
	_shot_bar.custom_minimum_size = Vector2(0, 12)
	bl_vbox.add_child(_shot_bar)

	_hint_lbl = Label.new()
	_hint_lbl.text = ""
	_hint_lbl.add_theme_font_size_override("font_size", 12)
	_hint_lbl.add_theme_color_override("font_color", Color(0.35, 0.96, 0.85))
	bl_vbox.add_child(_hint_lbl)

	# --- SAG ALT: KONTROLLER & KAMERA ---
	var br_panel := PanelContainer.new()
	br_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.15, 0.78), Color(1, 1, 1, 0.12), 12))
	br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_panel.offset_right = -18
	br_panel.offset_bottom = -18
	br_panel.offset_left = -360
	br_panel.offset_top = -148
	root.add_child(br_panel)

	var br_vbox := VBoxContainer.new()
	br_vbox.add_theme_constant_override("separation", 3)
	br_panel.add_child(br_vbox)

	_camera_lbl = Label.new()
	_camera_lbl.text = "Kamera [C]: Pro (3. Sahis)"
	_camera_lbl.add_theme_font_size_override("font_size", 13)
	_camera_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.32))
	br_vbox.add_child(_camera_lbl)

	_mute_lbl = Label.new()
	_mute_lbl.text = "Ses [M]: Acik"
	_mute_lbl.add_theme_font_size_override("font_size", 12)
	_mute_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 0.72))
	br_vbox.add_child(_mute_lbl)

	var ctrl_text := Label.new()
	ctrl_text.text = "WASD: Hareket | Shift: Depar | V/R: Calim\nSpace: Sut | E: Pas / Pas Iste | Q: Havadan Pas\nF: Mudahale | Tab: Oyuncu Degis | ESC: Menu"
	ctrl_text.add_theme_font_size_override("font_size", 12)
	ctrl_text.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	br_vbox.add_child(ctrl_text)

	# --- ALT ORTA: CANLI SAHA RADARI (MINI-HARITA) ---
	_radar = PitchRadar.new()
	_radar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_radar.offset_left = -110
	_radar.offset_right = 110
	_radar.offset_top = -150
	_radar.offset_bottom = -16
	root.add_child(_radar)

	# --- UST CANLI OLAY BILDIRIMI (KURTARIS / DIREK / CALIM) ---
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.11, 0.18, 0.90), Color(0.98, 0.84, 0.22, 0.80), 10))
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 94
	_toast_panel.offset_left = -185
	_toast_panel.offset_right = 185
	_toast_panel.offset_bottom = 132
	_toast_panel.visible = false
	root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.text = ""
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 16)
	_toast_panel.add_child(_toast_lbl)

	# --- ORTA GOL BANNER ---
	_goal_banner = PanelContainer.new()
	_goal_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.14, 0.24, 0.94), Color(0.98, 0.84, 0.16, 0.95), 18))
	_goal_banner.set_anchors_preset(Control.PRESET_CENTER)
	_goal_banner.offset_left = -260
	_goal_banner.offset_right = 260
	_goal_banner.offset_top = -75
	_goal_banner.offset_bottom = 75
	_goal_banner.visible = false
	root.add_child(_goal_banner)

	var gv := VBoxContainer.new()
	gv.alignment = BoxContainer.ALIGNMENT_CENTER
	_goal_banner.add_child(gv)

	_goal_title_lbl = Label.new()
	_goal_title_lbl.text = "GOOOOL!"
	_goal_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_title_lbl.add_theme_font_size_override("font_size", 46)
	_goal_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	gv.add_child(_goal_title_lbl)

	_goal_sub_lbl = Label.new()
	_goal_sub_lbl.text = "Turkiye"
	_goal_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_sub_lbl.add_theme_font_size_override("font_size", 20)
	gv.add_child(_goal_sub_lbl)

	# --- DURAKLATMA MENUSU (ESC) ---
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.02, 0.04, 0.08, 0.72)
	_pause_overlay.visible = false
	root.add_child(_pause_overlay)

	var p_center := CenterContainer.new()
	p_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(p_center)

	var p_panel := PanelContainer.new()
	p_panel.custom_minimum_size = Vector2(360, 270)
	p_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.19, 0.96), Color(0.20, 0.82, 0.68, 0.7), 16))
	p_center.add_child(p_panel)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 12)
	p_panel.add_child(pv)

	var p_title := Label.new()
	p_title.text = "MAC DURAKLATILDI"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", 24)
	pv.add_child(p_title)

	var btn_resume := Button.new()
	btn_resume.text = "Devam Et (ESC)"
	btn_resume.custom_minimum_size = Vector2(0, 42)
	btn_resume.pressed.connect(func(): set_paused(false))
	pv.add_child(btn_resume)

	var btn_cam := Button.new()
	btn_cam.text = "Kamera Acisini Degistir (C)"
	btn_cam.custom_minimum_size = Vector2(0, 42)
	btn_cam.pressed.connect(func(): toggle_camera_requested.emit())
	pv.add_child(btn_cam)

	var btn_restart := Button.new()
	btn_restart.text = "Maci Yeniden Baslat"
	btn_restart.custom_minimum_size = Vector2(0, 42)
	btn_restart.pressed.connect(func():
		set_paused(false)
		restart_requested.emit()
	)
	pv.add_child(btn_restart)

	var btn_menu := Button.new()
	btn_menu.text = "Mactan Cik (Ana Menu / Lobi)"
	btn_menu.custom_minimum_size = Vector2(0, 42)
	btn_menu.pressed.connect(func():
		set_paused(false)
		main_menu_requested.emit()
	)
	pv.add_child(btn_menu)

	# --- MAC SONU EKRANI ---
	_end_overlay = ColorRect.new()
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.color = Color(0.02, 0.04, 0.08, 0.78)
	_end_overlay.visible = false
	root.add_child(_end_overlay)

	var e_center := CenterContainer.new()
	e_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(e_center)

	var e_panel := PanelContainer.new()
	e_panel.custom_minimum_size = Vector2(420, 260)
	e_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.20, 0.97), Color(0.98, 0.82, 0.18, 0.85), 18))
	e_center.add_child(e_panel)

	var ev := VBoxContainer.new()
	ev.alignment = BoxContainer.ALIGNMENT_CENTER
	ev.add_theme_constant_override("separation", 14)
	e_panel.add_child(ev)

	_end_title_lbl = Label.new()
	_end_title_lbl.text = "MAC SONUCU"
	_end_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title_lbl.add_theme_font_size_override("font_size", 28)
	_end_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	ev.add_child(_end_title_lbl)

	_end_score_lbl = Label.new()
	_end_score_lbl.text = "Turkiye 2 - 1 Ingiltere"
	_end_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_score_lbl.add_theme_font_size_override("font_size", 22)
	ev.add_child(_end_score_lbl)

	var e_restart := Button.new()
	e_restart.text = "Rovans Maci (Tekrar Oyna)"
	e_restart.custom_minimum_size = Vector2(0, 44)
	e_restart.pressed.connect(func(): restart_requested.emit())
	ev.add_child(e_restart)

	var e_menu := Button.new()
	e_menu.text = "Ana Menuye Don"
	e_menu.custom_minimum_size = Vector2(0, 44)
	e_menu.pressed.connect(func(): main_menu_requested.emit())
	ev.add_child(e_menu)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _end_overlay.visible:
		set_paused(not _is_menu_open)
		get_viewport().set_input_as_handled()

func set_paused(paused: bool) -> void:
	_is_menu_open = paused
	if not NetworkManager.is_online:
		get_tree().paused = paused
	_pause_overlay.visible = paused

func setup_teams(home_team: Dictionary, away_team: Dictionary, mode_text: String) -> void:
	_home_name_lbl.text = String(home_team.get("short", "EV"))
	_away_name_lbl.text = String(away_team.get("short", "DEP"))
	var hcol: Color = home_team.get("jersey", Color.RED)
	var acol: Color = away_team.get("jersey", Color.BLUE)
	_home_color_rect.color = hcol
	_away_color_rect.color = acol
	if _radar != null:
		_radar.set_team_colors(hcol, acol)
	_mode_lbl.text = mode_text

func update_radar(home_players: Array[SoccerPlayer], away_players: Array[SoccerPlayer], active_player: SoccerPlayer, ball: SoccerBall, half_len: float, half_wid: float) -> void:
	if _radar != null:
		_radar.update_positions(home_players, away_players, active_player, ball, half_len, half_wid)

func show_event_toast(msg: String, text_color: Color = Color(1.0, 0.92, 0.40), duration: float = 1.65) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", text_color)
	_toast_panel.visible = true
	_toast_timer = duration

func update_mute_label(is_muted: bool) -> void:
	if _mute_lbl != null:
		_mute_lbl.text = "Ses [M]: Kapali" if is_muted else "Ses [M]: Acik"
		_mute_lbl.add_theme_color_override("font_color", Color(0.95, 0.45, 0.42) if is_muted else Color(0.45, 0.94, 0.72))

func update_score_and_time(home_score: int, away_score: int, seconds_left: float) -> void:
	_score_lbl.text = "%d  -  %d" % [home_score, away_score]
	var total := maxi(0, int(ceilf(seconds_left)))
	var mins := total / 60
	var secs := total % 60
	_timer_lbl.text = "%02d:%02d" % [mins, secs]

func update_player_state(player_label: String, stamina_val: float, shot_ratio: float, hint_text: String) -> void:
	_player_name_lbl.text = player_label
	_stamina_bar.value = stamina_val
	_shot_bar.value = shot_ratio * 100.0
	_hint_lbl.text = hint_text

func update_camera_label(cam_label: String) -> void:
	_camera_lbl.text = "Kamera [C]: %s" % cam_label

func show_goal_banner(team_name: String, scorer_text: String) -> void:
	_goal_title_lbl.text = "GOOOOL!"
	_goal_sub_lbl.text = "%s  (%s)" % [team_name, scorer_text]
	_goal_banner.visible = true

func hide_goal_banner() -> void:
	_goal_banner.visible = false

func show_match_end(title: String, score_summary: String) -> void:
	_end_title_lbl.text = title
	_end_score_lbl.text = score_summary
	_end_overlay.visible = true
