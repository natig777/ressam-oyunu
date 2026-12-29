extends Control
# Kağız: xətləri göstərir, editable olanda siçanla çəkdirir. Nöqtələr 0..1 aralığındadır.

signal op(kind: String, color: int, width: int, points: PackedVector2Array)

const Game := preload("res://scripts/game.gd")
const FLUSH := 0.15

var strokes := []: set = set_strokes
var editable := false
var ink := 0
var pen := 1
var forced_pen := -1 # saxtakarın gücü
var scramble := false # saxtakarın gücü

var _drawing := false
var _pending := PackedVector2Array()
var _kind := "new"
var _ink := 0
var _pen := 1
var _timer := 0.0
var _last := Vector2.ZERO


func set_strokes(s: Array) -> void:
	strokes = s
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#fbf6ea"))
	for s in strokes:
		var w: float = maxf(1.5, Game.WIDTHS[s.w] * size.x)
		var pts := PackedVector2Array()
		for p in s.p:
			pts.append(p * size)
		for p in pts:
			draw_circle(p, w / 2.0, Color(Game.INKS[s.c]))
		if pts.size() > 1:
			draw_polyline(pts, Color(Game.INKS[s.c]), w)


func _gui_input(e: InputEvent) -> void:
	if not editable:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_drawing = true
			_add(e.position, "new")
		else:
			stop()
	elif e is InputEventMouseMotion and _drawing:
		var p: Vector2 = (e.position / size).clamp(Vector2.ZERO, Vector2.ONE)
		if p.distance_to(_last) > 0.004:
			_add(e.position, "ext")


func _add(at: Vector2, kind: String) -> void:
	if kind == "new":
		_flush()
		_kind = "new"
		_ink = randi() % Game.INKS.size() if scramble else ink
		_pen = forced_pen if forced_pen >= 0 else pen
	_last = (at / size).clamp(Vector2.ZERO, Vector2.ONE)
	_pending.append(_last)
	Game.apply_op(strokes, kind, _ink, _pen, PackedVector2Array([_last]))
	queue_redraw()


func _process(dt: float) -> void:
	_timer += dt
	if _timer >= FLUSH:
		_timer = 0.0
		_flush()


func _flush() -> void:
	if _pending.is_empty():
		return
	op.emit(_kind, _ink, _pen, _pending)
	_pending = PackedVector2Array()
	_kind = "ext"


func stop() -> void:
	_drawing = false
	_flush()


func edit(kind: String) -> void:
	if not editable:
		return
	stop()
	Game.apply_op(strokes, kind, 0, 0, PackedVector2Array())
	op.emit(kind, 0, 0, PackedVector2Array())
	queue_redraw()
