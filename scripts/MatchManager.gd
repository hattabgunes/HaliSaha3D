extends Node3D
class_name MatchManager

const PLAYER_SCENE: PackedScene = preload("res://scenes/Player.tscn")
const BALL_SCENE: PackedScene = preload("res://scenes/Ball.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/HUD.tscn")

var pitch_builder: PitchBuilder
var ball: SoccerBall
var match_camera: MatchCamera
var hud: MatchHUD

var home_team: Dictionary
var away_team: Dictionary
var home_players: Array[SoccerPlayer] = []
var away_players: Array[SoccerPlayer] = []
var all_players: Array[SoccerPlayer] = []

# peer_id -> aktif kontrol ettigi SoccerPlayer
var peer_active_player: Dictionary = {}
var peer_team_map: Dictionary = {}
var active_human_player: SoccerPlayer = null
var _last_highlighted_target: SoccerPlayer = null

var home_score: int = 0
var away_score: int = 0
var time_remaining: float = 180.0
var is_goal_celebration: bool = false
var is_match_over: bool = false
var _goal_reset_timer: float = 0.0

var _presser_team_0: SoccerPlayer = null
var _presser_team_1: SoccerPlayer = null
var _auto_switch_cooldown: float = 0.0
var _net_broadcast_timer: float = 0.0

func _ready() -> void:
	home_team = GameConfig.get_team(GameConfig.home_team_id)
	away_team = GameConfig.get_team(GameConfig.away_team_id)
	time_remaining = float(GameConfig.match_duration_sec)

	var is_online: bool = NetworkManager.is_online
	var is_host: bool = NetworkManager.is_host()
	var my_peer_id: int = NetworkManager.get_my_peer_id()

	# 1) Saha kurulumu
	pitch_builder = PitchBuilder.new()
	pitch_builder.name = "PitchBuilder"
	add_child(pitch_builder)
	var dims: Vector2 = GameConfig.get_pitch_dimensions()
	pitch_builder.build_pitch(dims.x, dims.y, GameConfig.is_walled_pitch())
	if is_host:
		pitch_builder.goal_scored.connect(_on_goal_scored)

	# 2) Top kurulumu
	ball = BALL_SCENE.instantiate() as SoccerBall
	add_child(ball)
	if is_online and not is_host:
		ball.set_remote_proxy(true)
	else:
		ball.reset_to(Vector3(0.0, 0.5, 0.0))
		ball.hit_goalpost.connect(_on_ball_hit_goalpost)

	# 3) Kamera kurulumu
	match_camera = MatchCamera.new()
	match_camera.name = "MatchCamera"
	match_camera.current = true
	add_child(match_camera)

	# 4) Oyuncularin spawn edilmesi
	_spawn_all_players(dims.x * 0.5, dims.y * 0.5)

	var my_team_id: int = int(peer_team_map.get(my_peer_id, 0))
	match_camera.setup(ball, active_human_player, dims.x * 0.5, dims.y * 0.5, GameConfig.default_camera, my_team_id)

	# 5) HUD kurulumu
	hud = HUD_SCENE.instantiate() as MatchHUD
	add_child(hud)
	var mode_desc: String = ""
	if is_online:
		mode_desc = "ONLINE  •  %s" % NetworkManager.get_room_type_label(NetworkManager.room_type)
	else:
		var lock_note: String = "Tek Karakter Kilidi" if GameConfig.player_lock else "Takim Kontrolu (Tab ile degis)"
		mode_desc = "%s  •  %s" % [GameConfig.get_mode_display_name(), lock_note]
	hud.setup_teams(home_team, away_team, mode_desc)
	hud.update_score_and_time(home_score, away_score, time_remaining)
	hud.update_camera_label(match_camera.get_mode_label())
	hud.update_mute_label(SoundManager.muted)
	hud.restart_requested.connect(_on_restart_requested)
	hud.main_menu_requested.connect(_on_main_menu_requested)
	hud.toggle_camera_requested.connect(_on_toggle_camera)

	# 6) Online sinyalleri bagla
	if is_online:
		NetworkManager.client_input_received.connect(_on_client_input_received)
		NetworkManager.match_snapshot_received.connect(_on_match_snapshot_received)
		NetworkManager.match_event_received.connect(_on_match_event_received)
		NetworkManager.server_disconnected.connect(_on_server_disconnected)
		NetworkManager.match_start_requested.connect(_on_online_rematch_requested)

	SoundManager.play("whistle_short", 0.0, 0.02)
	hud.show_event_toast("MAC BASLADI!", Color(0.32, 0.96, 0.72), 1.5)

