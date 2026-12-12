extends Node

const SAVE_PATH: String = "user://custom_player.json"
const STAT_BUDGET: int = 24
const STAT_MIN: int = 2
const STAT_MAX: int = 10

enum MatchMode {
	HALI_SAHA_7V7,
	KLASIK_11V11,
	HIZLI_5V5
}

enum CameraMode {
	BROADCAST,
	PRO_THIRD_PERSON
}

# Aktif mac ayarlari
var match_mode: MatchMode = MatchMode.HALI_SAHA_7V7
var player_lock: bool = true # true = sadece kendi karakterini kontrol et (7v7 Hali Saha)
var default_camera: CameraMode = CameraMode.PRO_THIRD_PERSON
var match_duration_sec: int = 180
var home_team_id: String = "turkiye"
var away_team_id: String = "ingiltere"

# Oyuncunun kendi karakter profili (user://custom_player.json olarak kalici kaydedilir)
var custom_player: Dictionary = {
	"name": "Kaptan",
	"number": 10,
	"role": "FWD", # GK, DEF, MID, FWD
	"height_scale": 1.00, # 0.92 (Kisa), 1.00 (Orta), 1.09 (Uzun)
	"hair_style": 0, # 0: Kisa, 1: Kivircik/Afro, 2: Mohawk, 3: Uzun/Bagli, 4: Kel
	"skin_color": Color(0.92, 0.74, 0.58),
	"hair_color": Color(0.12, 0.09, 0.07),
	"boot_color": Color(0.10, 0.85, 0.95),
	"stat_pace": 6,
	"stat_shooting": 6,
	"stat_passing": 6,
	"stat_stamina": 6
}

