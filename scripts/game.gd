extends Node
# Oyunun bütün qaydaları host-da işləyir. Client yalnız istək göndərir, sirləri (söz, saxtakar) ayrıca alır.

signal state_changed
signal round_started
signal drawings_revealed
signal peek_received(target: int, strokes: Array, ms: int, keep: bool)
signal peek_stopped
signal papers_received(all: Dictionary, ms: int)
signal notice(text: String)
signal chat(from: String, text: String)
signal left(reason: String)
signal guess_options(options: Array)
signal ideas_changed

const Version := preload("res://scripts/version.gd")
const Powers := preload("res://scripts/powers.gd")
const PORT := 24545
const MIN_PLAYERS := 3
const MAX_PLAYERS := 10
const PEEKS := 3
const CATCH_MS := 5000 # boylanma bitəndən sonra tutmaq üçün qalan vaxt
const DRAW_TIMES := [60, 90, 120, 180, 240, 300, 420, 600]
const IDEA_SEC := 75
const IDEA_VOTE_SEC := 30
const IDEA_WORDS := 3
const IDEA_CATEGORY := "Oyunçuların fikri"
const VOTE_SEC := 90
const GUESS_SEC := 25
const MAX_POINTS := 6000
const COLORS := ["#d9482b", "#2f7f79", "#e8a33d", "#4a6fb5", "#8a4f9e", "#6b9a3c", "#d46a92", "#7a5236", "#3fa7c4", "#50535c"]
const WIDTHS := [0.006, 0.014, 0.034]
const INKS := ["#2b2320", "#d9482b", "#e8a33d", "#f2d64b", "#5b9a3f", "#2f7fc0", "#8a4f9e", "#8b5a34", "#f0b79a", "#fbf6ea"]

enum Phase { MENU, LOBBY, IDEA, IDEA_VOTE, DRAW, VOTE, GUESS, RESULT }

# Hamıya açıq vəziyyət
var phase := Phase.MENU
var players := {} # id -> {name, seat, score, peek, can_accuse, done, voted}
var seats := 0
var ends_at := 0
var result := {}
var settings := {draw_sec = 120, ideas = false}
# Yalnız özümün
var my_name := "Rəssam"
var am_faker := false
var my_prompt := ""
var my_category := ""
var my_peeks := 0
var my_power := ""
var power_used := false
var clue := ""
var ideas := [] # səsverməyə çıxan fikirlər, saxtakara göndərilmir
var my_idea := -1
var ideas_in := 0
var _effects := {} # güc -> bitmə vaxtı
var drawings := {} # açılmış şəkillər: id -> [{c, w, p}]
var looks := {} # id -> Vector2(yaw, pitch)

# Yalnız host
var _faker := 0
var _prompt := ""
var _category := ""
var _peeks_left := 0
var _peek_ends := 0
var _last_peek := -CATCH_MS
var _catch_ms := CATCH_MS
var _peeking := 0 # kimə baxır; players[].peek yalnız görünən hissəsidir
var _power := ""
var _power_used := false
var _armed := {} # aktiv edilmiş, amma hələ işini görməmiş güclər
var _decoys := []
var _decoy_ends := 0
var _ideas := {} # id -> mətn
var _pool := [] # təxmin üçün variantlar
var _strokes := {}
var _votes := {}
var _options := []
var _prompts := {} # kateqoriya -> [sözlər]
var _used := {}
var _leaving := ""


func _ready() -> void:
	var api := multiplayer as SceneMultiplayer
	api.auth_callback = _on_auth
	api.peer_authenticating.connect(func(id): api.send_auth(id, Version.current().to_utf8_buffer()))
	api.peer_authentication_failed.connect(_on_auth_failed)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, my_name))
	multiplayer.connection_failed.connect(func(): leave(_leaving if _leaving else "Hosta qoşulmaq alınmadı. IP ünvanı və Windows Firewall-u yoxla."))
	multiplayer.server_disconnected.connect(func(): leave(_leaving if _leaving else "Host oyundan çıxdı."))
	multiplayer.peer_disconnected.connect(_on_peer_left)
	_prompts = load_prompts()


static func load_prompts() -> Dictionary:
	var out := {}
	var cat := ""
	for line in FileAccess.get_file_as_string("res://data/prompts.txt").split("\n"):
		line = line.strip_edges()
		if line.begins_with("#"):
			cat = line.trim_prefix("#").strip_edges()
			out[cat] = []
		elif line != "":
			out[cat].append(line)
	return out


