class_name Rulebook
extends RefCounted
# The rules of the game. The sentence on the screen IS the rule: each line is read as
#     When <something happens>, <something follows>.
# To teach the game a new sentence, add a line to WHEN or THEN here, and for THEN also a case in game.gd, carry_out().

# WORDS are what the targets carry over their heads. What a word MEANS (take it, leave it, dash it) is in the dictionary, and rules can change that too.
const WORDS := ["note", "star", "bell", "mute", "thorn"]
const MEANINGS := ["take", "leave", "dash"]
const MEANS_FIRST := {"note": "take", "star": "take", "bell": "take", "mute": "leave", "thorn": "leave"}

# How often it happens: 2 = many times a bar, 1 = a few times, 0 = seldom.
static var WHEN := _whens()
# What it does, how often it may happen before it stops being a game (it only limits what the music proposes; you may make anything), and its page in the rule maker.
static var THEN := _thens()

static func _whens() -> Dictionary:
	var d := {
		"the kick plays": ["kick", 1, "The music"], "the snare plays": ["snare", 1, "The music"], "the hat plays": ["hat", 2, "The music"],
		"the bass plays": ["bass", 2, "The music"], "the lead plays": ["lead", 2, "The music"], "the beat lands": ["beat", 1, "The music"], "the bar starts": ["bar", 0, "The music"],
		"i take anything": ["catch", 0, "Me"], "i break anything": ["kill", 0, "Me"], "i get hurt": ["hurt", 0, "Me"], "i dash": ["dash", 0, "Me"], "a vote ends": ["vote", 0, "Me"]}
	for w in WORDS:
		d["i take a " + w] = ["take:" + w, 0, "A word"]
	for w in WORDS:
		d["i break a " + w] = ["break:" + w, 0, "A word"]
	return d

static func _thens() -> Dictionary:
	var d := {
		"i fire a shot": ["shoot", 2, "Me"], "i grow": ["grow", 1, "Me"], "i shrink": ["shrink", 1, "Me"], "i jump somewhere else": ["blink", 0, "Me"],
		"i heal a little": ["heal", 0, "Me"], "i score a point": ["score", 0, "Me"], "i lose a point": ["lose", 0, "Me"], "i have to listen": ["listen", 0, "Me"],
		"a ring of sparks bursts": ["ring", 0, "The world"], "the walls close in": ["close", 1, "The world"], "the walls open up": ["open", 1, "The world"],
		"gravity turns": ["gravity", 0, "The world"], "the colours change": ["colour", 1, "The world"], "the goal moves away": ["goal", 0, "The world"], "the oldest rule is struck": ["strike", 0, "The world"],
		"the tempo rises": ["faster", 0, "The music"], "the tempo falls": ["slower", 0, "The music"], "the key changes": ["key", 0, "The music"], "the rhythm mutates": ["mutate", 0, "The music"]}
	for w in WORDS:
		d["a %s appears" % w] = ["new:" + w, 2 if w == "note" else (1 if w in ["star", "bell"] else 0), "A word"]
		for v in [["jumps at me", "come", 1], ["runs away", "flee", 1], ["stops still", "still", 1], ["grows", "big", 1], ["shrinks", "small", 1], ["vanishes", "gone", 0]]:
			d["every %s %s" % [w, v[0]]] = ["%s:%s" % [v[1], w], v[2], "A word"]
		for m in MEANINGS:
			d["%s now means %s" % [w, m]] = ["mean:%s:%s" % [w, m], 0, "A word"]
		for x in WORDS:
			if x != w:
				d["every %s turns into a %s" % [w, x]] = ["turn:%s:%s" % [w, x], 0, "A word"]
			if WORDS.find(x) > WORDS.find(w):
				d["%s and %s trade meanings" % [w, x]] = ["trade:%s:%s" % [w, x], 0, "A word"]
	return d

