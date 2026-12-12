extends Control

var _mode_option: OptionButton
var _lock_check: CheckButton
var _duration_option: OptionButton
var _home_option: OptionButton
var _away_option: OptionButton
var _home_swatch: ColorRect
var _away_swatch: ColorRect
var _char_summary_lbl: Label
var _char_stats_lbl: Label
var _team_ids: Array[String] = []

func _ready() -> void:
	_team_ids = GameConfig.get_team_ids()
	_build_ui()
	_sync_ui_from_config()

func _make_card_style(bg: Color, border: Color, radius: int = 16, pad_h: int = 24, pad_v: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Arka plan koyu stadyum rengi
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.14)
	add_child(bg)

	# Alt yesil saha vurgu seridi
	var pitch_bar := ColorRect.new()
	pitch_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pitch_bar.offset_top = -10
	pitch_bar.color = Color(0.12, 0.72, 0.46)
	add_child(pitch_bar)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(740, 560)
	panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.08, 0.13, 0.20, 0.96), Color(0.15, 0.78, 0.56, 0.65), 18))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	# Baslik
	var title := Label.new()
	title.text = "HALISAHA 3D  •  PRO ARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.22, 0.94, 0.68))
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "7v7 Hali Saha (Tek Karakter)  •  3D Karakter Olusturucu  •  11v11 Klasik Takim Maci"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color(0.74, 0.82, 0.90))
	vbox.add_child(subtitle)

	vbox.add_child(HSeparator.new())

	# 1) Oyun Modu & Sure
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 14)
	vbox.add_child(mode_row)

	var mode_lbl := Label.new()
	mode_lbl.text = "Oyun Modu:"
	mode_lbl.custom_minimum_size = Vector2(140, 0)
	mode_row.add_child(mode_lbl)

	_mode_option = OptionButton.new()
	_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_option.add_item("7v7 Hali Saha (Tek Karakter Kilidi - Pro Kamera)", GameConfig.MatchMode.HALI_SAHA_7V7)
	_mode_option.add_item("11v11 Klasik Mac (Takim Kontrolu - TV Kamera)", GameConfig.MatchMode.KLASIK_11V11)
	_mode_option.add_item("5v5 Hizli Hali Saha (Tek Karakter Kilidi)", GameConfig.MatchMode.HIZLI_5V5)
	_mode_option.item_selected.connect(_on_mode_selected)
	mode_row.add_child(_mode_option)

	var dur_lbl := Label.new()
	dur_lbl.text = "Sure:"
	mode_row.add_child(dur_lbl)

	_duration_option = OptionButton.new()
	_duration_option.add_item("2 Dk", 120)
	_duration_option.add_item("3 Dk", 180)
	_duration_option.add_item("5 Dk", 300)
	mode_row.add_child(_duration_option)

	# Tek oyuncu kilidi secenegi
	_lock_check = CheckButton.new()
	_lock_check.text = "Tek Karakter Kilidi (Aciksa sadece kendi oyuncunu kontrol edersin; kapaliysa Tab ile oyuncu degisir)"
	vbox.add_child(_lock_check)

	# 2) Kendi Karakterin Karti + 3D Studyo Butonu
	var char_panel := PanelContainer.new()
	char_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.06, 0.11, 0.18, 0.95), Color(0.18, 0.78, 0.92, 0.55), 12, 16, 10))
	vbox.add_child(char_panel)

	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 14)
	char_panel.add_child(char_row)

	var char_info := VBoxContainer.new()
	char_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_info.add_theme_constant_override("separation", 4)
	char_row.add_child(char_info)

	_char_summary_lbl = Label.new()
	_char_summary_lbl.text = "#10 Kaptan  •  Forvet (FWD)  •  86 OVR"
	_char_summary_lbl.add_theme_font_size_override("font_size", 18)
	_char_summary_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34))
	char_info.add_child(_char_summary_lbl)

	_char_stats_lbl = Label.new()
	_char_stats_lbl.text = "Hiz: 6  |  Sut: 6  |  Pas/Calim: 6  |  Dayaniklilik: 6"
	_char_stats_lbl.add_theme_font_size_override("font_size", 13)
	_char_stats_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96))
	char_info.add_child(_char_stats_lbl)

	var edit_char_btn := Button.new()
	edit_char_btn.text = "3D KARAKTER OLUSTUR / DUZENLE"
	edit_char_btn.custom_minimum_size = Vector2(250, 46)
	edit_char_btn.add_theme_font_size_override("font_size", 14)
	edit_char_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.10, 0.42, 0.68), Color(0.28, 0.88, 1.0), 10, 14, 8))
	edit_char_btn.pressed.connect(_on_open_character_creator)
	char_row.add_child(edit_char_btn)

	vbox.add_child(HSeparator.new())

	# 3) Takim Secimi (Ev Sahibi vs Deplasman)
	var teams_grid := HBoxContainer.new()
	teams_grid.add_theme_constant_override("separation", 20)
	vbox.add_child(teams_grid)

	# Ev Sahibi
	var home_box := VBoxContainer.new()
	home_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_box.add_theme_constant_override("separation", 8)
	teams_grid.add_child(home_box)

	var h_lbl := Label.new()
	h_lbl.text = "SENIN TAKIMIN (EV SAHIBI)"
	h_lbl.add_theme_color_override("font_color", Color(0.35, 0.94, 0.72))
	home_box.add_child(h_lbl)

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 10)
	home_box.add_child(h_row)

	_home_swatch = ColorRect.new()
	_home_swatch.custom_minimum_size = Vector2(28, 34)
	h_row.add_child(_home_swatch)

	_home_option = OptionButton.new()
	_home_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_option.item_selected.connect(_on_team_selection_changed)
	h_row.add_child(_home_option)

	# VS
	var vs_lbl := Label.new()
	vs_lbl.text = "VS"
	vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_lbl.add_theme_font_size_override("font_size", 24)
	vs_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.22))
	teams_grid.add_child(vs_lbl)

	# Deplasman
	var away_box := VBoxContainer.new()
	away_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_box.add_theme_constant_override("separation", 8)
	teams_grid.add_child(away_box)

	var a_lbl := Label.new()
	a_lbl.text = "RAKIP TAKIM (DEPLASMAN)"
	a_lbl.add_theme_color_override("font_color", Color(0.98, 0.54, 0.45))
	away_box.add_child(a_lbl)

	var a_row := HBoxContainer.new()
	a_row.add_theme_constant_override("separation", 10)
	away_box.add_child(a_row)

	_away_swatch = ColorRect.new()
	_away_swatch.custom_minimum_size = Vector2(28, 34)
	a_row.add_child(_away_swatch)

	_away_option = OptionButton.new()
	_away_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_away_option.item_selected.connect(_on_team_selection_changed)
	a_row.add_child(_away_option)

	# Takimlari doldur
	for tid in _team_ids:
		var t: Dictionary = GameConfig.get_team(tid)
		var label_str := "%s  [%s - %d]" % [t["name"], t["category"], int(t["rating"])]
		_home_option.add_item(label_str)
		_away_option.add_item(label_str)

	# Kontrol ozeti
	var info := Label.new()
	info.text = "Kontroller: WASD Hareket  •  Shift Depar  •  V/R Calim  •  Space Sut  •  E Pas / Pas Iste  •  Q Havadan Pas  •  F Mudahale  •  C Kamera  •  M Ses"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	vbox.add_child(info)

	# Baslat Butonu
	var start_btn := Button.new()
	start_btn.text = "MACA BASLA"
	start_btn.custom_minimum_size = Vector2(0, 54)
	start_btn.add_theme_font_size_override("font_size", 22)
	var btn_style := _make_card_style(Color(0.10, 0.64, 0.42), Color(0.28, 0.96, 0.68), 12, 16, 10)
	start_btn.add_theme_stylebox_override("normal", btn_style)
	start_btn.pressed.connect(_on_start_pressed)
	vbox.add_child(start_btn)

	# IP Cok Oyunculu Odalar (14'lu / 10'lu / 1v1) Butonu
	var mp_btn := Button.new()
	mp_btn.text = "IP COK OYUNCULU ODALAR  (14'lu 7v7 / 10'lu 5v5 / 1v1)"
	mp_btn.custom_minimum_size = Vector2(0, 46)
	mp_btn.add_theme_font_size_override("font_size", 16)
	mp_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.14, 0.34, 0.68), Color(0.36, 0.78, 1.0), 12, 16, 8))
	mp_btn.pressed.connect(_on_open_multiplayer_lobby)
	vbox.add_child(mp_btn)

