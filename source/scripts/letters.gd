class_name Letters
extends RefCounted
# The Alphabet Sea. The melody brings letters up; each key is a note and a colour that swims away over the screen.

const SETS := ["ASDFJKL", "ASDFGHJKLERTUIOWNM", "ABCDEFGHIJKLMNOPQRSTUVWXYZ"] # easy, medium, hard
const STAY := [10.0, 4.0, 2.7] # seconds before one sinks
const VOICE := ["lead", "bell", "drop"]

var game
var up := [] # {letter, at, life}
var paint := [] # {letter, at, go, life, turn, color}
var row := 0 # hits in a row
var _rest := 0.0

func begin(g) -> void:
	game = g
	up.clear(); paint.clear()
	row = 0
	_rest = 1.5

func law() -> String:
	return "When a letter comes up, I hit it.\nIn a row: %d" % row

static func color_of(letter: String) -> Color:
	return Color.from_hsv((letter.unicode_at(0) - 65) / 26.0, 0.62, 1.0)

func on_note(part: String, pitch: int) -> void:
	if not part in ["lead", "bass"] or _rest > 0 or up.size() >= [1, 4, 7][game.mode]:
		return
	var from: String = SETS[game.mode]
	var letter := from[(pitch + randi() % 5) % from.length()]
	if up.any(func(u): return u.letter == letter):
		return
	var at := Vector2(500 + 700 * Music.phase, 600 - 470 * clampf(inverse_lerp(56, 94, pitch) if part == "lead" else 0.1, 0, 1))
	for u in up:
		if u.at.distance_to(at) < 120:
			at.y = 130 + fposmod(at.y + 150 - 130, 470)
	up.append({"letter": letter, "at": at, "life": STAY[game.mode]})
	_rest = [1.0, 0.5, 0.28][game.mode]

func step(d: float) -> void:
	_rest -= d
	for u in up:
		u.life -= d
		u.at.y += sin(Time.get_ticks_msec() * 0.002 + u.at.x) * 14 * d
	if up.any(func(u): return u.life <= 0):
		up = up.filter(func(u): return u.life > 0)
		row = 0
		game.mistake("SUNK")
	for p in paint:
		p.life -= d * 0.28
		p.go = p.go.rotated(sin(p.life * 9 + p.turn) * d * 2.5) # they swim
		p.at += p.go * d * (0.5 + 2.0 * Music.level.kick + Music.level.bass)
		if p.at.x < 0 or p.at.x > 1280: p.go.x = -p.go.x
		if p.at.y < 0 or p.at.y > 720: p.go.y = -p.go.y
		p.at = p.at.clamp(Vector2.ZERO, Vector2(1280, 720))
	paint = paint.filter(func(p): return p.life > 0)

func key(letter: String) -> void:
	var n := letter.unicode_at(0) - 65
	Music.play_now(VOICE[n % 3], n % 14 - 5, 0.45)
	Music.ask("letter", n + 1)
	var hit = null
	for u in up:
		if u.letter == letter:
			hit = u
	var at: Vector2 = hit.at if hit else Vector2(randf_range(450, 1230), randf_range(80, 640))
	for i in 5 if hit else 1:
		paint.append({"letter": letter, "at": at, "go": Vector2.from_angle(TAU * i / 5 + randf()) * randf_range(120, 320), "life": 1.0 if hit else 0.5, "turn": randf() * TAU, "color": color_of(letter)})
	while paint.size() > 90:
		paint.pop_front()
	if hit:
		up.erase(hit)
		row += 1
		game.gain(1)
	elif game.mode > 0: # on easy, playing around is free
		row = 0
		game.hearts -= 0.1 * game.mode
		game.check_life()
	game.hud.refresh()

func draw(on: CanvasItem, back: Color) -> void:
	on.draw_rect(Rect2(-20, -20, 1320, 760), back.darkened(0.62))
	for i in 9: # the sea: each line is moved by its own instrument
		var p := PackedVector2Array()
		var part: String = Music.PARTS[i % 5]
		for k in 41:
			p.append(Vector2(k * 32, 90 + i * 76 + sin(k * 0.5 + Time.get_ticks_msec() * 0.0012 * (1 + i % 3)) * (8 + 40 * Music.level[part])))
		on.draw_polyline(p, back.darkened(0.3), 3, true)
	for p in paint:
		var c := Color(p.color, p.life * 0.85)
		var s: float = 26 + 70 * (1 - p.life)
		on.draw_line(p.at, p.at - p.go * 0.35, Color(c, c.a * 0.5), s * 0.5, true)
		on.draw_circle(p.at, s * 0.62, c, true, -1, true)
		game._say(p.letter, p.at + Vector2(0, s * 0.33), int(s), Color(game.INK, p.life))
	for u in up:
		var whole: float = u.life / STAY[game.mode]
		var s: float = 46.0 + 8 * Music.level.lead
		on.draw_circle(u.at, s + 6, game.INK, true, -1, true)
		on.draw_circle(u.at, s, color_of(u.letter) if whole > 0.3 or fmod(u.life, 0.2) > 0.1 else Color.WHITE, true, -1, true)
		on.draw_arc(u.at, s + 14, -PI / 2, -PI / 2 + TAU * whole, 48, Color.WHITE, 6, true)
		game._say(u.letter, u.at + Vector2(0, 24), 68, game.INK)

func bot() -> void:
	if not up.is_empty() and up[0].life < STAY[game.mode] * 0.75:
		key(up[0].letter)
