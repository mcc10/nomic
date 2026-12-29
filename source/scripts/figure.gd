class_name Figure
extends RefCounted
# The musicians, drawn like the oldest cartoons: hose arms, white gloves, pie-cut eyes. Except that something is missing or in the wrong place.
# Nothing is a picture. Every line is worked out from the music, each frame.

const INK := Color(0.055, 0.055, 0.07)

## size 1 is about 150 tall, feet at `at`. walk: how far it has walked. mood: 1 happy, 0 calm, -1 hurt.
static func draw(on: CanvasItem, who: int, at: Vector2, size: float, look := Vector2.ZERO, walk := 0.0, mood := 0.0, turn := 0.0) -> void:
	var kick: float = Music.level.kick
	var bass: float = Music.level.bass
	var lead: float = Music.level.lead
	var time := Time.get_ticks_msec() / 1000.0 + who * 1.7
	var c: Color = Story.CAST[who].color
	on.draw_set_transform(at, turn, Vector2(1 + 0.14 * kick, 1 - 0.13 * kick) * size) # the kick squashes them
	var sway := sin(time * 2.6) * 5 + sin(Music.phase * TAU * 2) * 7
	var hip := Vector2(sway * 0.4, -46)
	var neck := Vector2(sway, -84)
	for side in [-1.0, 1.0]: # legs, with a hinge that the walk drives
		var swing := sin(walk * 0.09 + (PI if side > 0 else 0.0))
		var foot := Vector2(side * 13 + swing * 14, -4 - maxf(0, cos(walk * 0.09 + (PI if side > 0 else 0.0))) * 10 * minf(absf(walk), 1))
		_hose(on, hip + Vector2(side * 8, 6), hip.lerp(foot, 0.5) + Vector2(side * (9 + 8 * bass), 0), foot, 6)
		on.draw_circle(foot + Vector2(5 * side, 0), 9, INK)
		on.draw_rect(Rect2(foot + Vector2(5 * side - 9, 0), Vector2(18, 5)), INK)
	_blob(on, (hip + neck) / 2, Vector2(21, 27), c, sway * 0.02)
	for side in [-1.0, 1.0]: # arms: the bass makes them wobble
		var hand := neck + Vector2(side * (44 + 6 * sin(time * 3.1 + side)), 16 - 42 * maxf(mood, lead * 0.8) + 9 * sin(time * 2.2 + side * 2))
		var from := neck + Vector2(side * 17, 14)
		var bow := (from + hand) / 2 + Vector2(side * 6, 20 + 26 * bass * sin(time * 24))
		_hose(on, from, bow, hand, 6)
		_blob(on, hand, Vector2(10, 9), Color.WHITE)
		for f in 3:
			_blob(on, hand + Vector2.from_angle(-PI / 2 + side * (0.2 + f * 0.6)) * 10, Vector2(4.5, 4.5), Color.WHITE)
	_head(on, who, neck + Vector2(sway * 0.3, -6 - 5 * lead), c, look, mood, time, lead)
	on.draw_set_transform(Vector2.ZERO)

