class_name Composer
extends AudioStreamPlayer
# The built-in music: a small breakbeat composer and its instruments, all made from numbers.
# It writes a bar at a time, mixes the sound itself, and tells the game about each note at the moment it is heard.
# Everything random comes from one seed, so a seed is a song.

signal note(part: String, pitch: int, hard: float)
signal tick(step: int) ## 0 to 15
signal bar(number: int)
signal called(kind: String, turn: int) ## the listening: this is the sound to wait for
signal coming(id: int, kind: String, beats_left: int) ## a sound a step nearer; 0 = here
signal listening_over

const RATE := 44100
const SCALE := [0, 2, 3, 5, 7, 8, 10] # natural minor
const PULL := [[0, 5, 2, 6], [0, 3, 5, 4], [0, 6, 5, 6], [0, 2, 3, 5]] # chord roots, as steps of the scale

var dice := RandomNumberGenerator.new()
var bpm := 140.0
var root := 0 ## the key: 0 = C
var busy := 0.2 ## 0 to 1: how much happens
var muted := false
var bar_number := 0
var tempo := 1.0 ## the difficulty
var gentle := false ## the listening for beginners: one thing at a time, and only two sounds
var band := true ## false: only the listening sounds, for when Twinlane is the band
const THINGS := ["bell", "duck", "horn", "knock", "drop"]
const TURNS := 3
const TURN_BEATS := 20 # one bar to hear what to wait for, four bars of sounds
const ARRIVE := [[7, 11, 13, 15, 17, 19], [7, 9, 11, 13, 15, 17, 19], [7, 9, 11, 13, 15, 16, 17, 18, 19]]
var listening := false
var to_strike := 0 ## how many of them are the right one
var friends := [] ## sounds that have joined the band
var calm := false: ## the quiet rooms
	set(v):
		calm = v
		if v: bpm = 76.0
var spirit := "" ## the one that was found at the end: the first beat of every bar

var _from := 0 # the tick the listening begins at
var _things := [] # {id, beat, kind, side}
var _targets := []

var _kick := []; var _snare := []; var _hat := []; var _bass := []; var _motif := []
var _chords := []
var _sound := {}
var _voices := []

# Browsers and phones: this mixing is too much work for them, and the sound breaks up. There the same notes are played
# from recordings of the same instruments (sounds/, made by tests/bake.gd), and the machine's own audio does the mixing.
static var light := OS.has_feature("web") or OS.has_feature("mobile") or "--light" in OS.get_cmdline_user_args()
const PLAYERS := 28
const SOFTER := 0.72 # there is no limiter there
var _players: Array[AudioStreamPlayer] = []
var _turn := 0
var _bass_now: AudioStreamPlayer
var _files := {}
var _clock := 0 # microseconds, at the last look
var _going := false
var _queue := [] # [sample, kind, ...] waiting until they are heard
var _made := 0 # samples mixed so far
var _next := 0.0 # sample of the next tick
var _t := 0 # 64 ticks a bar
var _play: AudioStreamGeneratorPlayback
var _size := 0

func _ready() -> void:
	if light:
		_make_players()
		return
	_make_sounds()
	var g := AudioStreamGenerator.new()
	g.mix_rate = RATE
	g.buffer_length = 0.1
	stream = g
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Band")
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.35; hall.wet = 0.1; hall.hipass = 0.3
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, hall)
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, AudioEffectHardLimiter.new())
	bus = "Band"

func begin(song: int) -> void:
	halt()
	dice.seed = song
	bpm = dice.randf_range(128, 152) * tempo
	root = dice.randi() % 12
	busy = 0.2
	_chords = PULL[dice.randi() % PULL.size()]
	for p in ["kick", "snare", "hat", "bass", "motif"]:
		_write(p)
	_voices.clear(); _queue.clear()
	listening = false; band = true
	_start(0.0, 0)

