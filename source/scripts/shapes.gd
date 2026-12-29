class_name Shapes
extends RefCounted
# The House of Shapes: find the one that is asked for, by its name, by its number of sides, or because it is not like the others.

const SIDES := {"TRIANGLE": 3, "SQUARE": 4, "PENTAGON": 5, "HEXAGON": 6, "OCTAGON": 8} # what "sides" may ask for
const ALL := ["CIRCLE", "TRIANGLE", "SQUARE", "PENTAGON", "HEXAGON", "OCTAGON", "STAR", "HEART", "CRESCENT", "CROSS", "DIAMOND", "RECTANGLE"]
const COUNT := [3, 5, 7] # on the floor
const BARS := [8.0, 4.0, 3.0] # to find it

var game
var floor_now := [] # {name, at, go, turn, spin, size, hue, right}
var ask := ""
var left := 1.0 # seconds
var whole := 1.0
var _last := ""

func begin(g) -> void:
	game = g
	next_one()

func law() -> String:
	return ask + "\nWalk into it."

func next_one() -> void:
	var kind := randi() % 3
	if game.mode == 0 and kind == 2:
		kind = 1
	if game.progress() < 2:
		kind = 0 # by name first
	floor_now.clear()
	var names := []
	var right := ""
	var n: int = COUNT[game.mode]
	match kind:
		0:
			var from := ALL.filter(func(x): return x != _last)
			from.shuffle()
			names = from.slice(0, n)
			right = names[0]
			ask = "When I see the %s, I take it." % right
		1:
			right = SIDES.keys()[randi() % SIDES.size()]
			var others := ALL.filter(func(x): return x != right and not (right == "SQUARE" and x in ["DIAMOND", "RECTANGLE"])) # those have four too
			others.shuffle()
			names = [right] + others.slice(0, n - 1)
			ask = "When I see %d sides, I take it." % SIDES[right]
		2:
			var two := ALL.duplicate()
			two.shuffle()
			right = two[0]
			names = [right]
			for i in maxi(n - 1, 3):
				names.append(two[1])
			ask = "When one is not like the others, I take it."
	_last = right
	var spots := []
	for y in 3:
		for x in 4:
			spots.append(Vector2(560 + x * 195, 130 + y * 225) + Vector2(randf_range(-25, 25), randf_range(-25, 25)))
	spots = spots.filter(func(s): return s.distance_to(game.me) > 150)
	spots.shuffle()
	for i in names.size():
		floor_now.append({"name": names[i], "at": spots[i], "go": Vector2.from_angle(randf() * TAU) * 22 * game.mode, "turn": randf_range(-0.4, 0.4), "spin": randf_range(-0.5, 0.5) * game.mode, "size": randf_range(44, 60), "hue": randf(), "right": i == 0})
	whole = BARS[game.mode] * 240.0 / Music.bpm + 1.0
	left = whole
	game.hud.refresh()

func step(d: float) -> void:
	left -= d
	if left <= 0:
		game.mistake("TOO SLOW")
		if game.state == game.SHAPES:
			next_one()
		return
	for s in floor_now:
		s.at += s.go * d
		if s.at.x < 480 or s.at.x > 1200: s.go.x = -s.go.x
		if s.at.y < 90 or s.at.y > 640: s.go.y = -s.go.y
		s.at = s.at.clamp(Vector2(480, 90), Vector2(1200, 640))
		s.turn += s.spin * d
	for s in floor_now:
		if s.at.distance_to(game.me) < s.size * 0.8 + 12:
			if s.right:
				var n: int = SIDES.get(s.name, 3)
				for i in n: # as many notes as it has sides
					game.get_tree().create_timer(i * 0.07).timeout.connect(Music.play_now.bind("bell", i * 2 - 3, 0.35))
				Music.ask("shape", n)
				game._mark(s.at, Color.from_hsv(s.hue, 0.6, 1), 240)
				game._tell(s.name, 0.8)
				game.gain(1)
				if game.state == game.SHAPES:
					next_one()
			else:
				floor_now.erase(s)
				game.mistake("THAT WAS A " + s.name if s.name[0] != "O" else "THAT WAS AN " + s.name)
			return

