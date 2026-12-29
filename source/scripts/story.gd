class_name Story
extends RefCounted
# The story: who they are, where they go, what they must do there, and what is said. Change the words and numbers here.

# Their sound is one of the listening's sounds. Their law is always in force: nobody can strike it.
const CAST := [
	{"name": "Tolla", "sound": "bell", "color": Color("ffc53d"), "law": ["i break anything", "i heal a little"],
		"want": "I had a sound once. I think it made people look up.",
		"found": "I kept time in the dark. Somebody had to.",
		"end": "There. That is what looking up sounds like."},
	{"name": "Quill", "sound": "duck", "color": Color("5ed6a0"), "law": ["i take anything", "i fire a shot"],
		"want": "Mine is surely something noble. A cello. A cathedral.",
		"found": "If you heard something beautiful just now, it was probably mine.",
		"end": "It's a duck.\n\n... It's MY duck."},
	{"name": "Bram", "sound": "horn", "color": Color("ff6b57"), "law": ["the snare plays", "i fire a shot"],
		"want": "I have shouted my whole life. I would like to be heard once.",
		"found": "Sorry, was that loud? I can do louder.",
		"end": "One breath. And everybody moved over."},
	{"name": "Nock", "sound": "knock", "color": Color("b08cff"), "law": ["the kick plays", "the walls open up"],
		"want": "Nobody answers the door any more. I want to know who I was knocking for.",
		"found": "I knocked on every wall in here. You opened one.",
		"end": "It was me. I was on the other side."},
	{"name": "Plim", "sound": "drop", "color": Color("5cc8ff"), "law": ["i dash", "a note appears"],
		"want": "Small sounds go missing first.",
		"found": "I'm little. I fit in the gaps between the beats.",
		"end": "Small. Then rings, and rings, and rings."},
]

