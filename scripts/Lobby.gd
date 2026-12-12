extends Control

const ROLE_CODES: Array[String] = ["FWD", "MID", "DEF", "GK"]

var _connect_view: Control = null
var _room_view: Control = null
var _status_lbl: Label = null

# Baglanti ekrani kontrolleri
var _host_room_type_opt: OptionButton = null
var _host_port_spin: SpinBox = null
var _join_ip_edit: LineEdit = null
var _join_port_spin: SpinBox = null
var _lan_ip_text: String = "127.0.0.1"

# Aktif oda ekrani kontrolleri
var _room_header_lbl: Label = null
var _room_type_opt: OptionButton = null
var _home_team_opt: OptionButton = null
var _away_team_opt: OptionButton = null
var _dur_opt: OptionButton = null
var _home_list_vbox: VBoxContainer = null
var _away_list_vbox: VBoxContainer = null
var _home_title_lbl: Label = null
var _away_title_lbl: Label = null
var _my_role_opt: OptionButton = null
var _ready_btn: Button = null
var _start_btn: Button = null

var _team_ids: Array[String] = []
var _suppress_sync_signals: bool = false

func _ready() -> void:
	_team_ids = GameConfig.get_team_ids()
	var ips: Array[String] = NetworkManager.get_local_lan_ips()
	_lan_ip_text = ips[0] if ips.size() > 0 else "127.0.0.1"

	_build_ui()

	NetworkManager.lobby_state_changed.connect(_refresh_view)
	NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.server_disconnected.connect(_on_server_disconnected)
	NetworkManager.match_start_requested.connect(_on_match_start_requested)

	_refresh_view()

