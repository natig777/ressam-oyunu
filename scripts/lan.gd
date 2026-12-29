extends Node
# Eyni şəbəkədəki (LAN və ZeroTier) hostları tapır: client yayım sorğusu göndərir, host cavab verir.

signal found(ip: String, info: Dictionary)

const PORT := 24546
const ASK := "RESSAM?"

var _udp := PacketPeerUDP.new()
var _hosting := false
var _wait := 0.0

@onready var game := $"../Game"


func _process(dt: float) -> void:
	var want_host: bool = game.is_host()
	if want_host != _hosting or not _udp.is_bound():
		_udp.close()
		_hosting = want_host
		if _udp.bind(PORT if _hosting else 0) != OK:
			return
		_udp.set_broadcast_enabled(true)
		_wait = 0.0
	if not _hosting and game.phase == game.Phase.MENU:
		_wait -= dt
		if _wait <= 0.0:
			_wait = 2.0
			_ask()
	while _udp.get_available_packet_count() > 0:
		var text := _udp.get_packet().get_string_from_utf8()
		var ip := _udp.get_packet_ip()
		if _hosting and text == ASK:
			_udp.set_dest_address(ip, _udp.get_packet_port())
			_udp.put_packet(JSON.stringify({n = game.players[1].name, c = game.players.size(), v = game.Version.current()}).to_utf8_buffer())
		elif not _hosting and text.begins_with("{"):
			var info = JSON.parse_string(text)
			if info is Dictionary and info.has_all(["n", "c", "v"]):
				found.emit(ip, {n = str(info.n).left(14), c = int(info.c), v = str(info.v).left(12)})


func _ask() -> void:
	# shortcut: maska /24 və /16 fərz edilir, başqa maskalı şəbəkədə IP əl ilə yazılır
	var targets := {"255.255.255.255": true}
	for a in addresses():
		var q: PackedStringArray = a.ip.split(".")
		targets["%s.%s.%s.255" % [q[0], q[1], q[2]]] = true
		targets["%s.%s.255.255" % [q[0], q[1]]] = true
	for t in targets:
		_udp.set_dest_address(t, PORT)
		_udp.put_packet(ASK.to_utf8_buffer())


static func addresses() -> Array:
	var out := []
	for i in IP.get_local_interfaces():
		for a in i.addresses:
			if "." in a and not a.begins_with("127.") and not a.begins_with("169.254."):
				out.append({ip = a, zerotier = "zerotier" in str(i.friendly).to_lower()})
	out.sort_custom(func(x, y): return x.zerotier and not y.zerotier)
	return out
