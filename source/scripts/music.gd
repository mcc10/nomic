extends Node
# The one place the game hears music from, whoever makes it.
# Twinlane, when it plays; the built-in composer otherwise. The game never needs to know which.
# This file, twinlane.gd and composer.gd are the part to carry into the next game.

signal note(part: String, pitch: int, hard: float) ## part: kick, snare, hat, bass or lead
signal beat(number: int) ## 1 to 4
signal bar(number: int)
signal source_changed
signal called(kind: String, turn: int) ## the listening: strike at this sound
signal coming(id: int, kind: String, beats_left: int) ## a sound a beat nearer; 0 = it is here
signal listening_over

const PARTS := ["kick", "snare", "hat", "bass", "lead"]

var composer := Composer.new()
var from_twinlane := false
var _song := 0
var _want_listen := false
var _only := ""
var _wav := {}
var _hand: AudioStreamPlayer
var phase := 0.0 ## where in the bar, 0 to 1
var level := {} ## part: 1 when it was just struck, then falling
var key := 0 ## 0 = C. From Twinlane it is guessed from the bass
var dice: RandomNumberGenerator:
	get: return composer.dice
var bpm: float:
	get: return Twinlane.bpm if from_twinlane else composer.bpm

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(composer)
	if not Composer.light:
		for k in ["lead", "bell", "drop", "duck", "horn", "knock"]:
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS
			w.mix_rate = Composer.RATE
			var d := PackedByteArray()
			d.resize(composer.sound(k).size() * 2)
			for i in composer.sound(k).size():
				d.encode_s16(i * 2, int(clampf(composer.sound(k)[i], -1, 1) * 32000))
			w.data = d
			_wav[k] = w
		_hand = AudioStreamPlayer.new()
		var many := AudioStreamPolyphonic.new()
		many.polyphony = 24
		_hand.stream = many
		_hand.bus = "Band"
		add_child(_hand)
		_hand.play()
	for p in PARTS:
		level[p] = 0.0
	composer.note.connect(_heard)
	composer.called.connect(func(k, t): called.emit(k, t))
	composer.coming.connect(func(i, k, b): coming.emit(i, k, b))
	composer.listening_over.connect(func():
		if from_twinlane:
			composer.halt()
		listening_over.emit())
	composer.tick.connect(func(s):
		phase = s / 16.0
		if s % 4 == 0:
			beat.emit(s / 4 + 1))
	composer.bar.connect(func(n):
		key = composer.root
		bar.emit(n))
	Twinlane.note.connect(func(c, p, h): if from_twinlane: _heard(part_of(c, p), p, h))
	Twinlane.beat.connect(func(n): if from_twinlane: beat.emit(n))
	Twinlane.bar.connect(func(n):
		if from_twinlane:
			phase = 0.0
			if _want_listen:
				_want_listen = false
				composer.begin_silent(Twinlane.bpm)
				composer.listen(_only)
			bar.emit(n))
	Twinlane.started.connect(_switch.bind(true))
	Twinlane.stopped.connect(_switch.bind(false))

func begin(song: int) -> void:
	_song = song
	composer.begin(song)
	if from_twinlane:
		composer.halt()

## Begins the listening on the next bar, over whichever band is playing.
func listen(only := "") -> void:
	_only = only
	if from_twinlane:
		_want_listen = true
	else:
		composer.listen(only)

func _switch(to_twinlane: bool) -> void:
	from_twinlane = to_twinlane
	_want_listen = false
	if to_twinlane:
		composer.halt()
	else:
		composer.begin(_song)
	source_changed.emit()

func _process(delta: float) -> void:
	phase = minf(phase + delta * bpm / 240.0, 0.999)
	for p in PARTS:
		level[p] *= exp(-delta * 9.0)

func _heard(part: String, pitch: int, hard: float) -> void:
	level[part] = maxf(level[part], hard)
	if from_twinlane and part == "bass" and phase < 0.1:
		key = pitch % 12
	note.emit(part, pitch, hard)

## Which part a Twinlane channel plays: by its name, a drum kit by its General MIDI note, else by its number (1 kick ... 5 lead)
func part_of(channel: int, pitch: int) -> String:
	var n: String = str(Twinlane.names.get(channel, "")).to_lower()
	for p in PARTS:
		if p in n:
			return p
	for w in {"call": "lead", "you": "lead", "yes": "lead", "bell": "lead", "duck": "bass", "no": "snare"}: # Nomic Sound Games, the song made for Twinlane
		if n == w:
			return {"call": "lead", "you": "lead", "yes": "lead", "bell": "lead", "duck": "bass", "no": "snare"}[w]
	if "drum" in n or "kit" in n or "beat" in n:
		if pitch in [35, 36]:
			return "kick"
		return "snare" if pitch in [37, 38, 39, 40] else "hat"
	return PARTS[clampi(channel - 1, 0, 4)]

## A sound right now, from the player's hand. up: steps of the song's own scale, so it always fits.
func play_now(what: String, up := 0, loud := 0.5) -> void:
	if composer.muted:
		return
	var semitones: int = Composer.SCALE[posmod(up, 7)] + 12 * floori(up / 7.0) + (key + 6) % 12 - 6
	if Composer.light:
		composer.one(what, pow(2.0, semitones / 12.0), loud)
		return
	_hand.get_stream_playback().play_stream(_wav[what], 0, linear_to_db(loud), pow(2.0, semitones / 12.0))

## The game speaks back. The built-in composer obeys; Twinlane gets it as an event that code there can wait for.
func ask(what: String, how_much := 1.0) -> void:
	Twinlane.fire(what, how_much)
	match what:
		"faster": composer.bpm = minf(composer.bpm + 2.0, 200.0)
		"slower": composer.bpm = maxf(composer.bpm - 2.0, 80.0)
		"key": composer.root = (composer.root + 7) % 12
		"mutate": composer.mutate()
		"busy": composer.busy = clampf(how_much, 0.0, 1.0)