func _make_style(bg: Color, border: Color, radius: int = 14, pad_h: int = 18, pad_v: int = 14) -> StyleBoxFlat:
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

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.08, 0.13)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	# Ust Baslik
	var top_bar := HBoxContainer.new()
	root_vbox.add_child(top_bar)

	var title := Label.new()
	title.text = "IP COK OYUNCULU ODALAR  •  14'LU / 10'LU / 1v1"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.24, 0.94, 0.70))
	top_bar.add_child(title)

	var back_btn := Button.new()
	back_btn.text = "Ana Menuye Don"
	back_btn.custom_minimum_size = Vector2(150, 38)
	back_btn.pressed.connect(_on_back_to_menu)
	top_bar.add_child(back_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "Oda kurarak yerel IP'nizi arkadaslariniza verin veya bir odanin IP adresine katilin."
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.95))
	root_vbox.add_child(_status_lbl)

	# --- 1) BAGLANTI EKRANI (ODA KUR / IP ILE KATIL) ---
	_connect_view = VBoxContainer.new()
	_connect_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_connect_view.add_theme_constant_override("separation", 14)
	root_vbox.add_child(_connect_view)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	_connect_view.add_child(split)

	# SOL KART: ODA KUR (HOST)
	var host_card := PanelContainer.new()
	host_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.13, 0.20, 0.96), Color(0.18, 0.84, 0.60, 0.7), 16, 22, 18))
	split.add_child(host_card)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 14)
	host_card.add_child(hv)

	var ht := Label.new()
	ht.text = "ODA KUR (SUNUCU / HOST)"
	ht.add_theme_font_size_override("font_size", 22)
	ht.add_theme_color_override("font_color", Color(0.30, 0.96, 0.72))
	hv.add_child(ht)

	var h_desc := Label.new()
	h_desc.text = "14'lu (7v7) veya 10'lu (5v5) odada herkes kendi karakteriyle tek 1 oyuncuyu yonetir. Bos kalan yerleri yapay zeka tamamlar."
	h_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h_desc.add_theme_font_size_override("font_size", 13)
	h_desc.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	hv.add_child(h_desc)

	var htype_lbl := Label.new()
	htype_lbl.text = "Oda Tipi Sec:"
	hv.add_child(htype_lbl)

	_host_room_type_opt = OptionButton.new()
	_populate_room_type_option(_host_room_type_opt)
	hv.add_child(_host_room_type_opt)

	var hport_row := HBoxContainer.new()
	hport_row.add_theme_constant_override("separation", 10)
	hv.add_child(hport_row)

	var hpl := Label.new()
	hpl.text = "Port:"
	hport_row.add_child(hpl)

	_host_port_spin = SpinBox.new()
	_host_port_spin.min_value = 1024
	_host_port_spin.max_value = 65535
	_host_port_spin.value = NetworkManager.DEFAULT_PORT
	_host_port_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hport_row.add_child(_host_port_spin)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 10)
	hv.add_child(ip_row)

	var my_ip_lbl := Label.new()
	my_ip_lbl.text = "Senin Yerel IP'n: %s" % _lan_ip_text
	my_ip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	my_ip_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
	ip_row.add_child(my_ip_lbl)

	var copy_ip_btn := Button.new()
	copy_ip_btn.text = "IP Kopyala"
	copy_ip_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_lan_ip_text)
		_status_lbl.text = "Yerel IP panoya kopyalandi: %s" % _lan_ip_text
	)
	ip_row.add_child(copy_ip_btn)

	var host_btn := Button.new()
	host_btn.text = "ODAYI KUR"
	host_btn.custom_minimum_size = Vector2(0, 52)
	host_btn.add_theme_font_size_override("font_size", 20)
	host_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.62, 0.42), Color(0.28, 0.96, 0.68), 12, 16, 10))
	host_btn.pressed.connect(_on_host_pressed)
	hv.add_child(host_btn)

	# SAG KART: IP ILE ODAYA KATIL (JOIN)
	var join_card := PanelContainer.new()
	join_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.13, 0.20, 0.96), Color(0.22, 0.72, 0.98, 0.7), 16, 22, 18))
	split.add_child(join_card)

	var jv := VBoxContainer.new()
	jv.add_theme_constant_override("separation", 14)
	join_card.add_child(jv)

	var jt := Label.new()
	jt.text = "IP ILE ODAYA KATIL"
	jt.add_theme_font_size_override("font_size", 22)
	jt.add_theme_color_override("font_color", Color(0.32, 0.86, 1.0))
	jv.add_child(jt)

	var j_desc := Label.new()
	j_desc.text = "Odayi kuran arkadasinin IP adresini gir. Ayni bilgisayarda test etmek icin 127.0.0.1 yazabilirsin."
	j_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	j_desc.add_theme_font_size_override("font_size", 13)
	j_desc.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	jv.add_child(j_desc)

	var ip_in_lbl := Label.new()
	ip_in_lbl.text = "Oda IP Adresi:"
	jv.add_child(ip_in_lbl)

	_join_ip_edit = LineEdit.new()
	_join_ip_edit.text = "127.0.0.1"
	_join_ip_edit.placeholder_text = "Orn: 192.168.1.25 veya 127.0.0.1"
	jv.add_child(_join_ip_edit)

	var jport_row := HBoxContainer.new()
	jport_row.add_theme_constant_override("separation", 10)
	jv.add_child(jport_row)

	var jpl := Label.new()
	jpl.text = "Port:"
	jport_row.add_child(jpl)

	_join_port_spin = SpinBox.new()
	_join_port_spin.min_value = 1024
	_join_port_spin.max_value = 65535
	_join_port_spin.value = NetworkManager.DEFAULT_PORT
	_join_port_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jport_row.add_child(_join_port_spin)

	var cp: Dictionary = GameConfig.custom_player
	var my_char_lbl := Label.new()
	my_char_lbl.text = "Katilacagin Karakter: #%d %s (%s)" % [
		int(cp.get("number", 10)),
		String(cp.get("name", "Kaptan")),
		String(cp.get("role", "FWD"))
	]
	my_char_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.42))
	jv.add_child(my_char_lbl)

	var join_btn := Button.new()
	join_btn.text = "ODAYA KATIL"
	join_btn.custom_minimum_size = Vector2(0, 52)
	join_btn.add_theme_font_size_override("font_size", 20)
	join_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.44, 0.72), Color(0.32, 0.88, 1.0), 12, 16, 10))
	join_btn.pressed.connect(_on_join_pressed)
	jv.add_child(join_btn)

	var tip := Label.new()
	tip.text = "Ipucu: Farkli internetlerdeki arkadaslarla IP uzerinden oynamak icin Radmin VPN / ZeroTier kullanip oradaki IP'yi yazmaniz yeterlidir."
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.65, 0.74, 0.84))
	_connect_view.add_child(tip)

	# --- 2) AKTIF ODA LOBISI ---
	_room_view = VBoxContainer.new()
	_room_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_room_view.add_theme_constant_override("separation", 12)
	_room_view.visible = false
	root_vbox.add_child(_room_view)

	# Oda Ust Bilgi & Ayarlar
	var settings_panel := PanelContainer.new()
	settings_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.13, 0.20, 0.96), Color(0.20, 0.82, 0.65, 0.55), 14, 16, 12))
	_room_view.add_child(settings_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	settings_panel.add_child(sv)

	var sh_row := HBoxContainer.new()
	sh_row.add_theme_constant_override("separation", 10)
	sv.add_child(sh_row)

	_room_header_lbl = Label.new()
	_room_header_lbl.text = "ODA AKTIF"
	_room_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_header_lbl.add_theme_font_size_override("font_size", 18)
	_room_header_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	sh_row.add_child(_room_header_lbl)

	var copy2_btn := Button.new()
	copy2_btn.text = "IP Kopyala (%s:%d)" % [_lan_ip_text, NetworkManager.DEFAULT_PORT]
	copy2_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_lan_ip_text)
		_status_lbl.text = "Oda IP adresi panoya kopyalandi: %s" % _lan_ip_text
	)
	sh_row.add_child(copy2_btn)

	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 10)
	sv.add_child(cfg_row)

	_room_type_opt = OptionButton.new()
	_room_type_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_populate_room_type_option(_room_type_opt)
	_room_type_opt.item_selected.connect(_on_host_setting_changed)
	cfg_row.add_child(_room_type_opt)

	_home_team_opt = OptionButton.new()
	_away_team_opt = OptionButton.new()
	for tid: String in _team_ids:
		var t: Dictionary = GameConfig.get_team(tid)
		_home_team_opt.add_item(String(t["name"]))
		_away_team_opt.add_item(String(t["name"]))
	_home_team_opt.item_selected.connect(_on_host_setting_changed)
	_away_team_opt.item_selected.connect(_on_host_setting_changed)
	cfg_row.add_child(_home_team_opt)

	var vs_s := Label.new()
	vs_s.text = "VS"
	cfg_row.add_child(vs_s)
	cfg_row.add_child(_away_team_opt)

	_dur_opt = OptionButton.new()
	_dur_opt.add_item("2 Dk", 120)
	_dur_opt.add_item("3 Dk", 180)
	_dur_opt.add_item("5 Dk", 300)
	_dur_opt.item_selected.connect(_on_host_setting_changed)
	cfg_row.add_child(_dur_opt)

	# Takim Listeleri (Ev Sahibi & Deplasman)
	var teams_split := HBoxContainer.new()
	teams_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	teams_split.add_theme_constant_override("separation", 16)
	_room_view.add_child(teams_split)

	var home_panel := PanelContainer.new()
	home_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.18, 0.94), Color(0.24, 0.88, 0.62, 0.6), 14, 14, 12))
	teams_split.add_child(home_panel)

	var hcol := VBoxContainer.new()
	hcol.add_theme_constant_override("separation", 8)
	home_panel.add_child(hcol)

	_home_title_lbl = Label.new()
	_home_title_lbl.text = "EV SAHIBI TAKIMI"
	_home_title_lbl.add_theme_font_size_override("font_size", 17)
	_home_title_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.72))
	hcol.add_child(_home_title_lbl)

	var h_scroll := ScrollContainer.new()
	h_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hcol.add_child(h_scroll)

	_home_list_vbox = VBoxContainer.new()
	_home_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_list_vbox.add_theme_constant_override("separation", 6)
	h_scroll.add_child(_home_list_vbox)

	var away_panel := PanelContainer.new()
	away_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.18, 0.94), Color(0.95, 0.48, 0.38, 0.6), 14, 14, 12))
	teams_split.add_child(away_panel)

	var acol := VBoxContainer.new()
	acol.add_theme_constant_override("separation", 8)
	away_panel.add_child(acol)

	_away_title_lbl = Label.new()
	_away_title_lbl.text = "DEPLASMAN TAKIMI"
	_away_title_lbl.add_theme_font_size_override("font_size", 17)
	_away_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.56, 0.46))
	acol.add_child(_away_title_lbl)

	var a_scroll := ScrollContainer.new()
	a_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	acol.add_child(a_scroll)

	_away_list_vbox = VBoxContainer.new()
	_away_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_away_list_vbox.add_theme_constant_override("separation", 6)
	a_scroll.add_child(_away_list_vbox)

	# Alt Kontrol Cubugu (Takim degis, Mevki sec, Hazir, Baslat, Ayril)
	var ctrl_panel := PanelContainer.new()
	ctrl_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.19, 0.96), Color(1, 1, 1, 0.14), 14, 16, 12))
	_room_view.add_child(ctrl_panel)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	ctrl_panel.add_child(crow)

	var btn_t0 := Button.new()
	btn_t0.text = "Ev Sahibi'ne Gec"
	btn_t0.pressed.connect(func(): _update_my_slot_team(0))
	crow.add_child(btn_t0)

	var btn_t1 := Button.new()
	btn_t1.text = "Deplasman'a Gec"
	btn_t1.pressed.connect(func(): _update_my_slot_team(1))
	crow.add_child(btn_t1)

	var role_lbl := Label.new()
	role_lbl.text = "Mevki:"
	crow.add_child(role_lbl)

	_my_role_opt = OptionButton.new()
	for rc: String in ROLE_CODES:
		_my_role_opt.add_item(GameConfig.get_role_display_name(rc))
	_my_role_opt.item_selected.connect(_on_my_role_selected)
	crow.add_child(_my_role_opt)

	_ready_btn = Button.new()
	_ready_btn.text = "Hazir Degil"
	_ready_btn.toggle_mode = true
	_ready_btn.custom_minimum_size = Vector2(125, 42)
	_ready_btn.toggled.connect(_on_ready_toggled)
	crow.add_child(_ready_btn)

	_start_btn = Button.new()
	_start_btn.text = "MACI BASLAT"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size = Vector2(180, 44)
	_start_btn.add_theme_font_size_override("font_size", 18)
	_start_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.64, 0.42), Color(0.28, 0.96, 0.68), 10, 14, 8))
	_start_btn.pressed.connect(_on_start_match_pressed)
	crow.add_child(_start_btn)

	var leave_btn := Button.new()
	leave_btn.text = "Odadan Ayril"
	leave_btn.custom_minimum_size = Vector2(120, 42)
	leave_btn.add_theme_stylebox_override("normal", _make_style(Color(0.58, 0.14, 0.16), Color(0.95, 0.35, 0.35), 10, 12, 8))
	leave_btn.pressed.connect(_on_leave_room_pressed)
	crow.add_child(leave_btn)

