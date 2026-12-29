extends Node
# Avtomatik oyunçu. Bir host + 3 client prosesi 5 turu oynayır, host nəticələri yoxlayır:
#   godot --headless --path . -- --bot=host --name=A      (sonra --bot=client ilə B, C, D)

var main
var game
var arg := {}
var n := 0
var faker_name := ""
var expected := {1: ["voted", "guessed"], 2: ["caught"], 3: ["escaped"], 4: ["escaped"], 5: ["few", "fled"]}
var fails := 0
var _idea_sent := false
var _idea_voted := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1]
	main = get_parent()
	game = main.get_node("Game")
	game.my_name = arg.name
	game.round_started.connect(_round)
	game.chat.connect(func(from, text): if text == "men saxtakaram": faker_name = from)
	game.guess_options.connect(func(o): await _wait(1.0); game.guess.rpc_id(1, o[0]))
	game.notice.connect(func(t):
		print(arg.name, " notice: ", t)
		if "ittiham etdi" in t:
			check(game.am_faker, "false accusation shown only to faker"))
	game.state_changed.connect(_ideas)
	game.left.connect(func(w): print(arg.name, " left: ", w); get_tree().quit())
	await _wait(1.0)
	await shot("menu")
	if arg.bot == "host":
		check(game.host() == "", "host opens")
		while game.players.size() < int(arg.get("players", "4")):
			await _wait(0.2)
		await _wait(2.0)
		await shot("lobby")
		_static_checks()
		for r in expected:
			var before: Dictionary = game.players.duplicate(true)
			game.set_settings(90, r == 4)
			game.start_round()
			check(game.phase == (game.Phase.IDEA if r == 4 else game.Phase.DRAW), "round %d starts" % r)
			check(game.settings.draw_sec == 90 and game.seconds_left() in [75, 90], "draw time setting")
			if r == 2:
				game._power = "extra"
			while game.phase != game.Phase.RESULT:
				await _wait(0.1)
			check(game.result.reason in expected[r], "round %d: %s" % [r, game.result.reason])
			check(r == 5 or game.drawings.size() == before.size(), "drawings revealed")
			if r == 4:
				check(game._power != "six", "no six doors with player ideas")
				check(game.result.prompt.begins_with("çay süzən nənə"), "idea was drawn: " + game.result.prompt)
			if r == 1:
				check(game.drawings.values().all(func(d): return d.size() == 2 and d[0].p.size() >= 9), "strokes arrived")
			if r == 3:
				var bad: int = before.keys().filter(func(id): return game.players[id].score - before[id].score == -1).size()
				check(bad == game.players.size() - 1, "false accusers lose a point")
			await _wait(1.5)
			await shot("result%d" % r)
			if r == 4:
				await _all_powers()
		print("DONE fails=", fails)
		game.leave()
	elif arg.bot == "client":
		game.join("127.0.0.1")


func _static_checks() -> void:
	var P = game.Powers
	var seen := [0, 0, 0, 0, 0]
	for i in 20000:
		seen[P.ALL[P.roll()].r] += 1
	for i in 5:
		check(absf(seen[i] / 200.0 - P.RARITY[i][1]) < 1.5, "%s %.1f%%" % [P.RARITY[i][0], seen[i] / 200.0])
	check(P.ALL.size() == 30, "30 powers")
	check(game.peek_ms(3) == 3000 and game.peek_ms(4) == 2000 and game.peek_ms(6) == 2000 and game.peek_ms(7) == 1000, "peek length by player count")
	check(game.clean_idea("iki söz") == "" and game.clean_idea(" üç  sözlü cümlə ") == "üç sözlü cümlə", "idea needs 3 words")
	for id in ["first", "last", "vowels", "count", "lengths", "word", "mind"]:
		print(P.clue(id, "Çay süzən nənə"))
	var all := {}
	for list in game.load_prompts().values():
		for p in list:
			var n: int = p.split(" ").size()
			if all.has(p) or n < 2 or n > 6:
				check(false, "bad prompt " + p)
			all[p] = true
	check(all.size() >= 1000, "%d prompts" % all.size())


