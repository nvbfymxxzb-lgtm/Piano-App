#!/usr/bin/env python3
"""Writes Content/touch/touch-lessons.json: the seven touch lessons (docs/TOUCH-LESSONS.md).
Edit the words here, then run `python3 -B tools/build_touch_lessons.py`.

Drafts: written for this app, no teacher has read them. The notes are plain five-finger patterns and chords.
Rules for the words: the app hears keys and the pedal and cannot see a hand, so no sentence says what a hand did; `move` is
advice on moving and is shown apart, marked as a draft. "Bar", never "measure". "Right" and "left" are hands, never praise.
The words for a try are filled in by TouchWords.swift: {nth} "third", {note} "E" (a chord: "F"), {first} "left".
TouchCheck.swift reads every one of them back against the keys, so a new wording must be taught to it.
"""
import json, os

OUT = os.path.join(os.path.dirname(__file__), "..", "PianoCore", "Sources", "Curriculum", "Content", "touch", "touch-lessons.json")
C, D, E, F, G = 60, 62, 64, 65, 67
FIVE = [C, D, E, F, G]

def line(notes, beats=1): return [{"right": [n], "beats": beats} for n in notes]
def task(steps, bpm=72): return {"steps": steps, "bpm": bpm}

def turn(goal, steps, question, play, met, not_yet, how, move, listen, same, other, good_first, bpm=72, ask=None):
    return {"goal": goal, "task": task(steps, bpm),
            "listen": {"ask": listen, "goodFirst": good_first, "found": same, "other": other},
            "how": how, "move": move, "play": play, "ask": ask or question, "met": met, "notYet": not_yet}

JOINS = {"gap": "There was a gap after the {nth} note, {note}.",
         "gaps": "There were gaps. The longest came after the {nth} note, {note}.",
         "blur": "The {nth} note, {note}, was still down well after the next one began."}

