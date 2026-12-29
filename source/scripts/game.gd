extends Node2D
# Nomic: the game itself. It listens to Music, asks the Rulebook what follows, and carries it out.

enum { MENU, PLAY, EDIT, OVER, LISTEN, CARD, LETTERS, SHAPES, SMELLS, ROOM, HELP }

const FIELD := Rect2(24, 24, 1232, 610)
const INK := Color(0.055, 0.055, 0.07)
const GOAL := 500
const LISTEN_EVERY := 3 # votes

var state := MENU
var who := 0 # which musician, from Story.CAST
var mode := 0 # easy, medium, hard
var level := -1 # which dimension; -1 is free play
var saves := true # the tests keep their hands off your saved game
var helps := true # show how to play before each dimension
var help_back := -1 # the state that H came from
var go := Callable() # what begins when the help is closed
var single := false # one dimension by itself, from the menu
var won := false
var got := 0 # towards what this dimension asks for
var more := 0 # how far the goal has moved away
var hits := 0
var phrase := 8 # bars from vote to vote
var dark := 0.0
var letters := Letters.new()
var shapes := Shapes.new()
var smells := Smells.new()
var rooms := Rooms.new()
var reached := 0 # the furthest dimension, saved
var row := 0 # the menu
var pick := 0
var cards := [] # [who, words]
var card := 0
var shown := 0.0 # letters of it
var after := Callable()
var trail: Array[Vector2] = [] # where I have been: the band walks there
var walk := 0.0
var mood := 0.0
var book := Rulebook.new()
var song := 0
var demo := false # plays by itself: --demo

var me := Vector2.ZERO
var speed := Vector2.ZERO
var size_now := 1.0
var hearts := 5.0
var points := 0
var goal := GOAL
var safe := 0.0 # seconds left that nothing hurts
var dashing := 0.0
var rest := 0.0 # seconds until the next dash
var facing := Vector2.RIGHT
var space_was := false

var targets := [] # {word, at, life, warn, push, turn, size}: everything that carries a word
var sparks := [] # {at, go, life}
var shots := []
var marks := [] # rings that spread where something happened: {at, life, big, color}
var room := 1.0 # how open the walls are
var gravity := 0 # 0 none, then down, left, up, right
var hue_turn := 0.0
var hue_now := 0.0
var bars := 0
var motion := {} # what is being voted on
var verdict := ""
var verdict_life := 0.0
var shake := 0.0
var last_pitch := 72
var _todo := [] # events waiting for their rules: [cause, pitch, hard]

var font: FontVariation
var hud := Hud.new()
var touch := Touch.new()
var glass := Glass.new() # the touch controls, over everything
var films: Array[VideoStreamPlayer] = [] # backdrop.ogv, backdrop2.ogv ...

var target := "" # the listening: what to strike at
var comers := {} # id: {kind, eta (beats), side, done}
var listen_time := 0.0
var fly := 0.0 # how far down the tunnel
var streak := 0
var votes := 0
var wait_listen := 0.0 # seconds before a rule may start another one

