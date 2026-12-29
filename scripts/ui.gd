extends CanvasLayer

const Paper := preload("res://scripts/paper.gd")
const Version := preload("res://scripts/version.gd")
const Powers := preload("res://scripts/powers.gd")
const INK := Color("#2b2320")
const SOFT := Color("#7b6a5c")
const CREAM := Color("#f6eedd")
const RED := Color("#d9482b")
const TEAL := Color("#2f7f79")
const CONFIG := "user://settings.cfg"

var root := Control.new()
var menu: Control
var lobby: Control
var draw_ui: Control
var gallery: Control
var chat_box: Control
var guess_ui: Control
var zoom: Control
var idea_ui: Control
var idea_card: VBoxContainer
var idea_clock: Label
var idea_edit: LineEdit
var idea_pick := -1
var confirm: Control
var power_box: PanelContainer
var power_name: Label
var power_text: Label
var power_btn: Button
var photo: Control
var photo_until := 0
var blind: Control
var blind_text: Label
var fog: ColorRect
var setting_rows := []

var name_edit: LineEdit
var ip_edit: LineEdit
var menu_msg: Label
var servers: VBoxContainer
var update_btn: Button
var update_msg: Label
var lobby_list: VBoxContainer
var lobby_ips: Label
var start_btn: Button
var lobby_hint: Label
var word: Label
var role: Label
var clock: Label
var desk: Control
var sheet: Control
var hint: Label
var _up_hint := ""
var done_btn: Button
var target_box: PanelContainer
var target_btn: Button
var target := 0
var g_title: Label
var g_sub: Label
var g_clock: Label
var g_grid: GridContainer
var g_next: Button
var g_settings: Control
var my_vote := 0
var chat_log: RichTextLabel
var guess_list: VBoxContainer
var toasts: VBoxContainer
var _seen := {} # ip -> son görünmə vaxtı

@onready var main := get_parent()
@onready var game := $"../Game"
@onready var lan := $"../Lan"
@onready var updater := $"../Updater"


func _ready() -> void:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	_build_menu()
	_build_lobby()
	_build_draw()
	_build_gallery()
	_build_chat()
	_build_guess()
	_build_ideas()
	_build_confirm()
	zoom = _dim()
	zoom.get_meta("holder").gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: zoom.get_meta("holder").hide())
	zoom.get_meta("holder").hide()
	toasts = VBoxContainer.new()
	toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toasts.offset_top = 92
	toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)

	game.state_changed.connect(refresh)
	game.round_started.connect(_on_round)
	game.peek_received.connect(_on_peek)
	game.notice.connect(toast)
	game.ideas_changed.connect(_refresh_ideas)
	game.chat.connect(_on_chat)
	game.left.connect(func(why): menu_msg.text = why)
	game.guess_options.connect(_on_guess_options)
	lan.found.connect(_on_found)
	updater.available.connect(_on_update)
	updater.status.connect(func(t): update_msg.text = t)
	refresh()
	updater.check()


# ---------- Tema və köməkçilər ----------

func _box(color: Color, radius := 10, pad := 12, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(pad)
	b.content_margin_left = pad * 1.4
	b.content_margin_right = pad * 1.4
	if border.a > 0:
		b.set_border_width_all(2)
		b.border_color = border
	return b


func _theme() -> Theme:
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI Semibold", "Segoe UI", "Noto Sans", "sans-serif"])
	t.default_font = font
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", _box(CREAM, 14, 22))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var c: Color = {normal = Color("#e9dcc3"), hover = Color("#dfcda9"), pressed = Color("#cdb78e"), disabled = Color("#ece4d3")}[state]
		t.set_stylebox(state, "Button", _box(c, 10, 10))
	t.set_stylebox("focus", "Button", _focus())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("#8d8072"))
	t.set_stylebox("normal", "LineEdit", _box(Color.WHITE, 10, 10, Color("#cbb995")))
	t.set_stylebox("focus", "LineEdit", _focus())
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color("#857868"))
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	return t


func _focus() -> StyleBoxFlat:
	var b := _box(Color.WHITE, 10, 10, TEAL)
	b.draw_center = false
	return b


