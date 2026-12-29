class_name Maker
extends PanelContainer
# The rule maker: rules put together from tiles. Click, or arrows and Enter. Nothing to type.

const INK := Color(0.055, 0.055, 0.07)
const DOES := [["a new one appears", "a %s appears"], ["jumps at me", "every %s jumps at me"], ["runs away", "every %s runs away"], ["stops still", "every %s stops still"], ["grows", "every %s grows"], ["shrinks", "every %s shrinks"],
	["vanishes", "every %s vanishes"], ["now means TAKE", "%s now means take"], ["now means LEAVE", "%s now means leave"], ["now means DASH", "%s now means dash"], ["turns into a ...", ""], ["trades meanings with ...", ""]]
const TONE := {"take": Color.WHITE, "leave": Color("ff6b57"), "dash": Color("ffd23d")}

var hud
var draft := [] # [when, then]
var means := {}
var row := 0 # the tile being changed
var side := 0 # 0 when, 1 then
var word := "note" # for the rules about words
var second := "" # "turn" or "trade": waiting for the other word
var said := ""
var _focus := ""
var _all := {} # name: button

func open(book: Rulebook) -> void:
	draft = book.loose().map(func(r): return [r.when, r.then])
	means = book.means.duplicate()
	row = 0; side = 1; second = ""
	said = "Pick a tile on the left, then what it should say on the right."
	_focus = "then0" if not draft.is_empty() else "add"
	_take_word()
	build()

func _take_word() -> void: # begin from the word that is in the rule already
	if row < draft.size():
		for w in Rulebook.WORDS:
			if w in draft[row][side].split(" "):
				word = w
				return

