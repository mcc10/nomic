class_name Rooms
extends RefCounted
# The quiet parts: a room, some things in it, and a door. No lives, no clock. Walk, look, listen, think.
# Every puzzle can be solved by eye as well as by ear. After a few wrong tries a friend gives a hint.

const FLOOR := 556.0
const PATIENCE := [1, 2, 4] # wrong tries before a hint
const SPEEDS := ["SLOW", "STEADY", "FAST"]
const CLOCKS := ["RED", "BLUE", "GOLD"]
const TINT := [Color("ff6b57"), Color("5cc8ff"), Color("ffc53d")]

var game
var which := 0
var things := [] # {id, name, x, say}
var x := 120.0
var near = null
var says := ""
var speaker := -1
var shown := 0.0
var open := 0.0 # the door
var tries := 0
# the waiting room
var tune := [] # which chimes, in order
var played := []
var ring := {} # chime: glow
var boxing := 0.0 # the music box is playing
# the clockmaker
var right := [] # speed of each clock
var dials := [1, 1, 1]
var clues := []
# the study
var words := [[], []] # found: who, what
var slots := ["", ""]

func begin(g, n: int) -> void:
	game = g
	which = n
	x = 110; open = 0; tries = 0; near = null
	things.clear(); played.clear(); ring.clear()
	words = [[], []]; slots = ["", ""]; dials = [1, 1, 1]; boxing = 0
	match n:
		0:
			tune.clear()
			for i in [3, 5, 6][game.mode]:
				var c := randi() % 5
				while not tune.is_empty() and tune[-1] == c:
					c = randi() % 5
				tune.append(c)
			things = [{"id": "box", "name": "MUSIC BOX", "x": 250.0}, {"id": "birds", "name": "PAINTING", "x": 430.0, "say": "Birds on wires. The painter has numbered the nights, left to right. The high birds are small, like the high chimes."}]
			for i in 5:
				things.append({"id": "chime%d" % i, "name": "CHIME", "x": 610.0 + i * 95})
			talk(-1, "THE WAITING ROOM. Everyone here is waiting to be called. Nobody has been called for a very long time. There is a music box, and five chimes, and a door with no handle." if game.mode > 0 else "THE WAITING ROOM. Wind the music box: it plays %d notes. Then ring the chimes in the same order. The painting shows it too: a low bird is a long chime, a high bird is a short one." % tune.size())
		1:
			_set_clocks()
			things = []
			for i in 3:
				things.append({"id": "clock%d" % i, "name": CLOCKS[i] + " CLOCK", "x": 480.0 + i * 170})
			for i in clues.size():
				things.append({"id": "note", "name": "NOTE", "x": 190.0 + i * 85, "say": "A note, in careful handwriting: \"%s\"" % clues[i]})
			things.append({"id": "lever", "name": "LEVER", "x": 985.0})
			talk(-1, "THE CLOCKMAKER'S ROOM. Three clocks, and they do not agree. The clockmaker left notes before the Hush took the ticking out of him. No two clocks run at the same speed." if game.mode > 0 else "THE CLOCKMAKER'S ROOM. One clock should be slow, one steady, one fast. Read the notes on the left to find out which. Press Space at a clock to change it. Then pull the lever.")
		2:
			things = [
				{"id": "diary", "name": "DIARY", "x": 220.0, "word": ["HUSH", 0], "say": "\"Day one. I am the Hush. Nobody has asked me to sing. Day two. The same.\" It goes on like that for four hundred pages."},
				{"id": "pencil", "name": "PENCIL", "x": 340.0, "word": ["WRITES", 1], "say": "The pencil. It has no eraser. It has been bitten, all the way down, by someone nervous."},
				{"id": "king", "name": "PORTRAIT", "x": 470.0, "word": ["KING", 0], "say": "A king with his mouth painted over. Underneath: HE WAS LOUD."},
				{"id": "cage", "name": "BIRDCAGE", "x": 600.0, "word": ["SINGS", 1], "say": "An open birdcage. A card says: \"It sings when I am not in the room. I have checked.\""},
				{"id": "mirror", "name": "MIRROR", "x": 725.0, "word": ["SLEEPS", 1], "say": "A mirror under a sheet. You lift a corner. There is a small bed in it, and it has never been slept in."},
				{"id": "slot0", "name": "FIRST WORD", "x": 850.0}, {"id": "slot1", "name": "SECOND WORD", "x": 985.0}]
			talk(-1, "THE HUSH'S STUDY. So this is where it lives. It is very tidy. It is the loneliest room you have ever been in. On the wall is a law with two words missing, and the only door listens to it." if game.mode > 0 else "THE HUSH'S STUDY. The law on the wall has two gaps. Look at everything in the room: you will find words. Put two of them in the gaps, then try the door. What does the Hush wish for?")
	things.append({"id": "door", "name": "DOOR", "x": 1170.0})