func _label(text: String, size := 18, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, on: Callable, accent := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on)
	if accent.a > 0:
		b.add_theme_stylebox_override("normal", _box(accent, 10, 10))
		b.add_theme_stylebox_override("hover", _box(accent.lightened(0.1), 10, 10))
		b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.15), 10, 10))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color.WHITE)
	return b


func _screen() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	return c


func _dim() -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.06, 0.05, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := _screen()
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(bg)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(c)
	c.set_meta("holder", holder)
	return c


func _card(parent: Control, width: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	parent.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	return v


func toast(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(INK, 10, 10))
	p.add_child(_label(text, 18, CREAM))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toasts.add_child(p)
	get_tree().create_timer(4.5).timeout.connect(p.queue_free)


# ---------- Menyu ----------

func _build_menu() -> void:
	menu = _screen()
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	for s in ["left", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 36)
	menu.add_child(m)
	var v := _card(m, 430)
	v.add_child(_label("Saxtakar Rəssam", 40, RED))
	v.add_child(_wrap(_label("Hamı eyni şeyi çəkir. Biri nə çəkdiyini bilmir.", 17, SOFT)))
	v.add_child(_label("Adın", 15, SOFT))
	name_edit = LineEdit.new()
	name_edit.max_length = 14
	name_edit.placeholder_text = "Rəssam"
	v.add_child(name_edit)
	v.add_child(_button("Oyun qur (host)", _host, RED))
	v.add_child(HSeparator.new())
	v.add_child(_label("Şəbəkədə tapılan oyunlar", 15, SOFT))
	servers = VBoxContainer.new()
	servers.custom_minimum_size.y = 48
	v.add_child(servers)
	var h := HBoxContainer.new()
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "Hostun IP və ya ZeroTier ünvanı"
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_edit.text_submitted.connect(_join)
	h.add_child(ip_edit)
	h.add_child(_button("Qoşul", func(): _join(ip_edit.text), TEAL))
	v.add_child(h)
	menu_msg = _wrap(_label("", 16, RED))
	menu_msg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(menu_msg)
	update_btn = _button("", updater_install, TEAL)
	update_btn.hide()
	v.add_child(update_btn)
	var f := HBoxContainer.new()
	update_msg = _label("", 14, SOFT)
	update_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(_label("v" + Version.current(), 14, SOFT))
	f.add_child(update_msg)
	var q := _button("Çıxış", func(): get_tree().quit())
	f.add_child(q)
	v.add_child(f)
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	name_edit.text = cfg.get_value("me", "name", "")
	ip_edit.text = cfg.get_value("me", "ip", "")


func updater_install() -> void:
	updater.install()


func _save() -> void:
	game.my_name = name_edit.text
	var cfg := ConfigFile.new()
	cfg.set_value("me", "name", name_edit.text)
	cfg.set_value("me", "ip", ip_edit.text)
	cfg.save(CONFIG)


func _host() -> void:
	_save()
	menu_msg.text = game.host()


func _join(ip: String) -> void:
	ip = ip.strip_edges()
	if ip == "":
		menu_msg.text = "Hostun IP ünvanını yaz."
		return
	_save()
	var err: String = game.join(ip)
	menu_msg.text = err if err else "%s ünvanına qoşulur..." % ip


func _on_found(ip: String, info: Dictionary) -> void:
	if ip not in _seen:
		var b := _button("", func(): _join(ip))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.name = ip.replace(".", "_")
		servers.add_child(b)
	_seen[ip] = Time.get_ticks_msec()
	var btn: Button = servers.get_node(ip.replace(".", "_"))
	btn.text = "%s, %d/%d nəfər  (%s)" % [info.n, info.c, game.MAX_PLAYERS, ip]
	if info.v != Version.current():
		btn.text += "  v" + info.v


func _on_update(v: String) -> void:
	update_msg.text = "Yeni versiya var"
	update_btn.text = "Güncəllə: v%s" % v
	update_btn.show()


# ---------- Lobbi ----------

func _build_lobby() -> void:
	lobby = _screen()
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	for s in ["left", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 36)
	lobby.add_child(m)
	var v := _card(m, 380)
	v.add_child(_label("Masa", 32, RED))
	lobby_ips = _wrap(_label("", 15, SOFT))
	v.add_child(lobby_ips)
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 4)
	lobby_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(lobby_list)
	lobby_hint = _wrap(_label("", 15, SOFT))
	v.add_child(lobby_hint)
	v.add_child(_settings_row())
	start_btn = _button("Turu başlat", func(): game.start_round(), RED)
	v.add_child(start_btn)
	v.add_child(_button("Masadan qalx", func(): game.leave()))