## The words as they are shown: the ones from the dictionary in capitals
static func show(phrase: String) -> String:
	var out := []
	for w in phrase.split(" "):
		var last: String = out[-1] if not out.is_empty() else ""
		out.append(w.to_upper() if w in WORDS or w == "i" or (w in MEANINGS and last == "means") else w)
	return " ".join(out)

var means := MEANS_FIRST.duplicate()
var turned := {} # word: 1 just after its meaning changed

func set_meaning(word: String, to: String) -> void:
	if means[word] != to:
		means[word] = to
		turned[word] = 1.0

## The words that this game is about now: those the rules bring in, or that mean something else than they did
func in_play() -> Array:
	return WORDS.filter(func(w): return rules.any(func(r): return w in r.then.split(" ")) or means[w] != MEANS_FIRST[w])

const MOST := 7 ## rules in force at once; one more, and the oldest falls

class Rule:
	var number: int
	var when: String # the words
	var then: String
	var fixed := false # nobody can strike or change it
	var glow := 0.0 # 1 just after it acted
	var cause: String:
		get: return Rulebook.WHEN[when][0]
	var effect: String:
		get: return Rulebook.THEN[then][0]
	func text() -> String:
		return "When %s, %s." % [Rulebook.show(when), Rulebook.show(then)]

var rules: Array[Rule] = []
var next_number := 201

func _init() -> void:
	add("the lead plays", "a note appears")
	add("the kick plays", "every mute jumps at me")
	add("the bar starts", "a mute appears")

func add(when: String, then: String) -> Rule:
	var r := Rule.new()
	r.number = next_number
	next_number += 1
	r.when = when
	r.then = then
	rules.append(r)
	if loose().size() > MOST:
		strike_oldest()
	return r

## A law that stays, whatever is voted. Numbered from 101, as in the first Nomic.
func add_law(when: String, then: String) -> void:
	var r := Rule.new()
	r.number = 101
	r.fixed = true
	r.when = when
	r.then = then
	rules.push_front(r)

func loose() -> Array[Rule]:
	return rules.filter(func(r): return not r.fixed)

func strike_oldest() -> void:
	if not loose().is_empty():
		rules.erase(loose()[0])

func has(when: String, then: String) -> bool:
	return rules.any(func(r): return r.when == when and r.then == then)

## Reads one line. {when, then} if it was understood, else {error}.
static func read(line: String) -> Dictionary:
	var s := line.to_lower().strip_edges()
	var number := RegEx.create_from_string("^\\d+[.:)]?\\s*").search(s)
	if number:
		s = s.substr(number.get_end())
	s = s.replace("colors", "colours").rstrip(".!; ")
	var m := RegEx.create_from_string("^when(?:ever)?\\s+(.+?)(?:\\s*,\\s*then\\s+|\\s*,\\s*|\\s+then\\s+)(.+)$").search(s)
	if m == null:
		return {"error": "write it as: When ..., ..."}
	var a := _nearest(m.get_string(1), WHEN)
	var b := _nearest(m.get_string(2), THEN)
	if a[1] < 0.8:
		return {"error": "\"%s\" is not known. Nearest: \"%s\"" % [m.get_string(1), a[0]]}
	if b[1] < 0.8:
		return {"error": "\"%s\" is not known. Nearest: \"%s\"" % [m.get_string(2), b[0]]}
	return {"when": a[0], "then": b[0]}

static func _nearest(words: String, among: Dictionary) -> Array:
	if among.has(words):
		return [words, 1.0]
	var best := ["", -1.0]
	for k in among:
		var s: float = 1.0 if k == words else words.similarity(k)
		if s > best[1]:
			best = [k, s]
	return best

## The whole text box at once. Returns what is wrong, or "" when the new text is now the law.
func rewrite(text: String) -> String:
	var fresh: Array[Rule] = []
	var n := 0
	for line in text.split("\n"):
		n += 1
		if line.strip_edges() == "":
			continue
		var got := read(line)
		if got.has("error"):
			return "Line %d: %s" % [n, got.error]
		var r := Rule.new()
		r.when = got.when
		r.then = got.then
		for old in loose(): # an unchanged rule keeps its number
			if old.when == r.when and old.then == r.then and not fresh.any(func(f): return f.number == old.number):
				r.number = old.number
				break
		fresh.append(r)
	if fresh.size() > MOST:
		return "%d rules is the most at once; there are %d" % [MOST, fresh.size()]
	for r in fresh:
		if r.number == 0:
			r.number = next_number
			next_number += 1
	rules = rules.filter(func(r): return r.fixed) + fresh
	return ""

