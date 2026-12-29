class_name Hud
extends Control
# The text box over the screen: the rules in force, the motion on the table, and the editor where you rewrite them.

const INK := Color(0.055, 0.055, 0.07)

var game
var box := PanelContainer.new()
var top := Label.new()
var aim := Label.new() # what to do, in plain words
var bar := ColorRect.new()
var list := VBoxContainer.new()
var rows := []
var table := PanelContainer.new() # the motion
var table_text := Label.new()
var clock := ColorRect.new()
var foot := Label.new()
var pen := TextEdit.new()
var wrong := Label.new()
var words := HBoxContainer.new()
var maker := Maker.new()
var typing := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(48, 48)
	box.add_theme_stylebox_override("panel", _flat(Color(INK, 0.9), 18, 14))
	add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	_dress(top, 20)
	_dress(aim, 25)
	v.add_child(aim)
	v.add_child(top)
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.18)
	track.custom_minimum_size = Vector2(0, 5)
	bar.color = Color.WHITE
	bar.size.y = 5
	track.add_child(bar)
	v.add_child(track)
	list.add_theme_constant_override("separation", 1)
	v.add_child(list)
	table.add_theme_stylebox_override("panel", _flat(Color.WHITE, 10, 7))
	_dress(table_text, 19, INK)
	table_text.custom_minimum_size.x = 390
	table_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tv := VBoxContainer.new()
	tv.add_child(table_text)
	clock.color = INK
	clock.custom_minimum_size = Vector2(0, 5)
	clock.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tv.add_child(clock)
	table.add_child(tv)
	v.add_child(table)
	pen.custom_minimum_size = Vector2(700, 216)
	pen.add_theme_font_override("font", game.font)
	pen.add_theme_font_size_override("font_size", 21)
	pen.add_theme_stylebox_override("normal", _flat(Color(1, 1, 1, 0.1), 12, 10))
	pen.add_theme_stylebox_override("focus", _flat(Color(1, 1, 1, 0.1), 12, 10))
	pen.caret_blink = true
	v.add_child(pen)
	_dress(wrong, 18)
	wrong.custom_minimum_size.x = 700
	wrong.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(wrong)
	words.add_theme_constant_override("separation", 34)
	var plain := Rulebook.THEN.keys().filter(func(k): return Rulebook.THEN[k][2] != "A word")
	for part in [["When ...", Rulebook.WHEN.keys().filter(func(k): return Rulebook.WHEN[k][2] != "A word") + ["i take a star", "i break a mute", "(or any other word)"]], ["..., then", plain], ["... or about a word: NOTE STAR BELL MUTE THORN", ["a star appears", "every star jumps at me", "every star runs away", "every star stops still", "every star grows", "every star shrinks", "every star vanishes", "every star turns into a mute", "star now means take (leave, dash)", "star and mute trade meanings"]]]:
		var l := Label.new()
		_dress(l, 13)
		l.add_theme_constant_override("line_spacing", -2)
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		l.text = (part[0] + "\n" + "\n".join(part[1])).replace("\ni ", "\nI ")
		words.add_child(l)
	v.add_child(words)
	_dress(foot, 15, Color(1, 1, 1, 0.65))
	v.add_child(foot)
	Music.source_changed.connect(refresh)
	maker.hud = self
	maker.position = Vector2(20, 14)
	maker.custom_minimum_size = Vector2(1240, 694)
	add_child(maker)

func _dress(l: Label, px: int, color := Color.WHITE) -> void:
	l.add_theme_font_override("font", game.font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)