# Hostun hər turdan əvvəl dəyişə bildiyi ayarlar.
func _settings_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	var time := OptionButton.new()
	for sec in game.DRAW_TIMES:
		time.add_item("Vaxt: %s dəq" % str(sec / 60.0).trim_suffix(".0").replace(".", ","))
	var from := OptionButton.new()
	from.add_item("Söz: oyundan təsadüfi")
	from.add_item("Söz: oyunçuların fikri")
	var send := func(_i): game.set_settings(game.DRAW_TIMES[time.selected], from.selected == 1)
	time.item_selected.connect(send)
	from.item_selected.connect(send)
	row.add_child(time)
	row.add_child(from)
	setting_rows.append([row, time, from])
	return row


func _refresh_settings() -> void:
	for r in setting_rows:
		r[0].visible = game.is_host()
		r[1].select(game.DRAW_TIMES.find(game.settings.draw_sec))
		r[2].select(int(game.settings.ideas))


func _refresh_lobby() -> void:
	for c in lobby_list.get_children():
		c.queue_free()
	for id in game.players:
		var p: Dictionary = game.players[id]
		var l := _label("●  " + p.name + ("  (host)" if id == 1 else "") + ("  (sən)" if id == game.my_id() else ""), 19, Color(game.COLORS[p.seat]).darkened(0.15))
		lobby_list.add_child(l)
	var n: int = game.players.size()
	start_btn.visible = game.is_host()
	start_btn.disabled = n < game.MIN_PLAYERS
	if game.is_host():
		var lines := ["Dostların bu ünvana qoşulsun:"]
		for a in lan.addresses():
			lines.append(a.ip + ("  (ZeroTier)" if a.zerotier else "  (LAN)"))
		lobby_ips.text = "\n".join(lines)
	else:
		lobby_ips.text = "Host turu başladana qədər gözlə."
	lobby_hint.text = "%d/%d nəfər. Başlamaq üçün ən azı %d nəfər lazımdır." % [n, game.MAX_PLAYERS, game.MIN_PLAYERS]
	if not game.is_host():
		lobby_hint.text += "\nÇəkmə vaxtı %d saniyə. Söz: %s." % [game.settings.draw_sec, "oyunçuların fikri" if game.settings.ideas else "oyundan təsadüfi"]


# ---------- Rəsm ----------