# Milli takimlar ve kulup takimlari veritabani
var teams: Dictionary = {
	"turkiye": {
		"name": "Turkiye",
		"short": "TUR",
		"category": "Milli Takim",
		"jersey": Color(0.84, 0.09, 0.12),
		"accent": Color(0.98, 0.98, 0.98),
		"shorts": Color(0.84, 0.09, 0.12),
		"gk_jersey": Color(0.12, 0.52, 0.25),
		"rating": 83,
		"roster": ["Ugurcan", "Ferdi", "Merih", "Abdulkerim", "Zeki", "Hakan", "Orkun", "Arda", "Kenan", "Baris", "Semih"]
	},
	"ingiltere": {
		"name": "Ingiltere",
		"short": "ENG",
		"category": "Milli Takim",
		"jersey": Color(0.95, 0.96, 0.98),
		"accent": Color(0.08, 0.16, 0.42),
		"shorts": Color(0.08, 0.16, 0.42),
		"gk_jersey": Color(0.92, 0.72, 0.10),
		"rating": 86,
		"roster": ["Pickford", "Walker", "Stones", "Guehi", "Shaw", "Rice", "Mainoo", "Bellingham", "Saka", "Foden", "Kane"]
	},
	"brezilya": {
		"name": "Brezilya",
		"short": "BRA",
		"category": "Milli Takim",
		"jersey": Color(0.98, 0.84, 0.08),
		"accent": Color(0.05, 0.55, 0.22),
		"shorts": Color(0.06, 0.24, 0.68),
		"gk_jersey": Color(0.15, 0.18, 0.22),
		"rating": 86,
		"roster": ["Alisson", "Danilo", "Marquinhos", "Gabriel", "Wendell", "Guimaraes", "Paqueta", "Raphinha", "Rodrygo", "Vinicius", "Endrick"]
	},
	"ispanya": {
		"name": "Ispanya",
		"short": "ESP",
		"category": "Milli Takim",
		"jersey": Color(0.76, 0.08, 0.14),
		"accent": Color(0.98, 0.78, 0.10),
		"shorts": Color(0.08, 0.18, 0.46),
		"gk_jersey": Color(0.18, 0.65, 0.78),
		"rating": 87,
		"roster": ["Simon", "Carvajal", "LeNormand", "Laporte", "Cucurella", "Rodri", "Fabian", "Pedri", "Yamal", "Williams", "Morata"]
	},
	"galatasaray": {
		"name": "Galatasaray",
		"short": "GS",
		"category": "Lig Takimi",
		"jersey": Color(0.82, 0.10, 0.12),
		"accent": Color(0.98, 0.72, 0.06),
		"shorts": Color(0.12, 0.12, 0.14),
		"gk_jersey": Color(0.10, 0.56, 0.34),
		"rating": 82,
		"roster": ["Muslera", "Kaan", "Sanchez", "Abdulkerim", "Jakobs", "Torreira", "Sara", "Mertens", "Baris", "Yunus", "Osimhen"]
	},
	"fenerbahce": {
		"name": "Fenerbahce",
		"short": "FB",
		"category": "Lig Takimi",
		"jersey": Color(0.98, 0.82, 0.08),
		"accent": Color(0.06, 0.14, 0.38),
		"shorts": Color(0.06, 0.14, 0.38),
		"gk_jersey": Color(0.22, 0.64, 0.82),
		"rating": 82,
		"roster": ["Livakovic", "Osayi", "Djiku", "Becao", "Oosterwolde", "Amrabat", "Fred", "Szymanski", "Tadic", "Maximin", "Dzeko"]
	},
	"besiktas": {
		"name": "Besiktas",
		"short": "BJK",
		"category": "Lig Takimi",
		"jersey": Color(0.12, 0.12, 0.14),
		"accent": Color(0.96, 0.96, 0.96),
		"shorts": Color(0.12, 0.12, 0.14),
		"gk_jersey": Color(0.86, 0.36, 0.10),
		"rating": 80,
		"roster": ["Mert", "Svensson", "Paulista", "Uduokhai", "Masuaku", "AlMusrati", "Gedson", "Rafa", "Rashica", "Semih", "Immobile"]
	},
	"halisaha_mavi": {
		"name": "Hali Saha Mavi",
		"short": "MAV",
		"category": "Hali Saha",
		"jersey": Color(0.12, 0.45, 0.92),
		"accent": Color(0.95, 0.98, 1.0),
		"shorts": Color(0.08, 0.16, 0.34),
		"gk_jersey": Color(0.92, 0.48, 0.08),
		"rating": 80,
		"roster": ["Kamil", "Emre", "Burak", "Mert", "Can", "Kerem", "Kaptan", "Aras", "Ege", "Yusuf", "Alp"]
	},
	"halisaha_kirmizi": {
		"name": "Hali Saha Kirmizi",
		"short": "KRM",
		"category": "Hali Saha",
		"jersey": Color(0.90, 0.18, 0.22),
		"accent": Color(1.0, 0.94, 0.86),
		"shorts": Color(0.14, 0.14, 0.16),
		"gk_jersey": Color(0.18, 0.72, 0.32),
		"rating": 80,
		"roster": ["Volkan", "Onur", "Deniz", "Sinan", "Tuna", "Bora", "Kaan", "Umut", "Ozan", "Berk", "Enes"]
	}
}

func _ready() -> void:
	load_custom_player()

func get_hair_style_names() -> Array[String]:
	return ["Klasik Kisa", "Kivircik / Afro", "Mohawk", "Uzun / Bagli", "Kel"]

func get_role_display_name(role_code: String) -> String:
	match role_code:
		"GK":
			return "Kaleci (GK)"
		"DEF":
			return "Defans (DEF)"
		"MID":
			return "Orta Saha (MID)"
		"FWD":
			return "Forvet (FWD)"
	return "Forvet (FWD)"

func get_custom_player_ovr() -> int:
	var total: int = (
		int(custom_player.get("stat_pace", 6)) +
		int(custom_player.get("stat_shooting", 6)) +
		int(custom_player.get("stat_passing", 6)) +
		int(custom_player.get("stat_stamina", 6))
	)
	return clampi(62 + total, 68, 92)

