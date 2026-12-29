extends Node3D

const SeatScene := preload("res://scenes/seat.tscn")
const YAW := 1.45
const UP_MS := 5000 # başı yuxarıda saxlamaq olar
const UP_WAIT_MS := 3000 # sonra bu qədər gözləmək lazımdır
const EYE := Vector3(0, 1.42, 1.86)

var looking_up := false: set = set_looking_up
var hovered := 0
var _nodes := {} # id -> Seat
var _peek_target := 0
var _peek_until := 0
var _bird_until := 0
var _bird_shown := false
var _up_since := 0
var _up_ready := 0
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
	game.peek_stopped.connect(func(): _peek_until = 0)
	game.papers_received.connect(_on_papers)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot=") and ResourceLoader.exists("res://test/bot.gd"):
			var bot := Node.new()
			bot.set_script(load("res://test/bot.gd"))
			add_child(bot)


# shortcut: baş limiti hər kəsin öz oyununda sayılır, hiylə problemi olsa host yoxlamalıdır
func set_looking_up(v: bool) -> void:
	if v == looking_up or (v and (up_wait() > 0 or game.hit("smoke") or am_done())):
		return
	looking_up = v
	if v:
		_up_since = Time.get_ticks_msec()
	else:
		_up_ready = Time.get_ticks_msec() + UP_WAIT_MS
	if v and _nodes.has(game.my_id()):
		_nodes[game.my_id()].show_strokes(ui.sheet.strokes)
	ui.refresh_draw()


func in_first_person() -> bool:
	return game.phase == game.Phase.DRAW and _nodes.has(game.my_id())


func is_peeking() -> bool:
	return Time.get_ticks_msec() < maxi(_peek_until, _bird_until)


func am_done() -> bool:
	return game.players.get(game.my_id(), {}).get("done", false)


# Başı yenidən qaldırmağa qalan vaxt, ms.
func up_wait() -> int:
	return maxi(0, _up_ready - Time.get_ticks_msec())


func up_left() -> int:
	return maxi(0, _up_since + (1000 if game.hit("neck") else UP_MS) - Time.get_ticks_msec())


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
		_nodes[id].finished = game.phase == game.Phase.DRAW and game.players[id].done
		_nodes[id].set_hidden(id == game.my_id() and in_first_person())
	if game.phase != game.Phase.DRAW:
		_peek_until = 0
		_bird_until = 0


func _on_round() -> void:
	game.looks.clear()
	looking_up = false
	_up_ready = 0
	for id in _nodes:
		_nodes[id].show_strokes([])


func _on_revealed() -> void:
	for id in game.drawings:
		if _nodes.has(id):
			_nodes[id].show_strokes(game.drawings[id])


func _on_peek(target: int, strokes: Array, ms: int, _keep: bool) -> void:
	if not _nodes.has(target):
		return
	_nodes[target].show_strokes(strokes)
	_peek_target = target
	_peek_until = Time.get_ticks_msec() + ms


func _on_papers(all: Dictionary, ms: int) -> void:
	for id in all:
		if _nodes.has(id):
			_nodes[id].show_strokes(all[id])
	_bird_shown = true
	_bird_until = Time.get_ticks_msec() + ms


func _process(dt: float) -> void:
	var k := 1.0 - exp(-8.0 * dt)
	cam.fov = 94.0 if _bird_shown and in_first_person() else 65.0 # yuxarıdan bütün masa görünsün
	if not in_first_person():
		hovered = 0
		_orbit += dt * 0.12
		var pos := Vector3(sin(_orbit) * 3.9, 2.75, cos(_orbit) * 3.9)
		_move_cam(Transform3D(Basis.IDENTITY, pos).looking_at(Vector3(0, 0.85, 0)), k * 0.4)
		return
	var me = _nodes[game.my_id()]
	var look := Vector2(0, -1.05)
	if looking_up and not is_peeking() and (up_left() == 0 or game.hit("smoke") or am_done()):
		looking_up = false
	if looking_up:
		var m := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
		look = Vector2(-clampf(m.x, -1, 1) * YAW, -0.12 - clampf(m.y, -1, 1) * 0.45)
	if _bird_shown and Time.get_ticks_msec() >= _bird_until:
		_bird_shown = false
		for id in _nodes:
			if id != game.my_id():
				_nodes[id].show_strokes([])
	if _peek_target and Time.get_ticks_msec() >= _peek_until:
		if _nodes.has(_peek_target):
			_nodes[_peek_target].show_strokes([])
		_peek_target = 0
	if _peek_target and _nodes.has(_peek_target):
		var sheet = _nodes[_peek_target].paper
		var t := Transform3D(sheet.global_basis, sheet.global_position + sheet.global_basis * Vector3(0, 0.5, 0.2))
		_move_cam(t.looking_at(sheet.global_position), 1.0 - exp(-16.0 * dt)) # baxış cəmi 1-3 saniyədir
	elif _bird_shown:
		_move_cam(Transform3D(me.global_basis * Basis(Vector3.RIGHT, -PI / 2), me.global_basis * Vector3(0, 2.65, -0.4)), 1.0 - exp(-16.0 * dt))
	else:
		_move_cam(me.global_transform * Transform3D(Basis.from_euler(Vector3(look.y, look.x, 0)), EYE), k)
	for id in _nodes:
		if id != game.my_id():
			_nodes[id].look = Vector2(0, -0.1) if game.players[id].done else game.looks.get(id, Vector2(0, -0.8))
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
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE and not is_peeking() and not ui.is_confirming():
		looking_up = not looking_up
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Q and game.am_faker:
		game.use_power.rpc_id(1)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and looking_up:
		ui.select_target(hovered)