func _populate_room_type_option(opt: OptionButton) -> void:
	opt.clear()
	opt.add_item("14'lu Oda (7v7 - Herkes 1 Oyuncu)", NetworkManager.RoomType.ROOM_14_7V7)
	opt.add_item("10'lu Oda (5v5 - Herkes 1 Oyuncu)", NetworkManager.RoomType.ROOM_10_5V5)
	opt.add_item("1v1 Karsilikli Takim Maci (7v7)", NetworkManager.RoomType.VERSUS_1V1_7V7)
	opt.add_item("1v1 Karsilikli Takim Maci (11v11)", NetworkManager.RoomType.VERSUS_1V1_11V11)

func _refresh_view() -> void:
	var in_room: bool = NetworkManager.is_online
	_connect_view.visible = not in_room
	_room_view.visible = in_room
	if not in_room:
		return

	_suppress_sync_signals = true
	var max_p: int = NetworkManager.get_max_players_for_room(NetworkManager.room_type)
	var cur_p: int = NetworkManager.peers.size()
	var role_tag: String = "HOST" if NetworkManager.is_host() else "KATILIMCI"
	_room_header_lbl.text = "[%s]  %s  •  Oyuncular: %d / %d  •  Port: %d" % [
		role_tag,
		NetworkManager.get_room_type_label(NetworkManager.room_type),
		cur_p,
		max_p,
		NetworkManager.current_port
	]

	var host_can_edit: bool = NetworkManager.is_host()
	_room_type_opt.disabled = not host_can_edit
	_home_team_opt.disabled = not host_can_edit
	_away_team_opt.disabled = not host_can_edit
	_dur_opt.disabled = not host_can_edit
	_start_btn.visible = host_can_edit

	for i in range(_room_type_opt.item_count):
		if _room_type_opt.get_item_id(i) == NetworkManager.room_type:
			_room_type_opt.select(i)
			break
	_home_team_opt.select(maxi(0, _team_ids.find(NetworkManager.home_team_id)))
	_away_team_opt.select(maxi(1, _team_ids.find(NetworkManager.away_team_id)))
	for i in range(_dur_opt.item_count):
		if _dur_opt.get_item_id(i) == NetworkManager.match_duration_sec:
			_dur_opt.select(i)
			break

	var hteam: Dictionary = GameConfig.get_team(NetworkManager.home_team_id)
	var ateam: Dictionary = GameConfig.get_team(NetworkManager.away_team_id)
	_home_title_lbl.text = "EV SAHIBI: %s" % String(hteam["name"])
	_away_title_lbl.text = "DEPLASMAN: %s" % String(ateam["name"])

	var my_id: int = NetworkManager.get_my_peer_id()
	var is_lock_room: bool = NetworkManager.is_room_player_lock(NetworkManager.room_type)
	_my_role_opt.disabled = not is_lock_room

	if NetworkManager.peers.has(my_id):
		var my_entry: Dictionary = NetworkManager.peers[my_id]
		var r_idx: int = ROLE_CODES.find(String(my_entry.get("role", "FWD")))
		_my_role_opt.select(maxi(0, r_idx))
		var is_rdy: bool = bool(my_entry.get("ready", false))
		_ready_btn.button_pressed = is_rdy
		_ready_btn.text = "HAZIR!" if is_rdy else "Hazir Ol"

	_rebuild_team_lists()
	_suppress_sync_signals = false