func _build_peer_slot_assignments(formation: Array[Dictionary]) -> Dictionary:
	# Her takim icin: slot_idx -> peer_entry Dictionary
	var assigned: Dictionary = {0: {}, 1: {}}
	if not NetworkManager.is_online:
		return assigned

	var sorted_pids: Array[int] = []
	for pid_var in NetworkManager.peers.keys():
		sorted_pids.append(int(pid_var))
	sorted_pids.sort()

	for pid: int in sorted_pids:
		var entry: Dictionary = NetworkManager.peers[pid]
		var tid: int = clampi(int(entry.get("team_id", 0)), 0, 1)
		var wanted_role: String = String(entry.get("role", "FWD"))
		var team_slots: Dictionary = assigned[tid]
		var chosen_slot: int = -1

		# 1) Istenen mevkiye uyan ilk bos slotu bul (sondan basa forvet oncelikli)
		for idx in range(formation.size() - 1, -1, -1):
			if team_slots.has(idx):
				continue
			var fslot: Dictionary = formation[idx]
			if String(fslot["role"]) == wanted_role:
				chosen_slot = idx
				break

		# 2) O mevki doluysa bosta kalan herhangi bir saha slotunu bul
		if chosen_slot == -1:
			for idx in range(formation.size() - 1, 0, -1):
				if not team_slots.has(idx):
					chosen_slot = idx
					break

		# 3) Hala yoksa kaleci slotu
		if chosen_slot == -1 and not team_slots.has(0):
			chosen_slot = 0

		if chosen_slot != -1:
			team_slots[chosen_slot] = entry
			peer_team_map[pid] = tid

	return assigned