# Hər gücü hostda birbaşa işlədir, sonra vəziyyətə baxır.
func _all_powers() -> void:
	var drawn: Dictionary = game.drawings
	game.set_settings(300, false)
	game.start_round()
	await _wait(0.2)
	var f: int = game._faker
	var other: int = game.players.keys().filter(func(i): return i != f)[0]
	for power in game.Powers.ALL:
		game._armed = {}
		game._peeks_left = 3
		var left: int = game.ends_at
		check(game._activate(power) == "", "power " + power)
		match power:
			"extra": check(game._peeks_left == 4, "+1 peek")
			"refill": check(game._peeks_left == 6, "+3 peeks")
			"more_time": check(game.ends_at == left + 20000, "+20 s")
			"less_time": check(game.ends_at == left - 20000, "-20 s")
			"decoy": check(game._decoys.size() == 1 and game.players[f].peek == 0, "one decoy")
			"chaos":
				check(game.players[other].peek == 0, "chaos waits for the peek")
				game._start_peek(other)
				check(game.players.keys().all(func(i): return game.players[i].peek not in [0, i]) and game.players[f].peek == other, "all lean, faker at the target")
				check(game._peek_ends == game._decoy_ends and game._peek_ends - Time.get_ticks_msec() > 2900, "all straighten together")
				await _wait(0.6)
				await shot("chaos")
				game._stop_peek()
			"thief":
				game._votes = {1: f, 2: f, 3: f, 4: other, 5: other}
				check(game._top_voted() == other, "two votes stolen")
				game._votes = {}
			"smoke", "dark", "freeze", "colors", "thick", "neck", "lock":
				check(game._effects.has(power) and game.hit(power) == (f != 1), "effect " + power)
		game._stop_decoys()
	if arg.has("shots"): # təsirlər ekranda necə görünür
		var was: bool = game.am_faker
		for e in ["smoke", "dark"]:
			game._effects = {}
			game.am_faker = false
			game._effect(e)
			await _wait(0.4)
			await shot(e)
		game.am_faker = true
		game._papers(drawn, 3000)
		await _wait(0.8)
		await shot("bird")
		await _wait(2.5)
		var them: int = game.players.keys().filter(func(i): return i != 1)[0]
		game.peek_received.emit(them, drawn[them], 3000, true)
		await _wait(0.6)
		await shot("peek_view")
		game.am_faker = was
	check(game._choices(3).size() == 3 and game._prompt in game._choices(3), "three choices")
	game._finish("few")


func _ideas() -> void:
	if game.phase == game.Phase.IDEA and not _idea_sent:
		_idea_sent = true
		if game.am_faker:
			game.send_idea.rpc_id(1, "çay süzən nənə saxtakardan")
		else:
			game.send_idea.rpc_id(1, "iki söz")
			await _wait(1.0)
			main.ui.idea_edit.text = "çay süzən nənə " + arg.name
			await shot("idea")
			game.send_idea.rpc_id(1, main.ui.idea_edit.text)
	elif game.phase == game.Phase.IDEA_VOTE and not _idea_voted:
		_idea_voted = true
		await _wait(0.8)
		await shot("idea_vote")
		if game.am_faker:
			check(game.ideas.is_empty(), "faker sees no ideas")
			game.vote_idea.rpc_id(1, 0)
		else:
			check(game.ideas.size() == 3 and not game.ideas.has("çay süzən nənə saxtakardan"), "three ideas")
			game.vote_idea.rpc_id(1, game.my_idea) # öz fikri, rədd olunmalıdır
			game.vote_idea.rpc_id(1, (game.my_idea + 1) % 3)


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	fails += int(not ok)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(file: String) -> void:
	if arg.has("shots"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [arg.shots, arg.name, file])