func _ready() -> void:
	randomize()
	demo = "--demo" in OS.get_cmdline_user_args()
	_load()
	font = FontVariation.new()
	font.base_font = load("res://fonts/ArchivoNarrow.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	touch.game = self
	glass.game = self
	get_tree().quit_on_go_back = false
	Touch.on = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	layer.add_child(hud)
	layer.add_child(glass)
	_find_films()
	Music.note.connect(_on_note)
	Music.beat.connect(func(n): _happened("beat", last_pitch, 1.0 if n == 1 else 0.7))
	Music.bar.connect(_on_bar)
	Music.called.connect(_on_called)
	Music.coming.connect(_on_coming)
	Music.listening_over.connect(_on_listening_over)
	Music.source_changed.connect(func(): if state == LISTEN: _on_listening_over()) # the band left in the middle
	Music.source_changed.connect(func(): Music.ask("level", level + 1))
	fresh(randi() % 100000)
	if demo:
		_demo()

## Plays by itself. --demo alone tours the whole story. --play=3 is one dimension (0 free play), --mode=0..2, --who=0..4; --report prints the outcome and ends.
func _demo() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	who = int(o.get("--who", "0"))
	mode = int(o.get("--mode", "1"))
	if o.has("--play"):
		single = true
		if int(o["--play"]) == 0:
			start_free()
		else:
			begin_level(int(o["--play"]) - 1)
	else:
		start_story(0)

var _demo_wait := 0.0
func _demo_step(d: float) -> void:
	_demo_wait += d
	if state == CARD:
		if shown > cards[card][1].length() + 45:
			next_card()
	elif state == LETTERS:
		if _demo_wait > 0.25:
			_demo_wait = 0
			letters.bot()
	elif state == OVER:
		if "--report" in OS.get_cmdline_user_args():
			print("REPORT dimension %d mode %d who %d: %s, %d/%d, life %.1f, %d bars" % [level + 1, mode, who, "won" if won else "lost", progress(), needed(), hearts, bars])
			get_tree().quit()
		elif _demo_wait > 3 and not single:
			_demo_wait = 0
			begin_level(level)
	if state != OVER and state != LETTERS:
		_demo_wait = 0

# ---- the story

func start_story(from: int) -> void:
	single = false
	if from == 0:
		show_cards(Story.opening(who) + Story.arrival(who, 0, mode), begin_level.bind(0))
	else:
		show_cards(Story.arrival(who, from, mode), begin_level.bind(from))
	level = from
	_save()

func start_free() -> void:
	level = -1
	fresh(randi() % 100000)
	book.add_law(Story.CAST[who].law[0], Story.CAST[who].law[1])
	if mode == 0:
		book.rules = book.rules.filter(func(r): return not r.effect.begins_with("come:"))
	_explain(func():
		state = PLAY
		hud.refresh())

func begin_level(n: int) -> void:
	level = n
	fresh(7000 + n * 100 + who * 7) # the same dimension is always the same song
	Music.composer.friends = Story.band(who, n).map(func(i): return Story.CAST[i].sound)
	phrase = Story.DIMENSIONS[n].phrase
	book.rules.clear()
	book.next_number = 201
	var place: Dictionary = Story.DIMENSIONS[n]
	if not place.rules.is_empty():
		for x in place.get("easy", place.rules) if mode == 0 else place.rules:
			book.add(x[0], x[1])
		for w in place.get("means", {}):
			book.means[w] = place.means[w]
		book.add_law(Story.CAST[who].law[0], Story.CAST[who].law[1])
	if place.win == "room":
		Music.composer.calm = true
	safe = 4.0 if mode == 0 else 2.0
	_explain(func():
		if Music.from_twinlane:
			Twinlane.seek(0.0) # your song starts again with each dimension
		Music.ask("level", n + 1)
		match place.win:
			"listen": start_listening()
			"letters":
				state = LETTERS
				letters.begin(self)
			"shapes":
				state = SHAPES
				shapes.begin(self)
			"smells":
				state = SMELLS
				smells.begin(self)
			"room":
				state = ROOM
				rooms.begin(self, place.room)
			_: state = PLAY
		hud.refresh())

func _explain(then: Callable) -> void:
	go = then
	help_back = -1
	if helps and not demo:
		state = HELP
		hud.refresh()
	else:
		then.call()

func _close_help() -> void:
	if help_back >= 0:
		state = help_back
		hud.refresh()
	else:
		go.call()

func plain_goal() -> String: # what to do, in as few words as there are
	var n := needed()
	if level < 0:
		return "Get %d points" % n
	if blind() and n == 0:
		return "Hear your own sound in the dark"
	return {"lights": "Take %d things", "bars": "Stay standing for %d bars", "kills": "Dash through %d things", "carried": "Say YES to %d new rules", "letters": "Hit %d letters", "shapes": "Find %d shapes", "smells": "Pick %d flowers", "listen": "Hear your own sound %d times", "room": "Open the door"}[Story.DIMENSIONS[level].win].replace("%d", str(n))

func progress() -> int:
	if level < 0:
		return points
	return hits if Story.DIMENSIONS[level].win == "listen" else got

func needed() -> int:
	if level < 0:
		return goal
	if Story.DIMENSIONS[level].win == "listen":
		return ceili(Music.composer.to_strike * Story.MODES[mode].ear)
	return Story.need(level, mode) + more

func gain(n: int) -> void:
	got = maxi(got + n, 0)
	if level >= 0 and Story.DIMENSIONS[level].win != "listen" and got >= needed() and state in [PLAY, LETTERS, SHAPES, SMELLS]:
		_win()

func _counts(kind: String) -> void:
	if level >= 0 and Story.DIMENSIONS[level].win == kind:
		gain(1)

func mistake(why: String) -> void:
	hearts -= 0.5
	shake = 1.0
	mood = -1.0
	_tell(why, 0.8)
	Music.ask("hit")
	Music.play_now("knock", -7, 0.5)
	check_life()
	hud.refresh()

func check_life() -> void:
	if hearts < 0.45:
		_end()

func _win() -> void:
	won = true
	motion = {}
	Music.ask("won", level + 1)
	if level < 0 or single:
		state = OVER
		hud.refresh()
		return
	if level == Story.DIMENSIONS.size() - 1:
		Music.composer.spirit = Story.CAST[who].sound # it is back
		Music.ask("spirit", who + 1)
		show_cards(Story.ending(who), func():
			level = -1
			state = MENU)
		return
	reached = maxi(reached, level + 1)
	var next := level + 1
	_save_at(next)
	show_cards(Story.leaving(who, level) + Story.arrival(who, next, mode), begin_level.bind(next))

func lost_line() -> String:
	if level >= 0 and Story.DIMENSIONS[level].win == "listen" and hearts >= 0.45:
		return "SO CLOSE. You heard %d, and it takes %d." % [hits, needed()]
	return "THE RULES WON." if level < 0 else "HUSHED."

func show_cards(list: Array, then: Callable) -> void:
	cards = list
	card = 0
	shown = 0.0
	after = then
	state = CARD
	hud.refresh()

func next_card() -> void:
	if shown < cards[card][1].length():
		shown = 1e6
		return
	card += 1
	shown = 0.0
	Music.play_now(Story.CAST[who].sound if card >= cards.size() else "drop", 0, 0.3)
	if card >= cards.size():
		card = cards.size() - 1
		after.call()

func to_menu() -> void:
	state = MENU
	level = -1
	motion = {}
	fresh(randi() % 100000)

func _load() -> void:
	var f := ConfigFile.new()
	if not demo and saves and f.load("user://nomic.cfg") == OK:
		who = clampi(f.get_value("story", "who", 0), 0, 4)
		mode = clampi(f.get_value("story", "mode", 0), 0, 2)
		reached = clampi(f.get_value("story", "reached", 0), 0, Story.DIMENSIONS.size() - 1)

func _save() -> void:
	_save_at(level)

func _save_at(n: int) -> void:
	if demo or not saves:
		return
	reached = n
	var f := ConfigFile.new()
	f.set_value("story", "who", who)
	f.set_value("story", "mode", mode)
	f.set_value("story", "reached", n)
	f.save("user://nomic.cfg")

func menu_plays() -> Array:
	var out := [["THE STORY", func(): start_story(0)]]
	if reached > 0:
		out.append(["GO ON: " + Story.DIMENSIONS[reached].name, func(): start_story(reached)])
	out.append(["FREE PLAY", start_free])
	for i in Story.DIMENSIONS.size():
		out.append(["ONLY " + Story.DIMENSIONS[i].name, func():
			single = true
			begin_level(i)])
	return out

## backdrop.ogv, backdrop2.ogv, backdrop3.ogv and backdrop4.ogv: yours, beside the program or in the project folder, or else the ones in video/.
func _find_films() -> void:
	var found := []
	for folder in [] if OS.has_feature("web") or OS.has_feature("mobile") else [OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://")]:
		for n in ["", "2", "3", "4"]:
			var where: String = folder.path_join("backdrop%s.ogv" % n)
			if FileAccess.file_exists(where):
				var v := VideoStreamTheora.new()
				v.file = where
				found.append(v)
		if not found.is_empty():
			break
	if found.is_empty():
		for n in ["", "2"]:
			found.append(load("res://video/%s%s.ogv" % ["small" if Composer.light else "backdrop", n]))
	for v in found:
		var p := VideoStreamPlayer.new()
		p.stream = v
		p.loop = true
		p.volume_db = -80 # the music is already playing
		p.visible = false # only its picture is used, in _draw
		add_child(p)
		p.play()
		Twinlane.started.connect(p.play) # from the top, together with the song
		films.append(p)

class Glass extends Node2D:
	var game
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void: game.touch.draw(self)

func _input(e: InputEvent) -> void:
	if touch.input(e):
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: # Android's own back
		if state == MENU:
			get_tree().quit()
		elif state == EDIT:
			hud.close_editor()
		else:
			to_menu()

func menu_tap(at: Vector2) -> bool:
	if at.y > 190 and at.y < 462:
		var i := clampi(int((at.x - 90) / 220), 0, 4)
		if i == who:
			menu_plays()[mini(pick, menu_plays().size() - 1)][1].call()
		else:
			_menu_key(KEY_1 + i, false)
		return true
	for i in 3:
		if Rect2(340, 580 + i * 36, 600, 36).has_point(at):
			row = i
			if i == 2 and at.x > 460 and at.x < 820: # the words themselves begin it
				_menu_key(0, true)
			else:
				_menu_key(KEY_LEFT if at.x < 640 else KEY_RIGHT, false)
			return true
	if Rect2(960, 560, 280, 100).has_point(at):
		_menu_key(0, true)
		return true
	return false

func fresh(new_song: int) -> void:
	song = new_song
	book = Rulebook.new()
	me = FIELD.get_center() + Vector2(120, 60)
	speed = Vector2.ZERO
	size_now = 1.0; hearts = Story.MODES[mode].hearts; points = 0; goal = GOAL; safe = 2.0; room = 1.0; gravity = 0; hue_turn = 0.0
	bars = 0
	got = 0; more = 0; hits = 0; won = false; dark = 0.0; phrase = 8; mood = 0.0; verdict_life = 0.0
	trail.clear()
	Music.composer.calm = false
	Music.composer.friends = []; Music.composer.spirit = ""
	votes = 0; streak = 0; wait_listen = 0; target = ""
	comers.clear()
	motion = {}
	for list in [targets, sparks, shots, marks, _todo]:
		list.clear()
	Music.composer.tempo = Story.MODES[mode].tempo
	Music.composer.gentle = mode == 0
	Music.begin(song)
	Music.ask("busy", 0.2)
	hud.refresh()

# ---- music in

func _on_note(part: String, pitch: int, hard: float) -> void:
	if part == "lead":
		last_pitch = pitch
	if state == LETTERS:
		letters.on_note(part, pitch)
	if state == SMELLS:
		smells.on_note(part, pitch, hard)
	_happened(part, pitch, hard)

func _on_bar(_n: int) -> void:
	_happened("bar", last_pitch, 1.0)
	if not state in [PLAY, LETTERS, SHAPES, SMELLS, ROOM]:
		return
	bars += 1
	if state != PLAY:
		return
	_counts("bars")
	if state != PLAY:
		return
	_keep_winnable()
	if mode == 0 and level >= 0 and Story.DIMENSIONS[level].win != "carried":
		return # one thing at a time
	if bars % phrase == phrase / 2:
		motion = book.propose(Music.dice, [] if level < 0 else ["listen"], mode == 0)
		hud.refresh()
	elif bars % phrase == 0 and not motion.is_empty():
		_settle()

## Votes and rules may change anything except this: what the dimension asks for can still be done.
func _keep_winnable() -> void:
	if level < 0:
		return
	var win: String = Story.DIMENSIONS[level].win
	if not win in ["lights", "kills"]:
		return
	var fits := func(w): return (book.means[w] == "take") == (win == "lights")
	if book.rules.any(func(r): return r.effect.begins_with("new:") and fits.call(r.effect.get_slice(":", 1))):
		return
	var word := "note" if win == "lights" else "mute"
	if not fits.call(word):
		_mean(word, "take" if win == "lights" else "dash")
	if not book.rules.any(func(r): return r.effect == "new:" + word):
		book.add("the lead plays" if win == "lights" else "the bar starts", "a %s appears" % word).glow = 1.0
	_tell("%s IS BACK" % word.to_upper(), 1.4)
	hud.refresh()

func _settle() -> void:
	var aye := me.x > arena().get_center().x
	if aye:
		book.enact(motion)
		Music.ask("rule", book.rules.size())
	verdict = "NEW RULE" if aye else "NO CHANGE"
	verdict_life = 1.4
	motion = {}
	Music.ask("busy", clampf(book.rules.size() / 7.0, 0.2, 1.0))
	_happened("vote", last_pitch, 1.0)
	votes += 1
	if aye:
		_counts("carried")
	if level < 0 and votes % LISTEN_EVERY == 0:
		start_listening()
	hud.refresh()

func _happened(cause: String, pitch: int, hard: float) -> void:
	if state == PLAY and _todo.size() < 64:
		_todo.append([cause, pitch, hard])

# ---- rules out

## ---- the listening: sounds come at you out of the video, and one of them is the one to strike

func start_listening() -> void:
	state = LISTEN
	target = ""
	comers.clear()
	streak = 0
	hits = 0
	listen_time = 0.0
	motion = {}
	_todo.clear()
	Music.listen(Story.CAST[who].sound if level >= 0 and Story.DIMENSIONS[level].win == "listen" else "")
	Music.ask("listen", 1.0)
	hud.refresh()

func listen_law() -> String:
	return "Listen ..." if target == "" else Touch.say("When the %s reaches you, strike: SPACE.\nLet everything else pass.") % target.to_upper()

func listen_done() -> float:
	return clampf(listen_time / (Composer.TURNS * Composer.TURN_BEATS * 60.0 / Music.bpm), 0, 1)

func blind() -> bool:
	return level >= 0 and Story.DIMENSIONS[level].win == "listen"

func law() -> String:
	match state:
		LETTERS: return letters.law()
		SHAPES: return shapes.law()
		SMELLS: return smells.law()
	return listen_law() if state == LISTEN or blind() else Story.DIMENSIONS[maxi(level, 0)].goal.get_slice("\n", 0).replace("%d", str(needed()))

func _on_called(kind: String, turn: int) -> void:
	if state != LISTEN:
		return
	target = kind
	dark = Story.MODES[mode].dark[turn] if blind() else 0.0
	_tell(kind.to_upper() if not blind() else ["LISTEN", "DARKER", "ONLY YOU"][turn], 1.8)
	hud.refresh()

func _on_coming(id: int, kind: String, beats: int) -> void:
	if state != LISTEN:
		return
	if not comers.has(id):
		comers[id] = {"kind": kind, "eta": 0.0, "side": randf_range(-1, 1), "high": randf_range(-1, 1), "done": false}
	comers[id].eta = float(beats)

func _on_listening_over() -> void:
	if state != LISTEN:
		return
	if blind():
		if hits >= needed() and hits > 0:
			_win()
		else:
			_end()
		return
	state = PLAY
	wait_listen = 40.0
	targets.clear(); sparks.clear(); shots.clear()
	safe = 2.0
	Music.ask("listen", 0.0)
	hud.refresh()

func _listen(d: float) -> void:
	var beat := 60.0 / Music.bpm
	if target != "":
		listen_time += d
	for id in comers.keys():
		var c: Dictionary = comers[id]
		c.eta -= d / beat
		if demo and not c.done and c.kind == target and c.eta < 0.05:
			strike()
		if not c.done and c.eta * beat < -Story.MODES[mode].window:
			c.done = true
			if c.kind == target:
				_wrong("MISSED THE " + target.to_upper())
				if state != LISTEN:
					return
		if c.eta < -1.2:
			comers.erase(id)

func strike() -> void:
	var beat := 60.0 / Music.bpm
	var best = null
	for c in comers.values():
		if not c.done and absf(c.eta) * beat <= Story.MODES[mode].window and (best == null or absf(c.eta) < absf(best.eta)):
			best = c
	if best == null:
		if target != "":
			_wrong("NOT YET" if comers.values().any(func(c): return not c.done and c.kind == target) else "NOTHING THERE")
		return
	best.done = true
	if best.kind != target:
		_wrong("THAT WAS THE " + best.kind.to_upper())
		return
	streak += 1
	hits += 1
	mood = 1.0
	_mark(FIELD.get_center(), Color.WHITE, 420)
	_tell("YES" if streak < 3 else "YES x%d" % streak, 0.7)
	Music.ask("strike", streak)
	if level < 0:
		_score(5 + 2 * mini(streak, 5))

func _wrong(why: String) -> void:
	streak = 0
	mistake(why)

func _tell(what: String, seconds: float) -> void:
	verdict = what
	verdict_life = seconds

func carry_out(effect: String, cause: String, pitch: int, hard: float) -> void:
	var a := arena()
	if ":" in effect:
		_word_rule(effect.split(":"), cause, pitch, hard)
		return
	match effect:
		"ring":
			var from := place(cause, pitch)
			if from.distance_to(me) < 170:
				from = a.get_center() * 2 - from
			var n := 6 + pitch % 12 / 2 # the note decides how many
			for i in n:
				sparks.append({"at": from, "go": Vector2.from_angle(TAU * i / n + pitch) * (110 + 90 * hard) * (1.0 if mode > 0 else 0.62), "life": 6.0 if mode > 0 else 9.0})
			_mark(from, INK, 90)
		"shoot":
			var best = null
			for h in targets:
				if book.means[h.word] != "take" and (best == null or h.at.distance_to(me) < best.at.distance_to(me)):
					best = h
			var to: Vector2 = (best.at - me).normalized() if best else facing
			shots.append({"at": me, "go": to * 720.0, "life": 1.2})
		"close": room = maxf(room - 0.022 * hard, 0.5)
		"open": room = minf(room + 0.035 * hard, 1.0)
		"gravity": gravity = (gravity + 1) % 5
		"grow": size_now = minf(size_now + 0.12, 2.6)
		"shrink": size_now = maxf(size_now - 0.12, 0.5)
		"colour": hue_turn += 0.09
		"blink":
			_mark(me, Color.WHITE, 70)
			me = _far_place()
			safe = maxf(safe, 0.5)
			_mark(me, Color.WHITE, 70)
		"heal": hearts = minf(hearts + 0.25, Story.MODES[mode].hearts)
		"score":
			if level < 0: _score(5)
			else: gain(1)
		"lose":
			points = maxi(points - 5, 0)
			if level >= 0: gain(-1)
		"goal":
			goal += 25
			more = mini(more + 1, 6)
		"listen": if wait_listen <= 0: start_listening()
		"faster", "slower", "key", "mutate": Music.ask(effect)
		"strike":
			if book.loose().size() > 1:
				book.strike_oldest()
				hud.refresh()

## Rules about words: new, come, flee, still, big, small, gone, mean, turn, trade
func _word_rule(id: PackedStringArray, cause: String, pitch: int, hard: float) -> void:
	var word := id[1]
	match id[0]:
		"new": # what is to be taken is written on the field by the melody; the rest comes from far away
			_target(word, place(cause, pitch) if word in ["note", "star", "bell"] else _far_place())
			return
		"mean":
			_mean(word, id[2])
			return
		"trade":
			var was: String = book.means[word]
			_mean(word, book.means[id[2]])
			_mean(id[2], was)
			return
	for t in targets.duplicate():
		if t.word != word:
			continue
		match id[0]:
			"come": if t.warn <= 0: t.push = (me - t.at).normalized() * 290.0 * hard * Story.MODES[mode].pace
			"flee": t.push = (t.at - me).normalized() * 270.0
			"still":
				t.push = Vector2.ZERO
				t.still = 1.6
			"big": t.size = minf(t.size + 0.25, 2.4)
			"small": t.size = maxf(t.size - 0.2, 0.5)
			"gone":
				_mark(t.at, Color.WHITE)
				targets.erase(t)
			"turn":
				t.word = id[2]
				t.warn = 0.8 if book.means[id[2]] != "take" else 0.0
				_mark(t.at, Color.WHITE)

func _mean(word: String, to: String) -> void:
	if book.means[word] == to:
		return
	book.set_meaning(word, to)
	Music.play_now("bell", 7 if to == "take" else 0, 0.3)
	if to != "take":
		for t in targets: # a moment to read it
			if t.word == word:
				t.warn = maxf(t.warn, 1.6 if mode == 0 else 0.9)

func _target(word: String, at: Vector2) -> void:
	var most: int = {"note": 12, "star": 4, "bell": 2, "mute": Story.MODES[mode].most, "thorn": 5}[word]
	if targets.filter(func(t): return t.word == word).size() >= most:
		return
	var bad: bool = book.means[word] != "take"
	targets.append({"word": word, "at": at, "life": {"note": 6.0, "star": 7.0, "bell": 9.0, "mute": 11.0, "thorn": 13.0}[word] * (1.8 if mode == 0 and not bad else 1.0),
		"warn": 0.0 if not bad else (1.5 if mode == 0 else 0.7), "push": Vector2.ZERO, "turn": randf() * TAU, "size": 1.0, "still": 0.0})

func place(cause: String, pitch: int) -> Vector2:
	var up: float = {"kick": 0.15, "snare": 0.45, "hat": 0.85, "bass": inverse_lerp(34, 64, pitch)}.get(cause, inverse_lerp(56, 94, pitch))
	var a := arena().grow(-26)
	return _clear(Vector2(a.position.x + a.size.x * Music.phase, a.end.y - a.size.y * clampf(up, 0, 1)))

## Not under the text box, where nobody can see it
func _clear(p: Vector2) -> Vector2:
	var b := Rect2(hud.box.position, hud.box.size).grow(34)
	if b.has_point(p):
		p.x = b.end.x + (p.x - b.position.x) * 0.35
	return p.clamp(arena().position + Vector2.ONE * 20, arena().end - Vector2.ONE * 20)

func arena() -> Rect2:
	var s := FIELD.size * room
	return Rect2(FIELD.get_center() - s / 2, s)

func _far_place() -> Vector2:
	var a := arena().grow(-30)
	var best := a.get_center()
	var most := 0.0
	for _i in 8:
		var p := _clear(a.position + Vector2(randf(), randf()) * a.size)
		var d := p.distance_to(me)
		for h in targets:
			d = minf(d, p.distance_to(h.at) * 2)
		if d > most:
			most = d
			best = p
	return best

func _score(n: int) -> void:
	points += n
	if level < 0 and points >= goal and state in [PLAY, LISTEN]:
		_win()

func _mark(at: Vector2, color: Color, big := 46.0) -> void:
	marks.append({"at": at, "life": 1.0, "big": big, "color": color})

func _hurt() -> void:
	if safe > 0 or dashing > 0:
		return
	hearts -= 1
	safe = 1.3
	shake = 1.0
	Music.ask("hit")
	_mark(me, INK, 120)
	_happened("hurt", last_pitch, 1.0)
	mood = -1.0
	check_life()

func _end() -> void:
	state = OVER
	won = false
	motion = {}
	Music.ask("over")
	hud.refresh()

# ---- each frame

func _process(d: float) -> void:
	d = minf(d, 0.05)
	hue_now = lerp_angle(hue_now * TAU, ((Music.key * 7 % 12 / 12.0 if level < 0 else Story.DIMENSIONS[level].hue + Music.key * 7 % 12 / 90.0) + hue_turn) * TAU, 1 - exp(-d * 5)) / TAU
	shake = maxf(shake - d * 3, 0)
	verdict_life = maxf(verdict_life - d, 0)
	for r in book.rules:
		r.glow *= exp(-d * 7)
	for w in book.turned:
		book.turned[w] = maxf(book.turned[w] - d * 0.6, 0)
	for m in marks:
		m.life -= d * 2.5
	marks = marks.filter(func(m): return m.life > 0)
	if state == PLAY:
		_rules()
	if state == PLAY:
		_move(d)
	if state == LISTEN:
		_listen(d)
	if state == LETTERS:
		letters.step(d)
	if state == SHAPES:
		_walk(d, shapes.bot() if demo else _wish(), Rect2(0, 0, 1280, 720))
		shapes.step(d)
	if state == SMELLS:
		var space := Input.is_physical_key_pressed(KEY_SPACE) or touch.held or Input.is_joy_button_pressed(0, JOY_BUTTON_A) or (demo and smells.nose > 0.45)
		dashing = maxf(dashing - d, 0)
		rest = maxf(rest - d, 0)
		if space and not space_was and rest <= 0:
			dashing = 0.2
			rest = 1.1
			Music.play_now("drop", -4, 0.5)
		space_was = space and not demo
		_walk(d, (smells.bot() if demo else _wish()) * (2.4 if dashing > 0 else 1.0), Rect2(0, 0, 1280, 720))
		smells.step(d)
	if state == ROOM:
		rooms.step(d, rooms.bot() if demo else _wish().x)
	if state == CARD:
		shown += d * 48
	if demo:
		_demo_step(d)
	mood = move_toward(mood, 0, d * 0.9)
	wait_listen = maxf(wait_listen - d, 0)
	fly += d * (0.55 + 2.2 * Music.level.kick)
	for i in films.size(): # decoding costs, so only what is on the screen runs
		var seen: bool = state in [LISTEN, CARD] or (state in [PLAY, EDIT, OVER] and i == votes % films.size())
		if films[i].paused == seen:
			films[i].paused = not seen
	hud.follow()
	queue_redraw()

func _rules() -> void:
	var now := _todo
	_todo = [] # what these set off waits for the next frame, so that rules can feed each other without end
	for e in now:
		for r in book.rules.duplicate():
			if r.cause == e[0]:
				r.glow = maxf(r.glow, 0.4 + 0.6 * e[2])
				carry_out(r.effect, e[0], e[1], e[2])

func _wish() -> Vector2:
	if demo:
		return _bot()
	var w := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if w.length() < 0.25:
		w = Vector2.ZERO
	var on := func(a, b): return float(Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b))
	w += Vector2(on.call(KEY_D, KEY_RIGHT) - on.call(KEY_A, KEY_LEFT), on.call(KEY_S, KEY_DOWN) - on.call(KEY_W, KEY_UP))
	return (w + touch.stick).limit_length()

func _bot() -> Vector2:
	var w := Vector2.ZERO
	var near := 1e9
	for l in targets:
		if book.means[l.word] == "take" and l.at.distance_to(me) < near:
			near = l.at.distance_to(me)
			w = (l.at - me).normalized()
	var bad := targets.filter(func(t): return book.means[t.word] != "take" and t.warn <= 0)
	if level >= 0 and Story.DIMENSIONS[level].win == "kills" and rest <= 0 and not bad.is_empty():
		bad.sort_custom(func(x, y): return x.at.distance_to(me) < y.at.distance_to(me))
		return (bad[0].at - me).normalized()
	for h in bad + sparks:
		var off: Vector2 = me - h.at
		if off.length() < 120:
			w += off.normalized() * (120 - off.length()) / 40
	if not motion.is_empty() and bars % phrase == phrase - 1:
		w += Vector2(1.5 if me.x < arena().get_center().x + 60 else 0.0, 0)
	return w.limit_length()

## Simply walking, with nothing after you.
func _walk(d: float, w: Vector2, inside: Rect2) -> void:
	speed = speed.lerp(w * 360.0, 1 - exp(-d * 11))
	me = (me + speed * d).clamp(inside.position + Vector2(30, 60), inside.end - Vector2(30, 40))
	_step_along(d)

func _step_along(d: float) -> void:
	walk += speed.length() * d
	if trail.is_empty() or trail[-1].distance_to(me) > 6:
		trail.append(me)
	while trail.size() > 80:
		trail.pop_front()

func _move(d: float) -> void:
	var a := arena()
	var r := 15.0 * size_now
	var w := _wish()
	if w != Vector2.ZERO and dashing <= 0: # a dash keeps its line
		facing = w.normalized()
	var space := Input.is_physical_key_pressed(KEY_SPACE) or touch.held or Input.is_joy_button_pressed(0, JOY_BUTTON_A) or (demo and targets.any(func(h): return book.means[h.word] != "take" and h.warn <= 0 and h.at.distance_to(me) < 105 and (h.at - me).normalized().dot(facing) > 0.8))
	if space and not space_was and rest <= 0:
		_aim()
		dashing = 0.16
		rest = 0.55
		_happened("dash", last_pitch, 1.0)
		_mark(me, Color.WHITE)
	space_was = space and not demo
	dashing = maxf(dashing - d, 0)
	rest = maxf(rest - d, 0)
	safe = maxf(safe - d, 0)
	room = minf(room + d * 0.012, 1.0) # the walls slowly give way
	size_now = lerpf(size_now, 1.0, d * 0.12)
	speed = speed.lerp(w * 340.0, 1 - exp(-d * 11))
	var pull: Vector2 = [Vector2.ZERO, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT][gravity]
	me += (facing * 950.0 if dashing > 0 else speed + pull * 150.0) * d
	me = me.clamp(a.position + Vector2.ONE * r, a.end - Vector2.ONE * r)
	_step_along(d)

	for t in targets.duplicate():
		_move_target(t, d, r, a, pull)
		if state != PLAY:
			return
	targets = targets.filter(func(t): return t.life > 0)

	for s in sparks:
		s.life -= d
		s.at += s.go * d
		if s.at.distance_to(me) < r + 4:
			_hurt()
	sparks = sparks.filter(func(s): return s.life > 0 and a.has_point(s.at))
	for s in shots:
		s.life -= d
		s.at += s.go * d
	shots = shots.filter(func(s): return s.life > 0 and a.has_point(s.at))

## Keys know only eight directions, so a dash turns towards what is roughly in front of you.
func _aim() -> void:
	var best = null
	for t in targets:
		var to: Vector2 = t.at - me
		if book.means[t.word] == "take" or t.warn > 0 or to.length() > 230 or to.normalized().dot(facing) < 0.7:
			continue
		if best == null or to.length() < best.length():
			best = to
	if best != null:
		facing = best.normalized()

func _move_target(t: Dictionary, d: float, r: float, a: Rect2, pull: Vector2) -> void:
	t.life -= d
	t.warn -= d
	t.still = maxf(t.still - d, 0)
	t.turn += d * (1.0 + t.push.length() * 0.03)
	if t.life <= 0:
		return
	if t.warn <= 0 and t.still <= 0:
		t.push *= exp(-d * 5)
		var own := Vector2.ZERO # how each kind goes about
		match t.word:
			"mute": own = (me - t.at).normalized() * 42.0 * Story.MODES[mode].pace
			"star": own = Vector2.from_angle(t.turn * 0.7) * 75.0 * Story.MODES[mode].pace
			"bell": own = Vector2(0, cos(t.turn * 2.0)) * 26.0
		t.at = (t.at + (own + t.push + pull * 35) * d).clamp(a.position + Vector2.ONE * 14, a.end - Vector2.ONE * 14)
	var reach: float = 13.0 * t.size
	var near: bool = t.at.distance_to(me) < r + reach
	var meaning: String = book.means[t.word]
	if meaning == "take":
		if near:
			t.life = 0.0
			_mark(t.at, Color.WHITE)
			if t.word == "bell":
				hearts = minf(hearts + 0.5, Story.MODES[mode].hearts)
			_score(book.rules.size() * (3 if t.word == "star" else 1))
			Music.ask("light", book.rules.size())
			_happened("catch", last_pitch, 1.0)
			_happened("take:" + t.word, last_pitch, 1.0)
			_counts("lights")
		return
	if t.warn > 0:
		return
	if (dashing > 0 and t.at.distance_to(me) < r + reach + 14) or shots.any(func(s): return s.at.distance_to(t.at) < reach + 10):
		t.life = 0.0
		_mark(t.at, INK, 70)
		if meaning == "dash":
			_score(book.rules.size() * 2)
		_happened("kill", last_pitch, 1.0)
		_happened("break:" + t.word, last_pitch, 1.0)
		_counts("kills")
	elif near:
		_hurt()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if e.keycode == KEY_ESCAPE and state != MENU:
		to_menu()
		return
	if e.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if state == LETTERS: # every letter belongs to the sea
		if e.keycode >= KEY_A and e.keycode <= KEY_Z:
			letters.key(char(e.keycode))
		return
	if e.keycode == KEY_H and state in [PLAY, SHAPES, SMELLS, ROOM]:
		help_back = state
		state = HELP
		hud.refresh()
		return
	var yes: bool = e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	match e.keycode:
		KEY_M:
			Music.composer.muted = not Music.composer.muted
			return
		KEY_V: # the game as a layer in Twinlane's video editor
			Twinlane.picture_name = "Nomic"
			Twinlane.send_picture = not Twinlane.send_picture
			_tell("PICTURE TO TWINLANE: " + ("ON" if Twinlane.send_picture else "OFF"), 1.2)
			return
		KEY_P: # start and stop the song in Twinlane from here
			if Twinlane.playing:
				Twinlane.stop()
			else:
				Twinlane.play()
			return
	match state:
		MENU: _menu_key(e.keycode, yes)
		CARD: if yes: next_card()
		HELP:
			if yes: _close_help()
			elif blind(): Music.play_now(Story.CAST[who].sound, 0, 0.6)
		LISTEN: if e.keycode == KEY_SPACE: strike()
		ROOM: if yes: rooms.use()
		OVER:
			if e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				if level < 0:
					start_free()
				else:
					begin_level(level)

func _menu_key(k: int, yes: bool) -> void:
	var side := int(k in [KEY_RIGHT, KEY_D]) - int(k in [KEY_LEFT, KEY_A])
	row = clampi(row + int(k in [KEY_DOWN, KEY_S]) - int(k in [KEY_UP, KEY_W]), 0, 2)
	if k >= KEY_1 and k <= KEY_5:
		who = k - KEY_1
		Music.play_now(Story.CAST[who].sound, 0, 0.6)
	if side != 0:
		match row:
			0:
				who = posmod(who + side, 5)
				Music.play_now(Story.CAST[who].sound, 0, 0.6)
			1: mode = clampi(mode + side, 0, 2)
			2: pick = posmod(pick + side, menu_plays().size())
	if yes:
		menu_plays()[pick][1].call()

func _unhandled_input(e: InputEvent) -> void: # a gamepad, by way of the same keys
	if e is InputEventJoypadButton and e.pressed:
		var k: int = {JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_START: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT, JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN}.get(e.button_index, 0)
		if k != 0:
			var x := InputEventKey.new()
			x.keycode = k
			x.pressed = true
			_unhandled_key_input(x)

# ---- the picture

const CENTER := Vector2(640, 380) # where everything comes from

func _draw_tunnel(back: Color, gate := true) -> void:
	draw_rect(Rect2(-20, -20, 1320, 760), back.darkened(0.7))
	var n := 9
	var first := floori(fly)
	for k in n: # the near ones first, the far ones on top of them
		var z := k + 1 - (fly - first) # 0 near, n far
		var id := first + k
		var part: String = Music.PARTS[id % 5]
		var s := pow(0.66, z - 1.2)
		var spin: float = sin(fly * 0.21) * 0.22 * z + 0.25 * Music.level.snare * (1 if id % 2 else -1)
		var tone := Color.from_hsv(fposmod(hue_now + 0.07 * (id % 7), 1), 0.55, 1.0)
		tone.a = clampf(0.32 + 0.6 * Music.level[part] + 0.25 * sin(fly * 0.9 + id * 1.9), 0.12, 1.0) * clampf(z, 0, 1) # each layer comes and goes with an instrument
		draw_set_transform(CENTER, spin, Vector2.ONE * s)
		var r := Rect2(-640, -360, 1280, 720)
		if films.is_empty():
			draw_rect(r, Color(tone, tone.a * 0.4))
		else:
			var pic := films[id % films.size()].get_video_texture()
			if pic:
				draw_texture_rect(pic, r, false, tone)
		draw_rect(r, Color(tone.lightened(0.3), tone.a), false, 3 / maxf(s, 0.15))
	draw_set_transform(Vector2.ZERO)
	if not gate:
		return
	if dark > 0: # the blind level: the light goes, turn by turn
		draw_rect(Rect2(-20, -20, 1320, 760), Color(INK, dark))
	var seen := 1 - dark
	# the gate: a sound is here when its ring meets this one
	draw_arc(CENTER, 230, 0, TAU, 96, Color(INK, seen), 16, true)
	draw_arc(CENTER, 230, 0, TAU, 96, Color(1, 1, 1, seen), 7 + 6 * Music.level.kick, true)
	for c in comers.values():
		var near := pow(0.46, c.eta)
		var at := CENTER + Vector2(c.side * 330, c.high * 170) * clampf(c.eta / 3.0, 0, 1)
		var fade := clampf(1 + c.eta * 1.6, 0, 1) * (0.35 if c.done else 1.0) * seen
		draw_arc(at, 230 * near, 0, TAU, 72, Color(INK, fade), 9 + 14 * near, true)
		draw_arc(at, 230 * near, 0, TAU, 72, Color(1, 1, 1, fade), 3 + 7 * near, true)
	for m in marks:
		draw_arc(m.at if state != LISTEN else CENTER, 230 + m.big * (1 - m.life), 0, TAU, 80, Color(m.color, m.life), 18 * m.life + 1, true)
	if dark < 0.3:
		Figure.draw(self, who, CENTER + Vector2(0, 70), 0.9, Vector2(0, -0.5), 0, mood, sin(fly) * 0.1)
	else:
		Figure.eyes_only(self, CENTER - Vector2(0, 10), 1.3, mood) # all that is left to see

func _draw() -> void:
	var back := Color.from_hsv(fposmod(hue_now, 1), 0.74, 0.86)
	var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 9
	draw_rect(Rect2(-20, -20, 1320, 760), INK)
	draw_set_transform(off)
	match state:
		MENU:
			_draw_menu(back)
			_draw_verdict()
			return
		CARD:
			_draw_card(back)
			return
		HELP:
			_draw_help(back)
			return
		LETTERS:
			letters.draw(self, back)
			Figure.draw(self, who, Vector2(250, 690), 1.5, Vector2(1, -0.4), 0, mood)
			_draw_band()
			_draw_verdict()
			return
		SHAPES:
			shapes.draw(self, back)
			_draw_party()
			for m in marks:
				draw_arc(m.at, m.big * (1 - m.life) + 8, 0, TAU, 60, Color(m.color, m.life), 16 * m.life + 1, true)
			_draw_band()
			_draw_verdict()
			return
		ROOM:
			rooms.draw(self, back)
			return
		SMELLS:
			smells.draw(self, back)
			_draw_party()
			smells.draw_clouds(self)
			for m in marks:
				draw_arc(m.at, m.big * (1 - m.life) + 8, 0, TAU, 60, Color(m.color, m.life), 10 * m.life + 1, true)
			_draw_band()
			_draw_verdict()
			return
		LISTEN:
			_draw_tunnel(back)
			_draw_verdict()
			return
	var a := arena()
	draw_rect(a.grow(3 + 11 * Music.level.kick), back.darkened(0.45)) # the kick is the frame
	draw_rect(a, back.lerp(Color.WHITE, 0.16 * Music.level.snare)) # the snare is the light in the room
	if not films.is_empty() and films[votes % films.size()].get_video_texture():
		draw_texture_rect(films[votes % films.size()].get_video_texture(), a, false, Color(back.lightened(0.3), ((0.55 if level < 0 else 0.25) + 0.3 * Music.level.snare) * (0.35 if mode == 0 else 1.0)))
	if level >= 0:
		_draw_place(a, back)
	var line := back.darkened(0.13)
	for i in range(1, 16): # the bar, as on a piano roll
		var x := a.position.x + a.size.x * i / 16
		draw_line(Vector2(x, a.position.y), Vector2(x, a.end.y), line, 3.0 if i % 4 == 0 else 1.0)
	for i in range(1, 8):
		var y := a.position.y + a.size.y * i / 8
		draw_line(Vector2(a.position.x, y), Vector2(a.end.x, y), line, 1.0)
	if not motion.is_empty():
		_draw_vote(a, back)
	var wave := PackedVector2Array() # the bass is a string along the floor
	for i in 65:
		var u := i / 64.0
		wave.append(Vector2(a.position.x + a.size.x * u, a.end.y - 34 + sin(u * PI * 9 + Time.get_ticks_msec() * 0.03) * sin(u * PI) * 30 * Music.level.bass))
	draw_polyline(wave, back.darkened(0.4), 4, true)
	var px := a.position.x + a.size.x * Music.phase
	draw_line(Vector2(px, a.position.y), Vector2(px, a.end.y), back.lightened(0.45), 2)
	draw_rect(Rect2(px - 5, a.position.y, 10, 8 + 34 * Music.level.hat), Color.WHITE) # the hat rides on the playhead

	for t in targets:
		_draw_target(t.word, t.at, t.size, t.turn, t.warn > 0 or (t.life < 1.2 and fmod(t.life, 0.24) < 0.1))
	for t in targets:
		_draw_word(t)
	for s in sparks:
		draw_line(s.at - s.go * 0.05, s.at + s.go * 0.05, INK, 5, true)
	for s in shots:
		draw_line(s.at, s.at - s.go * 0.03, Color.WHITE, 5, true)
	for m in marks:
		draw_arc(m.at, m.big * (1 - m.life) + 8, 0, TAU, 40, Color(m.color, m.life), 5 * m.life + 1, true)
	if safe <= 0 or fmod(safe, 0.2) > 0.08:
		_draw_party()
	if gravity > 0:
		var g: Vector2 = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT][gravity - 1]
		draw_line(me + g * 48, me + g * 66, INK, 6)
		draw_circle(me + g * 68, 7, INK)
	_draw_band()
	draw_set_transform(Vector2.ZERO)
	_draw_book()
	_draw_verdict()