func _spawn_all_players(half_len: float, half_wid: float) -> void:
	var count: int = GameConfig.get_players_per_side()
	var formation: Array[Dictionary] = _get_formation(count)
	var is_online: bool = NetworkManager.is_online
	var is_host: bool = NetworkManager.is_host()
	var my_peer_id: int = NetworkManager.get_my_peer_id()

	var online_slots: Dictionary = _build_peer_slot_assignments(formation)

	# Offline modda kullanicinin slotunu belirle
	var offline_user_slot: int = formation.size() - 1
	if not is_online and GameConfig.player_lock:
		var wanted_role: String = String(GameConfig.custom_player.get("role", "FWD"))
		for idx in range(formation.size() - 1, -1, -1):
			var fslot: Dictionary = formation[idx]
			if String(fslot["role"]) == wanted_role:
				offline_user_slot = idx
				break

	for tid in range(2):
		var tdata: Dictionary = home_team if tid == 0 else away_team
		var roster: Array = tdata.get("roster", [])
		var team_online_slots: Dictionary = online_slots[tid]

		for i in range(formation.size()):
			var slot: Dictionary = formation[i]
			var norm: Vector2 = slot["pos"]
			var anchor := Vector3((-norm.x if tid == 0 else norm.x) * half_len, 0.0, (norm.y if tid == 0 else -norm.y) * half_wid)
			var role_str: String = slot["role"]

			var pname: String = String(roster[i % roster.size()]) if roster.size() > 0 else ("Ev %d" % (i + 1) if tid == 0 else "Dep %d" % (i + 1))
			var pnum: int = i + 1
			var skin: Color = _random_skin(i + tid * 5)
			var hair: Color = _random_hair(i + tid * 3)
			var boot: Color = Color(0.12, 0.14, 0.16) if tid == 0 else Color(0.92, 0.25, 0.14)
			var h_scale: float = 1.0
			var h_style: int = (i + tid * 2) % 4
			var s_pace: int = 6
			var s_shoot: int = 6
			var s_pass: int = 6
			var s_stam: int = 6
			var is_custom: bool = false
			var slot_peer_id: int = 0

			if is_online and team_online_slots.has(i):
				var entry: Dictionary = team_online_slots[i]
				slot_peer_id = int(entry.get("peer_id", 0))
				var prof: Dictionary = entry.get("profile", {})
				if GameConfig.player_lock:
					is_custom = true
					pname = String(prof.get("name", pname))
					pnum = int(prof.get("number", pnum))
					if prof.has("skin_hex"):
						skin = Color.html(String(prof["skin_hex"]))
					if prof.has("hair_hex"):
						hair = Color.html(String(prof["hair_hex"]))
					if prof.has("boot_hex"):
						boot = Color.html(String(prof["boot_hex"]))
					h_scale = float(prof.get("height_scale", 1.0))
					h_style = int(prof.get("hair_style", 0))
					s_pace = int(prof.get("stat_pace", 6))
					s_shoot = int(prof.get("stat_shooting", 6))
					s_pass = int(prof.get("stat_passing", 6))
					s_stam = int(prof.get("stat_stamina", 6))
			elif not is_online and tid == 0 and i == offline_user_slot:
				slot_peer_id = 1
				peer_team_map[1] = 0
				if GameConfig.player_lock:
					is_custom = true
					pname = String(GameConfig.custom_player.get("name", "Kaptan"))
					pnum = int(GameConfig.custom_player.get("number", 10))
					skin = GameConfig.custom_player.get("skin_color", skin)
					hair = GameConfig.custom_player.get("hair_color", hair)
					boot = GameConfig.custom_player.get("boot_color", boot)
					h_scale = float(GameConfig.custom_player.get("height_scale", 1.0))
					h_style = int(GameConfig.custom_player.get("hair_style", 0))
					s_pace = int(GameConfig.custom_player.get("stat_pace", 6))
					s_shoot = int(GameConfig.custom_player.get("stat_shooting", 6))
					s_pass = int(GameConfig.custom_player.get("stat_passing", 6))
					s_stam = int(GameConfig.custom_player.get("stat_stamina", 6))

			var jersey_col: Color = tdata["gk_jersey"] if role_str == "GK" else tdata["jersey"]
			var player := _create_player({
				"team_id": tid,
				"name": pname,
				"number": pnum,
				"role": role_str,
				"is_custom": is_custom,
				"home_anchor": anchor,
				"pitch_half_length": half_len,
				"pitch_half_width": half_wid,
				"goal_width": pitch_builder.goal_width,
				"jersey": jersey_col,
				"accent": tdata["accent"],
				"shorts": tdata["shorts"],
				"skin": skin,
				"hair": hair,
				"boot": boot,
				"height_scale": h_scale,
				"hair_style": h_style,
				"stat_pace": s_pace,
				"stat_shooting": s_shoot,
				"stat_passing": s_pass,
				"stat_stamina": s_stam
			}, is_online and not is_host)

			if tid == 0:
				home_players.append(player)
			else:
				away_players.append(player)
			all_players.append(player)

			if slot_peer_id > 0:
				_set_peer_active_player(slot_peer_id, player)

	# Eger istemci herhangi bir sebeple slota dusmediyse kendi takiminin son oyuncusuna bagla
	if active_human_player == null and home_players.size() > 0:
		_set_peer_active_player(my_peer_id, home_players[home_players.size() - 1])

func _create_player(cfg: Dictionary, remote_proxy: bool) -> SoccerPlayer:
	var p := PLAYER_SCENE.instantiate() as SoccerPlayer
	p.configure(cfg)
	p.is_remote_proxy = remote_proxy
	p.match_manager = self
	p.ball_ref = ball
	p.camera_ref = match_camera
	add_child(p)
	p.reset_to_anchor()
	if not remote_proxy:
		p.passed_to_teammate.connect(_on_player_passed)
		p.shot_taken.connect(_on_player_shot)
		p.goalkeeper_saved.connect(_on_goalkeeper_saved)
		p.skill_move_used.connect(_on_skill_move_used)
		p.ball_stolen.connect(_on_ball_stolen)
	return p

