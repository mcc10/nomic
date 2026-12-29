class_name Touch
extends RefCounted
# Phones and tablets: a stick under the left thumb, one big button under the right, and small ones for the rest.
# Every button is a key of the keyboard version, so the game itself never has to know.

static var on := false ## a finger has touched the screen

const REACH := 80.0
const BIG := Vector2(1130, 520) # the middle of the action button
const WORDS := [ # what the keyboard version says, and what a finger does instead
	["Move with the arrow keys or WASD.", "Slide your left thumb to move."],
	["Move: WASD or arrows     Blow it away: Space     Esc: menu", "Slide your left thumb to move. BLOW clears a cloud."],
	["Move: WASD or arrows     Esc: menu", "Slide your left thumb to move."],
	["Hit %d of them on your keyboard before they sink", "Tap %d of them before they sink"],
	["Every key is a note", "Every letter is a note"],
	["Press that key on your keyboard.", "Tap it."],
	["Every key makes a sound and a colour. Try some.", "Every letter makes a sound and a colour."],
	["Every key sings, even one that nobody asked for.     Esc: menu", "Tap the letters."],
	["DASH: hit it with Space.", "DASH: hit it with the DASH button."],
	["press Space to dash through it.", "press DASH to go through it."],
	["Space blows a cloud away.", "BLOW clears a cloud away."],
	["A dash (Space) blows them away.", "The BLOW button clears them away."],
	["Is it YOUR sound? Press Space.", "Is it YOUR sound? Tap the screen."],
	["Press Space to look at a thing, or to use it.", "Press USE to look at a thing, or to use it."],
	["Press Space at a clock", "Press USE at a clock"],
	["Press Tab to make rules of your own.", "Press RULES to make rules of your own."],
	["strike: SPACE.", "TAP."], ["Strike SPACE when your own reaches you.", "TAP the screen when your own reaches you."],
	["Left and right: walk     Space: look, use, or hurry the words", ""],
	["Tab: make your own rules     H: how to play     Esc: menu", "RULES: make your own"],
	["     H: how to play     Esc: menu", ""], ["   (Tab)", ""], ["   (Esc)", ""],
	["SPACE WHEN YOU ARE READY", "TAP WHEN YOU ARE READY"], ["Press any arrow to hear it.", "HEAR IT plays it."],
	["\nEnter: again     Esc: menu", ""], ["\nEnter: try again     Esc: menu", ""],
]

var game
var stick := Vector2.ZERO
var held := false # the big button
var _thumb := -1 # which finger is on the stick
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _press := -1

static func say(words: String) -> String:
	if on:
		for w in WORDS:
			words = words.replace(w[0], w[1])
	return words

func action() -> String:
	match game.state:
		game.PLAY: return "DASH"
		game.SMELLS: return "BLOW"
		game.ROOM: return "USE"
	return ""

func small() -> Array: # [rect, word, key], from the right
	var out := []
	var row := []
	match game.state:
		game.PLAY: row = [["MENU", KEY_ESCAPE], ["HELP", KEY_H], ["RULES", KEY_TAB]]
		game.SHAPES, game.SMELLS, game.ROOM: row = [["MENU", KEY_ESCAPE], ["HELP", KEY_H]]
		game.LISTEN, game.LETTERS, game.CARD, game.HELP: row = [["MENU", KEY_ESCAPE]]
	for i in row.size():
		out.append([Rect2(1160 - i * 104, 30, 94, 54), row[i][0], row[i][1]])
	if game.state == game.HELP and game.blind():
		out.append([Rect2(540, 600, 200, 50), "HEAR IT", KEY_UP])
	return out

## The buttons that a mouse can press too
func plates() -> Array:
	if game.state == game.OVER:
		return [[Rect2(410, 492, 220, 64), "AGAIN", KEY_ENTER], [Rect2(650, 492, 220, 64), "MENU", KEY_ESCAPE]]
	return []

func key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	var up: InputEventKey = e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)

func input(e: InputEvent) -> bool:
	if game.state == game.EDIT:
		return false
	if e is InputEventScreenTouch:
		if not on:
			on = true
			game.hud.refresh()
		if e.pressed:
			return _down(e.index, e.position)
		if e.index == _thumb:
			_thumb = -1
			stick = Vector2.ZERO
		if e.index == _press:
			_press = -1
			held = false
	elif e is InputEventScreenDrag and e.index == _thumb:
		_at = e.position
		stick = ((_at - _from) / REACH).limit_length()
		if stick.length() < 0.18:
			stick = Vector2.ZERO
		elif _from.distance_to(_at) > REACH: # it comes along with the thumb
			_from = _at - (_at - _from).limit_length(REACH)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		return _tap(e.position)
	return false

func _down(finger: int, at: Vector2) -> bool:
	for b in small():
		if b[0].grow(8).has_point(at):
			key(b[2])
			return true
	if _tap(at):
		return true
	if action() != "" and at.x > 700:
		if game.state == game.ROOM:
			key(KEY_SPACE)
		else:
			held = true
			_press = finger
		return true
	if game.state in [game.PLAY, game.SHAPES, game.SMELLS, game.ROOM] and _thumb < 0:
		_thumb = finger
		_from = at
		_at = at
		return true
	return false

func _tap(at: Vector2) -> bool: # a finger or a mouse
	for b in plates():
		if b[0].has_point(at):
			key(b[2])
			return true
	match game.state:
		game.CARD, game.HELP, game.LISTEN:
			key(KEY_SPACE)
			return true
		game.LETTERS:
			for u in game.letters.up:
				if u.at.distance_to(at) < 78:
					game.letters.key(u.letter)
					return true
		game.MENU: return game.menu_tap(at)
	return false

func draw(to: CanvasItem) -> void:
	for b in plates():
		_plate(to, b, 28)
	if not on or game.state == game.EDIT:
		return
	for b in small():
		_plate(to, b, 19)
	if action() != "":
		to.draw_circle(BIG, 82 if held else 76, Color(0.05, 0.05, 0.07, 0.75), true, -1, true)
		to.draw_arc(BIG, 76, 0, TAU, 60, Color.WHITE, 5, true)
		_word(to, action(), BIG + Vector2(0, 11), 32, Color.WHITE)
	if _thumb >= 0:
		to.draw_circle(_from, REACH, Color(1, 1, 1, 0.16), true, -1, true)
		to.draw_circle(_from + stick * REACH, 34, Color(1, 1, 1, 0.7), true, -1, true)
	elif game.state in [game.PLAY, game.SHAPES, game.SMELLS, game.ROOM]:
		to.draw_arc(Vector2(170, 520), REACH * 0.7, 0, TAU, 48, Color(1, 1, 1, 0.35), 4, true)

func _plate(to: CanvasItem, b: Array, px: int) -> void:
	to.draw_rect(b[0], Color.WHITE)
	to.draw_rect(b[0], game.INK, false, 4)
	_word(to, b[1], b[0].get_center() + Vector2(0, px * 0.36), px, game.INK)

func _word(to: CanvasItem, what: String, at: Vector2, px: int, tone: Color) -> void:
	var w: float = game.font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	to.draw_string(game.font, at - Vector2(w / 2, 0), what, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