func _sync_ui_from_config() -> void:
	for i in range(_mode_option.item_count):
		if _mode_option.get_item_id(i) == int(GameConfig.match_mode):
			_mode_option.select(i)
			break

	_lock_check.button_pressed = GameConfig.player_lock

	for i in range(_duration_option.item_count):
		if _duration_option.get_item_id(i) == GameConfig.match_duration_sec:
			_duration_option.select(i)
			break

	var cp: Dictionary = GameConfig.custom_player
	var role_name: String = GameConfig.get_role_display_name(String(cp.get("role", "FWD")))
	var ovr: int = GameConfig.get_custom_player_ovr()
	_char_summary_lbl.text = "#%d %s  •  %s  •  %d OVR" % [int(cp.get("number", 10)), String(cp.get("name", "Kaptan")), role_name, ovr]
	_char_stats_lbl.text = "Hiz: %d  |  Sut: %d  |  Pas/Calim: %d  |  Dayaniklilik: %d" % [
		int(cp.get("stat_pace", 6)),
		int(cp.get("stat_shooting", 6)),
		int(cp.get("stat_passing", 6)),
		int(cp.get("stat_stamina", 6))
	]

	var home_idx := _team_ids.find(GameConfig.home_team_id)
	var away_idx := _team_ids.find(GameConfig.away_team_id)
	_home_option.select(maxi(0, home_idx))
	_away_option.select(maxi(1, away_idx))
	_refresh_swatches()