func _rebuild_team_lists() -> void:
	for c in _home_list_vbox.get_children():
		c.queue_free()
	for c in _away_list_vbox.get_children():
		c.queue_free()

	var my_id: int = NetworkManager.get_my_peer_id()
	var is_lock_room: bool = NetworkManager.is_room_player_lock(NetworkManager.room_type)
	var home_humans: int = 0
	var away_humans: int = 0

	for pid_var in NetworkManager.peers.keys():
		var pid: int = int(pid_var)
		var entry: Dictionary = NetworkManager.peers[pid]
		var prof: Dictionary = entry.get("profile", {})
		var tid: int = int(entry.get("team_id", 0))
		var role_str: String = String(entry.get("role", "FWD")) if is_lock_room else "TAKIM"
		var rdy_str: String = "[HAZIR]" if bool(entry.get("ready", false)) else "[BEKLIYOR]"
		var you_tag: String = " (SEN)" if pid == my_id else ""
		var host_tag: String = " [HOST]" if pid == 1 else ""

		var row_lbl := Label.new()
		row_lbl.text = "#%d %s%s%s  •  %s  %s" % [
			int(prof.get("number", 10)),
			String(prof.get("name", "Oyuncu")),
			you_tag,
			host_tag,
			role_str,
			rdy_str
		]
		row_lbl.add_theme_font_size_override("font_size", 15)
		row_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.42) if pid == my_id else Color(0.92, 0.96, 1.0))

		if tid == 0:
			_home_list_vbox.add_child(row_lbl)
			home_humans += 1
		else:
			_away_list_vbox.add_child(row_lbl)
			away_humans += 1

	var per_side: int = 7 if NetworkManager.room_type == NetworkManager.RoomType.ROOM_14_7V7 else (5 if NetworkManager.room_type == NetworkManager.RoomType.ROOM_10_5V5 else (11 if NetworkManager.room_type == NetworkManager.RoomType.VERSUS_1V1_11V11 else 7))
	var rem_h: int = maxi(0, per_side - home_humans)
	var rem_a: int = maxi(0, per_side - away_humans)

	var ai_h := Label.new()
	ai_h.text = "+ %d bos slot yapay zeka (AI) ile doldurulacak" % rem_h
	ai_h.add_theme_font_size_override("font_size", 13)
	ai_h.add_theme_color_override("font_color", Color(0.58, 0.68, 0.78))
	_home_list_vbox.add_child(ai_h)

	var ai_a := Label.new()
	ai_a.text = "+ %d bos slot yapay zeka (AI) ile doldurulacak" % rem_a
	ai_a.add_theme_font_size_override("font_size", 13)
	ai_a.add_theme_color_override("font_color", Color(0.58, 0.68, 0.78))
	_away_list_vbox.add_child(ai_a)