func _build_draw() -> void:
	draw_ui = _screen()
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_right = -20
	top.offset_top = 12
	top.add_theme_stylebox_override("panel", _box(CREAM, 12, 10))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_ui.add_child(top)
	var h := HBoxContainer.new()
	top.add_child(h)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	word = _label("", 24)
	role = _label("", 15, SOFT)
	tv.add_child(word)
	tv.add_child(role)
	clock = _label("", 30, RED)
	h.add_child(clock)
	done_btn = _button("Şəkli bitirdim", func(): sheet.stop(); confirm.get_meta("holder").show())
	done_btn.focus_mode = Control.FOCUS_NONE
	h.add_child(done_btn)

	fog = ColorRect.new()
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_ui.add_child(fog)
	draw_ui.move_child(fog, 0)
	desk = _screen()
	desk.reparent(draw_ui)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_top = 96
	row.offset_bottom = -52
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk.add_child(row)
	var ratio := AspectRatioContainer.new()
	ratio.ratio = 4.0 / 3.0
	ratio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ratio.alignment_horizontal = AspectRatioContainer.ALIGNMENT_END
	ratio.size_flags_stretch_ratio = 6.0
	ratio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ratio)
	sheet = Paper.new()
	sheet.editable = true
	sheet.clip_contents = true
	sheet.mouse_default_cursor_shape = Control.CURSOR_CROSS
	sheet.op.connect(func(kind, c, w, pts): if game.phase == game.Phase.DRAW: game.draw_op.rpc_id(1, kind, c, w, pts))
	ratio.add_child(sheet)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(side)
	var tools := PanelContainer.new()
	tools.add_theme_stylebox_override("panel", _box(CREAM, 12, 10))
	tools.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(tools)
	var tv2 := VBoxContainer.new()
	tools.add_child(tv2)
	var grid := GridContainer.new()
	grid.columns = 2
	tv2.add_child(grid)
	var group := ButtonGroup.new()
	for i in game.INKS.size():
		var c := Color(game.INKS[i])
		var b := _swatch(group, func(): sheet.ink = i)
		b.add_theme_stylebox_override("normal", _box(c, 8, 4, Color("#cbb995")))
		b.add_theme_stylebox_override("hover", _box(c.lightened(0.1), 8, 4, SOFT))
		var on := _box(c, 8, 4, TEAL)
		on.set_border_width_all(4)
		on.set_expand_margin_all(3)
		b.add_theme_stylebox_override("pressed", on)
		b.tooltip_text = "Pozan" if i == game.INKS.size() - 1 else ""
		if i == game.INKS.size() - 1:
			b.text = "Poz"
			b.add_theme_font_size_override("font_size", 13)
		b.button_pressed = i == 0
		grid.add_child(b)
	var pens := ButtonGroup.new()
	for i in 3:
		var b := _swatch(pens, func(): sheet.pen = i)
		b.text = ["İncə", "Orta", "Qalın"][i]
		b.custom_minimum_size = Vector2(92, 34)
		b.add_theme_stylebox_override("pressed", _box(Color("#dfcda9"), 8, 5, TEAL))
		b.add_theme_stylebox_override("normal", _box(Color("#e9dcc3"), 8, 5))
		b.button_pressed = i == 1
		tv2.add_child(b)
	for t in [["Geri al", "undo"], ["Təmizlə", "clear"]]:
		var b := _button(t[0], func(): sheet.edit(t[1]))
		b.focus_mode = Control.FOCUS_NONE
		tv2.add_child(b)

	hint = _label("", 18, CREAM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -42
	hint.offset_bottom = -12
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color("#1c1210"))
	draw_ui.add_child(hint)

	target_box = PanelContainer.new()
	target_box.add_theme_stylebox_override("panel", _box(CREAM, 12, 8))
	target_btn = _button("", _act_on_target, RED)
	target_btn.focus_mode = Control.FOCUS_NONE
	target_box.add_child(target_btn)
	draw_ui.add_child(target_box)
	_build_power()
	_build_blind()


func _build_power() -> void:
	power_box = PanelContainer.new()
	power_box.position = Vector2(20, 104)
	power_box.custom_minimum_size.x = 268
	draw_ui.add_child(power_box)
	var v := VBoxContainer.new()
	power_box.add_child(v)
	power_name = _wrap(_label("", 20))
	power_text = _wrap(_label("", 16))
	power_btn = _button("Gücü işlət (Q)", func(): game.use_power.rpc_id(1), RED)
	power_btn.focus_mode = Control.FOCUS_NONE
	photo = Paper.new()
	photo.custom_minimum_size = Vector2(232, 174)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.clip_contents = true
	for c in [power_name, power_text, power_btn, photo]:
		v.add_child(c)


# Göz bağı: bitirəndən sonra ekranı yuxarıdan aşağı örtür.
func _build_blind() -> void:
	blind = _screen()
	blind.reparent(draw_ui)
	blind.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in 9:
		var fold := ColorRect.new()
		fold.color = Color("#4a0d12").darkened(0.25 * (i % 2))
		fold.anchor_right = 1.0
		fold.anchor_top = i / 9.0
		fold.anchor_bottom = (i + 1) / 9.0
		fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blind.add_child(fold)
	blind_text = _label("", 28, CREAM)
	blind_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	blind_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blind_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	blind.add_child(blind_text)
	blind.hide()