static func _head(on: CanvasItem, who: int, n: Vector2, c: Color, look: Vector2, mood: float, time: float, lead: float) -> void:
	match who:
		0: # the bell: an arch with nothing in it. The eyes ride on the rim, the clapper is the mouth
			var p := PackedVector2Array()
			for i in 25:
				p.append(n + Vector2(cos(PI + PI * i / 24) * 34, -22 + sin(PI + PI * i / 24) * 40))
			p.append(n + Vector2(42, 4)); p.append(n + Vector2(24, 4)); p.append(n + Vector2(17, -22))
			for i in 13:
				p.append(n + Vector2(cos(-PI * i / 12) * 17, -22 + sin(-PI * i / 12) * 18))
			p.append(n + Vector2(-24, 4)); p.append(n + Vector2(-42, 4))
			_shape(on, p, c)
			on.draw_polyline(PackedVector2Array([n + Vector2(-42, -4), n + Vector2(-24, -4)]), INK, 3)
			on.draw_polyline(PackedVector2Array([n + Vector2(24, -4), n + Vector2(42, -4)]), INK, 3)
			var swing := sin(time * 5.0) * (5 + 9 * lead)
			on.draw_line(n + Vector2(0, -40), n + Vector2(swing, -8), INK, 3, true)
			_blob(on, n + Vector2(swing, -4), Vector2(8, 8 + 5 * lead), Color.WHITE)
			_eyes(on, n + Vector2(0, -51), 13, 9, look, mood)
		1: # the reed: a bill with no head behind it. One eye has wandered off
			var open := 0.12 + 0.5 * lead
			for jaw in [-1.0, 1.0]:
				var p := PackedVector2Array()
				for i in 17:
					var a := PI * i / 16
					p.append(n + (Vector2(cos(a) * 44, sin(a) * 19 * jaw) + Vector2(6, 0)).rotated(open * jaw * 0.6) + Vector2(0, -24 + 5 * jaw))
				_shape(on, p, c if jaw > 0 else Color.WHITE)
			_eyes(on, n + Vector2(-6, -56 + 3 * sin(time * 2)), 0, 12, look, mood, 1)
			_eyes(on, n + Vector2(40 + 5 * cos(time * 1.3), -62 + 6 * sin(time * 1.3)), 0, 8, look, mood, 1)
		2: # the brass: the neck goes up and flares into a mouth, and the eyes stand outside it
			var w := 30 + 14 * lead
			var p := PackedVector2Array([n + Vector2(-7, 4), n + Vector2(-9, -26), n + Vector2(-w, -58), n + Vector2(w, -58), n + Vector2(9, -26), n + Vector2(7, 4)])
			_shape(on, p, c)
			_blob(on, n + Vector2(0, -58), Vector2(w, 10), Color.WHITE)
			_blob(on, n + Vector2(0, -58), Vector2(w * 0.7, 5.5), INK)
			for side in [-1.0, 1.0]:
				_hose(on, n + Vector2(side * 6, -8), n + Vector2(side * 26, -4), n + Vector2(side * 27, -24), 4)
				_eyes(on, n + Vector2(side * 27, -32), 0, 10, look, mood, 1)
		3: # the door: a square head, ajar, and somebody looks out from inside
			_shape(on, PackedVector2Array([n + Vector2(-32, 2), n + Vector2(-34, -62), n + Vector2(32, -64), n + Vector2(34, 2)]), INK)
			var ajar := 0.35 + 0.35 * sin(time * 0.9) * 0.5 + 0.4 * lead
			_eyes(on, n + Vector2(12, -36), 11, 9, look, mood)
			var edge := lerpf(30, -10, clampf(ajar, 0.25, 1))
			_shape(on, PackedVector2Array([n + Vector2(-32, 2), n + Vector2(-34, -62), n + Vector2(edge - 6, -57), n + Vector2(edge - 6, -3)]), c)
			_blob(on, n + Vector2(edge - 15, -28), Vector2(4, 4), Color.WHITE)
		_: # the drop: it does not touch the body, and leaves rings where the neck should be
			var up := n + Vector2(0, -30 + 6 * sin(time * 2.4) - 9 * lead)
			for i in 2:
				var u := fposmod(time * 0.8 + i * 0.5, 1.0)
				_ring(on, n + Vector2(0, -2), Vector2(8 + 26 * u, 3 + 7 * u), Color(INK, 1 - u))
			var p := PackedVector2Array()
			for i in 33:
				var a := TAU * i / 32 - PI / 2
				var r := 28.0
				p.append(up + Vector2(cos(a) * r * (1 - 0.55 * pow(maxf(0, -sin(a)), 2.0)), sin(a) * r * (1.0 if sin(a) > 0 else 1.55)))
			_shape(on, p, Color.WHITE)
			_blob(on, up + Vector2(0, 15), Vector2(9 + 4 * lead, 2.5 + 7 * lead), c)
			_eyes(on, up + Vector2(0, -3), 10, 9, look, mood)