func _get_formation(count: int) -> Array[Dictionary]:
	if count == 5:
		return [
			{"role": "GK", "pos": Vector2(0.93, 0.0)},
			{"role": "DEF", "pos": Vector2(0.58, 0.0)},
			{"role": "MID", "pos": Vector2(0.32, -0.45)},
			{"role": "MID", "pos": Vector2(0.32, 0.45)},
			{"role": "FWD", "pos": Vector2(0.12, 0.0)}
		]
	elif count == 7:
		return [
			{"role": "GK", "pos": Vector2(0.94, 0.0)},
			{"role": "DEF", "pos": Vector2(0.64, -0.34)},
			{"role": "DEF", "pos": Vector2(0.64, 0.34)},
			{"role": "MID", "pos": Vector2(0.36, -0.48)},
			{"role": "MID", "pos": Vector2(0.36, 0.48)},
			{"role": "FWD", "pos": Vector2(0.16, -0.22)},
			{"role": "FWD", "pos": Vector2(0.10, 0.14)}
		]
	else:
		return [
			{"role": "GK", "pos": Vector2(0.95, 0.0)},
			{"role": "DEF", "pos": Vector2(0.70, -0.58)},
			{"role": "DEF", "pos": Vector2(0.74, -0.20)},
			{"role": "DEF", "pos": Vector2(0.74, 0.20)},
			{"role": "DEF", "pos": Vector2(0.70, 0.58)},
			{"role": "MID", "pos": Vector2(0.45, -0.42)},
			{"role": "MID", "pos": Vector2(0.48, 0.0)},
			{"role": "MID", "pos": Vector2(0.45, 0.42)},
			{"role": "FWD", "pos": Vector2(0.20, -0.52)},
			{"role": "FWD", "pos": Vector2(0.20, 0.52)},
			{"role": "FWD", "pos": Vector2(0.10, 0.0)}
		]

func _random_skin(idx: int) -> Color:
	var palette: Array[Color] = [
		Color(0.93, 0.77, 0.62),
		Color(0.86, 0.66, 0.49),
		Color(0.72, 0.50, 0.35),
		Color(0.54, 0.35, 0.24),
		Color(0.96, 0.82, 0.70)
	]
	return palette[idx % palette.size()]

func _random_hair(idx: int) -> Color:
	var palette: Array[Color] = [
		Color(0.11, 0.09, 0.08),
		Color(0.28, 0.18, 0.10),
		Color(0.72, 0.58, 0.28),
		Color(0.18, 0.14, 0.12)
	]
	return palette[idx % palette.size()]

func _set_peer_active_player(peer_id: int, target: SoccerPlayer) -> void:
	if target == null:
		return
	var my_peer_id: int = NetworkManager.get_my_peer_id()
	if peer_active_player.has(peer_id):
		var old_p := peer_active_player[peer_id] as SoccerPlayer
		if old_p != null and is_instance_valid(old_p) and old_p != target:
			old_p.set_human_controlled(false, 0, false)
	peer_active_player[peer_id] = target
	var is_local: bool = (peer_id == my_peer_id)
	target.set_human_controlled(true, peer_id, is_local)
	if is_local:
		active_human_player = target
		if match_camera != null:
			match_camera.set_active_player(active_human_player)