func _on_host_pressed() -> void:
	var port: int = int(_host_port_spin.value)
	var r_type: int = _host_room_type_opt.get_item_id(_host_room_type_opt.selected)
	var err: Error = NetworkManager.host_room(port, r_type)
	if err != OK:
		_status_lbl.text = "Oda kurulamadi! Port %d baska bir uygulama tarafindan kullaniliyor olabilir." % port
	else:
		_status_lbl.text = "Oda kuruldu! Arkadaslariniz %s:%d adresine baglanabilir." % [_lan_ip_text, port]
		_refresh_view()

func _on_join_pressed() -> void:
	var ip: String = _join_ip_edit.text.strip_edges()
	var port: int = int(_join_port_spin.value)
	_status_lbl.text = "%s:%d adresine baglaniliyor..." % [ip, port]
	var err: Error = NetworkManager.join_room(ip, port)
	if err != OK:
		_status_lbl.text = "Baglanti baslatilamadi (Hata kodu: %d)." % err

func _on_connection_succeeded() -> void:
	_status_lbl.text = "Odaya baglanildi! Takimini ve mevkini secip Hazir ol."
	_refresh_view()

func _on_connection_failed(reason: String) -> void:
	_status_lbl.text = reason
	_refresh_view()

func _on_server_disconnected() -> void:
	_status_lbl.text = "Sunucu odadan ayrildi veya baglanti koptu."
	_refresh_view()

