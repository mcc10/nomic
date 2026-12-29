class_name Smells
extends RefCounted
# The Stink Orchard. The bass lets off smells, the melody grows flowers. Pick flowers; stay out of the smells; a dash blows them away.

const MOST := [3, 8, 11] # clouds at once
const NOSE := [5.0, 2.2, 1.5] # seconds in a smell before it is too much
const KINDS := [["OLD CHEESE", 0.15], ["WET DOG", 0.09], ["GYM SOCK", 0.27], ["SWAMP EGG", 0.2], ["FISH TUBA", 0.45]]

var game
var clouds := [] # {at, go, size, life, kind, seed}
var flowers := [] # {at, life, hue}
var nose := 0.0 # 0 fresh, 1 too much
var _rest := 0.0

func begin(g) -> void:
	game = g
	clouds.clear(); flowers.clear()
	nose = 0.0
	_rest = 1.0

func law() -> String:
	return "When a flower grows, I pick it.\nWhen something stinks, I am elsewhere."

func on_note(part: String, pitch: int, hard: float) -> void:
	if part == "bass" and _rest <= 0 and clouds.size() < MOST[game.mode]:
		_rest = [3.0, 0.9, 0.6][game.mode]
		var at := Vector2(420 + 820 * Music.phase, 700)
		if at.distance_to(game.me) < 220:
			at = Vector2(1280, randf_range(120, 600))
		clouds.append({"at": at, "go": (Vector2(randf_range(450, 1150), randf_range(100, 620)) - at).normalized() * randf_range(45, 80) * Story.MODES[game.mode].pace,
			"size": remap(clampf(pitch, 34, 64), 34, 64, 105, 55) * lerpf(0.8, 1.1, hard), "life": 11.0, "kind": randi() % KINDS.size(), "seed": randf() * 9}) # the lower, the bigger
	elif part == "lead" and flowers.size() < 5 and randf() < 0.5:
		var at := Vector2(470 + 740 * Music.phase, 640 - 540 * clampf(inverse_lerp(56, 94, pitch), 0, 1))
		if not flowers.any(func(f): return f.at.distance_to(at) < 80):
			flowers.append({"at": at, "life": 7.0 if game.mode > 0 else 14.0, "hue": randf()})

func step(d: float) -> void:
	_rest -= d
	var deep := 0.0
	for c in clouds:
		c.life -= d
		c.at += c.go * d + Vector2(sin(c.life * 1.3 + c.seed), cos(c.life + c.seed)) * 22 * d
		var off: Vector2 = game.me - c.at
		if game.dashing > 0 and off.length() < c.size + 70: # blown away
			c.go = -off.normalized() * 330
			c.life = minf(c.life, 1.2)
		elif off.length() < c.size * _full(c) * 0.85:
			deep = maxf(deep, 1.0 - 0.5 * off.length() / c.size)
			if nose > 0.5 and game.verdict_life <= 0:
				game._tell(KINDS[c.kind][0] + "!", 0.6)
	clouds = clouds.filter(func(c): return c.life > 0)
	nose = clampf(nose + d * (deep / NOSE[game.mode] if deep > 0 else -0.4), 0, 1)
	if nose >= 1:
		nose = 0.25
		game.mistake("TOO MUCH")
	for f in flowers:
		f.life -= d
		if f.life > 0 and f.at.distance_to(game.me) < 34:
			f.life = 0.0
			nose = maxf(nose - 0.35, 0)
			game._mark(f.at, Color.from_hsv(f.hue, 0.5, 1), 90)
			Music.play_now("bell", int(f.hue * 9), 0.3)
			Music.ask("light", game.got + 1)
			game.gain(1)
			if game.state != game.SMELLS:
				return
	flowers = flowers.filter(func(f): return f.life > 0)

func _full(c: Dictionary) -> float: # they swell up, and thin out
	return clampf((11.0 - c.life) * 1.2, 0.2, 1) * clampf(c.life, 0.3, 1)

func draw(on: CanvasItem, back: Color) -> void:
	on.draw_rect(Rect2(-20, -20, 1320, 760), back)
	for i in 9: # trees, in rows
		var x := i * 160.0
		var lean: float = sin(Time.get_ticks_msec() * 0.001 + i) * 10 * (1 + 3 * Music.level.bass)
		on.draw_line(Vector2(x, 720), Vector2(x + lean, 330), back.darkened(0.18), 26)
		on.draw_circle(Vector2(x + lean, 290), 84 + 10 * Music.level.kick, back.darkened(0.18))
	for f in flowers:
		var s: float = 13 * clampf(((7.0 if game.mode > 0 else 14.0) - f.life) * 3, 0, 1) * (1 + 0.3 * Music.level.lead)
		if f.life < 1.3 and fmod(f.life, 0.24) < 0.1:
			continue
		on.draw_line(f.at, f.at + Vector2(0, 38), game.INK, 5, true)
		for k in 6:
			var p: Vector2 = f.at + Vector2.from_angle(TAU * k / 6 + f.life) * s * 1.15
			on.draw_circle(p, s * 0.8 + 3, game.INK, true, -1, true)
		for k in 6:
			on.draw_circle(f.at + Vector2.from_angle(TAU * k / 6 + f.life) * s * 1.15, s * 0.8, Color.from_hsv(f.hue, 0.45, 1), true, -1, true)
		on.draw_circle(f.at, s * 0.75, Color.WHITE, true, -1, true)

func draw_clouds(on: CanvasItem) -> void: # over the band
	for c in clouds:
		var tone := Color.from_hsv(KINDS[c.kind][1], 0.75, 0.5, 0.42)
		var s: float = c.size * _full(c)
		for k in 7:
			on.draw_circle(c.at + Vector2.from_angle(TAU * k / 7 + c.life * 0.5) * s * 0.55, s * (0.46 + 0.07 * sin(c.life * 3 + k)), tone, true, -1, true)
		for k in 3: # the three wavy lines that have always meant this
			var p := PackedVector2Array()
			for i in 12:
				p.append(c.at + Vector2((k - 1) * s * 0.4 + sin(i * 0.9 + c.life * 5) * 7, s * 0.45 - i * s * 0.09))
			on.draw_polyline(p, game.INK, 5, true)
	# the nose
	on.draw_rect(Rect2(game.me + Vector2(-32, 38), Vector2(64, 10)), game.INK)
	on.draw_rect(Rect2(game.me + Vector2(-30, 40), Vector2(60 * nose, 6)), Color(0.75, 0.95, 0.2))

func bot() -> Vector2:
	var w := Vector2.ZERO
	var near := 1e9
	for f in flowers:
		var d: float = f.at.distance_to(game.me)
		for c in clouds:
			if c.at.distance_to(f.at) < c.size: d += 500
		if d < near:
			near = d
			w = (f.at - game.me).normalized() if d < 1200 else Vector2.ZERO
	for c in clouds:
		var off: Vector2 = game.me - c.at
		if off.length() < c.size + 40:
			w += off.normalized() * 1.6
	return w.limit_length()
