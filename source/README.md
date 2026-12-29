# Nomic

A game whose rules are written on the screen, and changed by the music and by you. After Peter Suber's Nomic (1982), where changing the rules is the move. Proof of concept for games made out of procedural music.

**Run:** open this folder in Godot 4.4 or later and press Play.

## The story

The Hush has crossed out everybody's spirit sound: the one sound that is only theirs. Choose one of five musicians (arrows, or 1 to 5), a difficulty and what to play. The game remembers how far you got, and every dimension can be played by itself from the menu.

| | You win when |
|---|---|
| The Stave | you have taken enough things |
| The Alphabet Sea | you have hit enough letters before they sink. Every key is a note and a colour |
| The Waiting Room | the music box's tune is played on the chimes |
| The Falling City | you are still standing after enough bars |
| The House of Shapes | you have found enough shapes: by name, by number of sides, or the odd one out |
| The Clockmaker's Room | the three clocks run as the notes say |
| The Mirror Market | you have dashed through enough things |
| The Stink Orchard | you have picked enough flowers without passing out |
| The Court of Rules | enough motions are carried: stand on the YES side |
| The Hush's Study | the right law opens the door |
| The Blind Level | you have struck your own spirit sound often enough, in the dark. The other four are your friends: let them pass |

Before each dimension the game says in plain words what to do, and waits for Space. **H** shows it again and holds the game still.

**Easy** is for finding out how it works: slower music, few enemies that only drift, short goals, a word on things (GOOD, BAD, DASH), a picture of the shape you are looking for, one letter at a time, and new rules only in the Court, where they are what it is about.

Easy, medium and hard change your life, the speed, how much is asked, and how exact your ear must be. The three rooms have no lives and no clock, and a friend gives a hint after a few wrong tries.

- Move: WASD, arrows or a gamepad. Space: dash (it turns towards what is in front of you), strike, look, go on. Esc: menu. M: mute. F11: full screen.
- **Tab** opens the rule maker. Pick tiles with the mouse, or with arrows and Enter; there is nothing to type. **Surprise me** makes one up. Law 101 is your musician's own and cannot be struck. (Type instead is still there for those who like it.)

### Words and the dictionary

Everything on the field has a word over it: NOTE stays where it is, STAR circles and is worth three, BELL heals, MUTE comes after you, THORN sits in the way. What to do with each is in the dictionary at the bottom: **TAKE** touch it, **LEAVE** stay away, **DASH** hit it with Space.

The meanings are not fixed. Votes and rules change them ("When the bar starts, NOTE and MUTE trade meanings"), the dictionary flashes, and what was good to touch is not. Rules can be about one word: "When I take a STAR, a BELL appears", "When the kick plays, every THORN shrinks", "When I get hurt, every MUTE turns into a NOTE".

- **Free play** is the first Nomic: 500 points, a vote every eight bars, and the listening after every third.

## With Twinlane

Start Nomic, then in Twinlane: Windows > Godot, Processing and OSC > **Send and take OSC**, and press Play. Twinlane takes over from the built-in music until you press Stop.

- A track named with kick, snare, hat, bass or lead plays that part. One named with drum, kit or beat is split by its General MIDI notes. Otherwise track 1 is kick, 2 snare, 3 hat, 4 bass, 5 and up lead.
- **P** plays and stops the song from here. Each dimension takes it back to its beginning.
- **V** sends the game's picture to Twinlane's video editor: + Program, and choose Nomic.
- Every channel is shown at the bottom right, by its name, as high as it is loud.
- The game answers with events that code can wait for, in all four languages: `level` (which dimension), `light`, `letter` (1 to 26), `shape` (its sides), `room`, `strike` (hits in a row), `hit` (a mistake), `rule`, `listen` (1 begins, 0 ends), `won`, `over`, `spirit`, `busy` (0 to 1), `faster`, `slower`, `key`, `mutate`. For example, in ChucK: `while (true) { TL.on("letter") => now; TL.note(48 + (TL.value("letter") $ int)); }`

## Your videos

Put up to four beside Nomic.exe, or in this folder: `backdrop.ogv`, `backdrop2.ogv`, `backdrop3.ogv`, `backdrop4.ogv`. They replace the two that come with the game (a fractal from the Processing sketch, and a glitched stand-in). On the field one shows at a time, and each vote brings the next. In the listening they are all layers of the tunnel, and each layer's opacity follows an instrument.

Godot plays Ogg Theora only, so convert Twinlane's MP4:

    ffmpeg -i song.mp4 -an -vf scale=960:-2 -c:v libtheora -q:v 7 -g 30 backdrop.ogv

They restart when Twinlane starts.

## The files

- `scripts/music.gd`, `composer.gd`, `twinlane.gd`: the music side, to carry into the next game. `Music.note(part, pitch, hard)`, `Music.beat`, `Music.bar`, `Music.level`, `Music.phase`, `Music.listen()` and `Music.ask()` are all a game needs.
- `scripts/story.gd`: the characters, dimensions, win conditions, difficulties and every spoken word. `figure.gd` draws the musicians.
- `letters.gd`, `shapes.gd`, `smells.gd`, `rooms.gd`: one dimension each.
- `scripts/rulebook.gd`: reads and writes the sentences, and thinks up motions. A new sentence is one line here, and so is a new word (WORDS). `maker.gd` is the rule maker.
- `scripts/game.gd`: what each sentence does (`carry_out`), and the picture. `scripts/hud.gd`: the text box.
- Test: `godot --headless --path . res://tests/test.tscn`. Watch it play itself: `godot --path . -- --demo` tours the story. Add `--play=5` for one dimension (0 is free play), `--mode=0` to `2`, `--who=0` to `4`

Font: Archivo Narrow, SIL Open Font License (fonts/OFL.txt).

## Making a new version

This folder on `main` is the current copy of the game. Start every change from here, and put it back here.

1. Test: `godot --headless --path . res://tests/test.tscn`, and again with `-- --light` at the end for the sound that browsers and phones use.
2. After changing an instrument in `composer.gd`, record them again for browsers and phones: `godot --headless --path . res://tests/bake.tscn`.
3. In Project > Export, raise the Android version code and name. Export Windows, Web and Android with the presets that are there. An Android update has to be signed with the same key as before; the key is not in this repository.
4. On the branch `downloads`, replace `Nomic-Windows.zip`, `Nomic.apk` and `Nomic-web.zip`, change `VERSION` and `NOTES.md`, and push. GitHub makes the release by itself. The same `Nomic-web.zip` goes on itch.io.

## License

GNU Affero General Public License, version 3 or later: see `LICENSE`. The font keeps its own, in `fonts/OFL.txt`.