func _build_confirm() -> void:
	confirm = _dim()
	var v := _card(confirm, 480)
	v.add_child(_label("Şəkli bitirdin?", 30, RED))
	v.add_child(_wrap(_label("Təsdiqləsən, daha çəkə bilməyəcəksən. Gözün bağlanacaq, kağızı qucağına alacaqsan.", 18, SOFT)))
	var h := HBoxContainer.new()
	h.add_child(_button("Bəli, bitirdim", func(): confirm.get_meta("holder").hide(); game.finish_drawing.rpc_id(1), RED))
	h.add_child(_button("Yox, çəkirəm", func(): confirm.get_meta("holder").hide()))
	v.add_child(h)
	confirm.get_meta("holder").hide()


func is_confirming() -> bool:
	return confirm.get_meta("holder").visible


func _on_peek(target_id: int, strokes: Array, _ms: int, keep: bool) -> void:
	if keep:
		photo.strokes = strokes.duplicate(true)
		photo_until = Time.get_ticks_msec() + 15000
	refresh_draw()


# ---------- Fikir yazmaq və seçmək ----------

func _build_ideas() -> void:
	var c := _dim()
	idea_ui = c.get_meta("holder")
	var v := _card(c, 620)
	idea_clock = _label("", 30, RED)
	idea_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(idea_clock)
	idea_card = VBoxContainer.new()
	v.add_child(idea_card)
	idea_ui.hide()


func _refresh_ideas() -> void:
	var typed := idea_edit.text if is_instance_valid(idea_edit) else ""
	var had_focus := is_instance_valid(idea_edit) and idea_edit.has_focus()
	for c in idea_card.get_children():
		idea_card.remove_child(c)
		c.queue_free()
	idea_edit = null
	if game.am_faker:
		idea_card.add_child(_label("Sən saxtakarsan", 30, RED))
		idea_card.add_child(_wrap(_label("Rəssamlar nə çəkəcəklərini seçir. Sən fikirləri görmürsən və səs vermirsən. Üzünü pozma!", 18, SOFT)))
	elif game.ideas:
		idea_card.add_child(_label("Hansını çəkək?", 30, RED))
		idea_card.add_child(_wrap(_label("Ən çox bəyənilən fikir çəkiləcək. Öz fikrinə səs vermək olmur.", 18, SOFT)))
		for i in game.ideas.size():
			var b := _button(game.ideas[i], func(): idea_pick = i; game.vote_idea.rpc_id(1, i); _refresh_ideas(), TEAL if idea_pick == i else Color.TRANSPARENT)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.disabled = i == game.my_idea
			idea_card.add_child(b)
	else:
		idea_card.add_child(_label("Nə çəkək?", 30, RED))
		idea_card.add_child(_wrap(_label("Ən azı 3 sözdən ibarət cümlə yaz. Məsələn: nənə samovardan çay süzür.", 18, SOFT)))
		var h := HBoxContainer.new()
		idea_edit = LineEdit.new()
		idea_edit.max_length = 80
		idea_edit.text = typed
		idea_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(idea_edit)
		var info := _label("%d/%d fikir yazılıb" % [game.ideas_in, game.players.size() - 1], 16, SOFT)
		var send := func():
			var ok: bool = game.clean_idea(idea_edit.text) != ""
			info.text = "Göndərildi. Vaxt bitənə qədər dəyişə bilərsən." if ok else "Ən azı 3 söz yaz."
			if ok:
				game.send_idea.rpc_id(1, idea_edit.text)
		idea_edit.text_submitted.connect(func(_t): send.call())
		h.add_child(_button("Göndər", send, TEAL))
		idea_card.add_child(h)
		idea_card.add_child(info)
		if had_focus or typed == "":
			idea_edit.grab_focus()
			idea_edit.caret_column = typed.length()


func _swatch(group: ButtonGroup, on: Callable) -> Button:
	var b := _button("", on)
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(41, 38)
	return b