func talk(who: int, what: String) -> void:
	speaker = who
	says = Touch.say(what)
	shown = 0

func _set_clocks() -> void:
	var all := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	right = all[randi() % 6]
	while true: # notes that are true, and together leave only one answer
		var picked := []
		for i in 3 if game.mode == 0 else 2:
			var a := randi() % 3
			var b := (a + 1 + randi() % 2) % 3
			var speed := randi() % 3
			picked.append(["not", a, speed] if randf() < 0.5 else ["quicker", a, b])
		var fits := all.filter(func(way): return picked.all(func(k): return _true_of(k, way)))
		if fits.size() == 1 and fits[0] == right:
			clues = picked.map(func(k): return "The %s one is not %s." % [CLOCKS[k[1]].to_lower(), SPEEDS[k[2]].to_lower()] if k[0] == "not" else "The %s one is quicker than the %s one." % [CLOCKS[k[1]].to_lower(), CLOCKS[k[2]].to_lower()])
			return

func _true_of(k: Array, way: Array) -> bool:
	return way[k[1]] != k[2] if k[0] == "not" else way[k[1]] > way[k[2]]

func step(d: float, wish: float) -> void:
	shown += d * 48
	x = clampf(x + wish * 300 * d, 60, 1220)
	game.walk += absf(wish) * 300 * d
	if wish != 0:
		game.facing = Vector2(signf(wish), 0)
	near = null
	for t in things:
		if absf(t.x - x) < 46 and (near == null or absf(t.x - x) < absf(near.x - x)):
			near = t
	for k in ring:
		ring[k] = maxf(ring[k] - d * 2, 0)
	boxing = maxf(boxing - d, 0)
	if open > 0:
		open = minf(open + d * 0.8, 2.2)
		if open >= 2.2:
			game._win()

func use() -> void:
	if shown < says.length():
		shown = 1e6
		return
	if near == null or open > 0:
		return
	var id: String = near.id
	if id == "door":
		if which == 2:
			_read_law()
		else:
			talk(-1, "No handle. It is waiting for something.")
			Music.play_now("knock", 0, 0.4)
	elif id == "box":
		if boxing <= 0:
			boxing = tune.size() * 0.45 + 0.3
			for i in tune.size():
				game.get_tree().create_timer(0.1 + i * 0.45).timeout.connect(func():
					Music.play_now("lead", tune[i] * 2 - 4, 0.45))
			talk(-1, "It still works. %d notes. Then it sighs, and stops." % tune.size())
	elif id.begins_with("chime"):
		_chime(int(id.right(1)))
	elif id.begins_with("clock"):
		var i := int(id.right(1))
		dials[i] = (dials[i] + 1) % 3
		Music.play_now("knock", dials[i] * 4, 0.4)
		talk(-1, "The %s clock now runs %s." % [CLOCKS[i].to_lower(), SPEEDS[dials[i]].to_lower()])
	elif id == "lever":
		if dials == right:
			_solved("The three clocks breathe in, and tick together. Behind the wall, somebody laughs for the first time in years.")
		else:
			_wrong("The lever drops. The clocks argue, and it springs back up.", "Start with the note that says \"quicker\". What can the slower one not be?" if clues.any(func(c): return "quicker" in c) else "Cross out what each clock is not. See what is left.")
	elif id.begins_with("slot"):
		var i := int(id.right(1))
		if words[i].is_empty():
			talk(-1, "A gap where a word used to be. You have not found one that fits here.")
		else:
			slots[i] = words[i][(words[i].find(slots[i]) + 1) % words[i].size()]
			Music.play_now("drop", i * 2, 0.4)
			talk(-1, "You write: %s." % slots[i])
	else:
		talk(-1, near.say)
		Music.play_now("drop", 0, 0.25)
		if near.has("word") and not near.word[0] in words[near.word[1]]:
			words[near.word[1]].append(near.word[0])
			says += "\nYou keep the word %s." % near.word[0]