## Only the listening sounds, in time with a song that plays elsewhere. Call it on that song's first beat of a bar.
func begin_silent(at_bpm: float) -> void:
	halt()
	bpm = at_bpm
	band = false
	listening = false
	_voices.clear(); _queue.clear()
	_start(RATE * (60.0 / bpm - (0.0 if light else (stream as AudioStreamGenerator).buffer_length)), 16) # join on the second beat, early by what waits in the buffer

func _start(next: float, tick_now: int) -> void:
	_made = 0; _next = next; _t = tick_now; bar_number = 0
	if light:
		_clock = Time.get_ticks_usec()
		_going = true
		return
	play()
	_play = get_stream_playback()
	_size = _play.get_frames_available()

func _write(part: String) -> void:
	match part:
		"kick":
			_kick = euclid(dice.randi_range(3, 6), 16, 0)
			_kick[0] = true
		"snare":
			_snare = []
			for i in 16:
				_snare.append(1.0 if i == 4 or i == 12 else (0.35 if dice.randf() < 0.16 else 0.0))
		"hat": _hat = euclid([7, 8, 9, 11, 12][dice.randi() % 5], 16, dice.randi() % 4)
		"bass":
			var on := euclid(dice.randi_range(4, 7), 16, dice.randi() % 3)
			_bass = []
			for i in 16:
				_bass.append([0, 0, 0, 4, 7, 2][dice.randi() % 6] if on[i] else -1)
		"motif": # a walk along the scale
			_motif = []
			var at := dice.randi_range(0, 7)
			for i in 16:
				at = clampi(at + dice.randi_range(-2, 2), -2, 11)
				_motif.append(at if i == 0 or dice.randf() < 0.42 else -99)

## Sounds come from far away, a step nearer on each beat, and one kind of them is the one to strike.
## With a sound named, that one stays the one to strike; else it changes every turn.
func listen(only := "") -> void:
	if listening:
		return
	listening = true
	_from = ceili(_t / 64.0) * 64
	_things = []
	_targets = []
	to_strike = 0
	var left := THINGS.duplicate()
	for turn in TURNS:
		var want: String = left.pop_at(0 if turn == 0 and dice.randf() < 0.5 else dice.randi() % left.size())
		if only != "":
			want = only
		_targets.append(want)
		var beats: Array = ARRIVE[turn] if not gentle else [7, 11, 15, 19]
		var sure := [dice.randi() % beats.size(), dice.randi() % beats.size()]
		for i in beats.size():
			var kind := want
			if not i in sure and dice.randf() > 0.3:
				var others := THINGS.filter(func(k): return k != want)
				if gentle: # the one that is least like it
					others = ["knock" if want in ["duck", "horn", "bell"] else "horn"]
				kind = others[dice.randi() % others.size()]
			to_strike += int(kind == want)
			_things.append({"id": _things.size(), "beat": turn * TURN_BEATS + beats[i], "kind": kind, "side": dice.randf_range(-0.9, 0.9)})

func _listen_beat() -> void:
	var beat := (_t - _from) / 16
	if beat < 0:
		return
	if beat >= TURNS * TURN_BEATS:
		_queue.append([_made, "over"])
		listening = false
		return
	var turn := beat / TURN_BEATS
	if beat % TURN_BEATS in [0, 2]:
		_sing(_targets[turn], 1.0, Vector2.ONE * 0.5, "thing")
		if beat % TURN_BEATS == 0:
			_queue.append([_made, "called", _targets[turn], turn])
	for th in _things:
		var far: int = th.beat - beat
		if far >= 0 and far <= 3:
			var side: float = th.side * far / 3.0 # it swings to the middle as it comes
			var g: float = [0.62, 0.3, 0.2, 0.13][far]
			# far away: quieter, duller, and a little higher, as something that rushes at you
			_sing(th.kind + ("" if far == 0 else "_far"), 1.0 + 0.012 * far, Vector2(1 - side, 1 + side) * g, "thing")
			_queue.append([_made, "coming", th.id, th.kind, far])