func _physics_process(delta: float) -> void:
	if is_match_over:
		return

	# Kamera degistirme (C) ve Ses ac/kapa (M) — hem Host hem Client'ta lokal calisir
	if Input.is_action_just_pressed("toggle_camera"):
		_on_toggle_camera()
	if Input.is_action_just_pressed("toggle_mute"):
		var now_muted: bool = SoundManager.toggle_mute()
		hud.update_mute_label(now_muted)
		hud.show_event_toast("SES KAPALI" if now_muted else "SES ACIK", Color(0.95, 0.85, 0.45), 1.1)

	# Client tarafi: girislerini Host'a gonder, HUD ve radari guncelle
	if NetworkManager.is_online and not NetworkManager.is_host():
		_send_local_client_input()
		_update_pass_target_highlight()
		_update_hud_and_radar()
		return

	if _auto_switch_cooldown > 0.0:
		_auto_switch_cooldown = maxf(0.0, _auto_switch_cooldown - delta)

	# Takim kontrolu modunda (player_lock == false) Tab ile en yakin oyuncuya gecis (Host)
	if not GameConfig.player_lock and Input.is_action_just_pressed("switch_player"):
		_switch_to_best_player_for_peer(1)

	# Gol kutlamasi sayaci
	if is_goal_celebration:
		_goal_reset_timer -= delta
		if _goal_reset_timer <= 0.0:
			is_goal_celebration = false
			hud.hide_goal_banner()
			_reset_for_kickoff()
			if NetworkManager.is_online:
				NetworkManager.broadcast_match_event("kickoff", {})
		_maybe_broadcast_snapshot(delta)
		_update_hud_and_radar()
		return

	# Mac suresi
	time_remaining = maxf(0.0, time_remaining - delta)
	if time_remaining <= 0.0:
		_finish_match()
		return

	# Takim kontrolu modunda (1v1 / offline 11v11) top o takimin baska oyuncusuna gelirse otomatik kontrolu ona ver
	if not GameConfig.player_lock and ball.owner_player is SoccerPlayer and _auto_switch_cooldown <= 0.0:
		var holder: SoccerPlayer = ball.owner_player as SoccerPlayer
		if holder.role != "GK":
			var holder_team: int = holder.team_id
			for pid_var in peer_team_map.keys():
				var pid: int = int(pid_var)
				if int(peer_team_map[pid]) == holder_team:
					var cur_p := peer_active_player.get(pid, null) as SoccerPlayer
					if cur_p != holder:
						_set_peer_active_player(pid, holder)
						_auto_switch_cooldown = 0.25
					break

	# AI pres yapacak en yakin oyunculari guncelle
	_presser_team_0 = _find_closest_ai_presser(home_players)
	_presser_team_1 = _find_closest_ai_presser(away_players)

	_update_pass_target_highlight()
	_update_hud_and_radar()
	_maybe_broadcast_snapshot(delta)

func _update_pass_target_highlight() -> void:
	var new_target: SoccerPlayer = null
	if active_human_player != null and is_instance_valid(active_human_player):
		new_target = active_human_player.get_current_pass_target()
	if _last_highlighted_target != new_target:
		if _last_highlighted_target != null and is_instance_valid(_last_highlighted_target):
			_last_highlighted_target.set_pass_target_highlight(false)
		_last_highlighted_target = new_target
		if _last_highlighted_target != null and is_instance_valid(_last_highlighted_target):
			_last_highlighted_target.set_pass_target_highlight(true)

func _update_hud_and_radar() -> void:
	hud.update_score_and_time(home_score, away_score, time_remaining)
	if active_human_player != null and is_instance_valid(active_human_player):
		var hint: String = ""
		var locked: SoccerPlayer = active_human_player.get_current_pass_target()
		if locked != null and is_instance_valid(locked):
			hint = "Hedef Pas: #%d %s [E/Q] | Sut [Space] | Calim [V/R]" % [locked.shirt_number, locked.player_name]
		elif ball.owner_player != null and ball.owner_player != active_human_player and ball.owner_player.get_team_id() == active_human_player.team_id:
			hint = "Takim arkadasindan pas istemek icin [E] veya [Q] bas!"
		elif active_human_player.has_ball():
			hint = "Top sende! [Space] Sut | [E] Pas | [V/R] Calim"
		elif active_human_player.role == "GK":
			hint = "Kaleci! Kurtaris icin [Space / F] ile uc!"
		else:
			hint = "Kayarak top kapmak icin [F] tusuna bas!"
		var plabel: String = "#%d %s (%s)" % [active_human_player.shirt_number, active_human_player.player_name, active_human_player.role]
		hud.update_player_state(plabel, active_human_player.stamina, active_human_player.shot_charge, hint)

	hud.update_radar(home_players, away_players, active_human_player, ball, pitch_builder.pitch_length * 0.5, pitch_builder.pitch_width * 0.5)

