extends Node3D

const REST := Vector3(0, 0.5, 1.98)

var look := Vector2.ZERO # yaw, pitch
var peek_at: Node3D = null
var drawing := false
var _t := randf() * 10.0

@onready var body: Node3D = $Body
@onready var head: Node3D = $Body/Head
@onready var hand: Node3D = $Body/HandR
@onready var paper: MeshInstance3D = $Paper
@onready var _hand_rest: Vector3 = hand.position


func setup(player_name: String, color: Color) -> void:
	var cloth: StandardMaterial3D = $Body/Torso.mesh.material.duplicate()
	cloth.albedo_color = color
	for n in [$Body/Torso, $Body/ArmL, $Body/ArmR, $Body/Head/Beret]:
		n.material_override = cloth
	$Body/Tag.text = player_name
	$Body/Tag.modulate = color.lightened(0.45)
	if paper.material_override == null:
		var m := StandardMaterial3D.new()
		m.albedo_texture = $View.get_texture()
		m.albedo_color = Color(1.2, 1.15, 1.06)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paper.material_override = m


func show_strokes(strokes: Array) -> void:
	$View/Sheet.strokes = strokes
	$View.render_target_update_mode = SubViewport.UPDATE_ONCE


# Birinci şəxsdə öz bədənim kameranı örtməsin.
func set_hidden(h: bool) -> void:
	body.visible = not h


func _process(dt: float) -> void:
	_t += dt
	var k := 1.0 - exp(-9.0 * dt)
	var pos := REST
	var turn := Quaternion.IDENTITY
	var head_turn := Quaternion.from_euler(Vector3(look.y, look.x, 0))
	if peek_at:
		var to := to_local(peek_at.paper.global_position) - REST
		var dir := Vector3(to.x, 0, to.z).normalized()
		pos += dir * 0.3 + Vector3.UP * 0.14
		turn = Quaternion(Vector3.UP.cross(dir), 0.5)
		head_turn = turn.inverse() * Quaternion.from_euler(Vector3(-0.5, atan2(-dir.x, -dir.z), 0))
	body.position = body.position.lerp(pos, k)
	body.quaternion = body.quaternion.slerp(turn, k)
	head.quaternion = head.quaternion.slerp(head_turn, k)
	var wiggle := Vector3(sin(_t * 9.0) * 0.05, absf(sin(_t * 5.0)) * 0.012, cos(_t * 6.3) * 0.03) if drawing and not peek_at else Vector3.ZERO
	hand.position = hand.position.lerp(_hand_rest + wiggle, k)