func _on_round() -> void:
	sheet.strokes = []
	target = 0
	my_vote = 0
	guess_ui.get_meta("holder").hide()
	confirm.get_meta("holder").hide()
	photo_until = 0
	blind.hide()
	if game.am_faker:
		word.text = "SƏN SAXTAKARSAN"
		word.add_theme_color_override("font_color", RED)
	else:
		word.text = "Çək: " + game.my_prompt
		word.add_theme_color_override("font_color", INK)
	refresh_draw()


func refresh_draw() -> void:
	if not draw_ui or game.phase != game.Phase.DRAW or not game.players.has(game.my_id()):
		return
	var me: Dictionary = game.players[game.my_id()]
	if main.looking_up or main.is_peeking():
		sheet.stop()
	desk.visible = not main.looking_up and not main.is_peeking()
	if game.am_faker:
		role.text = "Mövzu: %s. Sözü bilmirsən, bilirmiş kimi çək. Boylanma haqqı: %d" % [game.my_category, game.my_peeks]
	else:
		role.text = "Mövzu: %s. %s" % [game.my_category, "Boylananı görsən, tut!" if me.can_accuse else "İttiham haqqını işlətmisən."]
	power_box.visible = game.am_faker and game.my_power != ""
	if power_box.visible:
		var p: Dictionary = Powers.ALL[game.my_power]
		var rank: Array = Powers.RARITY[p.r]
		power_box.add_theme_stylebox_override("panel", _box(CREAM, 12, 12, Color(rank[2])))
		power_name.text = "%s\n%s güc" % [p.n, rank[0]]
		power_name.add_theme_color_override("font_color", Color(rank[2]))
		power_text.text = game.clue if game.clue else p.d
		power_btn.disabled = game.power_used
		power_btn.text = "İşlədildi" if game.power_used else "Gücü işlət (Q)"
	if me.done and not blind.visible:
		confirm.get_meta("holder").hide()
		blind.show()
		blind.position.y = -root.size.y
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(blind, "position:y", 0.0, 0.8)
	if not main.looking_up:
		target = 0
	elif game.am_faker:
		_up_hint = "Kimin kağızına baxmaq istəyirsən? Oyunçuya kliklə.   Space: kağıza qayıt"
	else:
		_up_hint = "Kimsə başqasının kağızına əyilir? Ona kliklə.   Space: kağıza qayıt"


func select_target(id: int) -> void:
	target = id


func _act_on_target() -> void:
	if game.am_faker:
		game.request_peek.rpc_id(1, target)
	else:
		game.request_accuse.rpc_id(1, target)
	target = 0


# ---------- Qalereya: səsvermə və nəticə ----------

func _build_gallery() -> void:
	var c := _dim()
	gallery = c.get_meta("holder")
	c.queue_free()
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 28
	v.offset_right = -330
	v.offset_top = 20
	v.offset_bottom = -20
	gallery.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	g_title = _wrap(_label("", 30, CREAM))
	g_sub = _wrap(_label("", 18, Color("#e6d3ae")))
	tv.add_child(g_title)
	tv.add_child(g_sub)
	g_clock = _label("", 34, Color("#ffb59f"))
	h.add_child(g_clock)
	g_grid = GridContainer.new()
	g_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g_grid.add_theme_constant_override("h_separation", 12)
	g_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(g_grid)
	g_settings = _settings_row()
	v.add_child(g_settings)
	g_next = _button("Növbəti tur", func(): game.start_round(), RED)
	v.add_child(g_next)