func _on_mode_selected(index: int) -> void:
	var mode_id := _mode_option.get_item_id(index)
	if mode_id == int(GameConfig.MatchMode.KLASIK_11V11):
		_lock_check.button_pressed = false
	else:
		_lock_check.button_pressed = true

func _on_team_selection_changed(_index: int) -> void:
	_refresh_swatches()

func _refresh_swatches() -> void:
	var hid := _team_ids[_home_option.selected]
	var aid := _team_ids[_away_option.selected]
	_home_swatch.color = GameConfig.get_team(hid)["jersey"]
	_away_swatch.color = GameConfig.get_team(aid)["jersey"]

func _on_start_pressed() -> void:
	var mode_id := _mode_option.get_item_id(_mode_option.selected)
	match mode_id:
		0:
			GameConfig.match_mode = GameConfig.MatchMode.HALI_SAHA_7V7
		1:
			GameConfig.match_mode = GameConfig.MatchMode.KLASIK_11V11
		2:
			GameConfig.match_mode = GameConfig.MatchMode.HIZLI_5V5
		_:
			GameConfig.match_mode = GameConfig.MatchMode.HALI_SAHA_7V7
	GameConfig.player_lock = _lock_check.button_pressed
	GameConfig.default_camera = GameConfig.CameraMode.PRO_THIRD_PERSON if GameConfig.player_lock else GameConfig.CameraMode.BROADCAST
	GameConfig.match_duration_sec = _duration_option.get_item_id(_duration_option.selected)
	GameConfig.home_team_id = _team_ids[_home_option.selected]
	GameConfig.away_team_id = _team_ids[_away_option.selected]
	NetworkManager.leave_room()

	get_tree().change_scene_to_file("res://scenes/Match.tscn")

func _on_open_character_creator() -> void:
	GameConfig.home_team_id = _team_ids[_home_option.selected]
	GameConfig.away_team_id = _team_ids[_away_option.selected]
	get_tree().change_scene_to_file("res://scenes/CharacterCreator.tscn")

func _on_open_multiplayer_lobby() -> void:
	GameConfig.home_team_id = _team_ids[_home_option.selected]
	GameConfig.away_team_id = _team_ids[_away_option.selected]
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