## Only the eyes: for the dark.
static func eyes_only(on: CanvasItem, at: Vector2, size: float, mood: float) -> void:
	on.draw_set_transform(at, 0, Vector2.ONE * size)
	_eyes(on, Vector2.ZERO, 14, 10, Vector2(sin(Time.get_ticks_msec() * 0.0013), -0.3), mood)
	on.draw_set_transform(Vector2.ZERO)

static func _eyes(on: CanvasItem, at: Vector2, apart: float, r: float, look: Vector2, mood: float, count := 2) -> void:
	var blink := fmod(Time.get_ticks_msec() / 1000.0 + at.x * 0.01, 3.7) < 0.12
	for i in count:
		var e := at + Vector2(apart * (i * 2 - 1) if count == 2 else 0.0, 0)
		if blink:
			on.draw_line(e - Vector2(r, 0), e + Vector2(r, 0), INK, 3, true)
			continue
		if mood < -0.3: # a cross, as they did it then
			_blob(on, e, Vector2(r, r * 1.35), Color.WHITE)
			for k in [-1.0, 1.0]:
				on.draw_line(e + Vector2(-r, -r * k) * 0.55, e + Vector2(r, r * k) * 0.55, INK, 3, true)
			continue
		_blob(on, e, Vector2(r, r * 1.35), Color.WHITE)
		var p := e + look.limit_length() * r * 0.35
		var pie := PackedVector2Array([p]) # a pie with one slice out
		for k in 19:
			pie.append(p + Vector2(cos(-0.2 + (TAU - 0.9) * k / 18), sin(-0.2 + (TAU - 0.9) * k / 18) * 1.3) * r * 0.62)
		on.draw_colored_polygon(pie, INK)

static func hush(on: CanvasItem, at: Vector2, size: float) -> void: # a scribble that somebody forgot to rub out
	var dice := RandomNumberGenerator.new()
	dice.seed = Time.get_ticks_msec() / 110 # drawn anew nine times a second
	on.draw_set_transform(at, 0, Vector2.ONE * size)
	_blob(on, Vector2(0, -80), Vector2(52, 74), INK)
	var p := PackedVector2Array()
	for i in 90:
		var a := i * 2.1 + dice.randf_range(-0.3, 0.3)
		p.append(Vector2(cos(a) * (62 + dice.randf_range(-14, 12)), -80 + sin(a) * (86 + dice.randf_range(-16, 12))))
	on.draw_polyline(p, INK, 3, true)
	for side in [-1.0, 1.0]:
		on.draw_line(Vector2(side * 10, -104), Vector2(side * 34, -108), Color.WHITE, 4, true)
	on.draw_line(Vector2(-12, -66), Vector2(12, -66), Color.WHITE, 3, true)
	on.draw_set_transform(Vector2.ZERO)

static func _hose(on: CanvasItem, a: Vector2, bow: Vector2, b: Vector2, w: float) -> void:
	var p := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		p.append(a.lerp(bow, u).lerp(bow.lerp(b, u), u))
	on.draw_polyline(p, INK, w, true)

static func _oval(at: Vector2, r: Vector2, turn := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 24:
		p.append(at + (Vector2.from_angle(TAU * i / 24) * r).rotated(turn))
	return p

static func _blob(on: CanvasItem, at: Vector2, r: Vector2, c: Color, turn := 0.0) -> void:
	_shape(on, _oval(at, r, turn), c)

static func _ring(on: CanvasItem, at: Vector2, r: Vector2, c: Color) -> void:
	var p := _oval(at, r)
	p.append(p[0])
	on.draw_polyline(p, c, 3, true)

static func _shape(on: CanvasItem, p: PackedVector2Array, c: Color) -> void:
	on.draw_colored_polygon(p, c)
	p.append(p[0])
	on.draw_polyline(p, INK, 4, true)