# win: what is counted. need: how many, on medium. phrase: bars from vote to vote.
# friend: this is where the next of the others is found.
const DIMENSIONS := [
	{"name": "THE STAVE", "win": "lights", "need": 25, "phrase": 8, "hue": 0.02, "friend": 0, "goal": "Take %d things. The dictionary says which words to take.", "count": "notes",
		"easy": [["the lead plays", "a note appears"], ["the bar starts", "a mute appears"]], "rules": [["the lead plays", "a note appears"], ["the snare plays", "every star runs away"], ["i take a note", "a star appears"], ["the kick plays", "every mute jumps at me"], ["the bar starts", "a mute appears"]],
		"say": "This is the Stave, where music used to be written down. The notes have come loose. Take them. You will only drop them."},
	{"name": "THE ALPHABET SEA", "win": "letters", "need": 30, "phrase": 8, "hue": 0.52, "goal": "Letters come up for air. Hit %d of them on your keyboard before they sink.\n\nEvery key is a note and a colour.", "count": "letters",
		"rules": [], "say": "I took all the words apart and threw them in here. Every letter still hums a little. It is unbearable."},
	{"name": "THE WAITING ROOM", "win": "room", "room": 0, "need": 1, "phrase": 8, "hue": 0.08, "goal": "Find the way out. Take your time.", "count": "doors", "rules": [], "say": "Sit down. Your name will be called. I am the one who calls them."},
	{"name": "THE FALLING CITY", "friend": 1, "win": "bars", "need": 20, "phrase": 8, "hue": 0.6, "goal": "Still be standing after %d bars.", "count": "bars",
		"easy": [["the lead plays", "a note appears"], ["the bar starts", "a ring of sparks bursts"]], "rules": [["the bar starts", "gravity turns"], ["the beat lands", "every mute jumps at me"], ["the snare plays", "a ring of sparks bursts"], ["the lead plays", "a note appears"]],
		"say": "I took the word DOWN out of this city. They have been looking for it ever since. How long can you stand, where nothing does?"},
	{"name": "THE HOUSE OF SHAPES", "win": "shapes", "need": 10, "phrase": 8, "hue": 0.12, "friend": 2, "goal": "Read what the house asks for, and walk into that shape. %d times.", "count": "found",
		"rules": [], "say": "One of these is the one you want. The rest are only shaped like it. The house does not like to be kept waiting."},
	{"name": "THE CLOCKMAKER'S ROOM", "win": "room", "room": 1, "need": 1, "phrase": 8, "hue": 0.55, "goal": "Find the way out. Take your time.", "count": "doors", "rules": [], "say": "He made clocks. I only asked him to make them quieter."},
	{"name": "THE MIRROR MARKET", "win": "kills", "need": 12, "phrase": 4, "hue": 0.84, "goal": "Break %d things. The dictionary says which words to dash through.", "count": "broken", "means": {"mute": "dash"},
		"easy": [["the bar starts", "a mute appears"], ["i break anything", "a note appears"]], "rules": [["the lead plays", "a note appears"], ["the bar starts", "a mute appears"], ["a vote ends", "note and mute trade meanings"], ["the kick plays", "every mute jumps at me"]],
		"say": "Everything here is for sale as its opposite. What you gather will hunt you. What hunts you will shine."},
	{"name": "THE STINK ORCHARD", "win": "smells", "need": 15, "phrase": 8, "hue": 0.3, "goal": "Pick %d flowers, and stay out of the smells.\n\nA dash (Space) blows them away.", "count": "flowers",
		"rules": [], "say": "I took away sound. I took away sight. Nobody ever thinks to guard their nose."},
	{"name": "THE COURT OF RULES", "friend": 3, "win": "carried", "need": 4, "phrase": 4, "hue": 0.42, "goal": "Get %d motions carried. Stand on the AYE side.", "count": "carried",
		"easy": [["the lead plays", "a note appears"], ["the bar starts", "a mute appears"]], "rules": [["the bass plays", "a note appears"], ["a vote ends", "a bell appears"], ["the bar starts", "a mute appears"], ["the kick plays", "the walls close in"]],
		"say": "This is where I write. Every law in every world was signed at this desk. You may vote. You will not like what you vote for."},
	{"name": "THE HUSH'S STUDY", "win": "room", "room": 2, "need": 1, "phrase": 8, "hue": 0.76, "goal": "Find the way out. Take your time.", "count": "doors", "rules": [], "say": "Not in there. That room is private. Please."},
	{"name": "THE BLIND LEVEL", "win": "listen", "need": 0, "phrase": 8, "hue": 0.72, "goal": "Strike only your own sound.", "count": "heard", "rules": [], "say": ""},
]

const MODES := [
	{"name": "EASY", "hearts": 8.0, "pace": 0.5, "need": 0.4, "most": 4, "window": 0.34, "ear": 0.4, "dark": [0.0, 0.25, 0.55], "tempo": 0.66},
	{"name": "MEDIUM", "hearts": 5.0, "pace": 1.0, "need": 1.0, "most": 14, "window": 0.17, "ear": 0.65, "dark": [0.0, 0.75, 1.0], "tempo": 0.9},
	{"name": "HARD", "hearts": 3.0, "pace": 1.3, "need": 1.4, "most": 18, "window": 0.12, "ear": 0.85, "dark": [0.75, 1.0, 1.0], "tempo": 1.0},
]

const NOBODY := -1 # the storyteller
const HUSH := -2

static func friend(who: int, n: int) -> int: # the others, in the order they are found
	return (who + 1 + n) % CAST.size()

static func band(who: int, level: int) -> Array: # who has been found before this dimension
	var out := []
	for i in level:
		if DIMENSIONS[i].has("friend"):
			out.append(friend(who, DIMENSIONS[i].friend))
	return out

static func opening(who: int) -> Array:
	return [
		[NOBODY, "Every musician is born with a spirit sound: the one sound in all the dimensions that is only theirs."],
		[NOBODY, "Then the Hush came through with a pencil, and crossed them out."],
		[who, CAST[who].want],
		[NOBODY, "Lost sounds end up in one place, past the last of the light. Many dimensions lie in between. In each of them the Hush has rewritten the rules.\n\nBut a rule that was rewritten once can be rewritten again."],
	]

