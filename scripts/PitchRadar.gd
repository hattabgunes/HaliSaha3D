extends Control
class_name PitchRadar

var home_color: Color = Color(0.84, 0.09, 0.12)
var away_color: Color = Color(0.95, 0.96, 0.98)

var _home_positions: Array[Vector2] = []
var _away_positions: Array[Vector2] = []
var _active_pos: Vector2 = Vector2.ZERO
var _has_active: bool = false
var _ball_pos: Vector2 = Vector2.ZERO
var _half_len: float = 34.0
var _half_wid: float = 22.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 134)

func set_team_colors(home_col: Color, away_col: Color) -> void:
	home_color = home_col
	away_color = away_col
	queue_redraw()

func update_positions(home_players: Array[SoccerPlayer], away_players: Array[SoccerPlayer], active_player: SoccerPlayer, ball: SoccerBall, half_len: float, half_wid: float) -> void:
	_half_len = maxf(1.0, half_len)
	_half_wid = maxf(1.0, half_wid)

	_home_positions.clear()
	for p in home_players:
		if is_instance_valid(p):
			_home_positions.append(Vector2(p.global_position.x, p.global_position.z))

	_away_positions.clear()
	for p in away_players:
		if is_instance_valid(p):
			_away_positions.append(Vector2(p.global_position.x, p.global_position.z))

	if active_player != null and is_instance_valid(active_player):
		_has_active = true
		_active_pos = Vector2(active_player.global_position.x, active_player.global_position.z)
	else:
		_has_active = false

	if ball != null and is_instance_valid(ball):
		_ball_pos = Vector2(ball.global_position.x, ball.global_position.z)

	queue_redraw()

func _world_to_radar(world_xz: Vector2, rect: Rect2) -> Vector2:
	var nx: float = clampf((world_xz.x / _half_len) * 0.5 + 0.5, 0.0, 1.0)
	var ny: float = clampf((world_xz.y / _half_wid) * 0.5 + 0.5, 0.0, 1.0)
	return Vector2(rect.position.x + nx * rect.size.x, rect.position.y + ny * rect.size.y)

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	# Dis cerceve
	draw_rect(full, Color(0.04, 0.08, 0.12, 0.80), true)
	draw_rect(full, Color(0.24, 0.84, 0.64, 0.55), false, 2.0)

	var pad: float = 10.0
	var field := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	draw_rect(field, Color(0.11, 0.38, 0.18, 0.78), true)

	var line_col := Color(0.92, 0.97, 0.94, 0.52)
	# Dis cizgi
	draw_rect(field, line_col, false, 1.5)
	# Orta cizgi
	var mid_x: float = field.position.x + field.size.x * 0.5
	var mid_y: float = field.position.y + field.size.y * 0.5
	draw_line(Vector2(mid_x, field.position.y), Vector2(mid_x, field.end.y), line_col, 1.5)
	# Orta daire
	draw_arc(Vector2(mid_x, mid_y), field.size.y * 0.17, 0.0, TAU, 24, line_col, 1.4)

	# Ceza sahalari
	var pen_w: float = field.size.x * 0.15
	var pen_h: float = field.size.y * 0.52
	var pen_y: float = mid_y - pen_h * 0.5
	draw_rect(Rect2(Vector2(field.position.x, pen_y), Vector2(pen_w, pen_h)), line_col, false, 1.4)
	draw_rect(Rect2(Vector2(field.end.x - pen_w, pen_y), Vector2(pen_w, pen_h)), line_col, false, 1.4)

	# Ev sahibi oyunculari
	for pos in _home_positions:
		var pt: Vector2 = _world_to_radar(pos, field)
		draw_circle(pt, 4.6, Color(0.05, 0.07, 0.10, 0.9))
		draw_circle(pt, 3.6, home_color)

	# Deplasman oyunculari
	for pos in _away_positions:
		var pt: Vector2 = _world_to_radar(pos, field)
		draw_circle(pt, 4.6, Color(0.05, 0.07, 0.10, 0.9))
		draw_circle(pt, 3.6, away_color)

	# Aktif oyuncu vurgusu
	if _has_active:
		var apt: Vector2 = _world_to_radar(_active_pos, field)
		draw_arc(apt, 6.8, 0.0, TAU, 18, Color(0.14, 0.96, 1.0, 0.95), 2.0)

	# Top
	var bpt: Vector2 = _world_to_radar(_ball_pos, field)
	draw_circle(bpt, 4.2, Color(0.05, 0.05, 0.05, 0.95))
	draw_circle(bpt, 3.0, Color(1.0, 0.94, 0.28))