func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_all.clear()
	add_theme_stylebox_override("panel", hud._flat(Color(INK, 0.97), 22, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	if Touch.on: # room for thumbs: the way out is at the top
		last.add_child(_text("MAKE THE RULES      ", 26))
		v.add_theme_constant_override("separation", 3)
		v.add_child(last)
	else:
		v.add_child(_text("MAKE THE RULES", 30))
	v.add_child(_text(said, 18, Color(1, 1, 1, 0.75)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	h.add_child(_left())
	h.add_child(_right())
	if not Touch.on:
		v.add_child(last)
	last.add_child(_button("done", Touch.say("PLAY WITH THESE RULES   (Tab)"), func(): hud.accept_maker(), Color("5ed6a0")))
	last.add_child(_button("back", Touch.say("Leave them as they were   (Esc)"), func(): hud.close_editor()))
	if not Touch.on:
		last.add_child(_button("type", "Type instead", func(): hud.type_instead()))
	if _all.has(_focus):
		_all[_focus].grab_focus.call_deferred()

func _left() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 640
	v.add_theme_constant_override("separation", 6)
	for i in draft.size():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		h.add_child(_text("When", 19))
		h.add_child(_tile(i, 0, 208))
		h.add_child(_tile(i, 1, 310))
		h.add_child(_button("out%d" % i, "X", func():
			draft.remove_at(i)
			row = clampi(row, 0, maxi(draft.size() - 1, 0))
			_go("add")))
		v.add_child(h)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 8)
	if draft.size() < Rulebook.MOST:
		more.add_child(_button("add", "+ Add a rule", func():
			draft.append(["the bar starts", "a star appears"])
			row = draft.size() - 1; side = 0; second = ""
			_go("when%d" % row)))
		more.add_child(_button("luck", "Surprise me", func():
			draft.append(_lucky())
			row = draft.size() - 1; side = 1; second = ""
			_take_word()
			_go("then%d" % row)))
	v.add_child(more)
	v.add_child(_text("THE DICTIONARY: press a word to change what it means", 18, Color(1, 1, 1, 0.75)))
	var d := HBoxContainer.new()
	d.add_theme_constant_override("separation", 6)
	for w in Rulebook.WORDS:
		d.add_child(_button("mean" + w, "%s\n%s" % [w.to_upper(), means[w].to_upper()], func():
			means[w] = Rulebook.MEANINGS[(Rulebook.MEANINGS.find(means[w]) + 1) % 3]
			_go("mean" + w), TONE[means[w]], 114))
	v.add_child(d)
	return v

func _right() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 478
	v.add_theme_constant_override("separation", 5)
	if draft.is_empty():
		v.add_child(_text("No rules at all. A quiet game.", 20))
		return v
	var now: String = draft[row][side]
	var from: Dictionary = Rulebook.WHEN if side == 0 else Rulebook.THEN
	v.add_child(_text("WHEN ..." if side == 0 else "... WHAT HAPPENS?", 21))
	if side == 1:
		v.add_child(_text("Something with a word:", 16, Color(1, 1, 1, 0.7)))
		v.add_child(_flow(Rulebook.WORDS.map(func(w): return ["word" + w, w.to_upper(), func():
			if second != "" and w != word:
				var a := word
				_put("every %s turns into a %s" % [a, w] if second == "turn" else ("%s and %s trade meanings" % ([a, w] if Rulebook.WORDS.find(a) < Rulebook.WORDS.find(w) else [w, a])))
				return
			word = w
			_go("word" + w), w == word])))
		if second != "":
			v.add_child(_text("... now pick the other word.", 18, Color("ffd23d")))
		else:
			v.add_child(_flow(DOES.map(func(x): return ["does" + x[0], x[0], func():
				if x[1] == "":
					second = "turn" if x[0].begins_with("turns") else "trade"
					_go("word" + word)
				else:
					_put(x[1] % word), x[1] != "" and x[1] % word == now])))
	var pages := []
	for k in from:
		if not from[k][2] in pages and not (side == 1 and from[k][2] == "A word"):
			pages.append(from[k][2])
	for p in pages:
		v.add_child(_text(p + ":", 16, Color(1, 1, 1, 0.7)))
		v.add_child(_flow(from.keys().filter(func(k): return from[k][2] == p).map(func(k): return ["pick" + k, Rulebook.show(k), func(): _put(k), k == now])))
	return v

func _put(phrase: String) -> void:
	draft[row][side] = phrase
	second = ""
	said = "When %s, %s." % [Rulebook.show(draft[row][0]), Rulebook.show(draft[row][1])]
	Music.play_now("drop", row * 2, 0.35)
	_go(("when%d" if side == 0 else "then%d") % row)

func _lucky() -> Array:
	for _i in 200:
		var w: String = Rulebook.WHEN.keys().pick_random()
		var t: String = Rulebook.THEN.keys().pick_random()
		if Rulebook.WHEN[w][1] <= Rulebook.THEN[t][1] and not Rulebook._circular(w, t):
			return [w, t]
	return ["the bar starts", "a star appears"]

func _go(focus: String) -> void:
	_focus = focus
	build.call_deferred()

func _tile(i: int, s: int, wide: int) -> Button:
	var on := i == row and s == side
	return _button(("when%d" if s == 0 else "then%d") % i, Rulebook.show(draft[i][s]), func():
		row = i; side = s; second = ""
		said = "Now pick on the right." 
		_take_word()
		_go(("when%d" if s == 0 else "then%d") % i), Color.WHITE if on else Color(1, 1, 1, 0.16), wide)

func _flow(items: Array) -> Control: # [name, words, what to do, chosen]
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 5)
	f.custom_minimum_size.x = 478
	for x in items:
		f.add_child(_button(x[0], x[1], x[2], Color.WHITE if x[3] else Color(1, 1, 1, 0.16), 0, 16))
	return f

func _text(what: String, px: int, tone := Color.WHITE) -> Label:
	var l := Label.new()
	hud._dress(l, px, tone)
	l.text = what
	return l

func _button(id: String, words: String, does: Callable, tone := Color(1, 1, 1, 0.16), wide := 0, px := 18) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size.x = wide
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_override("font", hud.game.font)
	b.add_theme_font_size_override("font_size", px)
	var ink := INK if tone.a > 0.5 else Color.WHITE
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_stylebox_override("normal", hud._flat(tone, 9, _tall()))
	b.add_theme_stylebox_override("hover", hud._flat(tone.lerp(Color(1, 1, 1, maxf(tone.a, 0.4)), 0.5), 9, _tall()))
	b.add_theme_stylebox_override("pressed", hud._flat(Color(0.7, 0.7, 0.7, maxf(tone.a, 0.5)), 9, _tall()))
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_border_width_all(3)
	edge.border_color = Color("5cc8ff")
	b.add_theme_stylebox_override("focus", edge)
	b.pressed.connect(does)
	_all[id] = b
	return b

func _tall() -> int:
	return 6 if Touch.on else 3

func text() -> String:
	return "\n".join(draft.map(func(d): return "When %s, %s." % [Rulebook.show(d[0]), Rulebook.show(d[1])]))
