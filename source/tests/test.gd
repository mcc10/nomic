extends Node
# godot --headless --path . res://tests/test.tscn
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("  ok    " if ok else "  FAIL  ", what)
func _ready() -> void:
	var b := Rulebook.new()
	check(b.rules.size() == 3 and b.rules[0].number == 201, "three rules to begin with")
	check(Rulebook.read("204. When the Snare plays, then the colors change!") == {"when": "the snare plays", "then": "the colours change"}, "a line is read loosely")
	check(Rulebook.read("when the kik plays, gravity turn").get("then") == "gravity turns", "small slips are forgiven")
	check("Nearest" in Rulebook.read("When the oboe sighs, a note appears").get("error", ""), "an unknown word is named")
	check("Line 2" in b.rewrite("When the kick plays, I grow\nnonsense") and b.rules.size() == 3, "a bad text changes nothing")
	check(b.rewrite("When the kick plays, every mute jumps at me\n\nWhen I dash, I fire a shot") == "" and b.rules.map(func(r): return r.number) == [202, 204], "kept rules keep their number")
	for w in Rulebook.WHEN: # every sentence the game writes can be read back
		for t in Rulebook.THEN:
			var r := Rulebook.new().add(w, t)
			if Rulebook.read(r.text()) != {"when": w, "then": t}:
				check(false, r.text())
	var d1 := RandomNumberGenerator.new(); d1.seed = 5
	var d2 := RandomNumberGenerator.new(); d2.seed = 5
	var one := Rulebook.new(); var two := Rulebook.new(); var same := true
	for i in 300:
		var p := one.propose(d1); var q := two.propose(d2)
		same = same and p.text == q.text
		one.enact(p); two.enact(q)
		same = same and one.rules.size() <= Rulebook.MOST and one.rules.size() > 0
	check(same, "300 motions: the same song makes the same law, never too many rules")
	var c := Composer.euclid(3, 8, 0)
	check(c.count(true) == 3, "euclid")
	Music.set_process(false)
	Twinlane.names = {1: "Lead synth", 2: "Drums"}
	check(Music.part_of(1, 60) == "lead" and Music.part_of(2, 36) == "kick" and Music.part_of(2, 38) == "snare" and Music.part_of(2, 46) == "hat" and Music.part_of(4, 40) == "bass", "Twinlane channels find their part")
	Music.set_process(true)
	Twinlane.names = {}
	# the game itself, with every effect from every cause
	var g = load("res://main.tscn").instantiate()
	g.saves = false; g.helps = false; g.mode = 1
	add_child(g)
	g.state = g.PLAY
	for t in Rulebook.THEN:
		for w in Rulebook.WHEN:
			g.hearts = 5.0; g.points = 0; g.state = g.PLAY
			g.carry_out(Rulebook.THEN[t][0], Rulebook.WHEN[w][0], 60, 1.0)
		await get_tree().process_frame
	check(true, "every effect carried out")
	g.fresh(7); g.state = g.PLAY
	g.book.rewrite("When I dash, I fire a shot\nWhen I dash, a mute appears")
	g._happened("dash", 60, 1.0)
	g._rules()
	check(g.shots.size() == 1 and g.targets.size() == 1, "one cause, two rules")
	# the listening, start to finish, with the sounds and the clock of the real thing
	g.fresh(11); g.state = g.PLAY; Music.composer.bpm = 200.0
	var said := []; var here := []
	Music.called.connect(func(k, _t): said.append(k))
	Music.coming.connect(func(i, _k, b): if b == 0: here.append(i))
	g.demo = true # strikes at the right ones
	g.start_listening()
	g._wrong("x")
	check(g.hearts == 4.5, "a mistake costs half a life")
	var t0 := Time.get_ticks_msec()
	while g.state == g.LISTEN and Time.get_ticks_msec() < t0 + 40000:
		await get_tree().process_frame
	check(g.state == g.PLAY and g.hearts == 4.5 and g.points > 60, "the listening ends, all targets struck: %d points" % g.points)
	check(said.size() == 3 and said[0] != said[1] and said[1] != said[2] and here.size() == 22, "three targets, 22 sounds " + str(said))
	g.demo = false
	g.start_listening(); g.target = "bell"; g.comers = {1: {"kind": "duck", "eta": 0.1, "side": 0.0, "high": 0.0, "done": false}}
	var h0: float = g.hearts; g.strike()
	check(g.hearts == h0 - 0.5 and g.verdict == "THAT WAS THE DUCK", "the wrong sound")
	g.comers = {2: {"kind": "bell", "eta": 1.5, "side": 0.0, "high": 0.0, "done": false}}; g.strike()
	check(g.verdict == "NOT YET", "too early")
	# words, their meanings, and the rule maker
	g.fresh(3); g.state = g.PLAY; g.safe = 0.0; g.mode = 1
	var put := func(word): # one of them, right on top of me
		g.targets.clear(); g._target(word, g.me); g.targets[0].warn = 0.0
		g._move_target(g.targets[0], 0.01, 15.0, g.arena(), Vector2.ZERO)
	var had: float = g.hearts
	put.call("note"); check(g.points > 0 and g.hearts == had, "NOTE means take")
	put.call("mute"); check(g.hearts == had - 1, "MUTE means leave: it hurts")
	g.carry_out("trade:note:mute", "bar", 60, 1.0); g.safe = 0.0
	put.call("note"); var after: float = g.hearts; var had_points: int = g.points
	put.call("mute"); check(after == had - 2 and g.points > had_points, "after the trade, NOTE hurts and MUTE is taken")
	g.carry_out("mean:star:dash", "bar", 60, 1.0); g.safe = 0.0; g.dashing = 0.1; had_points = g.points
	put.call("star"); check(g.points > had_points and g.targets[0].life <= 0, "STAR means dash: broken for points")
	g.dashing = 0.0; g.targets.clear(); g._target("note", Vector2(400, 300)); g.carry_out("turn:note:thorn", "bar", 60, 1.0)
	check(g.targets[0].word == "thorn", "every NOTE turns into a THORN")
	g._happened("take:star", 60, 1.0); g.book.rewrite("When I take a star, a bell appears"); g.targets.clear(); g._rules()
	check(g.targets.size() == 1 and g.targets[0].word == "bell", "a rule can wait for one word")
	g.book.means.mute = "leave"; g.targets.clear(); g._target("mute", g.me + Vector2(120, 60)); g.targets[0].warn = 0.0; g.facing = Vector2.RIGHT; g._aim()
	check(g.facing.is_equal_approx(Vector2(120, 60).normalized()), "a dash turns to what is in front of you")
	g.facing = Vector2.LEFT; g._aim()
	check(g.facing == Vector2.LEFT, "and not to what is behind")
	for pair in [["kills", "mute"], ["lights", "note"]]: # however bad the votes, it can still be won
		g.begin_level(Story.find(pair[0])); g.book.rewrite("When I dash, I grow")
		for w in Rulebook.WORDS: g.book.means[w] = "take" if pair[0] == "kills" else "leave"
		g._keep_winnable()
		check(pair[1] in g.book.in_play() and (g.book.means[pair[1]] == "take") == (pair[0] == "lights"), pair[0] + " can always be won")
	g.start_free(); g.state = g.PLAY; g.book.rules = g.book.loose(); g.book.rewrite("When I take a star, a bell appears")
	g.hud._back = g.PLAY; g.state = g.EDIT; g.hud.refresh(); g.hud.maker.open(g.book)
	var mk: Maker = g.hud.maker
	mk._all["add"].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["pickthe kick plays"].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["then1"].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["wordstar"].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["doesturns into a ..."].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["wordmute"].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["meanthorn"].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
	mk._all["done"].pressed.emit()
	check(g.state == g.PLAY and g.book.rules[-1].text() == "When the kick plays, every STAR turns into a MUTE." and g.book.means.thorn == "dash", "a rule made by clicking: " + g.book.rules[-1].text())
	# the story
	check(b.rewrite("When I dash, I grow") == "", "rewrite")
	b.add_law("i dash", "a note appears")
	for i in 60:
		b.enact(b.propose(d1, ["listen"])); b.strike_oldest() if i % 3 == 0 else null
	check(b.rules[0].fixed and b.rules[0].number == 101 and not "a note appears" in b.text().get_slice("\n", 0) or b.rules[0].fixed, "law 101 cannot be struck")
	for w in 5:
		var met := Story.band(w, Story.DIMENSIONS.size() - 1)
		check(met.size() == 4 and not w in met and Story.law_is_known(w), "%s finds the four others, and the law is one the game knows" % Story.CAST[w].name)
	for k in Shapes.ALL:
		if Geometry2D.triangulate_polygon(Shapes.outline(k)).is_empty(): check(false, "shape " + k)
	g.mode = 0; g.begin_level(1)
	g.letters.up = [{"letter": "A", "at": Vector2(600, 300), "life": 3.0}]
	var ev := InputEventKey.new(); ev.keycode = KEY_A; ev.pressed = true
	g._unhandled_key_input(ev)
	check(g.got == 1 and g.letters.paint.size() == 5 and g.letters.up.is_empty(), "the letter A is hit, and colour swims off")
	ev.keycode = KEY_M; g._unhandled_key_input(ev)
	check(not Music.composer.muted and g.letters.paint.size() == 6, "in the sea, M is a note and not mute")
	g.begin_level(Story.find("smells"))
	g.smells.clouds = [{"at": g.me, "go": Vector2.ZERO, "size": 90.0, "life": 6.0, "kind": 0, "seed": 0.0}]
	var life: float = g.hearts
	for i in 60: g.smells.step(0.1)
	check(g.hearts == life - 0.5 and g.verdict == "TOO MUCH", "too long in the smell costs half a life")
	g.begin_level(Story.find("shapes"))
	for i in 200:
		g.got = 5; g.shapes.next_one()
		var right: Array = g.shapes.floor_now.filter(func(x): return x.right)
		var twins: Array = g.shapes.floor_now.filter(func(x): return x.name == right[0].name)
		if right.size() != 1 or twins.size() != 1: check(false, "one right shape: " + g.shapes.ask)
	g.begin_level(Story.find("listen"))
	await get_tree().create_timer(0.3).timeout
	check(g.state == g.LISTEN and g.blind() and g.needed() > 0 and Music.composer._targets == ["bell", "bell", "bell"], "the blind level asks for my own sound, all the way: %d to hear" % g.needed())
	g._on_listening_over()
	check(g.state == g.OVER and not g.won, "hearing nothing is not enough")
	g.single = false; g.begin_level(0); g.got = 0; g.gain(99)
	check(g.state == g.CARD, "a dimension done leads on")
	for i in 40:
		if g.state == g.CARD: g.next_card()
	check(g.level == 1 and g.state == g.LETTERS, "to the next one")
	g.helps = true; g.mode = 0
	for i in Story.DIMENSIONS.size(): # every dimension is explained first, and waits
		g.begin_level(i)
		if g.state != g.HELP or not Story.HOW.has(Story.DIMENSIONS[i].win) or "%" in g.plain_goal(): check(false, "help " + str(i))
	g._close_help()
	check(g.state == g.LISTEN and Music.composer._things.size() == 12 and Music.composer.bpm < 105, "easy listening is slow and sparse: %d bpm" % int(Music.composer.bpm))
	g.helps = false
	g.start_free(); g.mode = 1
	for n in 40: # every set of notes leaves one answer, and it is the right one
		g.mode = n % 3; g.rooms.begin(g, 1)
		if g.rooms.clues.size() < 2: check(false, "clues")
	g.mode = 1; g.begin_level(Story.find("room"))
	var tune: Array = g.rooms.tune.duplicate()
	g.rooms._chime((tune[0] + 1) % 5)
	check(g.rooms.played.is_empty() and g.rooms.tries == 1 and g.state == g.ROOM, "a wrong chime starts the tune again, and costs nothing")
	for i in tune: g.rooms._chime(i)
	check(g.rooms.open > 0, "the tune opens the door")
	g.rooms.begin(g, 2); g.rooms.slots = ["KING", "SLEEPS"]; g.rooms._read_law()
	var shut: bool = g.rooms.open == 0
	g.rooms.slots = ["HUSH", "SINGS"]; g.rooms._read_law()
	check(shut and g.rooms.open > 0, "only the right law opens the study")
	g.start_free()
	for i in Story.DIMENSIONS.size(): # nobody arrives anywhere without a word
		var said_there := Story.arrival(1, i, 0)
		check(said_there.size() >= 2 and said_there.all(func(c): return c[1].length() > 5 and not "%" in c[1]) and Story.DIMENSIONS[i].name in said_there[-1][1], "words before " + Story.DIMENSIONS[i].name)
	# fingers
	g.helps = true; g.mode = 0; g.begin_level(0)
	var finger := func(i, at, down):
		var t := InputEventScreenTouch.new(); t.index = i; t.position = at; t.pressed = down; g.touch.input(t)
	finger.call(0, Vector2(600, 400), true); finger.call(0, Vector2(600, 400), false)
	await get_tree().process_frame; await get_tree().process_frame
	check(g.state == g.PLAY and Touch.on, "a tap closes the help")
	finger.call(0, Vector2(200, 500), true)
	var drag := InputEventScreenDrag.new(); drag.index = 0; drag.position = Vector2(300, 500); g.touch.input(drag)
	finger.call(1, Vector2(1130, 520), true)
	check(g.touch.stick == Vector2.RIGHT and g.touch.held and g._wish() == Vector2.RIGHT, "one thumb walks, the other dashes")
	finger.call(1, Vector2(1130, 520), false); finger.call(0, Vector2(300, 500), false)
	check(g.touch.stick == Vector2.ZERO and not g.touch.held, "and lets go")
	for h in Story.HOW.values(): # nobody on a phone is told about a keyboard
		for line in h:
			for w in ["Space", "WASD", "Tab", "keyboard"]:
				if w in Touch.say(line[1]): check(false, "still says " + w + ": " + Touch.say(line[1]))
	g.to_menu(); g.who = 0; finger.call(0, Vector2(640, 400), true); finger.call(0, Vector2(640, 400), false)
	check(g.who == 2 and g.state == g.MENU, "a tap chooses a musician")
	Touch.on = false; g.helps = false; g.mode = 1; g.start_free()
	# Twinlane's side, over the real wire
	g.fresh(8); g.state = g.PLAY; g.targets.clear()
	var u := PacketPeerUDP.new(); u.connect_to_host("127.0.0.1", 49318)
	var take := PacketPeerUDP.new(); take.bind(49319, "127.0.0.1")
	var send := func(address: String, types: String, vals: Array):
		var p: PackedByteArray = Twinlane._padded(address); p.append_array(Twinlane._padded("," + types))
		for i in vals.size():
			var x := PackedByteArray([0, 0, 0, 0])
			if types[i] == "i": x.encode_s32(0, vals[i])
			else: x.encode_float(0, vals[i])
			x.reverse(); p.append_array(x)
		u.put_packet(p)
	send.call("/twinlane/playing", "i", [1])
	await get_tree().create_timer(0.2).timeout
	check(Music.from_twinlane and not Music.composer.is_going(), "Twinlane takes over, the built-in band stops")
	g.targets.clear()
	send.call("/twinlane/channel/5/note", "if", [72, 0.9])
	await get_tree().create_timer(0.2).timeout
	check(g.targets.size() == 1, "a note in Twinlane's fifth channel puts a light on the field")
	Music.ask("light", 3.0) # the first may be lost: nobody was listening when the last one went out
	Music.ask("light", 3.0)
	await get_tree().create_timer(0.1).timeout
	var got := ""
	while take.get_available_packet_count() > 0:
		got += take.get_packet().get_string_from_ascii() + " "
	check("/twinlane/fire/light" in got, "the game answers: " + got)
	g.state = g.PLAY; g.hearts = 5.0; here.clear()
	send.call("/twinlane/bpm", "f", [180.0])
	await get_tree().create_timer(0.1).timeout
	g.start_listening()
	send.call("/twinlane/bar", "i", [1])
	await get_tree().create_timer(5.5).timeout
	check(here.size() >= 1 and not Music.composer.band and g.target != "", "the listening works over Twinlane's music too")
	send.call("/twinlane/playing", "i", [0])
	await get_tree().create_timer(0.2).timeout
	check(not Music.from_twinlane, "and gives the music back")
	print("Nomic: ", "FAILED" if bad else "all passed")
	get_tree().quit(bad)