func _chime(i: int) -> void:
	ring["chime%d" % i] = 1.0
	Music.play_now("bell", i * 2 - 4, 0.5)
	if tune[played.size()] == i:
		played.append(i)
		if played.size() == tune.size():
			_solved("The door has been waiting to hear that. It has no handle because it only ever needed to be asked.")
	else:
		played.clear()
		if tune[0] == i:
			played.append(i)
		_wrong("Somewhere, a chair creaks. Not quite. The tune starts again from the beginning.", "Look at the painting. Each bird is one note. The longest chime is the lowest wire.")

func _read_law() -> void:
	if "" in slots:
		talk(-1, "The door listens. The law has no words in it yet. It waits.")
	elif slots == ["HUSH", "SINGS"]:
		Music.play_now("lead", -7, 0.3)
		_solved("From somewhere behind the wallpaper comes one small, rusty, frightened note. The door opens at once. It has been hoping for this longer than you have.")
	else:
		_wrong("The door considers \"When the %s %s\". It stays shut." % slots.map(func(s): return s.to_lower()), "Read the diary again. What did it want, that nobody ever asked for?")

func _wrong(what: String, hint: String) -> void:
	tries += 1
	Music.play_now("knock", -5, 0.4)
	game.mood = -0.2
	var band := Story.band(game.who, game.level)
	if tries >= PATIENCE[game.mode] and not band.is_empty():
		talk(band[tries % band.size()], hint)
	else:
		talk(-1, what)

func _solved(what: String) -> void:
	talk(-1, what)
	open = 0.01
	game.mood = 1.0
	Music.ask("room", which + 1)
	for i in 5:
		game.get_tree().create_timer(i * 0.12).timeout.connect(Music.play_now.bind("bell", i * 2 - 3, 0.35))

func bot() -> float: # knows the answers, and walks to them
	if open > 0 or shown < says.length() + 30:
		return 0.0
	var go := ""
	match which:
		0: go = "chime%d" % tune[played.size()]
		1:
			go = "lever"
			for i in 3:
				if dials[i] != right[i]: go = "clock%d" % i
		2:
			go = "door"
			if slots[1] != "SINGS": go = "slot1" if "SINGS" in words[1] else "cage"
			if slots[0] != "HUSH": go = "slot0" if "HUSH" in words[0] else "diary"
	for t in things:
		if t.id == go:
			if absf(t.x - x) < 12:
				use()
				return 0.0
			return signf(t.x - x)
	return 0.0