func _refresh_gallery() -> void:
	var voting: bool = game.phase == game.Phase.VOTE
	var over: bool = game.phase == game.Phase.RESULT
	g_clock.visible = not over
	g_next.visible = over and game.is_host()
	g_settings.visible = g_next.visible
	g_next.disabled = game.players.size() < game.MIN_PLAYERS
	if voting:
		g_title.text = "Saxtakar kimdir?"
		g_sub.text = "Şəkillərə bax, müzakirə et, səs ver." if game.am_faker else "Söz: %s. Müzakirə et, amma sözü yazma!" % game.my_prompt
	elif game.phase == game.Phase.GUESS:
		g_title.text = "Saxtakar tapıldı!"
		g_sub.text = "Son şansı: sözü tapsa, qalib gələcək."
	else:
		var r: Dictionary = game.result
		g_title.text = {
			caught = "%s saxtakarı boylananda tutdu!" % r.who,
			voted = "Rəssamlar qalib gəldi!",
			guessed = "Saxtakar sözü tapdı və qalib gəldi!",
			escaped = "Saxtakar qaçıb qurtardı!",
			fled = "Saxtakar masadan qaçdı.",
			few = "Oyunçu azaldı, tur dayandı.",
		}[r.reason]
		g_sub.text = "Saxtakar: %s.  Söz: %s" % [r.faker_name, r.prompt if r.prompt else "seçilməmişdi"]
	for c in g_grid.get_children():
		g_grid.remove_child(c)
		c.queue_free()
	var n: int = game.players.size()
	g_grid.columns = n if n <= 3 else ceili(n / 2.0)
	for id in game.players:
		g_grid.add_child(_picture(id, voting, over))


func _picture(id: int, voting: bool, over: bool) -> Control:
	var p: Dictionary = game.players[id]
	var card := PanelContainer.new()
	var fake: bool = over and game.result.faker == id
	card.add_theme_stylebox_override("panel", _box(CREAM, 10, 8, RED if fake else Color.TRANSPARENT))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var title: String = p.name + (" (sən)" if id == game.my_id() else "")
	if over:
		var votes: int = game.result.votes.values().count(id)
		title += "  %d xal" % p.score + ("  · %d səs" % votes if votes else "")
	elif p.voted:
		title += "  ✓"
	var l := _label(title, 16, Color(game.COLORS[p.seat]).darkened(0.2))
	l.clip_text = true
	v.add_child(l)
	var ratio := AspectRatioContainer.new()
	ratio.ratio = 4.0 / 3.0
	ratio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(ratio)
	var pic := Paper.new()
	pic.strokes = game.drawings.get(id, [])
	pic.clip_contents = true
	pic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pic.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _zoom(pic.strokes))
	ratio.add_child(pic)
	if voting and id != game.my_id():
		var b := _button("Səs verdin" if my_vote == id else "Saxtakar budur", func(): my_vote = id; game.vote.rpc_id(1, id), RED if my_vote == id else Color.TRANSPARENT)
		b.add_theme_font_size_override("font_size", 15)
		v.add_child(b)
	return card


func _zoom(strokes: Array) -> void:
	for c in zoom.get_children():
		c.queue_free()
	var pic := Paper.new()
	pic.custom_minimum_size = Vector2(840, 630)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.strokes = strokes
	zoom.add_child(pic)
	zoom.get_meta("holder").show()


# ---------- Söhbət və təxmin ----------

func _build_chat() -> void:
	chat_box = PanelContainer.new()
	chat_box.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	chat_box.offset_left = -310
	chat_box.offset_right = -20
	chat_box.offset_top = 20
	chat_box.offset_bottom = -20
	root.add_child(chat_box)
	var v := VBoxContainer.new()
	chat_box.add_child(v)
	v.add_child(_label("Söhbət", 20, TEAL))
	chat_log = RichTextLabel.new()
	chat_log.scroll_following = true
	chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(chat_log)
	var e := LineEdit.new()
	e.placeholder_text = "Yaz və Enter bas"
	e.max_length = 140
	e.keep_editing_on_text_submit = true
	e.text_submitted.connect(func(t): game.send_chat.rpc_id(1, t); e.clear())
	v.add_child(e)


func _on_chat(from: String, text: String) -> void:
	chat_log.push_color(TEAL.darkened(0.2))
	chat_log.add_text(from + ": ")
	chat_log.pop()
	chat_log.add_text(text + "\n")


func _build_guess() -> void:
	guess_ui = _dim()
	guess_list = _card(guess_ui, 560)
	guess_ui.get_meta("holder").hide()


func _on_guess_options(options: Array) -> void:
	for c in guess_list.get_children():
		c.queue_free()
	guess_list.add_child(_label("Səni tapdılar!", 30, RED))
	guess_list.add_child(_wrap(_label("Son şans: hamı nə çəkirdi? Düz tapsan, sən qalibsən.", 18, SOFT)))
	for o in options:
		guess_list.add_child(_button(o, func(): game.guess.rpc_id(1, o)))
	guess_ui.get_meta("holder").show()