LESSONS = [
    {"kind": "even", "title": "Even notes", "line": "Five notes, equally loud and equally far apart.", "minutes": 3,
     "turns": [turn("even", line(FIVE), "Were they even?",
        "Play C D E F G with your right hand, evenly. Any speed you like.",
        "Even: all five about as loud, and about as far apart.",
        {"late": "There was a longer wait before the {nth} note, {note}.",
         "early": "The {nth} note, {note}, came sooner than the others.",
         "louder": "The {nth} note, {note}, was louder than the others.",
         "softer": "The {nth} note, {note}, was softer than the others."},
        "Count slowly and evenly in your head, and give every note the same weight.",
        "Let the thumb and the little finger press no harder than the others.",
        "Listen to both. Which one is even?", "Yes. In the other one, notes come too soon or too late, and some are louder.",
        "It was the other one. Here, notes come too soon or too late, and some are louder.", False)],
     "bars": "Now the same in your song: every note as loud as the next, and in step."},
    {"kind": "joined", "title": "Joined notes", "line": "No gap between one key and the next.", "minutes": 3,
     "turns": [turn("joined", line(FIVE), "Were they joined?",
        "Play C D E F G with your right hand, joined. Any speed you like.",
        "No gaps: each note lasted until the next one began.", JOINS,
        "Hold each key until the next one is down, then let it go.",
        "Think of walking: one finger steps down as the last one steps off.",
        "Listen to both. In which one are the notes joined?", "Yes. In the other one there is a little silence after each note.",
        "It was the other one. Here there is a little silence after each note.", True)],
     "bars": "Now the same in your song: hold each note until the next one is down."},
    {"kind": "short", "title": "Short and light", "line": "Each key up again at once, and no louder.", "minutes": 4,
     "turns": [turn("short", line(FIVE + FIVE), "Were the second five short, and no louder?",
        "Play C D E F G joined, then the same five again, short. Right hand, any speed you like.",
        "Short and light: each key came up at once, and no louder than before.",
        {"long": "The {nth} short note, {note}, was held too long to be short.",
         "longs": "Several of the second five were too long to be short, most of all the {nth} short note, {note}.",
         "shortLouder": "The short notes were louder than the five before them."},
        "Let each key come straight back up, but keep the same distance from note to note. Short does not mean louder or faster.",
        "Tap the key and let it lift your finger, as if it were warm.",
        "Listen to both. Each plays five notes twice. In which one are the second five short?",
        "Yes. In the other one the second five are as long as the first.",
        "It was the other one. Here the second five are as long as the first.", False)],
     "bars": "Now the same in your song: the notes with a dot are short, and no louder."},
    {"kind": "louder", "title": "Louder and softer", "line": "Five notes that grow, then one heavy and one light.", "minutes": 4,
     "turns": [turn("grow", line(FIVE), "Did they grow?",
        "Play C D E F G with your right hand. Start softly, and make each note a little louder.",
        "They grew: softest at the start, louder step by step.",
        {"flat": "The last note was not much louder than the first.",
         "dip": "The {nth} note, {note}, was softer than the one before it."},
        "Begin more softly than you think you need, so that there is room to grow.",
        "Press each key a little faster than the one before; the keys themselves need no more time.",
        "Listen to both. Which one grows louder?", "Yes. The other one stays the same all the way.",
        "It was the other one. This one stays the same all the way.", True),
      turn("lean", line([E, D], 2), "Was the second one softer?",
        "Play E, then D, joined: the first heavy, the second light. Right hand.",
        "Heavy, then light, and joined.",
        dict({"notSofter": "The second note, {note}, was not much softer than the first."}, **JOINS),
        "Lean on the first note, and let the second one just happen.",
        "Let the hand sink on the first key and float up on the second.",
        "Now two notes. In which one is the second note lighter?", "Yes. In the other one both are the same.",
        "It was the other one. Here both are the same.", False)],
     "bars": "Now in your song: the tune climbs here. Let it grow a little on the way up."},
    {"kind": "tune", "title": "The tune on top", "line": "One hand sings, the other stays under it.", "minutes": 4,
     "turns": [turn("tune",
        [{"right": [E], "left": [48, 55]}, {"right": [F]}, {"right": [G], "left": [48, 55]}, {"right": [F]}, {"right": [E], "left": [48, 55]}],
        "Was the tune on top?",
        "The right hand plays E F G F E, the tune. The left hand plays C and G together with the first, third and last note. Make the tune louder.",
        "The tune was on top: the right hand was clearly louder than the left.",
        {"under": "The left hand was louder than the tune.",
         "little": "The tune was only a little louder than the left hand."},
        "Play the left hand so softly that you nearly lose it, and let the right hand sing over it.",
        "Rest a little more of your arm on the right hand, and let the left hand stay close to its keys.",
        "Listen to both. In which one can you follow the tune above the rest?", "Yes. In the other one the left hand covers the tune.",
        "It was the other one. Here the left hand covers the tune.", False)],
     "bars": "Now the same in your song: the {tune} hand has the tune. Let it sing over the other."},
    {"kind": "together", "title": "Hands together", "line": "Both hands land as one sound.", "minutes": 3,
     "turns": [turn("together", [{"right": [r], "left": [l]} for r, l in zip(FIVE, [55, 53, 52, 50, 48])], "Did they land together?",
        "Both hands: the right starts on C and climbs, the left starts on G and goes down, thumb to little finger. Land each pair as one sound.",
        "Together: every pair landed as one sound.",
        {"apart": "In the {nth} pair the {first} hand came first.",
         "aparts": "Several pairs were apart. The furthest was the {nth} pair: there the {first} hand came first."},
        "Slow down until every pair sounds like one key, not two.",
        "Feel both fingers touch their keys before you press.",
        "Listen to both. In which one do the hands land together?", "Yes. In the other one the left hand comes first each time.",
        "It was the other one. Here the left hand comes first each time.", True)],
     "bars": "Now the same in your song: wherever both hands play at once, one sound."},
    {"kind": "pedal", "title": "The pedal", "line": "Up as the new chord sounds, and down again.", "minutes": 4,
     "turns": [turn("pedal", [{"right": [r, r + 4, r + 7], "beats": 2} for r in (60, 65, 67, 60)], "Did each chord sound clear?",
        "Four chords with your right hand: C, F, G, C. Press the pedal after the first. At each new chord: up as it sounds, then down again.",
        "Clear changes: the pedal came up with each new chord and went down again.",
        {"pedalStayed": "The pedal stayed down as the {nth} chord, {note}, began, so two chords sounded at once.",
         "pedalEarly": "The pedal went down just before the {nth} chord, {note}, not after it.",
         "pedalLate": "The pedal went down again late after the {nth} chord, {note}.",
         "pedalNotAgain": "The pedal came up at the {nth} chord, {note}, and did not go down again.",
         "pedalNotDown": "The pedal was already up when the {nth} chord, {note}, began.",
         "silence": "There was a silence before the {nth} chord, {note}."},
        "Play the chord first. Then the pedal goes up and straight down again, while your fingers still hold the chord.",
        "Keep your heel on the floor, and let the ball of the foot do the work.",
        "Listen to both. In which one is each chord clear of the one before?", "Yes. In the other one the chords run into each other.",
        "It was the other one. Here the chords run into each other.", True, bpm=60)],
     "bars": "Now the same in your song: change the pedal where the harmony changes."},
]

SHARED = {
    "first": "The first one", "second": "The second one", "yes": "Yes", "no": "No",
    "heardIt": "You heard it.", "heardOther": "The picture shows something else than you heard. Listen once more as you play.",
    "onceMore": "Once more, just like that.", "again": "Try it once more.", "listenAgain": "Listen to the two again, then try once more.",
    "goalMet": "Twice in a row.",
    "noBars": "This song has no bars that fit this touch. That is all for today.",
    "barsNotMarked": "Nothing is marked here. Listen for yourself.",
    "done": "That is the lesson. Listen for the same touch when you play your song.",
    "stopped": "You can come back to this lesson at any time.",
    "moveLabel": "A way to try it (a draft, not checked by a teacher)",
    "cannotTell": {
        "wrongNotes": "Those were not the notes of this exercise, so I can't tell. Start again from the first one.",
        "tooFew": "Some notes are missing, so I can't tell. Play all of them.",
        "noLoudness": "Every key arrived with the same loudness, so I can't tell. Look at the piano's Key Touch setting, and play on the piano's own keys.",
        "noPedal": "No pedal arrived, so I can't tell. Is it plugged in, and did it go all the way down?",
        "pedalDown": "The pedal was down, so I can't tell what the keys did. Try it without the pedal.",
        "disconnected": "The piano was disconnected, so I can't tell. Connect it and try again.",
    },
}

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w") as f:
    json.dump({"lessons": LESSONS, "shared": SHARED}, f, indent=1, ensure_ascii=False); f.write("\n")
print(len(LESSONS), "touch lessons written")