func _draw_verdict() -> void:
	if state == OVER: # nobody should have to look for how it went
		draw_rect(Rect2(0, 330, 1280, 150), INK)
		_say("YOU DID IT" if won else "TRY AGAIN", Vector2(640, 434), 84, Color.WHITE)
		return
	if mode == 0 and safe > 0 and state == PLAY and level >= 0:
		draw_rect(Rect2(me + Vector2(-26, -76), Vector2(52, 28)), Color.WHITE)
		_say("YOU", me + Vector2(0, -55), 21, INK)
	if verdict_life > 0:
		var fade := minf(verdict_life * 2, 1)
		_say(verdict, Vector2(644, 424), 110, Color(INK, fade))
		_say(verdict, Vector2(640, 420), 110, Color(1, 1, 1, fade))

func _draw_vote(a: Rect2, back: Color) -> void:
	var c := a.get_center()
	var aye := me.x > c.x
	var half := Vector2(a.size.x / 2, a.size.y)
	draw_rect(Rect2(Vector2(c.x if aye else a.position.x, a.position.y), half), Color(1, 1, 1, 0.13))
	draw_line(Vector2(c.x, a.position.y), Vector2(c.x, a.end.y), INK, 4)
	_say("NO", Vector2(a.position.x + half.x / 2, a.end.y - 90), 96, back.darkened(0.2 if aye else 0.55))
	_say("YES", Vector2(c.x + half.x / 2, a.end.y - 90), 96, back.darkened(0.55 if aye else 0.2))