# ---------- Qoşulma ----------

func host() -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS + 2) != OK:
		return "Host açılmadı: %d portu məşğuldur." % PORT
	multiplayer.multiplayer_peer = peer
	_reset()
	phase = Phase.LOBBY
	_add_player(1, my_name)
	return ""


func join(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		return "Ünvan düzgün deyil: %s" % ip
	_reset()
	multiplayer.multiplayer_peer = peer
	return ""


func leave(reason := "") -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_reset()
	state_changed.emit()
	left.emit(reason)


func _reset() -> void:
	phase = Phase.MENU
	players = {}
	seats = 0
	result = {}
	drawings = {}
	looks = {}
	am_faker = false
	my_prompt = ""
	_leaving = ""
	_faker = 0
	_strokes = {}
	_votes = {}


# Versiya RPC-dən əvvəl yoxlanır, çünki fərqli versiyaların RPC siyahısı uyğun gəlməyə bilər.
func _on_auth(id: int, data: PackedByteArray) -> void:
	var theirs := data.get_string_from_utf8()
	if theirs == Version.current():
		(multiplayer as SceneMultiplayer).complete_auth(id)
	elif id == 1:
		_leaving = "Versiyalar fərqlidir: hostda %s, səndə %s. Oyunu güncəlləyin." % [theirs.left(12), Version.current()]


func _on_auth_failed(id: int) -> void:
	if id == 1:
		leave.call_deferred(_leaving if _leaving else "Host cavab vermədi.")


func is_host() -> bool:
	return phase != Phase.MENU and multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if multiplayer.multiplayer_peer else 0


func _sender() -> int:
	return multiplayer.get_remote_sender_id()


@rpc("any_peer", "reliable")
func _hello(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if players.has(id):
		return
	var why := ""
	if players.size() >= MAX_PLAYERS:
		why = "Masa doludur (maksimum %d nəfər)." % MAX_PLAYERS
	elif phase != Phase.LOBBY and phase != Phase.RESULT:
		why = "Tur davam edir. Bir azdan yenidən qoşul."
	if why:
		_reject.rpc_id(id, why)
		return
	_add_player(id, player_name)


@rpc("authority", "reliable")
func _reject(why: String) -> void:
	leave.call_deferred(why)


func _add_player(id: int, player_name: String) -> void:
	var base := player_name.strip_edges().replace("\n", " ").left(14)
	if base == "":
		base = "Rəssam"
	var final := base
	var n := 2
	while players.values().any(func(p): return p.name == final):
		final = "%s %d" % [base, n]
		n += 1
	players[id] = {name = final, seat = 0, score = 0, peek = 0, can_accuse = true, done = false, voted = false}
	_reseat()
	_push()


func _reseat() -> void:
	seats = players.size()
	var i := 0
	for id in players:
		players[id].seat = i
		i += 1


func _on_peer_left(id: int) -> void:
	if phase == Phase.MENU or not multiplayer.is_server() or not players.has(id):
		return
	var gone: String = players[id].name
	players.erase(id)
	_strokes.erase(id)
	_votes.erase(id)
	_say.rpc("%s oyundan çıxdı." % gone)
	match phase:
		Phase.LOBBY, Phase.RESULT:
			_reseat()
		_:
			for v in _votes.keys():
				if _votes[v] == id:
					_votes.erase(v)
					players[v].voted = false
			if _peeking == id:
				_stop_peek()
			_decoys.erase(id)
			for p in players.values():
				if p.peek == id:
					p.peek = 0
			if id == _faker:
				_finish("fled", gone)
				return
			if players.size() < MIN_PLAYERS:
				_finish("few")
				return
			_check_all_ready()
	_push()


# ---------- Vəziyyətin yayılması ----------

func _push() -> void:
	_sync.rpc({phase = phase, players = players, seats = seats, result = result, settings = settings, left = maxi(0, ends_at - Time.get_ticks_msec())})


@rpc("authority", "call_local", "reliable")
func _sync(s: Dictionary) -> void:
	phase = s.phase
	players = s.players
	seats = s.seats
	result = s.result
	settings = s.settings
	if not multiplayer.is_server():
		ends_at = Time.get_ticks_msec() + s.left
	state_changed.emit()


@rpc("authority", "call_local", "reliable")
func _say(text: String) -> void:
	notice.emit(text)


func seconds_left() -> int:
	return maxi(0, ceili((ends_at - Time.get_ticks_msec()) / 1000.0))


# ---------- Tur ----------

func start_round() -> void:
	if not is_host() or players.size() < MIN_PLAYERS or (phase != Phase.LOBBY and phase != Phase.RESULT):
		return
	_reseat()
	_faker = players.keys().pick_random()
	_prompt = ""
	_category = ""
	_strokes = {}
	_votes = {}
	_ideas = {}
	result = {}
	for id in players:
		players[id].merge({peek = 0, can_accuse = true, done = false, voted = false}, true)
	if not settings.ideas:
		_random_prompt()
		_begin_draw()
		return
	phase = Phase.IDEA
	ends_at = Time.get_ticks_msec() + IDEA_SEC * 1000
	for id in players:
		_brief.rpc_id(id, id == _faker)
	_push()


func set_settings(draw_sec: int, use_ideas: bool) -> void:
	if is_host() and draw_sec in DRAW_TIMES:
		settings = {draw_sec = draw_sec, ideas = use_ideas}
		_push()


func _random_prompt() -> void:
	_category = _prompts.keys().pick_random()
	var fresh: Array = _prompts[_category].filter(func(p): return not _used.has(p))
	if fresh.is_empty():
		_used.clear()
		fresh = _prompts[_category]
	_prompt = fresh.pick_random()
	_used[_prompt] = true
	_pool = _prompts[_category]


func _begin_draw() -> void:
	_peeks_left = PEEKS
	_last_peek = -CATCH_MS
	_catch_ms = CATCH_MS
	_peeking = 0
	_decoys = []
	_armed = {}
	_power = Powers.roll()
	while _category == IDEA_CATEGORY and _power == "six":
		_power = Powers.roll() # oyunçuların öz fikirlərini göstərmək çox asan olardı
	_power_used = false
	for id in players:
		_strokes[id] = []
	phase = Phase.DRAW
	ends_at = Time.get_ticks_msec() + settings.draw_sec * 1000
	_push()
	for id in players:
		var f: bool = id == _faker
		_role.rpc_id(id, f, "" if f else _prompt, _category, PEEKS, _power if f else "")


@rpc("authority", "call_local", "reliable")
func _role(faker: bool, prompt: String, category: String, peeks: int, power: String) -> void:
	am_faker = faker
	my_prompt = prompt
	my_category = category
	my_peeks = peeks
	my_power = power
	power_used = false
	clue = ""
	_effects = {}
	drawings = {}
	round_started.emit()


# ---------- Oyunçuların fikirləri ----------
# Kimin yazmadığı heç kimə göstərilmir, yoxsa saxtakar bilinər.

@rpc("authority", "call_local", "reliable")
func _brief(faker: bool) -> void:
	am_faker = faker
	my_prompt = ""
	ideas = []
	my_idea = -1
	ideas_in = 0
	ideas_changed.emit()


static func clean_idea(text: String) -> String:
	var words := text.replace("\n", " ").left(80).split(" ", false)
	return " ".join(words) if words.size() >= IDEA_WORDS else ""


@rpc("any_peer", "call_local", "reliable")
func send_idea(text: String) -> void:
	var id := _sender()
	text = clean_idea(text)
	if not multiplayer.is_server() or phase != Phase.IDEA or not players.has(id) or id == _faker or text == "":
		return
	_ideas[id] = text
	for other in players:
		if other != _faker:
			_idea_count.rpc_id(other, _ideas.size())
	_check_all_ready()


@rpc("authority", "call_local", "reliable")
func _idea_count(n: int) -> void:
	ideas_in = n
	ideas_changed.emit()


@rpc("authority", "call_local", "reliable")
func _show_ideas(texts: Array, mine: int) -> void:
	ideas = texts
	my_idea = mine
	ideas_changed.emit()


@rpc("any_peer", "call_local", "reliable")
func vote_idea(index: int) -> void:
	var id := _sender()
	if not multiplayer.is_server() or phase != Phase.IDEA_VOTE or not players.has(id) or id == _faker:
		return
	if index < 0 or index >= _ideas.size() or _ideas.keys()[index] == id:
		return
	_votes[id] = index
	_check_all_ready()


func _pick_idea() -> void:
	var texts := _ideas.values()
	var score := texts.map(func(_t): return 0)
	for i in _votes.values():
		score[i] += 1
	var best := range(texts.size()).filter(func(i): return score[i] == score.max())
	_random_prompt()
	if texts:
		_pool = texts + _prompts[_category].filter(func(p): return p != _prompt).slice(0, 5)
		_prompt = texts[best.pick_random()]
		_category = IDEA_CATEGORY
	_votes = {}
	_begin_draw()


func _process(_dt: float) -> void:
	if phase == Phase.MENU or not multiplayer.is_server():
		return
	var now := Time.get_ticks_msec()
	if phase == Phase.DRAW and _peeking and now >= _peek_ends:
		_stop_peek()
		_push()
	if phase == Phase.DRAW and _decoys and now >= _decoy_ends:
		_stop_decoys()
		_push()
	if phase in [Phase.IDEA, Phase.IDEA_VOTE, Phase.DRAW, Phase.VOTE, Phase.GUESS] and now >= ends_at:
		_advance()


func _advance() -> void:
	match phase:
		Phase.IDEA:
			if _ideas.size() < 2:
				_pick_idea()
				return
			phase = Phase.IDEA_VOTE
			ends_at = Time.get_ticks_msec() + IDEA_VOTE_SEC * 1000
			for id in players:
				if id != _faker:
					_show_ideas.rpc_id(id, _ideas.values(), _ideas.keys().find(id))
			_push()
		Phase.IDEA_VOTE:
			_pick_idea()
		Phase.DRAW:
			_stop_peek()
			_stop_decoys()
			phase = Phase.VOTE
			ends_at = Time.get_ticks_msec() + VOTE_SEC * 1000
			_reveal.rpc(_strokes)
			_push()
		Phase.VOTE:
			if _top_voted() == _faker:
				phase = Phase.GUESS
				ends_at = Time.get_ticks_msec() + GUESS_SEC * 1000
				_options = _choices(6)
				_push()
				_ask_guess.rpc_id(_faker, _options)
			else:
				_finish("escaped")
		Phase.GUESS:
			_finish("voted")


func _choices(n: int) -> Array:
	var out := _pool.filter(func(p): return p != _prompt)
	out.shuffle()
	out = out.slice(0, n - 1) + [_prompt]
	out.shuffle()
	return out


# Ən çox səs alan tək oyunçu, bərabərlikdə 0.
func _top_voted() -> int:
	var count := {}
	for t in _votes.values():
		count[t] = count.get(t, 0) + 1
	if _armed.has("thief") and count.has(_faker):
		count[_faker] -= 2
		if count[_faker] <= 0:
			count.erase(_faker)
	var best := 0
	var tie := false
	for t in count:
		if best == 0 or count[t] > count[best]:
			best = t
			tie = false
		elif count[t] == count[best]:
			tie = true
	return 0 if tie else best


# reason: caught (boylananda tutuldu), voted, guessed, escaped, fled, few
func _finish(reason: String, who := "") -> void:
	if phase == Phase.DRAW:
		_reveal.rpc(_strokes)
	var faker_wins := reason in ["guessed", "escaped"]
	if reason != "few" and _prompt != "":
		for id in players:
			if id == _faker:
				players[id].score += 3 if faker_wins else 0
			elif not faker_wins:
				players[id].score += 1
	_peeking = 0
	_decoys = []
	for id in players:
		players[id].peek = 0
	result = {
		reason = reason, faker = _faker, who = who, prompt = _prompt, category = _category,
		faker_name = players[_faker].name if players.has(_faker) else who, votes = _votes,
	}
	phase = Phase.RESULT
	_push()


@rpc("authority", "call_local", "reliable")
func _reveal(all: Dictionary) -> void:
	drawings = all
	drawings_revealed.emit()


# ---------- Oyunçu istəkləri (host yoxlayır) ----------

@rpc("any_peer", "call_local", "reliable")
func draw_op(op: String, color: int, width: int, points: PackedVector2Array) -> void:
	var id := _sender()
	if not multiplayer.is_server() or phase != Phase.DRAW or not _strokes.has(id) or players[id].done:
		return
	apply_op(_strokes[id], op, color, width, points)


# Həm host, həm də öz kağızım üçün eyni məntiq.
static func apply_op(strokes: Array, op: String, color: int, width: int, points: PackedVector2Array) -> void:
	match op:
		"undo":
			strokes.pop_back()
		"clear":
			strokes.clear()
		"new", "ext":
			if color < 0 or color >= INKS.size() or width < 0 or width >= WIDTHS.size() or points.is_empty():
				return
			var total := points.size()
			for s in strokes:
				total += s.p.size()
			if total > MAX_POINTS:
				return
			for i in points.size():
				if not points[i].is_finite():
					return
				points[i] = points[i].clamp(Vector2.ZERO, Vector2.ONE)
			if op == "new" or strokes.is_empty():
				strokes.append({c = color, w = width, p = points})
			else:
				strokes[-1].p.append_array(points)


@rpc("any_peer", "call_local", "reliable")
func request_peek(target: int) -> void:
	var id := _sender()
	if not multiplayer.is_server() or phase != Phase.DRAW or id != _faker or _peeks_left <= 0:
		return
	if target == id or not players.has(target) or _peeking or players[id].done or players[target].done:
		return
	_start_peek(target)


func _start_peek(target: int) -> void:
	if not _armed.has("endless"):
		_peeks_left -= 1
	var ms := peek_ms(players.size()) + (2000 if _armed.erase("long") else 0)
	_catch_ms = 1000 if _armed.erase("slip") else CATCH_MS
	_peek_ends = Time.get_ticks_msec() + ms
	_peeking = target
	if _armed.erase("chaos"): # hamı birlikdə əyilir və birlikdə düzəlir, həqiqətən baxan yalnız saxtakardır
		ms = maxi(ms, 3000)
		_peek_ends = Time.get_ticks_msec() + ms
		_stop_decoys()
		_lean(players.keys().filter(func(p): return p != _faker and not players[p].done), _peek_ends)
	if not _armed.erase("ghost"):
		players[_faker].peek = target
	_push()
	_peek.rpc_id(_faker, target, _strokes[target], _peeks_left, ms, _armed.erase("photo"))


# Masada adam çox olduqca baxış qısalır.
static func peek_ms(count: int) -> int:
	return 3000 if count <= 3 else 2000 if count <= 6 else 1000


@rpc("authority", "call_local", "reliable")
func _peek(target: int, strokes: Array, peeks: int, ms: int, keep: bool) -> void:
	my_peeks = peeks
	peek_received.emit(target, strokes, ms, keep)


func _stop_peek() -> void:
	if not _peeking:
		return
	_peeking = 0
	if players.has(_faker):
		if players[_faker].peek:
			players[_faker].peek = 0
			_last_peek = Time.get_ticks_msec()
		_peek_stop.rpc_id(_faker)


@rpc("authority", "call_local", "reliable")
func _peek_stop() -> void:
	peek_stopped.emit()


func _lean(who: Array, until: int) -> void:
	_decoys = who
	_decoy_ends = until
	for id in who:
		players[id].peek = players.keys().filter(func(o): return o != id and not players[o].done).pick_random()


func _stop_decoys() -> void:
	for id in _decoys:
		if players.has(id):
			players[id].peek = 0
	_decoys = []


# ---------- Güclər ----------

@rpc("any_peer", "call_local", "reliable")
func use_power() -> void:
	if not multiplayer.is_server() or phase != Phase.DRAW or _sender() != _faker or _power_used or players[_faker].done:
		return
	var why := _activate(_power)
	if why:
		_say.rpc_id(_faker, why)
		return
	_power_used = true
	var text := Powers.clue(_power, _prompt)
	if _power in ["three", "six"]:
		text = "Bunlardan biri: " + " / ".join(_choices(3 if _power == "three" else 6))
	_power_done.rpc_id(_faker, text, _peeks_left)
	_push()


# Güc indi işləyə bilmirsə səbəbini qaytarır, güc xərclənmir.
func _activate(power: String) -> String:
	var now := Time.get_ticks_msec()
	match power:
		"extra":
			_peeks_left += 1
		"refill":
			_peeks_left += 3
		"endless":
			_peeks_left = maxi(_peeks_left, 1)
			_armed[power] = true
		"shield", "thief":
			_armed[power] = true
		"long", "slip", "ghost", "photo", "chaos":
			if _peeks_left <= 0:
				return "Baxış haqqın qalmayıb, bu güc işləməz."
			_armed[power] = true
		"more_time":
			ends_at += 20000
		"less_time":
			if ends_at - now < 30000:
				return "Vaxt onsuz da azdır."
			ends_at -= 20000
		"decoy":
			var who := players.keys().filter(func(id): return id != _faker and not players[id].done)
			if who.is_empty():
				return "İndi boylandırmağa adam yoxdur."
			_lean([who.pick_random()], now + 3000)
		"bird":
			var open := {}
			for id in players:
				if id != _faker and not players[id].done:
					open[id] = _strokes[id]
			if open.is_empty():
				return "Açıq kağız qalmayıb."
			_papers.rpc_id(_faker, open, 3000)
		_:
			if Powers.EFFECTS.has(power):
				_effect.rpc(power)
	return ""


@rpc("authority", "call_local", "reliable")
func _power_done(text: String, peeks: int) -> void:
	power_used = true
	clue = text
	my_peeks = peeks
	state_changed.emit()


@rpc("authority", "call_local", "reliable")
func _papers(all: Dictionary, ms: int) -> void:
	papers_received.emit(all, ms)


@rpc("authority", "call_local", "reliable")
func _effect(power: String) -> void:
	_effects[power] = Time.get_ticks_msec() + Powers.EFFECTS[power][0]
	if not am_faker:
		notice.emit(Powers.EFFECTS[power][1])


# Bu təsir hazırda məni vururmu? Saxtakara təsir etmir.
func hit(power: String) -> bool:
	return not am_faker and Time.get_ticks_msec() < _effects.get(power, 0)


@rpc("any_peer", "call_local", "reliable")
func request_accuse(target: int) -> void:
	var id := _sender()
	if not multiplayer.is_server() or phase != Phase.DRAW or not players.has(id) or not players.has(target):
		return
	if id == _faker or id == target or not players[id].can_accuse or players[id].done or Time.get_ticks_msec() < _effects.get("lock", 0):
		return
	players[id].can_accuse = false
	var fresh: bool = players[_faker].peek != 0 or Time.get_ticks_msec() - _last_peek < _catch_ms
	if target == _faker and fresh:
		if _armed.erase("shield"):
			_say.rpc_id(_faker, "Qalxan səni qorudu! %s səni tutmuşdu." % players[id].name)
			_push()
			return
		players[id].score += 1
		_finish("caught", players[id].name)
		return
	players[id].score -= 1
	_say.rpc_id(_faker, "%s səhvən %s adlı oyunçunu ittiham etdi (−1 xal)." % [players[id].name, players[target].name])
	_push()


# Geri qaytarmaq olmur: gözü bağlanır, kağızı qucağına alır.
@rpc("any_peer", "call_local", "reliable")
func finish_drawing() -> void:
	var id := _sender()
	if not multiplayer.is_server() or phase != Phase.DRAW or not players.has(id) or players[id].done:
		return
	players[id].done = true
	if id == _faker or id == _peeking:
		_stop_peek()
		if _decoys.size() > 1:
			_stop_decoys() # çaşqınlıqda saxtakar tək düzəlib seçilməsin
	if id in _decoys:
		players[id].peek = 0
		_decoys.erase(id)
	for d in _decoys:
		if players[d].peek == id:
			players[d].peek = 0
	_check_all_ready()
	_push()


@rpc("any_peer", "call_local", "reliable")
func vote(target: int) -> void:
	var id := _sender()
	if not multiplayer.is_server() or phase != Phase.VOTE or not players.has(id) or not players.has(target) or id == target:
		return
	_votes[id] = target
	players[id].voted = true
	_check_all_ready()
	_push()


func _check_all_ready() -> void:
	if phase in [Phase.IDEA, Phase.IDEA_VOTE]:
		var in_: Dictionary = _ideas if phase == Phase.IDEA else _votes
		if players.keys().all(func(id): return id == _faker or in_.has(id)):
			_advance()
		return
	var key := "done" if phase == Phase.DRAW else "voted"
	if phase in [Phase.DRAW, Phase.VOTE] and players.values().all(func(p): return p[key]):
		_advance()


@rpc("authority", "call_local", "reliable")
func _ask_guess(options: Array) -> void:
	guess_options.emit(options)


@rpc("any_peer", "call_local", "reliable")
func guess(text: String) -> void:
	if not multiplayer.is_server() or phase != Phase.GUESS or _sender() != _faker:
		return
	_finish("guessed" if text == _prompt else "voted")


@rpc("any_peer", "call_local", "reliable")
func send_chat(text: String) -> void:
	var id := _sender()
	text = text.strip_edges().replace("\n", " ").left(140)
	if multiplayer.is_server() and players.has(id) and text != "":
		_chat.rpc(players[id].name, text)


@rpc("authority", "call_local", "reliable")
func _chat(from: String, text: String) -> void:
	chat.emit(from, text)


@rpc("any_peer", "unreliable_ordered")
func send_look(look: Vector2) -> void:
	if look.is_finite():
		looks[_sender()] = look
