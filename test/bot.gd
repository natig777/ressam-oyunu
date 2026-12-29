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
	game.notice.connect(func(t): print(arg.name, " notice: ", t))
	game.left.connect(func(w): print(arg.name, " left: ", w); get_tree().quit())
	await _wait(1.0)
	await shot("menu")
	if arg.bot == "host":
		check(game.host() == "", "host opens")
		while game.players.size() < int(arg.get("players", "4")):
			await _wait(0.2)
		await _wait(2.0)
		await shot("lobby")
		for r in expected:
			var before: Dictionary = game.players.duplicate(true)
			game.start_round()
			check(game.phase == game.Phase.DRAW, "round %d starts" % r)
			while game.phase != game.Phase.RESULT:
				await _wait(0.1)
			check(game.result.reason in expected[r], "round %d: %s" % [r, game.result.reason])
			check(r == 5 or game.drawings.size() == before.size(), "drawings revealed")
			if r == 1:
				check(game.drawings.values().all(func(d): return d.size() == 2 and d[0].p.size() >= 9), "strokes arrived")
			if r == 3:
				var bad: int = before.keys().filter(func(id): return game.players[id].score - before[id].score == -1).size()
				check(bad == game.players.size() - 1, "false accusers lose a point")
			await _wait(1.5)
			await shot("result%d" % r)
		print("DONE fails=", fails)
		game.leave()
	elif arg.bot == "client":
		game.join("127.0.0.1")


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
				var got := []
				game.peek_received.connect(func(_t, s): got.append_array(s), CONNECT_ONE_SHOT)
				game.request_peek.rpc_id(1, game.players.keys().filter(func(i): return i != me)[0])
				await _wait(1.2)
				check(got.size() == 2 and game.my_peeks == 2, "faker sees target strokes")
				await shot("peeking")
			else:
				await _wait(1.6)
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
	game.set_done.rpc_id(1, true)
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