func _flat(color: Color, x: int, y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.content_margin_left = x; s.content_margin_right = x
	s.content_margin_top = y; s.content_margin_bottom = y
	return s

func refresh() -> void:
	if not is_node_ready():
		return
	var editing: bool = game.state == game.EDIT
	for r in rows:
		r.panel.queue_free()
	rows.clear()
	if not editing:
		for r in game.book.rules:
			if game.mode == 0 and r.fixed:
				continue # one thing less to read
			var p := PanelContainer.new()
			var s := _flat(Color(1, 1, 1, 0), 6, 2)
			p.add_theme_stylebox_override("panel", s)
			var l := Label.new()
			_dress(l, 19)
			l.text = "%d   %s" % [r.number, r.text()]
			p.add_child(l)
			list.add_child(p)
			rows.append({"rule": r, "panel": p, "style": s, "label": l})
	maker.visible = editing and not typing
	box.visible = not maker.visible
	list.visible = not editing
	visible = not game.state in [game.MENU, game.CARD, game.ROOM, game.HELP]
	var hearing: bool = game.state in [game.LISTEN, game.LETTERS, game.SHAPES, game.SMELLS] or (game.state == game.OVER and game.book.rules.is_empty())
	if hearing:
		list.visible = false
	table.visible = hearing or (not editing and not game.motion.is_empty())
	if hearing:
		table_text.text = Touch.say(game.law())
	elif table.visible:
		table_text.text = "A new rule? %s\nStand on the right for YES, on the left for NO." % game.motion.text
	pen.visible = editing
	words.visible = editing
	wrong.visible = editing
	match game.state:
		game.PLAY: foot.text = "Tab: make your own rules     H: how to play     Esc: menu"
		game.LISTEN: foot.text = "They all look alike. Only your ears can tell.     H: how to play     Esc: menu"
		game.LETTERS: foot.text = "Every key sings, even one that nobody asked for.     Esc: menu"
		game.SMELLS: foot.text = "Move: WASD or arrows     Blow it away: Space     Esc: menu"
		game.SHAPES: foot.text = "Move: WASD or arrows     Esc: menu"
		game.EDIT: foot.text = "Tab: make it law     Esc: leave it as it was"
		game.OVER: foot.text = ("DONE. YOU WON." if game.won else game.lost_line()) + "\nEnter: %s     Esc: menu" % ("again" if game.won or game.level < 0 else "try again")
	foot.text = Touch.say(foot.text)
	box.custom_minimum_size.x = 430
	box.reset_size()

func follow() -> void:
	box.reset_size() # as tall as its text, no more
	var need: int = game.needed()
	top.text = "%s     %d / %d %s     life %s     %s" % ["NOMIC" if game.level < 0 else Story.DIMENSIONS[game.level].name, game.progress(), need, "points" if game.level < 0 else Story.DIMENSIONS[game.level].count, str(snappedf(game.hearts, 0.1)), "Twinlane" if Music.from_twinlane else Story.MODES[game.mode].name]
	aim.text = game.plain_goal()
	bar.size = Vector2(bar.get_parent().size.x * clampf(float(game.progress()) / maxi(need, 1), 0, 1), 5)
	for r in rows:
		r.style.bg_color = Color(1, 1, 1, r.rule.glow)
		r.label.add_theme_color_override("font_color", INK if r.rule.glow > 0.45 else Color.WHITE)
	if game.state == game.LISTEN:
		clock.custom_minimum_size.x = 380 * (1 - game.listen_done())
	elif game.state == game.SHAPES:
		clock.custom_minimum_size.x = 380 * clampf(game.shapes.left / game.shapes.whole, 0, 1)
	elif game.state in [game.LETTERS, game.SMELLS]:
		clock.custom_minimum_size.x = 0
	elif table.visible:
		var left: float = game.phrase - (game.bars % game.phrase) - Music.phase
		clock.custom_minimum_size.x = 380 * clampf(left / (game.phrase / 2.0), 0, 1)
	var under: bool = game.state == game.PLAY and Rect2(box.position, box.size).grow(20).has_point(game.me)
	box.modulate.a = lerpf(box.modulate.a, 0.35 if under else 1.0, 0.15)

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		if not game.state in [game.EDIT, game.PLAY, game.OVER] or (game.state == game.OVER and game.book.rules.is_empty()):
			return
		if game.state == game.EDIT:
			if typing:
				enact()
			else:
				accept_maker()
		else:
			_back = game.state
			game.state = game.EDIT
			typing = false
			refresh()
			maker.open(game.book)
	elif e.keycode == KEY_ESCAPE and game.state == game.EDIT:
		get_viewport().set_input_as_handled()
		_close()

var _back := 0

func type_instead() -> void:
	typing = true
	pen.text = maker.text()
	wrong.text = "One rule a line, at most %d. The music goes on; the game waits." % Rulebook.MOST
	game.book.means = maker.means.duplicate()
	refresh()
	pen.grab_focus()

func accept_maker() -> void:
	var problem: String = game.book.rewrite(maker.text())
	if problem != "":
		maker.said = problem
		maker.build()
		return
	for w in maker.means:
		game.book.set_meaning(w, maker.means[w])
	game.motion = {}
	game.safe = maxf(game.safe, 2.0) # a moment to look around
	_close()

func close_editor() -> void:
	_close()

func enact() -> void:
	var problem: String = game.book.rewrite(pen.text)
	if problem != "":
		wrong.text = problem
		return
	game.motion = {} # the motion may have been about a rule that is gone
	_close()

func _close() -> void:
	pen.release_focus()
	game.state = _back
	refresh()