func text() -> String:
	return "\n".join(loose().map(func(r): return r.text()))

## A change to vote on: a new rule, a rule rewritten or struck, or a word that means something else. `dice` is the composer's own, so the same song makes the same proposals.
func propose(dice: RandomNumberGenerator, without := [], gentle := false) -> Dictionary:
	var kind := dice.randf()
	var open := loose()
	if open.size() >= 5 and kind < 0.25:
		var r := open[dice.randi() % open.size()]
		return {"kind": "strike", "rule": r, "text": "Strike rule %d." % r.number}
	for _i in 300:
		if kind < 0.5 and not in_play().is_empty() and not gentle and _i < 20:
			var word: String = in_play()[dice.randi() % in_play().size()]
			var to: String = MEANINGS[dice.randi() % 3]
			if to != means[word] and _leaves_some(word, to):
				return {"kind": "mean", "word": word, "to": to, "text": "From now on, %s means %s." % [word.to_upper(), to.to_upper()]}
			continue
		var w: String = WHEN.keys()[dice.randi() % WHEN.size()]
		var pages := ["A word", "A word", "A word", "Me", "The world", "The music"]
		var page: String = pages[dice.randi() % pages.size()]
		var those := THEN.keys().filter(func(k): return THEN[k][2] == page)
		var t: String = those[dice.randi() % those.size()]
		var amend: bool = open.size() >= 3 and kind > 0.7
		var target: Rule = open[dice.randi() % open.size()] if amend else null
		if amend:
			w = target.when
		var id: PackedStringArray = THEN[t][0].split(":")
		if WHEN[w][1] > THEN[t][1] or has(w, t) or THEN[t][0] in without or _circular(w, t) or (gentle and not _is_kind(id)):
			continue
		if id[0] != "new" and id.size() > 1 and not id[1] in in_play(): # nothing about words that nobody has met
			continue
		if id[0] == "mean" and (id[2] == means[id[1]] or not _leaves_some(id[1], id[2])):
			continue
		var asks: PackedStringArray = WHEN[w][0].split(":")
		if asks.size() > 1 and not asks[1] in in_play():
			continue
		if amend:
			return {"kind": "amend", "rule": target, "when": w, "then": t, "text": "Rule %d now ends: %s." % [target.number, show(t)]}
		return {"kind": "add", "when": w, "then": t, "text": "When %s, %s." % [show(w), show(t)]}
	return {}

## There has to be something left to take
func _leaves_some(word: String, to: String) -> bool:
	return to == "take" or rules.any(func(r): return r.effect.begins_with("new:") and r.effect.get_slice(":", 1) != word and means[r.effect.get_slice(":", 1)] == "take")

static func _is_kind(id: PackedStringArray) -> bool: # nothing that makes it harder
	match id[0]:
		"shoot", "open", "grow", "colour", "heal", "score": return true
		"new", "come": return id[1] in ["note", "star", "bell"]
		"flee", "still", "small", "gone": return id[1] in ["mute", "thorn"]
		"mean": return id[2] == "take"
	return false

func enact(p: Dictionary) -> void:
	match p.kind:
		"add": add(p.when, p.then)
		"strike": rules.erase(p.rule)
		"mean": set_meaning(p.word, p.to)
		"amend":
			if p.rule in rules:
				p.rule.then = p.then
				p.rule.glow = 1.0

static func _circular(w: String, t: String) -> bool:
	return [WHEN[w][0], THEN[t][0]] in [["catch", "score"], ["catch", "lose"], ["hurt", "heal"], ["vote", "strike"]]