static func outline(kind: String) -> PackedVector2Array: # about 1 across from the middle
	var p := PackedVector2Array()
	match kind:
		"SQUARE": return PackedVector2Array([Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)])
		"RECTANGLE": return PackedVector2Array([Vector2(-1.1, -0.5), Vector2(1.1, -0.5), Vector2(1.1, 0.5), Vector2(-1.1, 0.5)])
		"DIAMOND": return PackedVector2Array([Vector2(0, -1.15), Vector2(0.65, 0), Vector2(0, 1.15), Vector2(-0.65, 0)])
		"CROSS":
			var a := 0.34
			return PackedVector2Array([Vector2(-a, -1), Vector2(a, -1), Vector2(a, -a), Vector2(1, -a), Vector2(1, a), Vector2(a, a), Vector2(a, 1), Vector2(-a, 1), Vector2(-a, a), Vector2(-1, a), Vector2(-1, -a), Vector2(-a, -a)])
		"STAR":
			for i in 10:
				p.append(Vector2.from_angle(-PI / 2 + TAU * i / 10) * (1.1 if i % 2 == 0 else 0.47))
		"HEART":
			for i in 40:
				var t := TAU * (i + 0.5) / 40
				p.append(Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) / 16.0)
		"CRESCENT":
			for i in 25:
				p.append(Vector2.from_angle(PI * 0.3 + PI * 1.4 * i / 24))
			var a := p[24]
			var b := p[0]
			for i in range(1, 16): # the bite comes back through the inside
				var u := i / 16.0
				p.append(a.lerp(b, u) + Vector2(-0.95 * sin(PI * u), 0))
		_:
			var n: int = SIDES.get(kind, 48)
			for i in n:
				p.append(Vector2.from_angle(-PI / 2 + TAU * i / n + (PI / n if n % 2 == 0 and n < 20 else 0.0)))
	return p

func draw(on: CanvasItem, back: Color) -> void:
	on.draw_rect(Rect2(-20, -20, 1320, 760), back.darkened(0.25))
	for i in 12: # rooms within rooms
		var r := Rect2(Vector2(820, 365) - Vector2(860, 480) * (i + 1 - fposmod(game.fly * 0.3, 1.0)) / 9.0, Vector2(1720, 960) * (i + 1 - fposmod(game.fly * 0.3, 1.0)) / 9.0)
		on.draw_rect(r, back.darkened(0.36), false, 3 + 12 * Music.level.kick)
	if game.mode == 0: # the picture of it, beside the words
		for s in floor_now:
			if s.right:
				var q := outline(s.name)
				for i in q.size():
					q[i] = Vector2(560, 110) + q[i] * 34
				on.draw_rect(Rect2(506, 56, 108, 108), Color.WHITE)
				on.draw_colored_polygon(q, game.INK)
	for s in floor_now:
		var p := outline(s.name)
		var beat: float = 1 + 0.12 * Music.level.snare
		for i in p.size():
			p[i] = s.at + p[i].rotated(s.turn + 0.08 * sin(Time.get_ticks_msec() * 0.004 + s.hue * 9) * (1 + 2 * Music.level.bass)) * s.size * beat
		on.draw_colored_polygon(p, Color.from_hsv(s.hue, 0.5, 1))
		p.append(p[0])
		on.draw_polyline(p, game.INK, 7, true)

func bot() -> Vector2:
	var w := Vector2.ZERO
	for s in floor_now:
		var d: Vector2 = s.at - game.me
		if s.right:
			w += d.normalized()
		elif d.length() < 120:
			w += (-d.normalized() + d.normalized().orthogonal() * 0.6) * (150 - d.length()) / 40
	return w.limit_length()