func serialize_custom_player() -> Dictionary:
	var skin: Color = custom_player.get("skin_color", Color(0.92, 0.74, 0.58))
	var hair: Color = custom_player.get("hair_color", Color(0.12, 0.09, 0.07))
	var boot: Color = custom_player.get("boot_color", Color(0.10, 0.85, 0.95))
	return {
		"name": String(custom_player.get("name", "Kaptan")),
		"number": int(custom_player.get("number", 10)),
		"role": String(custom_player.get("role", "FWD")),
		"height_scale": float(custom_player.get("height_scale", 1.0)),
		"hair_style": int(custom_player.get("hair_style", 0)),
		"skin_hex": skin.to_html(false),
		"hair_hex": hair.to_html(false),
		"boot_hex": boot.to_html(false),
		"stat_pace": int(custom_player.get("stat_pace", 6)),
		"stat_shooting": int(custom_player.get("stat_shooting", 6)),
		"stat_passing": int(custom_player.get("stat_passing", 6)),
		"stat_stamina": int(custom_player.get("stat_stamina", 6))
	}

func apply_serialized_profile(data: Dictionary) -> void:
	var raw_name: String = String(data.get("name", "Kaptan")).strip_edges()
	custom_player["name"] = raw_name if raw_name.length() > 0 else "Kaptan"
	custom_player["number"] = clampi(int(data.get("number", 10)), 1, 99)

	var r: String = String(data.get("role", "FWD"))
	if r != "GK" and r != "DEF" and r != "MID" and r != "FWD":
		r = "FWD"
	custom_player["role"] = r
	custom_player["height_scale"] = clampf(float(data.get("height_scale", 1.0)), 0.90, 1.12)
	custom_player["hair_style"] = clampi(int(data.get("hair_style", 0)), 0, 4)

	if data.has("skin_hex"):
		custom_player["skin_color"] = Color.html(String(data["skin_hex"]))
	if data.has("hair_hex"):
		custom_player["hair_color"] = Color.html(String(data["hair_hex"]))
	if data.has("boot_hex"):
		custom_player["boot_color"] = Color.html(String(data["boot_hex"]))

	custom_player["stat_pace"] = clampi(int(data.get("stat_pace", 6)), STAT_MIN, STAT_MAX)
	custom_player["stat_shooting"] = clampi(int(data.get("stat_shooting", 6)), STAT_MIN, STAT_MAX)
	custom_player["stat_passing"] = clampi(int(data.get("stat_passing", 6)), STAT_MIN, STAT_MAX)
	custom_player["stat_stamina"] = clampi(int(data.get("stat_stamina", 6)), STAT_MIN, STAT_MAX)

func save_custom_player() -> void:
	var payload: Dictionary = serialize_custom_player()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()

func load_custom_player() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		apply_serialized_profile(parsed as Dictionary)

func get_team(team_id: String) -> Dictionary:
	if teams.has(team_id):
		return teams[team_id]
	return teams["turkiye"]

func get_team_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in teams.keys():
		ids.append(String(key))
	return ids

func get_players_per_side() -> int:
	match match_mode:
		MatchMode.HIZLI_5V5:
			return 5
		MatchMode.HALI_SAHA_7V7:
			return 7
		MatchMode.KLASIK_11V11:
			return 11
	return 7

func get_pitch_dimensions() -> Vector2:
	match match_mode:
		MatchMode.HIZLI_5V5:
			return Vector2(54.0, 34.0)
		MatchMode.HALI_SAHA_7V7:
			return Vector2(68.0, 44.0)
		MatchMode.KLASIK_11V11:
			return Vector2(96.0, 62.0)
	return Vector2(68.0, 44.0)

func is_walled_pitch() -> bool:
	return match_mode != MatchMode.KLASIK_11V11

func get_mode_display_name() -> String:
	match match_mode:
		MatchMode.HIZLI_5V5:
			return "5v5 Hizli Hali Saha"
		MatchMode.HALI_SAHA_7V7:
			return "7v7 Hali Saha (Tek Karakter)"
		MatchMode.KLASIK_11V11:
			return "11v11 Klasik Mac"
	return "7v7 Hali Saha"