func mutate() -> void:
	_write(["kick", "snare", "hat", "bass", "motif"][dice.randi() % 5])

## k hits spread as evenly as they go over n steps
static func euclid(k: int, n: int, turn: int) -> Array:
	var out := []
	for i in n:
		out.append(((i + turn) * k) % n < k)
	return out

func pitch(degree: int, octave: int) -> int:
	return 12 * octave + root + SCALE[posmod(degree, 7)] + 12 * floori(degree / 7.0)

func _process(_d: float) -> void:
	if light:
		if _going:
			_keep_time()
		return
	if not playing or _play == null:
		return
	var free := _play.get_frames_available()
	if free > 0:
		_play.push_buffer(_mix(free))
	var heard := _made - (_size - _play.get_frames_available())
	_tell_until(heard)

func _tell_until(heard: int) -> void:
	while not _queue.is_empty() and _queue[0][0] <= heard:
		var e: Array = _queue.pop_front()
		match e[1]:
			"note": note.emit(e[2], e[3], e[4])
			"tick": tick.emit(e[2])
			"called": called.emit(e[2], e[3])
			"coming": coming.emit(e[2], e[3], e[4])
			"over": listening_over.emit()
			"bar":
				bar_number = e[2]
				bar.emit(e[2])

func _mix(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	var at := 0
	while at < n:
		while _next <= _made:
			_compose()
			_next += RATE * 60.0 / bpm / 16.0
		var len := mini(n - at, maxi(1, ceili(_next) - _made))
		for v in _voices:
			var s: PackedFloat32Array = v[0]
			var p: float = v[1]
			var step: float = v[2]
			var g: Vector2 = v[3]
			var last := s.size() - 2
			for i in range(at, at + len):
				var k := int(p)
				if k >= last:
					break
				out[i] += g * lerpf(s[k], s[k + 1], p - k)
				p += step
			v[1] = p
		_voices = _voices.filter(func(v): return v[1] < v[0].size() - 2)
		_made += len
		at += len
	if muted:
		out.fill(Vector2.ZERO)
	return out

func _compose() -> void:
	if listening and _t % 16 == 0:
		_listen_beat()
	if not band:
		_t += 1
		return
	var bar_now := _t / 64
	var step := (_t % 64) / 4
	var part := _t % 4
	var chord: int = _chords[bar_now % 4]
	var fill := bar_now % 4 == 3 and step >= 12 # the last beat of every fourth bar
	if part == 0:
		if step == 0:
			_queue.append([_made, "bar", bar_now])
			if bar_now > 0 and bar_now % 8 == 0:
				mutate()
		_queue.append([_made, "tick", step])
		if _kick[step] and not fill:
			_strike("kick", 36, 1.0 if step == 0 else 0.8)
		if _snare[step] > 0 and not fill:
			_strike("snare", 38, _snare[step])
		if _hat[step]:
			_strike("hat", 42, 0.8 if step % 4 == 2 else 0.45)
		if not listening:
			for i in friends.size():
				if step == (i * 5 + 3) % 16 and (bar_now + i) % 2 == 0:
					_sing(friends[i] + "_far", 1.0, Vector2(0.6 + 0.2 * i, 1.4 - 0.2 * i) * 0.3, "thing")
			if spirit != "" and step == 0:
				_sing(spirit, 1.0, Vector2.ONE * 0.4, "thing")
		if _bass[step] >= 0:
			_strike("bass", pitch(chord + _bass[step], 3), 0.8)
		var up: int = _motif[step]
		if up > -99 and not listening and (step % 2 == 0 or busy > 0.35):
			if bar_now % 4 == 2: # the third bar answers upside down
				up = 7 - up
			_strike("lead", pitch(chord + up, 5), 0.6 + 0.3 * float(step % 4 == 0))
	if fill and (part == 0 or (part == 2 and busy > 0.3) or busy > 0.7):
		_strike("snare", 38 + (step - 12), 0.4 + 0.15 * (step - 12))
	_t += 1

func _sing(what: String, rate: float, gain: Vector2, tag: String) -> void:
	if not light:
		_voices.append([_sound[what], 0.0, rate, gain, tag])
	elif not muted:
		if absf(gain.x - gain.y) > 0.02 and _files.has(what + "_l"): # one for each ear
			one(what + "_l", rate, gain.x)
			one(what + "_r", rate, gain.y)
		else:
			var p := one(what, rate, (gain.x + gain.y) / 2)
			if tag == "bass":
				_bass_now = p

## Plays a recording at once
func one(what: String, rate: float, loud: float) -> AudioStreamPlayer:
	if loud < 0.01:
		return null
	for _i in PLAYERS: # the next free one, or else the one that began first
		_turn = (_turn + 1) % PLAYERS
		if not _players[_turn].playing:
			break
	var p := _players[_turn]
	p.stream = _files[what]
	p.pitch_scale = rate
	p.volume_db = linear_to_db(loud * SOFTER)
	p.play()
	return p

func _make_players() -> void:
	for k in ["kick", "snare", "hat", "bass", "lead"]:
		_files[k] = load("res://sounds/%s.res" % k)
	for k in THINGS:
		for far in ["", "_far"]:
			for ear in ["", "_l", "_r"]:
				_files[k + far + ear] = load("res://sounds/%s%s%s.res" % [k, far, ear])
	for i in PLAYERS:
		var p := AudioStreamPlayer.new()
		if OS.has_feature("web"):
			p.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE # the browser plays it by itself, however busy the game is
		add_child(p)
		_players.append(p)

func _keep_time() -> void:
	var now := Time.get_ticks_usec()
	var gone := mini(now - _clock, 250000) # after a pause it goes on where it was, and does not race to catch up
	_clock = now
	_made += int(gone * RATE / 1000000.0)
	while _next <= _made:
		_compose()
		_next += RATE * 60.0 / bpm / 16.0
	_tell_until(_made)

func halt() -> void:
	_going = false
	stop()

func is_going() -> bool:
	return _going if light else playing

func _strike(part: String, p: int, hard: float) -> void:
	if calm:
		if part == "snare" or (part == "hat" and hard < 0.7):
			return
		hard *= 0.55
	var base: int = {"kick": 36, "snare": 38, "hat": 42, "bass": 36, "lead": 72}[part]
	var gain: float = {"kick": 0.44, "snare": 0.28, "hat": 0.12, "bass": 0.23, "lead": 0.16}[part] * hard * (0.55 if listening else 1.0)
	var pan: float = {"kick": 0.0, "snare": 0.0, "hat": 0.35, "bass": 0.0, "lead": sin(p * 1.7) * 0.4}[part]
	if part == "bass" and light:
		if _bass_now and _bass_now.playing and _bass_now.stream == _files.bass:
			_bass_now.stop()
	elif part == "bass": # one note at a time
		_voices = _voices.filter(func(v): return v[4] != "bass")
	_sing(part, pow(2.0, (p - base) / 12.0), Vector2(1 - pan, 1 + pan) * gain, part)
	_queue.append([_made, "note", part, p, hard])

func _make_sounds() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var turn := [0.0] # in a list, so that it is kept from one sample to the next
	_sound.kick = _render(0.32, func(t):
		turn[0] += (46.0 + 190.0 * exp(-t * 38.0)) / RATE
		return tanh(sin(TAU * turn[0]) * 1.8) * exp(-t * 9.0) + r.randf_range(-0.3, 0.3) * exp(-t * 400.0))
	_sound.snare = _render(0.2, func(t):
		return r.randf_range(-1, 1) * exp(-t * 19.0) * 0.8 + sin(TAU * 188.0 * t) * exp(-t * 28.0) * 0.8)
	var was := [0.0]
	_sound.hat = _render(0.07, func(t):
		var x := r.randf_range(-1, 1)
		var y: float = x - was[0]
		was[0] = x
		return y * exp(-t * 60.0))
	var low := [0.0, 0.0]
	var c2 := 65.406
	_sound.bass = _render(0.42, func(t):
		var x := fposmod(t * c2, 1.0) * 2 - 1 + (fposmod(t * c2 * 1.006, 1.0) * 2 - 1)
		var cut := 0.02 + 0.16 * exp(-t * 11.0)
		low[0] += cut * (x - low[0])
		low[1] += cut * (low[0] - low[1])
		return tanh(low[1] * 1.6) * minf(1.0, (0.42 - t) * 40.0) * exp(-t * 2.0))
	var c5 := 523.25
	_sound.lead = _render(0.55, func(t):
		var bend := sin(TAU * c5 * 2.0 * t) * 1.6 * exp(-t * 9.0)
		return (sin(TAU * c5 * t + bend) + 0.35 * sin(TAU * c5 * 1.004 * t + bend)) * exp(-t * 7.0) * minf(1.0, t * 600.0))

	_sound.bell = _render(1.3, func(t):
		var x := 0.0
		for p in [[0.5, 0.35, 1.6], [1.0, 0.5, 2.2], [1.19, 0.3, 3.0], [2.0, 0.35, 4.0], [2.74, 0.25, 6.0], [4.07, 0.15, 9.0]]:
			x += p[1] * sin(TAU * 830.0 * p[0] * t) * exp(-t * p[2])
		return x * 0.75 * minf(1.0, (1.3 - t) * 10))
	var q := [0.0, 0.0, 0.0, 0.0, 0.0]
	_sound.duck = _render(0.3, func(t): # a reed through two throats, "quack"
		q[0] = fposmod(q[0] + (250.0 - 330.0 * t + 25.0 * sin(t * 160.0)) / RATE, 1.0)
		var x := (1.0 if q[0] < 0.18 else -0.22) + r.randf_range(-0.12, 0.12)
		var a: float = TAU * (1150.0 - 1100.0 * t) / RATE
		q[1] += a * q[2]; q[2] += a * (x - q[1] - 0.16 * q[2])
		var b: float = TAU * 2400.0 / RATE
		q[3] += b * q[4]; q[4] += b * (x - q[3] - 0.2 * q[4])
		return tanh((q[2] * 0.9 + q[4] * 0.6) * 0.8) * minf(1.0, t * 90) * minf(1.0, (0.3 - t) * 14))
	_sound.horn = _render(0.42, func(t):
		var x := 0.0
		for f in [349.0, 440.0]:
			x += (1.0 if fposmod(f * t, 1.0) < 0.35 else -0.5) * 0.35
		return x * minf(1.0, t * 120) * minf(1.0, (0.42 - t) * 16))
	_sound.knock = _render(0.16, func(t):
		return (sin(TAU * 410.0 * t) + 0.6 * sin(TAU * 1130.0 * t)) * exp(-t * 42.0) * 0.8 + r.randf_range(-0.5, 0.5) * exp(-t * 260.0))
	_sound.drop = _render(0.2, func(t):
		return sin(TAU * (520.0 * t + 3800.0 * t * t)) * exp(-t * 15.0) * minf(1.0, t * 300) * 0.9)
	for k in THINGS:
		var dull := PackedFloat32Array()
		var y := 0.0
		for x in _sound[k]:
			y += 0.16 * (x - y)
			dull.append(y)
		_sound[k + "_far"] = dull

func sound(k: String) -> PackedFloat32Array:
	return _sound[k]

func _render(seconds: float, f: Callable) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(seconds * RATE))
	for i in s.size():
		s[i] = f.call(float(i) / RATE)
	return s