func id_of(player: String) -> int:
	for id in game.players:
		if game.players[id].name == player:
			return id
	return 0


func _round() -> void:
	if n == 4 and game.settings.draw_sec == 300:
		return # _all_powers
	n += 1
	faker_name = ""
	var me: int = game.my_id()
	await _wait(0.3)
	if game.am_faker:
		game.send_chat.rpc_id(1, "men saxtakaram")
	var sheet = main.ui.sheet
	for s in 2:
		sheet.ink = randi() % 9
		var c := Vector2(randf_range(0.3, 0.7), randf_range(0.3, 0.7))
		for i in 25:
			var p: Vector2 = c + Vector2.from_angle(i * 0.28) * (0.1 + 0.12 * s)
			sheet._add(p * sheet.size, "new" if i == 0 else "ext")
		sheet.stop()
	sheet.edit("undo")
	sheet._add(sheet.size * 0.2, "new")
	for i in 10:
		sheet._add(sheet.size * Vector2(0.2 + i * 0.06, 0.8), "ext")
	sheet.stop()
	await _wait(1.0)
	if n <= 2:
		await shot("draw%d" % n)
	var faker := id_of(faker_name)
	if faker == 0:
		push_error("faker unknown")
	if not game.am_faker:
		game.request_peek.rpc_id(1, faker) # icazəsiz istək, host rədd etməlidir
	match n:
		2:
			main.looking_up = true
			await _wait(0.8)
			if game.am_faker:
				game.use_power.rpc_id(1)
				await _wait(0.3)
				check(game.power_used and game.my_peeks == 4, "power used over network")
				var got := []
				game.peek_received.connect(func(_t, s, _ms, _k): got.append_array(s), CONNECT_ONE_SHOT)
				game.request_peek.rpc_id(1, game.players.keys().filter(func(i): return i != me)[0])
				await _wait(0.6)
				check(got.size() == 2 and game.my_peeks == 3, "faker sees target strokes")
				await shot("peeking")
			else:
				await _wait(0.9)
				check(game.players[faker].peek != 0, "peek visible to others")
				main.ui.select_target(faker)
				await _wait(0.2)
				await shot("sees_peek")
				if game.players.keys().filter(func(i): return i != faker)[0] == me:
					await _wait(0.8)
					game.request_accuse.rpc_id(1, faker)
			return
		3:
			if not game.am_faker:
				game.request_accuse.rpc_id(1, faker) # boylanmayıb, sübut yoxdur
				await _wait(0.4)
		5:
			if arg.name == "D":
				game.leave("test")
			elif arg.name == "C":
				await _wait(1.0)
				if game.phase == game.Phase.DRAW:
					game.leave("test")
			return
	await _wait(0.5)
	if n == 1 and arg.name == "B":
		main.ui.confirm.get_meta("holder").show()
		await shot("confirm")
	if n == 1 and arg.name == "A":
		main.looking_up = true # digərlərinin gözü bağlananda bax
		await _wait(2.5)
		await shot("others_done")
		await _wait(3.0)
		check(not main.looking_up and main.up_wait() > 0, "head comes down after 5 s")
		main.looking_up = true
		check(not main.looking_up, "head cooldown")
	game.finish_drawing.rpc_id(1)
	if n == 1 and arg.name != "A":
		await _wait(1.2)
		await shot("blind")
		check(main.am_done() and not sheet.editable, "locked after finishing")
		game.draw_op.rpc_id(1, "clear", 0, 0, PackedVector2Array()) # bitirəndən sonra rədd olunmalıdır
	while game.phase == game.Phase.DRAW:
		await _wait(0.1)
	await _wait(0.8)
	if n == 1:
		await shot("vote")
	var ids: Array = game.players.keys()
	if n == 1 and me != faker:
		game.vote.rpc_id(1, faker)
	else: # hər kəs növbəti oyunçuya: bərabərlik, saxtakar qurtulur
		game.vote.rpc_id(1, ids[(ids.find(me) + 1) % ids.size()])
