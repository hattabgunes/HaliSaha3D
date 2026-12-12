extends Node

const DEFAULT_PORT: int = 7777

enum RoomType {
	ROOM_14_7V7,
	ROOM_10_5V5,
	VERSUS_1V1_7V7,
	VERSUS_1V1_11V11
}

signal lobby_state_changed
signal connection_succeeded
signal connection_failed(reason: String)
signal server_disconnected
signal match_start_requested
signal client_input_received(peer_id: int, input_data: Dictionary)
signal match_snapshot_received(snapshot: Dictionary)
signal match_event_received(event_name: String, payload: Dictionary)

var is_online: bool = false
var room_type: int = RoomType.ROOM_14_7V7
var home_team_id: String = "turkiye"
var away_team_id: String = "ingiltere"
var match_duration_sec: int = 180
var current_port: int = DEFAULT_PORT

# peer_id (int) -> {peer_id, team_id, role, ready, profile}
var peers: Dictionary = {}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_host() -> bool:
	return (not is_online) or multiplayer.is_server()

func get_my_peer_id() -> int:
	if not is_online or multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()

func get_max_players_for_room(r_type: int) -> int:
	match r_type:
		RoomType.ROOM_14_7V7:
			return 14
		RoomType.ROOM_10_5V5:
			return 10
		RoomType.VERSUS_1V1_7V7:
			return 2
		RoomType.VERSUS_1V1_11V11:
			return 2
	return 14

func get_room_type_label(r_type: int) -> String:
	match r_type:
		RoomType.ROOM_14_7V7:
			return "14'lu Oda (7v7 - Herkes 1 Oyuncu)"
		RoomType.ROOM_10_5V5:
			return "10'lu Oda (5v5 - Herkes 1 Oyuncu)"
		RoomType.VERSUS_1V1_7V7:
			return "1v1 Karsilikli Takim Maci (7v7)"
		RoomType.VERSUS_1V1_11V11:
			return "1v1 Karsilikli Takim Maci (11v11)"
	return "14'lu Oda (7v7)"

func is_room_player_lock(r_type: int) -> bool:
	return r_type == RoomType.ROOM_14_7V7 or r_type == RoomType.ROOM_10_5V5

func get_local_lan_ips() -> Array[String]:
	var result: Array[String] = []
	var all_ips: PackedStringArray = IP.get_local_addresses()
	for addr: String in all_ips:
		if addr.contains(":"):
			continue
		if addr == "127.0.0.1" or addr.begins_with("169.254."):
			continue
		result.append(addr)
	if result.is_empty():
		result.append("127.0.0.1")
	return result

func host_room(port: int = DEFAULT_PORT, r_type: int = RoomType.ROOM_14_7V7) -> Error:
	leave_room()
	room_type = r_type
	home_team_id = GameConfig.home_team_id
	away_team_id = GameConfig.away_team_id
	match_duration_sec = GameConfig.match_duration_sec
	current_port = port

	var peer := ENetMultiplayerPeer.new()
	var max_clients: int = maxi(1, get_max_players_for_room(r_type) - 1)
	var err: Error = peer.create_server(port, max_clients)
	if err != OK:
		return err

	multiplayer.multiplayer_peer = peer
	is_online = true

	var host_profile: Dictionary = GameConfig.serialize_custom_player()
	peers[1] = {
		"peer_id": 1,
		"team_id": 0,
		"role": String(host_profile.get("role", "FWD")),
		"ready": true,
		"profile": host_profile
	}
	lobby_state_changed.emit()
	return OK

func join_room(ip: String, port: int = DEFAULT_PORT) -> Error:
	leave_room()
	current_port = port
	var clean_ip: String = ip.strip_edges()
	if clean_ip.is_empty():
		clean_ip = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(clean_ip, port)
	if err != OK:
		return err

	multiplayer.multiplayer_peer = peer
	is_online = true
	return OK

func leave_room() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_online = false
	peers.clear()
	lobby_state_changed.emit()

func _on_peer_connected(_peer_id: int) -> void:
	# Yeni baglanan kisi profilini _rpc_register_player ile gonderecek
	pass

func _on_peer_disconnected(peer_id: int) -> void:
	if peers.has(peer_id):
		peers.erase(peer_id)
	if is_host():
		_broadcast_lobby_state()
	lobby_state_changed.emit()

func _on_connected_to_server() -> void:
	var profile: Dictionary = GameConfig.serialize_custom_player()
	_rpc_register_player.rpc_id(1, profile)
	connection_succeeded.emit()

func _on_connection_failed() -> void:
	leave_room()
	connection_failed.emit("Sunucuya baglanilamadi. IP ve Port adresini kontrol edin.")

func _on_server_disconnected() -> void:
	leave_room()
	server_disconnected.emit()

func request_update_my_slot(team_id: int, role: String, ready: bool) -> void:
	if not is_online:
		return
	if is_host():
		_apply_slot_update(1, team_id, role, ready)
	else:
		_rpc_update_slot.rpc_id(1, team_id, role, ready)