func _say(what: String, at: Vector2, px: int, color: Color) -> void:
	var w := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, at - Vector2(w / 2, 0), what, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

## Me, and the ones who have been found, walking where I walked.
func _draw_party() -> void:
	var band := Story.band(who, maxi(level, 0)) if level >= 0 else []
	for i in range(band.size() - 1, -1, -1):
		var at := trail[maxi(0, trail.size() - 1 - (i + 1) * 9)] if not trail.is_empty() else me
		if at.distance_to(me) > 14:
			Figure.draw(self, band[i], at + Vector2(0, 26), 0.3, facing, walk + i * 40)
	if rest > 0:
		draw_arc(me + Vector2(0, 26), 17, 0, TAU * (1 - rest / 0.55), 24, Color.WHITE, 4, true) # the dash comes back
	Figure.draw(self, who, me + Vector2(0, 26), 0.46 * lerpf(1, size_now, 0.8), facing, walk, mood, speed.x * 0.0005)

## What each channel in Twinlane is doing, by its own name.
func _draw_band() -> void:
	if not Music.from_twinlane:
		return
	var i := 0
	for c in Twinlane.names:
		if i >= 16:
			break
		var x := 1240.0 - i * 22
		var h := 6 + 90 * clampf(Twinlane.level(c) * 2.5, 0, 1)
		draw_rect(Rect2(x - 9, 706 - h, 17, h), Color(INK, 0.8))
		draw_rect(Rect2(x - 6, 709 - h, 11, h - 6), Color.WHITE)
		draw_set_transform(Vector2(x + 5, 700 - h), -PI / 2)
		draw_string(font, Vector2.ZERO, str(Twinlane.names[c]).left(14), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
		draw_set_transform(Vector2.ZERO)
		i += 1

func _draw_place(a: Rect2, back: Color) -> void: # each dimension has its own ground
	var c := back.darkened(0.2)
	var m := a.get_center()
	match Story.DIMENSIONS[level].win:
		"lights": # five lines, that the melody bends
			for i in 5:
				var p := PackedVector2Array()
				for k in 33:
					var u := k / 32.0
					p.append(Vector2(a.position.x + a.size.x * u, m.y + (i - 2) * a.size.y * 0.13 + sin(u * 7 + fly * 0.7) * 16 * (0.4 + Music.level.lead)))
				draw_polyline(p, c, 9, true)
		"bars": # a city built from both ends
			for i in 13:
				var w := a.size.x / 13
				var up: float = (0.18 + 0.2 * absf(sin(i * 2.3))) * a.size.y * (1 + 0.12 * Music.level.bass)
				var down: float = (0.18 + 0.2 * absf(sin(i * 1.7 + 1))) * a.size.y * (1 + 0.12 * Music.level.kick)
				draw_rect(Rect2(a.position.x + i * w, a.position.y, w - 5, up), c)
				draw_rect(Rect2(a.position.x + i * w, a.end.y - down, w - 5, down), c)
				for k in 3:
					draw_rect(Rect2(a.position.x + i * w + 14 + k * 22, a.end.y - down + 16, 10, 16), back.lightened(0.3 * Music.level.lead))
		"kills": # everything twice
			for i in 7:
				var s := (i + 1 - fposmod(fly * 0.25, 1)) / 7.0
				for side in [-1.0, 1.0]:
					var o := m + Vector2(side * a.size.x * 0.25, 0)
					var h := Vector2(a.size.x * 0.25, a.size.y * 0.5) * s
					draw_polyline(PackedVector2Array([o - Vector2(h.x, 0), o - Vector2(0, h.y), o + Vector2(h.x, 0), o + Vector2(0, h.y), o - Vector2(h.x, 0)]), c, 4 + 8 * Music.level.snare, true)
		"carried": # columns, and the bench
			for i in 8:
				var x := a.position.x + a.size.x * (i + 0.5) / 8
				draw_rect(Rect2(x - 24, a.position.y + 40, 48, a.size.y - 80), c)
				draw_rect(Rect2(x - 36, a.position.y + 22, 72, 20 + 8 * Music.level.kick), c)
				draw_rect(Rect2(x - 36, a.end.y - 42, 72, 20), c)

func _write(what: String, at: Vector2, px: int, color: Color, wide := -1.0, center := false) -> void:
	draw_multiline_string(font, at, what, HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, color)

func _draw_menu(back: Color) -> void:
	draw_rect(Rect2(-20, -20, 1320, 760), back)
	for i in 5: # five strings
		draw_line(Vector2(0, 250 + i * 34), Vector2(1280, 250 + i * 34), back.darkened(0.13), 5 + 10 * Music.level[Music.PARTS[i]])
	_say("NOMIC", Vector2(640, 128), 130, INK)
	_say("CHOOSE YOUR MUSICIAN", Vector2(640, 176), 34, INK)
	for i in 5:
		var on := i == who
		Figure.draw(self, i, Vector2(200 + i * 220, 440), 1.35 if on else 0.85, Vector2(who - i, -0.2), 0.0, 1.0 if on else 0.0)
		_say(str(i + 1), Vector2(200 + i * 220 - (95 if on else 60), 440), 24, INK)
	draw_rect(Rect2(0, 462, 1280, 260), INK)
	var c: Dictionary = Story.CAST[who]
	_say(c.name.to_upper(), Vector2(640, 506), 38, c.color)
	_say(c.want, Vector2(640, 536), 22, Color.WHITE)
	_say(("Law 101: When %s, %s." % c.law).replace(" i ", " I "), Vector2(640, 562), 18, Color(1, 1, 1, 0.65))
	var rows := ["PLAY AS " + c.name.to_upper(), Story.MODES[mode].name, menu_plays()[mini(pick, menu_plays().size() - 1)][0]]
	for i in 3:
		var y := 584.0 + i * 34
		if i == row:
			draw_rect(Rect2(390, y, 500, 32), Color.WHITE)
		_say("<   %s   >" % rows[i] if i == row else rows[i], Vector2(640, y + 24), 23, INK if i == row else Color.WHITE)
	draw_rect(Rect2(960, 584, 280, 76), Color("5ed6a0"))
	_say("PLAY", Vector2(1100, 638), 46, INK)
	_say("Tap a musician, then PLAY. Tap a line on its left or right side to change it." if Touch.on else "Click, or: arrows choose     Space begins     H how to play     M mute     F11 full screen" + ("" if OS.has_feature("web") else "     Twinlane: P play or stop, V send it this picture"), Vector2(640, 708), 16, Color(1, 1, 1, 0.6))

func _draw_card(back: Color) -> void:
	_draw_tunnel(back, false)
	var speaker: int = cards[card][0]
	var words: String = Touch.say(cards[card][1])
	var talking := shown < words.length()
	var band := Story.band(who, maxi(level, 0))
	match speaker:
		Story.HUSH:
			Figure.hush(self, Vector2(640, 440), 1.9 + 0.1 * Music.level.kick)
		Story.NOBODY:
			Figure.draw(self, who, Vector2(640, 440), 1.7, Vector2(0, -0.6), 0, 0.3)
			for i in band.size():
				Figure.draw(self, band[i], Vector2([420, 860, 250, 1030][i], 440), 1.1, Vector2(0, -0.6))
		_:
			Figure.draw(self, speaker, Vector2(640, 440), 2.3, Vector2(0, 0.2), 0, 0.7 if talking else 0.2)
	draw_rect(Rect2(140, 462, 1000, 214), INK)
	var name: String = "THE HUSH" if speaker == Story.HUSH else ("" if speaker == Story.NOBODY else Story.CAST[speaker].name.to_upper())
	var top := 506.0
	if name != "":
		_write(name, Vector2(176, 502), 24, Color.WHITE if speaker < 0 else Story.CAST[speaker].color)
		top = 544.0
	_write(words.left(int(shown)), Vector2(176, top), 27, Color.WHITE, 930)
	if not talking:
		_say("TAP" if Touch.on else "SPACE", Vector2(1090, 662), 17, Color(1, 1, 1, 0.5 + 0.5 * Music.level.kick))

func _draw_target(word: String, at: Vector2, big := 1.0, turn := 0.0, faint := false) -> void:
	var p := PackedVector2Array()
	var tone := Color.WHITE
	match word:
		"note": p = Figure._oval(at, Vector2.ONE * (11 + 4 * Music.level.lead) * big)
		"star":
			tone = Color("ffd23d")
			for q in Shapes.outline("STAR"):
				p.append(at + q.rotated(sin(turn) * 0.4) * 19 * big)
		"bell":
			tone = Color("ff9ec4")
			for q in [Vector2(-1, 0.7), Vector2(-0.7, 0.4), Vector2(-0.6, -0.4), Vector2(-0.3, -0.9), Vector2(0.3, -0.9), Vector2(0.6, -0.4), Vector2(0.7, 0.4), Vector2(1, 0.7)]:
				p.append(at + q.rotated(sin(turn * 4) * 0.25) * 17 * big)
		"mute":
			tone = INK
			for k in 4:
				p.append(at + Vector2.from_angle(turn + TAU * k / 4) * 18 * big)
		"thorn":
			tone = Color("5b2a86")
			for k in 14:
				p.append(at + Vector2.from_angle(turn * 0.3 + TAU * k / 14) * (21 if k % 2 == 0 else 10) * big)
	if not faint:
		draw_colored_polygon(p, tone)
	p.append(p[0])
	draw_polyline(p, INK, 3, true)

func _draw_word(t: Dictionary) -> void: # its word, over it. On easy, the meaning as well
	var meaning: String = book.means[t.word]
	var words: String = t.word.to_upper() + (": " + meaning.to_upper() if mode == 0 else "")
	var px := 19 if t.at.distance_to(me) < 260 else 15
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var y: float = t.at.y - 20 * t.size - 9
	if y < FIELD.position.y + 22:
		y = t.at.y + 20 * t.size + px + 6
	draw_rect(Rect2(t.at.x - w / 2 - 5, y - px, w + 10, px + 5), INK)
	_say(words, Vector2(t.at.x, y - 1), px, Color.WHITE)

## The dictionary: what each word means now. It flashes when a meaning changes.
func _draw_book() -> void:
	draw_rect(Rect2(-20, 646, 1320, 100), INK)
	_write("DICTIONARY", Vector2(28, 690), 22, Color.WHITE)
	var x := 160.0
	var there := book.in_play()
	for t in targets:
		if not t.word in there:
			there.append(t.word)
	for w in there:
		var meaning: String = book.means[w]
		var new_now: float = book.turned.get(w, 0.0)
		var tone: Color = {"take": Color.WHITE, "leave": Color("ff6b57"), "dash": Color("ffd23d")}[meaning]
		draw_rect(Rect2(x, 654, 206, 56), Color(1, 1, 1, 0.14 + 0.8 * new_now * absf(sin(new_now * 14))))
		draw_circle(Vector2(x + 28, 682), 25, Color(1, 1, 1, 0.55), true, -1, true)
		_draw_target(w, Vector2(x + 28, 682))
		_write(w.to_upper(), Vector2(x + 60, 676), 20, Color.WHITE)
		draw_rect(Rect2(x + 58, 681, 140, 25), tone)
		_say(meaning.to_upper(), Vector2(x + 128, 701), 21, INK)
		x += 214

func _draw_help(back: Color) -> void:
	draw_rect(Rect2(-20, -20, 1320, 760), back)
	_say("FREE PLAY" if level < 0 else Story.DIMENSIONS[level].name, Vector2(640, 96), 62, INK)
	draw_rect(Rect2(190, 124, 900, 56), INK)
	_say(plain_goal(), Vector2(640, 163), 34, Color.WHITE)
	var win: String = "free" if level < 0 else Story.DIMENSIONS[level].win
	var how: Array = Story.HOW[win]
	for i in how.size():
		var y := 252.0 + i * 98
		draw_rect(Rect2(190, y - 42, 900, 84), back.lightened(0.55))
		_picture(how[i][0], Vector2(250, y))
		_write(Touch.say(how[i][1]), Vector2(330, y + 10), 27, INK, 740)
	_say(Touch.say("SPACE WHEN YOU ARE READY"), Vector2(640, 690), 34, INK if fmod(Time.get_ticks_msec() / 1000.0, 1.2) < 0.9 else back.darkened(0.3))
	if win == "listen":
		_say(Touch.say("Your sound is the %s. Press any arrow to hear it.") % Story.CAST[who].sound.to_upper() if blind() else "", Vector2(640, 580), 27, INK)

func _picture(what: String, at: Vector2) -> void:
	match what:
		"me": Figure.draw(self, who, at + Vector2(0, 36), 0.5, Vector2(1, 0), Time.get_ticks_msec() * 0.12)
		"light":
			draw_circle(at, 16, INK, true, -1, true)
			draw_circle(at, 12, Color.WHITE, true, -1, true)
		"word":
			_draw_target("note", at + Vector2(0, 14))
			draw_rect(Rect2(at + Vector2(-28, -32), Vector2(56, 24)), INK)
			_say("NOTE", at + Vector2(0, -13), 19, Color.WHITE)
		"book":
			draw_rect(Rect2(at - Vector2(40, 26), Vector2(80, 52)), INK)
			_say("NOTE", at + Vector2(0, -6), 18, Color.WHITE)
			draw_rect(Rect2(at + Vector2(-34, 0), Vector2(68, 22)), Color.WHITE)
			_say("TAKE", at + Vector2(0, 18), 18, INK)
		"means":
			for i in 3:
				draw_rect(Rect2(at + Vector2(-40, -31 + i * 21), Vector2(80, 20)), [Color.WHITE, Color("ff6b57"), Color("ffd23d")][i])
				_say(["TAKE", "LEAVE", "DASH"][i], at + Vector2(0, -15 + i * 21), 17, INK)
		"tab":
			draw_rect(Rect2(at - Vector2(30, 17), Vector2(60, 34)), INK)
			_say("RULES" if Touch.on else "TAB", at + Vector2(0, 8), 20, Color.WHITE)
		"hunter": draw_colored_polygon(PackedVector2Array([at + Vector2(0, -22), at + Vector2(22, 0), at + Vector2(0, 22), at + Vector2(-22, 0)]), INK)
		"spark":
			for i in 3:
				draw_line(at + Vector2(-24 + i * 20, -8 + i * 6), at + Vector2(-12 + i * 20, -14 + i * 6), INK, 6, true)
		"space":
			draw_rect(Rect2(at - Vector2(38, 15), Vector2(76, 30)), INK)
			_say({"lights": "DASH", "kills": "DASH", "smells": "BLOW", "room": "USE", "listen": "TAP"}.get(Story.DIMENSIONS[maxi(level, 0)].win, "DASH") if Touch.on else "SPACE", at + Vector2(0, 7), 20, Color.WHITE)
		"letter":
			draw_circle(at, 28, INK, true, -1, true)
			draw_circle(at, 24, Letters.color_of("F"), true, -1, true)
			_say("F", at + Vector2(0, 12), 34, INK)
		"ring": draw_arc(at, 26, -PI / 2, PI, 40, INK, 7, true)
		"music":
			draw_circle(at + Vector2(-8, 14), 11, INK, true, -1, true)
			draw_line(at + Vector2(1, 14), at + Vector2(1, -22), INK, 5)
			draw_line(at + Vector2(1, -22), at + Vector2(18, -12), INK, 6)
		"shape": draw_colored_polygon(PackedVector2Array([at + Vector2(0, -26), at + Vector2(27, 22), at + Vector2(-27, 22)]), INK)
		"flower":
			for k in 6:
				draw_circle(at + Vector2.from_angle(TAU * k / 6) * 15, 12, INK, true, -1, true)
			draw_circle(at, 10, Color.WHITE, true, -1, true)
		"cloud":
			for k in 6:
				draw_circle(at + Vector2.from_angle(TAU * k / 6) * 17, 15, Color(0.35, 0.33, 0.08), true, -1, true)
			for k in 3:
				draw_line(at + Vector2(-14 + k * 14, 12), at + Vector2(-8 + k * 14, -14), Color.WHITE, 3, true)
		"vote":
			draw_rect(Rect2(at - Vector2(42, 24), Vector2(42, 48)), INK)
			draw_rect(Rect2(at - Vector2(0, 24), Vector2(42, 48)), Color.WHITE)
			_say("NO", at + Vector2(-21, 7), 19, Color.WHITE)
			_say("YES", at + Vector2(21, 7), 19, INK)