func _on_host_setting_changed(_idx: int) -> void:
	if _suppress_sync_signals or not NetworkManager.is_host():
		return
	var r_type: int = _room_type_opt.get_item_id(_room_type_opt.selected)
	var hid: String = _team_ids[_home_team_opt.selected]
	var aid: String = _team_ids[_away_team_opt.selected]
	var dur: int = _dur_opt.get_item_id(_dur_opt.selected)
	NetworkManager.host_update_room_settings(r_type, hid, aid, dur)

func _update_my_slot_team(new_team_id: int) -> void:
	var my_id: int = NetworkManager.get_my_peer_id()
	if not NetworkManager.peers.has(my_id):
		return
	var entry: Dictionary = NetworkManager.peers[my_id]
	NetworkManager.request_update_my_slot(new_team_id, String(entry.get("role", "FWD")), bool(entry.get("ready", false)))

func _on_my_role_selected(idx: int) -> void:
	if _suppress_sync_signals:
		return
	var my_id: int = NetworkManager.get_my_peer_id()
	if not NetworkManager.peers.has(my_id):
		return
	var entry: Dictionary = NetworkManager.peers[my_id]
	var new_role: String = ROLE_CODES[clampi(idx, 0, ROLE_CODES.size() - 1)]
	NetworkManager.request_update_my_slot(int(entry.get("team_id", 0)), new_role, bool(entry.get("ready", false)))

func _on_ready_toggled(pressed: bool) -> void:
	if _suppress_sync_signals:
		return
	var my_id: int = NetworkManager.get_my_peer_id()
	if not NetworkManager.peers.has(my_id):
		return
	var entry: Dictionary = NetworkManager.peers[my_id]
	NetworkManager.request_update_my_slot(int(entry.get("team_id", 0)), String(entry.get("role", "FWD")), pressed)

func _on_start_match_pressed() -> void:
	NetworkManager.host_start_match()

func _on_match_start_requested() -> void:
	get_tree().change_scene_to_file("res://scenes/Match.tscn")

func _on_leave_room_pressed() -> void:
	NetworkManager.leave_room()
	_status_lbl.text = "Odadan ayrildiniz."
	_refresh_view()

func _on_back_to_menu() -> void:
	NetworkManager.leave_room()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