func host_update_room_settings(r_type: int, h_team: String, a_team: String, duration: int) -> void:
	if not is_online or not is_host():
		return
	room_type = r_type
	home_team_id = h_team
	away_team_id = a_team
	match_duration_sec = duration
	_broadcast_lobby_state()

func host_start_match() -> void:
	if not is_online or not is_host():
		return
	_apply_room_config_to_game()
	_rpc_start_match.rpc(room_type, home_team_id, away_team_id, match_duration_sec, peers)

func _apply_room_config_to_game() -> void:
	match room_type:
		RoomType.ROOM_14_7V7:
			GameConfig.match_mode = GameConfig.MatchMode.HALI_SAHA_7V7
			GameConfig.player_lock = true
			GameConfig.default_camera = GameConfig.CameraMode.PRO_THIRD_PERSON
		RoomType.ROOM_10_5V5:
			GameConfig.match_mode = GameConfig.MatchMode.HIZLI_5V5
			GameConfig.player_lock = true
			GameConfig.default_camera = GameConfig.CameraMode.PRO_THIRD_PERSON
		RoomType.VERSUS_1V1_7V7:
			GameConfig.match_mode = GameConfig.MatchMode.HALI_SAHA_7V7
			GameConfig.player_lock = false
			GameConfig.default_camera = GameConfig.CameraMode.BROADCAST
		RoomType.VERSUS_1V1_11V11:
			GameConfig.match_mode = GameConfig.MatchMode.KLASIK_11V11
			GameConfig.player_lock = false
			GameConfig.default_camera = GameConfig.CameraMode.BROADCAST

	GameConfig.home_team_id = home_team_id
	GameConfig.away_team_id = away_team_id
	GameConfig.match_duration_sec = match_duration_sec

func _pick_auto_team() -> int:
	var count_0: int = 0
	var count_1: int = 0
	for pid in peers.keys():
		var info: Dictionary = peers[pid]
		if int(info.get("team_id", 0)) == 0:
			count_0 += 1
		else:
			count_1 += 1
	return 0 if count_0 <= count_1 else 1

func _apply_slot_update(sender_id: int, team_id: int, role: String, ready: bool) -> void:
	if not peers.has(sender_id):
		return
	var entry: Dictionary = peers[sender_id]
	entry["team_id"] = clampi(team_id, 0, 1)
	if role == "GK" or role == "DEF" or role == "MID" or role == "FWD":
		entry["role"] = role
	entry["ready"] = ready
	peers[sender_id] = entry
	_broadcast_lobby_state()

func _broadcast_lobby_state() -> void:
	if not is_online or not is_host():
		return
	_rpc_sync_lobby.rpc(room_type, home_team_id, away_team_id, match_duration_sec, peers)

@rpc("any_peer", "reliable")
func _rpc_register_player(profile: Dictionary) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var auto_team: int = _pick_auto_team()
	var wanted_role: String = String(profile.get("role", "FWD"))
	if wanted_role != "GK" and wanted_role != "DEF" and wanted_role != "MID" and wanted_role != "FWD":
		wanted_role = "FWD"
	peers[sender_id] = {
		"peer_id": sender_id,
		"team_id": auto_team,
		"role": wanted_role,
		"ready": false,
		"profile": profile
	}
	_broadcast_lobby_state()

@rpc("any_peer", "reliable")
func _rpc_update_slot(team_id: int, role: String, ready: bool) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_apply_slot_update(sender_id, team_id, role, ready)

@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby(r_type: int, h_team: String, a_team: String, duration: int, peer_map: Dictionary) -> void:
	room_type = r_type
	home_team_id = h_team
	away_team_id = a_team
	match_duration_sec = duration
	peers = peer_map.duplicate(true)
	lobby_state_changed.emit()

@rpc("authority", "call_local", "reliable")
func _rpc_start_match(r_type: int, h_team: String, a_team: String, duration: int, peer_map: Dictionary) -> void:
	room_type = r_type
	home_team_id = h_team
	away_team_id = a_team
	match_duration_sec = duration
	peers = peer_map.duplicate(true)
	_apply_room_config_to_game()
	match_start_requested.emit()

# --- MAC ICI GERCEK ZAMANLI SENKRONIZASYON ---
func send_client_input(input_data: Dictionary) -> void:
	if not is_online or is_host():
		return
	_rpc_client_input.rpc_id(1, input_data)

func broadcast_match_snapshot(snapshot: Dictionary) -> void:
	if not is_online or not is_host():
		return
	_rpc_match_snapshot.rpc(snapshot)

func broadcast_match_event(event_name: String, payload: Dictionary = {}) -> void:
	if not is_online or not is_host():
		return
	_rpc_match_event.rpc(event_name, payload)

@rpc("any_peer", "unreliable_ordered")
func _rpc_client_input(input_data: Dictionary) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	client_input_received.emit(sender_id, input_data)

@rpc("authority", "unreliable_ordered")
func _rpc_match_snapshot(snapshot: Dictionary) -> void:
	if is_host():
		return
	match_snapshot_received.emit(snapshot)

@rpc("authority", "reliable")
func _rpc_match_event(event_name: String, payload: Dictionary) -> void:
	if is_host():
		return
	match_event_received.emit(event_name, payload)