# ---------- Ümumi ----------

func refresh() -> void:
	var ph: int = game.phase
	var P = game.Phase
	menu.visible = ph == P.MENU
	lobby.visible = ph == P.LOBBY
	draw_ui.visible = ph == P.DRAW
	gallery.visible = ph in [P.VOTE, P.GUESS, P.RESULT]
	idea_ui.visible = ph in [P.IDEA, P.IDEA_VOTE]
	_refresh_settings()
	if ph != P.DRAW:
		confirm.get_meta("holder").hide()
	chat_box.visible = ph in [P.LOBBY, P.VOTE, P.GUESS, P.RESULT]
	if ph != P.GUESS:
		guess_ui.get_meta("holder").hide()
	if not gallery.visible:
		zoom.get_meta("holder").hide()
	match ph:
		P.MENU:
			chat_log.clear()
		P.LOBBY:
			menu_msg.text = ""
			_refresh_lobby()
		P.DRAW:
			refresh_draw()
		P.IDEA:
			idea_pick = -1
		P.IDEA_VOTE:
			pass
		_:
			_refresh_gallery()


func _process(_dt: float) -> void:
	for ip in _seen.keys():
		if Time.get_ticks_msec() - _seen[ip] > 6000:
			_seen.erase(ip)
			var b := servers.get_node(ip.replace(".", "_"))
			servers.remove_child(b)
			b.queue_free()
	var left: int = game.seconds_left()
	var time := "%d:%02d" % [left / 60, left % 60]
	clock.text = time
	g_clock.text = time
	idea_clock.text = time
	if game.phase != game.Phase.DRAW:
		return
	var peeking: bool = main.is_peeking()
	desk.visible = not main.looking_up and not peeking
	hint.visible = not peeking
	fog.color = Color(0, 0, 0, 0.97) if game.hit("dark") else Color(0.75, 0.73, 0.7, 0.9)
	fog.visible = game.hit("dark") or game.hit("smoke")
	# İşıq sönəndə kağız da görünmür, tüstüdə yalnız masa.
	desk.modulate = Color(0.03, 0.03, 0.03) if game.hit("dark") else Color.WHITE
	photo.visible = Time.get_ticks_msec() < photo_until
	power_box.reset_size()
	var done: int = game.players.values().filter(func(p): return p.done).size()
	blind_text.text = "Gözün bağlıdır, kağız qucağındadır.\nBitirən: %d/%d   Vaxt: %s" % [done, game.players.size(), time]
	var frozen: bool = game.hit("freeze") or main.am_done()
	if frozen and sheet.editable:
		sheet.stop()
	sheet.editable = not frozen
	sheet.forced_pen = 2 if game.hit("thick") else -1
	sheet.scramble = game.hit("colors")
	if main.looking_up:
		hint.text = _up_hint + "   %d s" % ceili(main.up_left() / 1000.0)
	elif game.hit("smoke"):
		hint.text = "Tüstü var, başını qaldıra bilmirsən"
	elif main.up_wait() > 0:
		hint.text = "Başını yenidən qaldırmağa %d s" % ceili(main.up_wait() / 1000.0)
	else:
		hint.text = "Space: başını qaldır, masaya bax"
	if not game.players.has(target) or not main.looking_up or peeking:
		target = 0
	var allowed: bool = game.my_peeks > 0 if game.am_faker else game.players.get(game.my_id(), {}).get("can_accuse", false) and not game.hit("lock")
	if game.am_faker and target and game.players[target].done:
		allowed = false # kağızı qucağındadır
	target_box.visible = target != 0 and allowed
	if target_box.visible:
		var who: String = game.players[target].name
		target_btn.text = "%s: kağızına boylan (%d)" % [who, game.my_peeks] if game.am_faker else "Tutdum! Saxtakar %s" % who
		target_box.reset_size()
		var area := root.size - target_box.size
		target_box.position = (main.seat_screen_pos(target) + Vector2(-target_box.size.x / 2, 60)).clamp(Vector2(0, 90), area)