static func arrival(who: int, level: int, mode: int) -> Array:
	if DIMENSIONS[level].win == "listen":
		return [
			[friend(who, 3), "We can't walk in there with you. But you will hear us."],
			[HUSH, "No light. No rules. Five sounds in the dark, all of them lost. You will not know your own."],
			[NOBODY, "THE BLIND LEVEL\n\nFour of the sounds are your friends: let them pass. Strike SPACE when your own reaches you. This is it. Listen."],
		]
	return [[HUSH, DIMENSIONS[level].say], [NOBODY, "%s\n\n%s" % [DIMENSIONS[level].name, DIMENSIONS[level].goal.replace("%d", str(need(level, mode)))]]]

static func leaving(who: int, level: int) -> Array:
	if DIMENSIONS[level].win == "room":
		return []
	if not DIMENSIONS[level].has("friend"):
		return [[band(who, level)[-1], "Nobody here. But something heard us. Keep playing."]]
	var f := friend(who, DIMENSIONS[level].friend)
	return [[f, CAST[f].found], [NOBODY, "%s joins the band." % CAST[f].name]]

static func ending(who: int) -> Array:
	return [
		[who, CAST[who].end],
		[HUSH, "That was crossed out. I crossed it out myself."],
		[friend(who, 0), "Then we'll write it again. Louder."],
		[NOBODY, "And the Hush, who had never had a sound of its own, sat down at the back. And listened."],
		[NOBODY, "THE END\n\nThe band plays on. Listen for %s on the first beat of every bar.\nFour others are still waiting for their story." % CAST[who].name],
	]

static func need(level: int, mode: int) -> int:
	return maxi(1, roundi(DIMENSIONS[level].need * MODES[mode].need))

static func law_is_known(who: int) -> bool: # for the test
	return Rulebook.WHEN.has(CAST[who].law[0]) and Rulebook.THEN.has(CAST[who].law[1]) and CAST[who].sound in Composer.THINGS

static func find(win: String) -> int:
	for i in DIMENSIONS.size():
		if DIMENSIONS[i].win == win:
			return i
	return -1

# What is shown before each dimension: a picture, and a few plain words. H shows it again.
const HOW := {
	"lights": [["me", "This is you. Move with the arrow keys or WASD."], ["word", "Everything has a word over it. Read the word."], ["book", "Look the word up in the dictionary, at the bottom of the screen."], ["means", "TAKE: touch it.   LEAVE: stay away.   DASH: hit it with Space."]],
	"letters": [["letter", "A letter comes up. Press that key on your keyboard."], ["ring", "The white ring is how long you have. No hurry."], ["music", "Every key makes a sound and a colour. Try some."]],
	"bars": [["me", "Move with the arrow keys or WASD."], ["spark", "Stay out of the way of the black sparks."], ["music", "Stay standing until the counter at the top is full."]],
	"shapes": [["shape", "Read which shape is asked for. Its picture is beside the words."], ["me", "Walk into that shape. Leave the others alone."]],
	"kills": [["book", "Look in the dictionary: MUTE means DASH here. You want them."], ["space", "Move towards a MUTE and press Space to dash through it."], ["means", "Meanings can change. When the dictionary flashes, read it again."]],
	"smells": [["flower", "Walk into the flowers to pick them."], ["cloud", "Stay out of the smelly clouds. The green bar fills while you are in one."], ["space", "Space blows a cloud away."]],
	"carried": [["vote", "A new rule is asked for. The screen splits in two."], ["me", "Stand on the YES side until the time is up."], ["book", "Keep an eye on the dictionary for what to take and what to leave."]],
	"listen": [["music", "Sounds come at you, louder with each beat."], ["ring", "When a ring meets the big ring, the sound is here."], ["space", "Is it YOUR sound? Press Space. Is it another? Do nothing."]],
	"room": [["me", "Walk left and right. Nothing here can hurt you."], ["space", "Press Space to look at a thing, or to use it."], ["music", "Take all the time you want."]],
	"free": [["word", "Everything has a word over it. The dictionary at the bottom says what to do with it."], ["means", "TAKE: touch it.   LEAVE: stay away.   DASH: hit it with Space."], ["vote", "Now and then a new rule is asked for. Where you stand is your vote."], ["tab", "Press Tab to make rules of your own. You pick words, there is nothing to type."]],
}