func draw(on: CanvasItem, back: Color) -> void:
	var ink: Color = game.INK
	on.draw_rect(Rect2(-20, -20, 1320, 760), back.darkened(0.35))
	for i in 17: # wallpaper, breathing slowly
		on.draw_rect(Rect2(i * 80 - 10, 0, 34 + 4 * Music.level.bass, FLOOR), back.darkened(0.41))
	on.draw_rect(Rect2(0, FLOOR - 24, 1280, 24), back.darkened(0.6))
	on.draw_rect(Rect2(0, FLOOR, 1280, 200), back.darkened(0.68))
	for t in things:
		var at := Vector2(t.x, FLOOR)
		var lit: bool = near == t
		var line := 6 if lit else 4
		var id: String = t.id
		if id == "door":
			var gap := clampf(open, 0, 1)
			_box(on, Rect2(at.x - 62, 230, 124, FLOOR - 230), Color.WHITE if gap > 0 else ink, line)
			_box(on, Rect2(at.x - 62, 230, 124 * (1 - gap * 0.85), FLOOR - 230), back.lightened(0.25), line)
		elif id == "box":
			_box(on, Rect2(at.x - 46, 470, 92, 62), Color.WHITE, line)
			on.draw_circle(at + Vector2(58, -62), 9, ink)
			on.draw_line(at + Vector2(46, -48), at + Vector2(58, -62).rotated(0), ink, 5)
			if boxing > 0:
				on.draw_circle(at + Vector2(sin(boxing * 9) * 20, -116 - 8 * absf(sin(boxing * 14))), 13, Color.WHITE)
		elif id == "birds":
			_box(on, Rect2(at.x - 78, 220, 156, 130), Color.WHITE, line)
			for w in 5:
				on.draw_line(Vector2(at.x - 70, 240 + w * 23), Vector2(at.x + 70, 240 + w * 23), Color(ink, 0.5), 2)
			for i in tune.size():
				var p := Vector2(at.x - 58 + 116.0 * i / (tune.size() - 1), 332 - tune[i] * 23 - 8)
				var s: float = 9 - tune[i]
				on.draw_circle(p, s, ink, true, -1, true)
				on.draw_line(p, p + Vector2(s + 6, -2), ink, 3)
		elif id.begins_with("chime"):
			var i := int(id.right(1))
			if game.mode == 0 and tries >= 2 and open <= 0 and tune[mini(played.size(), tune.size() - 1)] == i: # this one
				on.draw_circle(Vector2(at.x, 178 + 6 * sin(Time.get_ticks_msec() * 0.006)), 11, Color.WHITE, true, -1, true)
			var long := 210 - i * 32
			var sway: float = sin(ring.get(id, 0.0) * 18) * 12 * ring.get(id, 0.0)
			on.draw_line(Vector2(at.x, 150), Vector2(at.x + sway * 0.3, 210), ink, 3)
			_box(on, Rect2(at.x - 13 + sway, 210, 26, long), Color.WHITE.lerp(back.lightened(0.5), 1 - ring.get(id, 0.0)), line)
		elif id.begins_with("clock"):
			var i := int(id.right(1))
			var beat: float = [0.5, 1.0, 2.0][dials[i]] * (game.bars + Music.phase) * 4
			_box(on, Rect2(at.x - 44, 300, 88, FLOOR - 300), TINT[i], line)
			on.draw_circle(Vector2(at.x, 350), 34, Color.WHITE, true, -1, true)
			on.draw_arc(Vector2(at.x, 350), 34, 0, TAU, 40, ink, 4, true)
			on.draw_line(Vector2(at.x, 350), Vector2(at.x, 350) + Vector2.from_angle(floorf(beat) * TAU / 12 - PI / 2) * 26, ink, 5, true)
			var bob := Vector2(at.x + sin(beat * PI) * 22, 480)
			on.draw_line(Vector2(at.x, 396), bob, ink, 4, true)
			on.draw_circle(bob, 12, ink, true, -1, true)
			game._say(SPEEDS[dials[i]], Vector2(at.x, 285), 24, Color.WHITE)
		elif id == "lever":
			_box(on, Rect2(at.x - 24, 440, 48, 90), Color.WHITE, line)
			var tip := Vector2(at.x + 34, 400 + 100 * clampf(open, 0, 1))
			on.draw_line(Vector2(at.x, 480), tip, ink, 9, true)
			on.draw_circle(tip, 14, TINT[0], true, -1, true)
		elif id.begins_with("slot"):
			var i := int(id.right(1))
			_box(on, Rect2(at.x - 62, 330, 124, 48), Color.WHITE, line)
			game._say(slots[i] if slots[i] != "" else "?", Vector2(at.x, 364), 27, ink)
			if i == 0:
				_box(on, Rect2(at.x - 74, 236, 284, 170), ink, 1)
				_box(on, Rect2(at.x - 62, 330, 124, 48), Color.WHITE, line)
				game._say(slots[0] if slots[0] != "" else "?", Vector2(at.x, 364), 27, ink)
				game._say("LAW 1: When the", Vector2(at.x + 68, 300), 27, Color.WHITE)
				game._say("... the door opens.", Vector2(at.x + 68, 396), 20, Color.WHITE)
		else: # paper, and things on tables
			var tall := 60.0
			if id == "note":
				_box(on, Rect2(at.x - 26, 330, 52, 64), Color.WHITE, line)
				for k in 4:
					on.draw_line(Vector2(at.x - 17, 344 + k * 12), Vector2(at.x + 17 - k * 3, 344 + k * 12), ink, 3)
				continue
			if id in ["king", "mirror"]:
				_box(on, Rect2(at.x - 44, 240, 88, 130), Color.WHITE if id == "king" else back.lightened(0.55), line)
				if id == "king":
					on.draw_circle(Vector2(at.x, 310), 26, ink, true, -1, true)
					on.draw_colored_polygon(PackedVector2Array([Vector2(at.x - 26, 292), Vector2(at.x - 26, 258), Vector2(at.x - 12, 274), Vector2(at.x, 254), Vector2(at.x + 12, 274), Vector2(at.x + 26, 258), Vector2(at.x + 26, 292)]), TINT[2])
					on.draw_rect(Rect2(at.x - 18, 316, 36, 9), Color.WHITE)
				else:
					on.draw_colored_polygon(PackedVector2Array([Vector2(at.x - 44, 240), Vector2(at.x + 44, 240), Vector2(at.x + 44, 350), Vector2(at.x + 4, 330), Vector2(at.x - 44, 362)]), Color(1, 1, 1, 0.9))
				continue
			_box(on, Rect2(at.x - 42, FLOOR - tall, 84, 9), ink, 1)
			on.draw_line(at + Vector2(0, -tall), at, ink, 8)
			match id:
				"diary": _box(on, Rect2(at.x - 26, FLOOR - tall - 16, 52, 16), TINT[0], line)
				"pencil":
					on.draw_line(at + Vector2(-24, -tall - 8), at + Vector2(16, -tall - 8), TINT[2], 9)
					on.draw_line(at + Vector2(16, -tall - 8), at + Vector2(27, -tall - 8), ink, 5)
				"cage":
					on.draw_arc(at + Vector2(0, -tall - 34), 32, PI, TAU, 24, ink, line, true)
					for k in 5:
						on.draw_line(at + Vector2(-32 + k * 16, -tall - 36 - 22 * sin(PI * k / 4.0)), at + Vector2(-32 + k * 16, -tall), ink, 4)
	Figure.draw(on, game.who, Vector2(x, FLOOR + 14), 1.0, game.facing + Vector2(0, -0.3), game.walk, game.mood)
	if near and open <= 0:
		var w: float = game.font.get_string_size(near.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		on.draw_rect(Rect2(x - w / 2 - 10, 180 if which == 2 else 384, w + 20, 30), Color.WHITE)
		game._say(near.name, Vector2(x, 202 if which == 2 else 406), 20, ink)
	on.draw_rect(Rect2(60, 582, 1160, 122), ink)
	var top := 616.0
	if speaker >= 0:
		game._write(Story.CAST[speaker].name.to_upper(), Vector2(84, 612), 20, Story.CAST[speaker].color)
		top = 640
	game._write(says.left(int(shown)), Vector2(84, top), 23, Color.WHITE, 1110)
	game._say(Touch.say("Left and right: walk     Space: look, use, or hurry the words"), Vector2(640, 718), 14, Color(1, 1, 1, 0.6))
	if which == 0:
		for i in tune.size():
			on.draw_circle(Vector2(at_dot(i), 116), 9, Color.WHITE if i < played.size() else ink, true, -1, true)

func at_dot(i: int) -> float:
	return 800 + (i - (tune.size() - 1) / 2.0) * 30

func _box(on: CanvasItem, r: Rect2, c: Color, line: int) -> void:
	on.draw_rect(r, c)
	on.draw_rect(r, game.INK, false, line)
