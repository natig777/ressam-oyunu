extends Node3D

const SeatScene := preload("res://scenes/seat.tscn")
const YAW := 1.45
const EYE := Vector3(0, 1.42, 1.86)

var looking_up := false: set = set_looking_up
var hovered := 0
var _nodes := {} # id -> Seat
var _peek_target := 0
var _peek_until := 0
var _look_timer := 0.0
var _orbit := 0.0

@onready var game := $Game
@onready var cam: Camera3D = $Camera
@onready var ui := $UI


func _ready() -> void:
	print("Saxtakar Rəssam v", game.Version.current())
	game.state_changed.connect(_on_state)
	game.round_started.connect(_on_round)
	game.drawings_revealed.connect(_on_revealed)
	game.peek_received.connect(_on_peek)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot=") and ResourceLoader.exists("res://test/bot.gd"):
			var bot := Node.new()
			bot.set_script(load("res://test/bot.gd"))
			add_child(bot)


func set_looking_up(v: bool) -> void:
	looking_up = v
	if v and _nodes.has(game.my_id()):
		_nodes[game.my_id()].show_strokes(ui.sheet.strokes)
	ui.refresh_draw()


func in_first_person() -> bool:
	return game.phase == game.Phase.DRAW and _nodes.has(game.my_id())


func is_peeking() -> bool:
	return Time.get_ticks_msec() < _peek_until


func _on_state() -> void:
	for id in _nodes.keys():
		if not game.players.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
	for id in game.players:
		var p: Dictionary = game.players[id]
		if not _nodes.has(id):
			_nodes[id] = SeatScene.instantiate()
			$Seats.add_child(_nodes[id])
		var s = _nodes[id]
		s.rotation.y = TAU * p.seat / maxi(game.seats, 1)
		s.setup(p.name, Color(game.COLORS[p.seat % game.COLORS.size()]))
	for id in game.players:
		_nodes[id].peek_at = _nodes.get(game.players[id].peek)
		_nodes[id].drawing = game.phase == game.Phase.DRAW and not game.players[id].done
		_nodes[id].set_hidden(id == game.my_id() and in_first_person())
	if game.phase != game.Phase.DRAW:
		_peek_until = 0


func _on_round() -> void:
	game.looks.clear()
	looking_up = false
	for id in _nodes:
		_nodes[id].show_strokes([])


func _on_revealed() -> void:
	for id in game.drawings:
		if _nodes.has(id):
			_nodes[id].show_strokes(game.drawings[id])


func _on_peek(target: int, strokes: Array) -> void:
	if not _nodes.has(target):
		return
	_nodes[target].show_strokes(strokes)
	_peek_target = target
	_peek_until = Time.get_ticks_msec() + game.PEEK_MS


func _process(dt: float) -> void:
	var k := 1.0 - exp(-8.0 * dt)
	if not in_first_person():
		hovered = 0
		_orbit += dt * 0.12
		var pos := Vector3(sin(_orbit) * 3.9, 2.75, cos(_orbit) * 3.9)
		_move_cam(Transform3D(Basis.IDENTITY, pos).looking_at(Vector3(0, 0.85, 0)), k * 0.4)
		return
	var me = _nodes[game.my_id()]
	var look := Vector2(0, -1.05)
	if looking_up:
		var m := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
		look = Vector2(-clampf(m.x, -1, 1) * YAW, -0.12 - clampf(m.y, -1, 1) * 0.45)
	if _peek_target and not is_peeking():
		if _nodes.has(_peek_target):
			_nodes[_peek_target].show_strokes([])
		_peek_target = 0
	if _peek_target and _nodes.has(_peek_target):
		var sheet = _nodes[_peek_target].paper
		var t := Transform3D(sheet.global_basis, sheet.global_position + sheet.global_basis * Vector3(0, 0.5, 0.2))
		_move_cam(t.looking_at(sheet.global_position), k)
	else:
		_move_cam(me.global_transform * Transform3D(Basis.from_euler(Vector3(look.y, look.x, 0)), EYE), k)
	for id in _nodes:
		if id != game.my_id():
			_nodes[id].look = game.looks.get(id, Vector2(0, -0.8))
	_look_timer += dt
	if _look_timer > 0.1:
		_look_timer = 0.0
		if game.players.size() > 1:
			game.send_look.rpc(look)
	_update_hover()


func _move_cam(to: Transform3D, k: float) -> void:
	cam.global_transform = cam.global_transform.interpolate_with(to, k)


func _update_hover() -> void:
	hovered = 0
	if not looking_up or is_peeking():
		return
	var best := 110.0
	var mouse := get_viewport().get_mouse_position()
	for id in _nodes:
		var at: Vector3 = _nodes[id].body.global_position + Vector3.UP * 0.6
		if id == game.my_id() or cam.is_position_behind(at):
			continue
		var d := cam.unproject_position(at).distance_to(mouse)
		if d < best:
			best = d
			hovered = id


func seat_screen_pos(id: int) -> Vector2:
	if not _nodes.has(id):
		return Vector2.ZERO
	return cam.unproject_position(_nodes[id].body.global_position + Vector3.UP * 0.6)


func _unhandled_input(e: InputEvent) -> void:
	if not in_first_person():
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE and not is_peeking():
		looking_up = not looking_up
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and looking_up:
		ui.select_target(hovered)