func _send_local_client_input() -> void:
	var move_dir: Vector3 = Vector3.ZERO
	if active_human_player != null and is_instance_valid(active_human_player):
		move_dir = active_human_player._get_camera_relative_input()
	var payload: Dictionary = {
		"mx": move_dir.x,
		"mz": move_dir.z,
		"sprint": Input.is_action_pressed("sprint"),
		"shoot_held": Input.is_action_pressed("shoot"),
		"pass_just": Input.is_action_just_pressed("pass_ball"),
		"lob_just": Input.is_action_just_pressed("lob_pass"),
		"tackle_just": Input.is_action_just_pressed("tackle") or Input.is_action_just_pressed("shoot"),
		"skill_just": Input.is_action_just_pressed("skill_move"),
		"switch_just": Input.is_action_just_pressed("switch_player")
	}
	NetworkManager.send_client_input(payload)

func _on_client_input_received(peer_id: int, input_data: Dictionary) -> void:
	if not NetworkManager.is_host():
		return
	if not GameConfig.player_lock and bool(input_data.get("switch_just", false)):
		_switch_to_best_player_for_peer(peer_id)
	var p := peer_active_player.get(peer_id, null) as SoccerPlayer
	if p != null and is_instance_valid(p):
		p.set_remote_input(input_data)

func _maybe_broadcast_snapshot(delta: float) -> void:
	if not NetworkManager.is_online or not NetworkManager.is_host():
		return
	_net_broadcast_timer += delta
	if _net_broadcast_timer < 0.033:
		return
	_net_broadcast_timer = 0.0

	var p_states: Array = []
	for p: SoccerPlayer in all_players:
		p_states.append(p.export_network_state())

	var owner_idx: int = -1
	if ball.owner_player is SoccerPlayer:
		owner_idx = all_players.find(ball.owner_player as SoccerPlayer)

	var active_map: Dictionary = {}
	for pid_var in peer_active_player.keys():
		var pid: int = int(pid_var)
		var ap := peer_active_player[pid] as SoccerPlayer
		if ap != null:
			active_map[pid] = all_players.find(ap)

	var snap: Dictionary = {
		"bp": ball.global_position,
		"bv": ball.linear_velocity,
		"bo": owner_idx,
		"ps": p_states,
		"am": active_map,
		"hs": home_score,
		"as": away_score,
		"tr": time_remaining
	}
	NetworkManager.broadcast_match_snapshot(snap)

func _on_match_snapshot_received(snap: Dictionary) -> void:
	if NetworkManager.is_host():
		return
	home_score = int(snap.get("hs", home_score))
	away_score = int(snap.get("as", away_score))
	time_remaining = float(snap.get("tr", time_remaining))

	ball.apply_network_state(snap.get("bp", ball.global_position), snap.get("bv", Vector3.ZERO))
	var owner_idx: int = int(snap.get("bo", -1))
	if owner_idx >= 0 and owner_idx < all_players.size():
		ball.owner_player = all_players[owner_idx]
	else:
		ball.owner_player = null

	var p_states: Array = snap.get("ps", [])
	var count: int = mini(p_states.size(), all_players.size())
	for i in range(count):
		var st: Dictionary = p_states[i]
		all_players[i].apply_network_state(st)

	var my_pid: int = NetworkManager.get_my_peer_id()
	var active_map: Dictionary = snap.get("am", {})
	if active_map.has(my_pid):
		var my_idx: int = int(active_map[my_pid])
		if my_idx >= 0 and my_idx < all_players.size():
			var target_p: SoccerPlayer = all_players[my_idx]
			if active_human_player != target_p:
				_set_peer_active_player(my_pid, target_p)

func _on_match_event_received(event_name: String, payload: Dictionary) -> void:
	match event_name:
		"goal":
			is_goal_celebration = true
			SoundManager.play("goal_cheer", 1.5, 0.03)
			if match_camera != null:
				match_camera.add_shake(0.68)
			hud.show_goal_banner(String(payload.get("team", "")), String(payload.get("scorer", "")))
		"kickoff":
			is_goal_celebration = false
			hud.hide_goal_banner()
			SoundManager.play("whistle_short", -1.0, 0.02)
		"toast":
			var msg: String = String(payload.get("msg", ""))
			var col: Color = Color.html(String(payload.get("color", "ffe866")))
			var dur: float = float(payload.get("dur", 1.5))
			hud.show_event_toast(msg, col, dur)
			var sfx: String = String(payload.get("sfx", ""))
			if not sfx.is_empty():
				SoundManager.play(sfx, 0.5, 0.06)
			var shake: float = float(payload.get("shake", 0.0))
			if shake > 0.0 and match_camera != null:
				match_camera.add_shake(shake)
		"match_end":
			is_match_over = true
			SoundManager.play("whistle_long", 0.5, 0.01)
			hud.show_match_end(String(payload.get("title", "MAC SONUCU")), String(payload.get("summary", "")))

func _find_closest_ai_presser(players: Array[SoccerPlayer]) -> SoccerPlayer:
	var best: SoccerPlayer = null
	var best_dist: float = 99999.0
	for p: SoccerPlayer in players:
		if not is_instance_valid(p) or p.role == "GK" or p.is_human_controlled:
			continue
		var d: float = p.global_position.distance_to(ball.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best

func should_ai_press_ball(player: SoccerPlayer) -> bool:
	if ball.owner_player != null and ball.owner_player.get_team_id() == player.team_id:
		return false
	if player.team_id == 0:
		return player == _presser_team_0
	return player == _presser_team_1

func get_team_players(tid: int) -> Array[SoccerPlayer]:
	return home_players if tid == 0 else away_players

func is_play_frozen() -> bool:
	return is_goal_celebration or is_match_over

func _switch_to_best_player_for_peer(peer_id: int) -> void:
	var tid: int = int(peer_team_map.get(peer_id, 0))
	var pool: Array[SoccerPlayer] = home_players if tid == 0 else away_players
	var current_p := peer_active_player.get(peer_id, null) as SoccerPlayer
	var best: SoccerPlayer = null
	var best_dist: float = 99999.0
	for p: SoccerPlayer in pool:
		if not is_instance_valid(p) or p == current_p or p.role == "GK":
			continue
		var d: float = p.global_position.distance_to(ball.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	if best != null:
		_set_peer_active_player(peer_id, best)
		_auto_switch_cooldown = 0.4

func _on_player_passed(receiver: SoccerPlayer) -> void:
	if GameConfig.player_lock or receiver == null or receiver.role == "GK":
		return
	for pid_var in peer_team_map.keys():
		var pid: int = int(pid_var)
		if int(peer_team_map[pid]) == receiver.team_id:
			_set_peer_active_player(pid, receiver)
			_auto_switch_cooldown = 0.35
			break

func _on_player_shot(_shooter: SoccerPlayer, power_ratio: float) -> void:
	if power_ratio > 0.65 and match_camera != null:
		match_camera.add_shake(0.24)

func _on_goalkeeper_saved(gk: SoccerPlayer) -> void:
	if match_camera != null:
		match_camera.add_shake(0.35)
	var msg: String = "MUTHIS KURTARIS! %s" % gk.player_name
	hud.show_event_toast(msg, Color(0.26, 0.94, 1.0), 1.6)
	if NetworkManager.is_online:
		NetworkManager.broadcast_match_event("toast", {"msg": msg, "color": "42f0ff", "dur": 1.6, "sfx": "save_block", "shake": 0.35})

func _on_skill_move_used(player: SoccerPlayer) -> void:
	if player != null and player.is_local_viewer_player:
		hud.show_event_toast("RULET CALIM!", Color(0.40, 0.98, 0.68), 1.1)

func _on_ball_stolen(tackler: SoccerPlayer, _victim: SoccerPlayer) -> void:
	if match_camera != null:
		match_camera.add_shake(0.22)
	var msg: String = "KAYARAK TOP KAPTI! %s" % tackler.player_name
	hud.show_event_toast(msg, Color(0.38, 0.98, 0.62), 1.4)
	if NetworkManager.is_online:
		NetworkManager.broadcast_match_event("toast", {"msg": msg, "color": "61fa9e", "dur": 1.4, "sfx": "kick_soft", "shake": 0.22})

func _on_ball_hit_goalpost(_speed: float) -> void:
	if match_camera != null:
		match_camera.add_shake(0.48)
	hud.show_event_toast("DIREKTEN DONDU!", Color(1.0, 0.70, 0.20), 1.6)
	if NetworkManager.is_online:
		NetworkManager.broadcast_match_event("toast", {"msg": "DIREKTEN DONDU!", "color": "ffb333", "dur": 1.6, "sfx": "post_hit", "shake": 0.48})

func _on_goal_scored(scoring_team: int) -> void:
	if is_goal_celebration or is_match_over:
		return
	is_goal_celebration = true
	_goal_reset_timer = 2.4
	SoundManager.play("goal_cheer", 1.5, 0.03)
	if match_camera != null:
		match_camera.add_shake(0.68)

	if scoring_team == 0:
		home_score += 1
	else:
		away_score += 1

	var team_dict: Dictionary = home_team if scoring_team == 0 else away_team
	var scorer_name: String = "Gol!"
	if ball.last_touch_player != null and is_instance_valid(ball.last_touch_player):
		var sp := ball.last_touch_player as SoccerPlayer
		if sp != null:
			scorer_name = "#%d %s" % [sp.shirt_number, sp.player_name]
			if sp.team_id != scoring_team:
				scorer_name += " (Kendi Kalesine)"

	hud.update_score_and_time(home_score, away_score, time_remaining)
	hud.show_goal_banner(String(team_dict["name"]), scorer_name)
	if NetworkManager.is_online:
		NetworkManager.broadcast_match_event("goal", {"team": String(team_dict["name"]), "scorer": scorer_name})

func _reset_for_kickoff() -> void:
	ball.reset_to(Vector3(0.0, 0.5, 0.0))
	for p: SoccerPlayer in home_players:
		p.reset_to_anchor()
	for p: SoccerPlayer in away_players:
		p.reset_to_anchor()
	SoundManager.play("whistle_short", -1.0, 0.02)

func _finish_match() -> void:
	is_match_over = true
	SoundManager.play("whistle_long", 0.5, 0.01)
	var hname: String = String(home_team["name"])
	var aname: String = String(away_team["name"])
	var title: String = "BERABERLIK!"
	if home_score > away_score:
		title = "%s KAZANDI!" % hname.to_upper()
	elif away_score > home_score:
		title = "%s KAZANDI!" % aname.to_upper()
	var summary: String = "%s  %d  -  %d  %s" % [hname, home_score, away_score, aname]
	hud.show_match_end(title, summary)
	if NetworkManager.is_online:
		NetworkManager.broadcast_match_event("match_end", {"title": title, "summary": summary})

func _on_toggle_camera() -> void:
	var _new_mode: GameConfig.CameraMode = match_camera.toggle_mode()
	hud.update_camera_label(match_camera.get_mode_label())

func _on_restart_requested() -> void:
	get_tree().paused = false
	if NetworkManager.is_online:
		if NetworkManager.is_host():
			NetworkManager.host_start_match()
		return
	get_tree().reload_current_scene()

func _on_main_menu_requested() -> void:
	get_tree().paused = false
	if NetworkManager.is_online:
		NetworkManager.leave_room()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_server_disconnected() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

func _on_online_rematch_requested() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/Match.tscn")
