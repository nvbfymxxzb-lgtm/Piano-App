#!/usr/bin/env python3
"""Writes skills.json and the lesson files. Edit lessons here, then run this script.

All lessons are drafts: written for this app, not reviewed by a piano teacher.
Every example and answer is checked by the app's own tests (ContentTests), which
validate chords, scales and answers against the theory code.
"""
import json, os

ROOT = os.path.join(os.path.dirname(__file__), "..", "PianoCore", "Sources", "Curriculum", "Content")

SKILLS = [
    ("p.posture", "pianoTechnique", "Sitting and hand shape", []),
    ("p.reading", "pianoTechnique", "Reading notes on the staff", []),
    ("p.keyboard", "pianoTechnique", "Finding notes on the keyboard", []),
    ("p.scales", "pianoTechnique", "Scales and fingering", ["p.posture"]),
    ("p.blockChords", "pianoTechnique", "Playing chords", ["m.triads"]),
    ("p.inversions", "pianoTechnique", "Chord inversions and smooth changes", ["p.blockChords"]),
    ("p.brokenChords", "pianoTechnique", "Broken chords", ["p.blockChords"]),
    ("p.legato", "pianoTechnique", "Legato touch", ["p.scales"]),
    ("p.dynamics", "pianoTechnique", "Loud, soft and balance between the hands", []),
    ("p.pedal", "pianoTechnique", "Pedaling", ["p.legato"]),
    ("p.handIndependence", "pianoTechnique", "Independent hands", ["p.scales"]),
    ("p.practice", "pianoTechnique", "How to practise", []),
    ("p.handPositions", "pianoTechnique", "Hand positions and moving the hand", ["p.posture"]),
    ("p.leadSheet", "pianoTechnique", "Playing from chord symbols", ["p.inversions", "m.roman"]),
    ("p.arpeggios", "pianoTechnique", "Arpeggios", ["p.brokenChords", "p.scales"]),
    ("m.rhythm", "musicTheory", "Note values and meter", []),
    ("m.compoundMeter", "musicTheory", "Six-eight and other compound meters", ["m.rhythm"]),
    ("m.intervals", "musicTheory", "Intervals", []),
    ("m.majorKeys", "musicTheory", "Major scales and key signatures", ["m.intervals"]),
    ("m.minorKeys", "musicTheory", "Minor keys", ["m.majorKeys"]),
    ("m.triads", "musicTheory", "Triads", ["m.intervals"]),
    ("m.seventhChords", "musicTheory", "Seventh chords", ["m.triads"]),
    ("m.roman", "musicTheory", "Chords in a key (Roman numerals)", ["m.triads", "m.majorKeys"]),
    ("m.cadences", "musicTheory", "Cadences and common progressions", ["m.roman"]),
]

def text(t): return {"type": "text", "text": " ".join(t.split())}
def keyboard(keys, labels=None, caption=None):
    b = {"type": "keyboard", "keys": keys}
    if labels: b["labels"] = labels
    if caption: b["text"] = caption
    return b
def scale(tonic, kind="major", hand="right", caption=None):
    b = {"type": "scale", "scaleTonic": tonic, "scaleType": kind, "hand": hand}
    if caption: b["text"] = caption
    return b
def chord(root, quality="major", inversion=0): return {"root": root, "quality": quality, "inversion": inversion}
def chords(specs, labels=None, caption=None):
    b = {"type": "chords", "chords": specs}
    if labels: b["chordLabels"] = labels
    if caption: b["text"] = caption
    return b
def checklist(items, caption=None):
    b = {"type": "checklist", "items": items}
    if caption: b["text"] = caption
    return b
def song(id, caption): return {"type": "songLink", "songId": id, "text": caption}
def gen(kind, count, caption=None, **kw):
    b = {"type": "generated", "generator": dict(kind=kind, count=count, **kw)}
    if caption: b["text"] = caption
    return b
_n = [0]
def ex(kind, prompt, **kw):
    _n[0] += 1
    return {"type": "exercise", "exercise": dict(id=f"ex{_n[0]}", kind=kind, prompt=prompt, **kw)}
def choice(prompt, options, answer, explanation):
    return ex("choice", prompt, options=options, answer=answer, explanation=explanation)
def play_chord(prompt, spec, inversion=False, explanation=None):
    kw = dict(chord=spec, requireInversion=inversion)
    if explanation: kw["explanation"] = explanation
    return ex("playChord", prompt, **kw)
def play_scale(prompt, tonic, kind="major", hand="right"):
    return ex("playScale", prompt, scaleTonic=tonic, scaleType=kind, hand=hand, octaves=1)
def progression(prompt, specs, labels, explanation=None):
    kw = dict(chords=specs, labels=labels)
    if explanation: kw["explanation"] = explanation
    return ex("playProgression", prompt, **kw)

def phrase(song_id, first, last, hand, mode="wait", tempo=None):
    """Play bars first..last (indexes; a pickup is index 0) of a bundled song, one hand or both."""
    b = {"type": "phrase", "songId": song_id, "measures": [first, last], "phraseMode": mode, "hand": hand}
    if tempo: b["tempoPercent"] = tempo
    return b

def pattern(title, lh, rh=None, hand="left", time="4/4", tempo=72, mode="wait", tempo_percent=None, caption=None):
    """A few bars written into the lesson itself (a left-hand pattern), practised like a song's phrase.
    Original exercises on I, IV and V; with no right hand, the right hand rests."""
    bars = lh.count("|") + 1
    rest = {"4/4": "r:w", "3/4": "r:h."}[time]
    b = {"type": "phrase", "measures": [0, bars - 1], "phraseMode": mode, "hand": hand,
         "notation": dict(title=title, composer="A pattern for this lesson", keyFifths=0, minor=False, time=time,
                          tempo=tempo, pickup=False, rh=rh or " | ".join([rest] * bars), lh=lh)}
    if tempo_percent: b["tempoPercent"] = tempo_percent
    if caption: b["text"] = caption
    return b

HEARS = "The app listens to which keys you press, how hard and when. It cannot see your hands, so the points in this lesson are for you to check yourself."

def lesson(id, title, summary, minutes, skills, blocks, sources=None):
    d = dict(id=id, title=title, summary=summary, minutes=minutes, skillIds=skills, reviewState="draft", blocks=blocks)
    if sources: d["sources"] = sources
    return d

UNITS = []
def unit(id, track, order, title, summary, lessons):
    UNITS.append(dict(id=id, track=track, order=order, title=title, summary=summary, lessons=lessons))

# ---------------------------------------------------------------- Piano technique & theory

# Review T11: reading and rhythm bridges, each tied to a real two-measure phrase of a bundled song.
# Phrase blocks name the song, the [first, last] measure indexes, the hand, and how to practise it
# (wait, rhythm, or rhythmOnly: tap the rhythm on any key, pitch ignored).
UNITS.append({
    "id": "P0",
    "track": "pianoTechnique",
    "order": 0,
    "title": "Reading and rhythm basics",
    "summary": "Landmark notes, steps and skips, the two staves, and rhythm on its own, each tied to a real two-bar phrase.",
    "lessons": [
        {
            "id": "b1.1",
            "title": "Landmark notes",
            "summary": "Three notes on each staff to find everything else from.",
            "minutes": 6,
            "skillIds": [
                "p.reading"
            ],
            "reviewState": "draft",
            "blocks": [
                {
                    "type": "text",
                    "text": "Already reading both staves and counting comfortably? Skip this unit: nothing in it is required before the songs."
                },
                {
                    "type": "text",
                    "text": "You do not need to know every note by name. Learn a few landmarks and count up or down from them, one letter per line or space."
                },
                {
                    "type": "keyboard",
                    "keys": [
                        60
                    ],
                    "labels": [
                        "Middle C"
                    ]
                },
                {
                    "type": "text",
                    "text": "On the treble staff: middle C sits on a short extra line just below the staff. G is on the second line from the bottom, the line the treble clef curls around. The C an octave above middle C is in the third space."
                },
                {
                    "type": "generated",
                    "generator": {
                        "kind": "staffNote",
                        "count": 4,
                        "notes": [
                            "C4",
                            "G4",
                            "C5"
                        ],
                        "clef": "treble"
                    }
                },
                {
                    "type": "text",
                    "text": "On the bass staff: F below middle C is on the fourth line, between the two dots of the bass clef. The C an octave below middle C is in the second space."
                },
                {
                    "type": "generated",
                    "generator": {
                        "kind": "staffNote",
                        "count": 3,
                        "notes": [
                            "C3",
                            "F3",
                            "C4"
                        ],
                        "clef": "bass"
                    }
                },
                {
                    "type": "text",
                    "text": "Now use it. The opening of Ode to Joy uses only the treble staff: it starts on E, the bottom line of the treble staff, just above middle C's extra line. Take it at your own pace; the music waits for you."
                },
                {
                    "type": "phrase",
                    "songId": "ode-to-joy",
                    "measures": [
                        0,
                        1
                    ],
                    "phraseMode": "wait",
                    "hand": "right"
                }
            ]
        },
        {
            "id": "b1.2",
            "title": "Steps, skips and the two staves",
            "summary": "Reading by distance, and which staff goes to which hand.",
            "minutes": 7,
            "skillIds": [
                "p.reading"
            ],
            "reviewState": "draft",
            "blocks": [
                {
                    "type": "text",
                    "text": "Already reading both staves and counting comfortably? Skip this unit: nothing in it is required before the songs."
                },
                {
                    "type": "text",
                    "text": "Notes move by distance. From a line to the very next space (or space to line) is a step: the next key. From a line to the next line is a skip: miss one key out. Same place, same key: a repeat."
                },
                {
                    "type": "generated",
                    "generator": {
                        "kind": "stepSkip",
                        "count": 4,
                        "notes": [
                            "C4",
                            "D4",
                            "E4",
                            "F4",
                            "G4",
                            "A4",
                            "B4",
                            "C5"
                        ]
                    }
                },
                {
                    "type": "text",
                    "text": "Piano music is written on two staves joined by a brace. Usually the top (treble) staff is for the right hand and the bottom (bass) staff for the left. Middle C sits between them, on a short extra line, in either staff."
                },
                {
                    "type": "text",
                    "text": "Read the left hand of the same two bars: one held chord per bar: C, E and G, then B, D and G. Then put the hands together, still at your own pace."
                },
                {
                    "type": "phrase",
                    "songId": "ode-to-joy",
                    "measures": [
                        0,
                        1
                    ],
                    "phraseMode": "wait",
                    "hand": "left"
                },
                {
                    "type": "phrase",
                    "songId": "ode-to-joy",
                    "measures": [
                        0,
                        1
                    ],
                    "phraseMode": "wait",
                    "hand": "both"
                }
            ]
        },
        {
            "id": "b1.3",
            "title": "Rhythm on its own",
            "summary": "Tap the rhythm on any key before adding the notes.",
            "minutes": 8,
            "skillIds": [
                "m.rhythm"
            ],
            "reviewState": "draft",
            "blocks": [
                {
                    "type": "text",
                    "text": "Already reading both staves and counting comfortably? Skip this unit: nothing in it is required before the songs."
                },
                {
                    "type": "text",
                    "text": "Here only the timing counts: tap the rhythm on any key, with the metronome. Which key you press does not matter at all. Count out loud if it helps."
                },
                {
                    "type": "phrase",
                    "songId": "ode-to-joy",
                    "measures": [
                        0,
                        1
                    ],
                    "phraseMode": "rhythmOnly",
                    "hand": "right",
                    "tempoPercent": 80
                },
                {
                    "type": "text",
                    "text": "Three-four time has three beats in a bar. Amazing Grace starts before the first full bar: that single note is a pickup, on beat 3."
                },
                {
                    "type": "phrase",
                    "songId": "amazing-grace",
                    "measures": [
                        0,
                        2
                    ],
                    "phraseMode": "rhythmOnly",
                    "hand": "right",
                    "tempoPercent": 80
                },
                {
                    "type": "text",
                    "text": "A rest is a beat of silence: do not tap on it. When the Saints starts this line after a rest on beat 1, so the first tap is on beat 2."
                },
                {
                    "type": "phrase",
                    "songId": "when-the-saints",
                    "measures": [
                        2,
                        3
                    ],
                    "phraseMode": "rhythmOnly",
                    "hand": "right",
                    "tempoPercent": 80
                },
                {
                    "type": "text",
                    "text": "A tie joins two notes of the same pitch into one longer note: tap once and hold through the tie. Here the long note carries across the bar line."
                },
                {
                    "type": "phrase",
                    "songId": "amazing-grace",
                    "measures": [
                        7,
                        8
                    ],
                    "phraseMode": "rhythmOnly",
                    "hand": "right",
                    "tempoPercent": 80
                },
                {
                    "type": "text",
                    "text": "Six-eight time is felt as two beats, each split into three. Greensleeves starts on a pickup eighth note, the last one before the first full bar."
                },
                {
                    "type": "phrase",
                    "songId": "greensleeves",
                    "measures": [
                        0,
                        2
                    ],
                    "phraseMode": "rhythmOnly",
                    "hand": "right",
                    "tempoPercent": 70
                }
            ]
        }
    ]
})

# The path begins with "How to practise" too. It keeps the id it had in P4: progress is saved by id.
unit("P1", "pianoTechnique", 1, "Setting up", "How to practise, how to sit, how to hold your hands, and how to find your way around the keys.", [
    lesson("p4.4", "How to practise", "A few bars at a time, slowly, and stopping while it is still going well.", 6, ["p.practice"], [
        text("Most progress comes from playing a small passage correctly several times, not from playing a whole piece through with the same mistakes."),
        checklist([
            "Work on two to four bars at a time.",
            "Where a passage is hard, learn each hand alone first. Then put them together early, one or two bars at a time.",
            "Start slowly enough to play the right notes with ease. Then raise the speed in small steps, or take turns: a slow try, then a short, faster one.",
            "When a spot keeps going wrong, play only the two or three notes around it.",
            "Stop after a good run. End a session on something that worked.",
            "Come back the next day: what you can still play tomorrow is what you have learned.",
            "Rest your hands for about five minutes after every twenty to thirty minutes of playing. Stop at once if anything hurts.",
        ]),
        text("The steps the app gives you for each song follow this pattern. You can skip any step, but give the slow ones a fair try: they are where you get to know the notes."),
    ]),
    lesson("p1.1", "Sitting and hand shape", "A comfortable position you can keep without strain.", 6, ["p.posture"], [
        text("Good technique starts before you play a note. The aim is simple: nothing should feel tight or held. Stop right away for pain, numbness, tingling or growing stiffness, and rest your hands in your lap."),
        text(HEARS),
        checklist([
            "Sit on the front half of the bench, feet flat on the floor.",
            "Sit far enough back that your elbows are slightly in front of your body, not pinned to your sides.",
            "Adjust the bench height so your forearms are about level with the keys.",
            "Let your shoulders drop. Check them again after a minute of playing.",
            "Let your fingers keep their natural curve, neither flat nor curled up tight. The thumb rests on its side corner.",
            "Start with your wrist about level with your hand, not sagging and not arched. Keep it loose, so it can move as you play.",
        ], "Check each point at your piano:"),
        text("Let the weight of your arm help your fingers, so you need not press hard. Once a note sounds, use just enough weight to keep its key down."),
        choice("Something starts to ache in your forearm during practice. What should you do?",
               ["Push through; it will loosen up", "Stop, rest, and check your position before continuing", "Play louder to build strength", "Lower the bench as far as it goes"], 1,
               "Pain is a signal to stop. Rest, then check your seat height, shoulders and wrists. If it keeps happening, ask a teacher or a doctor."),
        text("The app cannot check any of this for you. Recording a short video of yourself from the side, or a single lesson with a teacher, is the best way to check your position."),
    ]),
    lesson("p1.2", "Finding your way around the keys", "Use the black keys as landmarks.", 6, ["p.keyboard"], [
        text("The black keys come in groups of two and three. Every C sits just left of a group of two black keys, and every F sits just left of a group of three."),
        keyboard([60, 65], ["C", "F"], "Middle C, and the F above it."),
        text("From one key to the very next key, black or white, is a half step. Two half steps make a whole step."),
        keyboard([60, 61, 62], ["C", "C♯", "D"], "C to C♯ is a half step. C to D is a whole step."),
        choice("Which white key sits just left of a group of three black keys?", ["C", "E", "F", "B"], 2, "F is left of the three black keys; C is left of the two."),
        choice("How many half steps are there from E up to F?", ["One", "Two", "Three", "None"], 0, "E and F are next-door white keys with no black key between them: one half step."),
        ex("playInterval", "Play the note a whole step above D4 (the D next to middle C).", rootMidi=62, semitones=2,
           explanation="A whole step above D is E."),
        ex("playInterval", "Play the note a half step above E4.", rootMidi=64, semitones=1, explanation="A half step above E is F."),
    ]),
])

unit("P2", "pianoTechnique", 3, "Scales and fingering", "Even scales with the standard fingerings, starting with the thumb crossing.", [
    lesson("p2.1", "C major and the thumb crossing", "Eight notes with five fingers: where the thumb passes under.", 10, ["p.scales"], [
        text("A scale has eight notes but you have five fingers, so the thumb has to pass under. Going up in the right hand, the thumb passes under after finger 3. The fingering is 1 2 3, then 1 2 3 4 5. That crossing is part of the scale. The practice screen says \"Move your hand\" only when you pick your hand up and put it down in a new place."),
        scale("C", "major", "right", "C major, right hand, with fingering."),
        text("Start moving your thumb early, while fingers 2 and 3 are playing, and let your forearm travel sideways with it. Don't twist your wrist or lift your elbow. Teachers differ here: some pass the thumb under the hand, others shift the whole hand across, above all in fast scales. Use the way that feels comfortable. The finger numbers are the same."),
        text("Coming down, finger 3 crosses over the thumb. The left hand mirrors this: going up it plays 5 4 3 2 1, then finger 3 crosses over, 3 2 1."),
        play_scale("Play C major, right hand, up and down. Go slowly; the music waits for you.", "C", "major", "right"),
        scale("C", "major", "left", "C major, left hand."),
        play_scale("Now the left hand.", "C", "major", "left"),
        text("After each scale the app shows how even your notes were in timing and in loudness. You may hear a bump at the crossing: the note after the thumb comes late or loud. If you see that, practise just the three notes around the crossing. Both hands together is harder. If it tangles, leave it for now and play warm-up 5, C major in opposite directions."),
        play_scale("Play C major hands together.", "C", "major", "both"),
    ], sources=["Standard scale fingering as printed in common scale manuals; check against your own reference."]),
    lesson("p2.2", "G, D and F major", "The same shape with one or two black keys, and one new fingering.", 10, ["p.scales", "m.majorKeys"], [
        text("G major and D major use exactly the same fingering as C major. G major has one sharp, F♯. D major has two, F♯ and C♯."),
        scale("G", "major", "right"),
        play_scale("Play G major, right hand.", "G", "major", "right"),
        play_scale("Play G major, left hand.", "G", "major", "left"),
        scale("D", "major", "right"),
        play_scale("Play D major, right hand.", "D", "major", "right"),
        text("F major has one flat, B♭. In the right hand the thumb stays off that black key, so the fingering changes: 1 2 3 4, then 1 2 3 4. The left hand keeps the usual fingering."),
        scale("F", "major", "right"),
        play_scale("Play F major, right hand. The thumb passes under after finger 4.", "F", "major", "right"),
        play_scale("Play F major, left hand.", "F", "major", "left"),
    ], sources=["Standard scale fingering as printed in common scale manuals; check against your own reference."]),
    lesson("p2.4", "A, E and B♭ major", "Three more keys, and the first flat-key fingering.", 10, ["p.scales", "m.majorKeys"], [
        text("A major (three sharps) and E major (four sharps) use the same fingering as C major in both hands. The black keys simply fall under fingers 2, 3 and 4."),
        scale("A", "major", "right"),
        play_scale("Play A major, right hand.", "A", "major", "right"),
        play_scale("Play A major, left hand.", "A", "major", "left"),
        scale("E", "major", "right"),
        play_scale("Play E major, right hand.", "E", "major", "right"),
        text("B♭ major (two flats) is different. The thumb stays on white keys, so in the right hand it starts on finger 2 and the thumb goes on C and F. In the left hand finger 3 starts on B♭, and the octave B♭ is finger 2."),
        scale("Bb", "major", "right", "B♭ major, right hand: 2 1 2 3 1 2 3 4."),
        play_scale("Play B♭ major, right hand. Watch the fingering at the start.", "Bb", "major", "right"),
        play_scale("Play B♭ major, left hand.", "Bb", "major", "left"),
    ], sources=["Standard scale fingering as printed in common scale manuals; check against your own reference."]),
    lesson("p2.3", "A minor", "The minor scale that shares C major's notes, and its harmonic form.", 8, ["p.scales", "m.minorKeys"], [
        text("A natural minor uses only white keys, like C major, but starts and ends on A. The fingering is the same as C major."),
        scale("A", "naturalMinor", "right"),
        play_scale("Play A natural minor, right hand.", "A", "naturalMinor", "right"),
        text("Music in a minor key very often raises the seventh note by a half step, which pulls strongly back to the keynote. In A minor that note is G♯. This form is called the harmonic minor."),
        scale("A", "harmonicMinor", "right"),
        play_scale("Play A harmonic minor, right hand. Listen for the wide step from F to G♯.", "A", "harmonicMinor", "right"),
        song("greensleeves", "Greensleeves is in A minor and uses both G and G♯."),
    ]),
    # The fingering principles of docs/FINGERING.md, in the order a beginner meets them, each tied to a song.
    lesson("p2.5", "Choosing fingers", "Seven rules behind the finger numbers in the music.", 8, ["p.scales"], [
        text("The small numbers by the notes are suggested fingers: 1 is the thumb and 5 is the little finger, in both "
             "hands. The app works them out from published fingering rules. No teacher has checked them yet, so treat "
             "them as a good first choice, not a law. Seven rules sit behind them."),
        text("1. Same notes, same fingers. Choose a fingering that fits your hand comfortably, then keep it every time you play the "
             "passage. That is how the hand learns it. When a passage comes back, the app gives it the same fingers as the first time wherever they fit."),
        text("2. Five fingers, five keys. In an easy piece the hand rests over five neighbouring keys, one finger per key, "
             "and stays there. Ode to Joy uses C D E F G with fingers 1 2 3 4 5 and moves only once."),
        keyboard([60, 62, 64, 65, 67], ["1", "2", "3", "4", "5"], "Right hand in C position: one finger per key."),
        song("ode-to-joy", "Ode to Joy stays in this position until the leap down to G."),
        text("3. Long fingers on black keys. Fingers 2, 3 and 4 are longer and reach the black keys easily. The thumb and "
             "the little finger are shorter and belong on white keys. Chopin showed his students this hand shape first: "
             "E, F♯, G♯, A♯ and B, with the long fingers on the three black keys. Up to level 3 the app keeps the thumb "
             "off black keys."),
        keyboard([64, 66, 68, 70, 71], ["1", "2", "3", "4", "5"], "The hand's natural shape: long fingers on black keys."),
        song("fur-elise", "Für Elise opens with fingers 5 and 4 on E and D♯, so the thumb never has to play the black key."),
        text("4. The thumb is the pivot. To go further than five keys without jumping, the thumb passes under the hand "
             "(right hand going up, left hand going down), or finger 3 or 4 crosses over the thumb the other way. The "
             "thumb lands on a white key whenever it can. The hint box under the music says where a pass comes."),
        text("5. Move on the long note. When the hand has to move to a new place, move during a long note, a rest or a "
             "leap, not in the middle of quick notes. The practice screen says \"Move your hand\" at those places."),
        song("greensleeves", "In Greensleeves the leap up to the high G is a move: finger 5 takes the G."),
        text("6. Move rather than stretch. Two neighbouring fingers comfortably cover about two keys. If an interval feels "
             "like a stretch, the better fingering usually moves the hand instead, or uses fingers further apart."),
        text("7. The music comes first. The best fingering is the one that lets the music sound as written: the slur "
             "joined, the accent clear, the tempo steady. Printed fingers come from someone who does not know your hand. "
             "If a passage feels impossible, try another fingering before practising harder, then keep the one that works."),
        choice("Which fingers are best on black keys?",
               ["The thumb and the little finger", "Fingers 2, 3 and 4", "Only the thumb", "It makes no difference"], 1,
               "The three long fingers reach the black keys easily. The thumb and little finger are short, so they sit best on white keys."),
        choice("Your hand has to move to a new place in the melody. When is the best moment?",
               ["In the middle of quick notes", "During a long note, a rest or a leap", "Never: stretch instead", "Before the piece starts"], 1,
               "A long note or a rest gives the hand time to get there early, so the next note is not late."),
        choice("You have played a passage with one fingering for a week. Today you are tempted to try different fingers each time. What helps most?",
               ["Change the fingers every time", "Keep one fingering, the same every time", "Play it without the thumb", "Look at your hands instead of the music"], 1,
               "The same fingers every time is how the passage becomes automatic. Change a fingering only on purpose, then keep the new one."),
    ], sources=[
        "R. Parncutt, J. Sloboda, E. Clarke, M. Raekallio, P. Desain, An Ergonomic Model of Keyboard Fingering for Melodic Fragments, Music Perception 14(4), 1997.",
        "C. P. E. Bach, Essay on the True Art of Playing Keyboard Instruments (1753), chapter 1, on fingering.",
        "J.-J. Eigeldinger, Chopin: Pianist and Teacher (the natural hand position E, F♯, G♯, A♯, B).",
        "G. Fitch, Practising the Piano: Top Tips for Choosing Piano Fingering.",
        "The app's rules and sources are listed in docs/FINGERING.md.",
    ]),
])

C_, F_, G_ = chord("C"), chord("F"), chord("G")
unit("P3", "pianoTechnique", 4, "Chords on the keyboard", "Triad shapes, inversions, and moving between chords with the least motion.", [
    lesson("p3.1", "Triad shapes", "Major and minor triads under the hand.", 8, ["p.blockChords", "m.triads"], [
        text("A triad is a three-note chord built by skipping every other note of the scale: play one, skip one, play one, skip one, play one. With the notes this close together it sits under fingers 1, 3 and 5 of the right hand, or 5, 3 and 1 of the left."),
        chords([chord("C"), chord("C", "minor")], ["C major", "C minor"], "The middle note decides major or minor."),
        text("Rest your fingertips on all three keys first. Then let the weight of your arm sink in, so the notes sound at the same moment. Let go, and keep your hand loose."),
        play_chord("Play a C major chord.", chord("C")),
        play_chord("Play an A minor chord.", chord("A", "minor")),
        gen("chordPlay", 6, "Now play each chord the app asks for. Any octave is fine.", keys=["C", "F", "G", "D", "A", "E"], qualities=["major", "minor"]),
    ]),
    lesson("p3.2", "Inversions", "The same three notes with a different one at the bottom.", 10, ["p.inversions", "m.triads"], [
        text("You can play the notes of a chord in any order. When the root is at the bottom the chord is in root position. Move the bottom note up an octave and you get the first inversion; do it again for the second inversion."),
        chords([chord("C", "major", 0), chord("C", "major", 1), chord("C", "major", 2)], ["root position", "first inversion", "second inversion"]),
        text("Usual right-hand fingerings are 1 3 5 for root position, 1 2 5 for first inversion and 1 3 5 for second inversion. In the left hand, from the lowest note up, they are 5 3 1, 5 3 1 and 5 2 1. The rule behind them: the wider gap of the chord goes between the fingers with more room, so the hand keeps its natural shape. Let your hand choose what is comfortable; the app does not know which fingers you use."),
        play_chord("Play C major in first inversion: E at the bottom.", chord("C", "major", 1), True),
        play_chord("Play C major in second inversion: G at the bottom.", chord("C", "major", 2), True),
        play_chord("Play F major in second inversion: C at the bottom.", chord("F", "major", 2), True),
        gen("chordPlay", 6, "Play each chord with the named note at the bottom.", keys=["C", "F", "G"], qualities=["major"], inversions=True),
    ]),
    lesson("p3.3", "Changing chords smoothly", "Use inversions so the hand hardly moves.", 10, ["p.inversions", "m.roman"], [
        text("If you play C, F and G all in root position, the hand has to jump. Use inversions instead and the chords sit right next to each other: notes that two chords share stay where they are, and the other fingers move by a step."),
        chords([chord("C"), chord("F", "major", 2), chord("G", "major", 1), chord("C")], ["C", "F (C at the bottom)", "G (B at the bottom)", "C"],
               "From C to F the bottom note C stays. From C to G the top note G stays."),
        progression("Play C, then F with C at the bottom, then G with B at the bottom, then C again.",
                    [chord("C"), chord("F", "major", 2), chord("G", "major", 1), chord("C")], ["C", "F/C", "G/B", "C"],
                    "These are the three main chords of C major, played without moving the hand away."),
        text("Before each change, look for the note the two chords share and keep that finger down."),
        song("when-the-saints", "When the Saints uses exactly these three shapes in the left hand."),
        song("ode-to-joy", "Ode to Joy moves between C and G with B at the bottom."),
    ]),
    lesson("p3.4", "Broken chords and arpeggios", "Play the notes of a chord one at a time, evenly.", 10, ["p.brokenChords", "p.arpeggios"], [
        text("A broken chord plays the notes of a chord one after another instead of together. When the pattern climbs through the chord and carries on into the next octave, it is called an arpeggio."),
        text("Keep the hand shape of the chord while you play the notes separately: the fingers stay near their keys, and your forearm carries the hand a little sideways. Don't twist your wrist."),
        chords([chord("C"), chord("F"), chord("G"), chord("C")], ["C", "F", "G", "C"], "Hold each chord first, then play it note by note, low to high and back down."),
        play_chord("Hold C major in root position. Then, keeping the shape, play the notes one at a time.", chord("C")),
        play_chord("Now hold G major in first inversion (B at the bottom), and play it the same way.", chord("G", "major", 1), True),
        text("Over two octaves your hand has to change place, as in a scale. In C major the right hand plays "
             "C E G with 1 2 3, takes the next C with the thumb, plays C E G with 1 2 3 again, and ends on the top C "
             "with 5. The left hand starts on the little finger, 5 4 2 1, then 4 2 1. Coming down, use the same fingers "
             "in reverse. Finger 5 plays only the first or last note, never inside the run."),
        keyboard([48, 52, 55, 60, 64, 67, 72], ["1", "2", "3", "1", "2", "3", "5"], "Right hand, C major arpeggio, two octaves."),
        keyboard([36, 40, 43, 48, 52, 55, 60], ["5", "4", "2", "1", "4", "2", "1"], "Left hand, C major arpeggio, two octaves."),
        text("G major, F major and A minor use exactly the same fingers as C: right hand 1 2 3, 1 2 3, 5; left hand "
             "5 4 2 1, 4 2 1. In each of them the thumb lands on the root, a white key, in every octave."),
        keyboard([55, 59, 62, 67, 71, 74, 79], ["1", "2", "3", "1", "2", "3", "5"], "Right hand, G major arpeggio: G B D."),
        keyboard([53, 57, 60, 65, 69, 72, 77], ["1", "2", "3", "1", "2", "3", "5"], "Right hand, F major arpeggio: F A C."),
        keyboard([57, 60, 64, 69, 72, 76, 81], ["1", "2", "3", "1", "2", "3", "5"], "Right hand, A minor arpeggio: A C E."),
        text("D, E, A and B major have a black key in the middle. The right hand stays 1 2 3, 1 2 3, 5, but the left hand "
             "uses finger 3 instead of 4 for that black key: 5 3 2 1, 3 2 1."),
        keyboard([38, 42, 45, 50, 54, 57, 62], ["5", "3", "2", "1", "3", "2", "1"], "Left hand, D major arpeggio: D F♯ A."),
        text("When you are ready: the keys with more black notes. The thumb still plays only white keys, so the fingers "
             "change. E♭, A♭ and D♭ major, and C♯, F♯ and G♯ minor (black, white, black): right hand 2 1 2 4, 1 2 4; "
             "left hand 2 1 4 2, 1 4 2. The thumb takes the one white note of the chord."),
        keyboard([51, 55, 58, 63, 67, 70, 75], ["2", "1", "2", "4", "1", "2", "4"], "Right hand, E♭ major arpeggio: E♭ G B♭. The thumb plays G."),
        keyboard([39, 43, 46, 51, 55, 58, 63], ["2", "1", "4", "2", "1", "4", "2"], "Left hand, E♭ major arpeggio."),
        text("B♭ major: right hand 2 1 2 4, 1 2 4; left hand 3 2 1, 3 2 1, 3. B♭ minor: right hand 2 3 1, 2 3 1, 2; "
             "left hand 3 2 1, 3 2 1, 3."),
        keyboard([58, 62, 65, 70, 74, 77, 82], ["2", "1", "2", "4", "1", "2", "4"], "Right hand, B♭ major arpeggio: B♭ D F."),
        keyboard([34, 38, 41, 46, 50, 53, 58], ["3", "2", "1", "3", "2", "1", "3"], "Left hand, B♭ major arpeggio."),
        text("Two chords have no white key at all: F♯ major (F♯ A♯ C♯) and E♭ minor (E♭ G♭ B♭). There the thumb has to "
             "play the black root, with the C major fingers: right hand 1 2 3, 1 2 3, 5. Left hand: F♯ major 5 3 2 1, "
             "3 2 1; E♭ minor 5 4 2 1, 4 2 1."),
        keyboard([54, 58, 61, 66, 70, 73, 78], ["1", "2", "3", "1", "2", "3", "5"], "Right hand, F♯ major arpeggio: the thumb on the black F♯."),
        text("The thumb has further to go here than in a scale. Start early, and let your forearm travel sideways. A tiny gap "
             "where your hand changes place is fine. Never force a stretch."),
        text("Evenness matters more than speed. Start slowly with a steady beat. The app's timing spread figure tells you how even the notes were after a clean run."),
        song("prelude-in-c", "Bach's Prelude in C is one broken chord per bar: the best possible arpeggio study."),
        song("auld-lang-syne", "Auld Lang Syne has broken chords in the left hand under the tune."),
    ], sources=["Arpeggio fingering: R. T. Kelley, Arpeggio Fingering Chart, and J. Morin, Scale & Arpeggio Fingerings for Piano (two octaves)."]),
])

C_ = chord("C")
unit("P5", "pianoTechnique", 7, "Playing from chord symbols", "Turn a melody and a few chord letters into a full piano part.", [
    lesson("p5.1", "Reading chord symbols", "What C, Am, G7 and F/C mean on a lead sheet.", 8, ["p.leadSheet", "m.triads"], [
        text("Pop songs, hymns and jazz standards are often written as a lead sheet: just the melody, with chord symbols above it. The pianist makes up the accompaniment from the symbols."),
        text("A capital letter alone means a major chord (G). A small m means minor (Am). A 7 adds the dominant seventh (G7). A slash names the bass note: F/C means an F chord with C at the bottom."),
        chords([chord("C"), chord("A", "minor"), chord("G", "dominant7"), chord("F", "major", 2)], ["C", "Am", "G7", "F/C"]),
        choice("What does Dm mean?", ["D major", "D minor", "D diminished", "D with a seventh"], 1, "A small m means minor: D minor is D – F – A."),
        choice("What is the lowest note of G/B?", ["G", "B", "D", "It depends"], 1, "The note after the slash is the bass: G major with B at the bottom."),
        gen("chordPlay", 6, "Play each chord from its name.", keys=["C", "G", "F", "D", "A", "E"], qualities=["major", "minor"]),
        play_chord("Play G7.", chord("G", "dominant7")),
    ]),
    lesson("p5.2", "Left-hand patterns", "Four ways to turn a chord symbol into an accompaniment.", 12, ["p.leadSheet", "p.brokenChords"], [
        text("Once you know the chord, the left hand can play it in different ways. Choose the pattern to suit the song."),
        text("1. Block chord: all three notes together, held for the bar. Calm and simple."),
        text("2. Root and fifth: just the two outer notes, an open sound that leaves room for the melody. In C that is C and G."),
        text("3. Broken chord: root, fifth, then the third an octave up, for example C – G – E, repeated. Good for flowing ballads."),
        text("4. Root then chord: a low root on beat 1, then the chord on beats 2 and 3 (or 2, 3 and 4). This is the waltz or march pattern."),
        keyboard([48, 55, 64], ["C", "G", "E"], "The broken-chord pattern in C: root, fifth, third."),
        progression("With the left hand, hold each chord as a block: C, then F, then G, then C. Then try the other patterns on your own.",
                    [chord("C"), chord("F"), chord("G"), chord("C")], ["C", "F", "G", "C"],
                    "The app checks block chords. The other three patterns use the same notes, spread out in time."),
        song("brahms-lullaby", "The Lullaby uses root-then-chord in three-time."),
        song("auld-lang-syne", "Auld Lang Syne uses the broken-chord pattern."),
        text("Lesson P5.4 has each of these patterns written out to play, and P5.5 adds Alberti, stride and boogie basses."),
    ]),
    lesson("p5.3", "The four-chord song in any key", "I–V–vi–IV with smooth inversions, in C, G and F.", 12, ["p.leadSheet", "p.inversions", "m.roman"], [
        text("Many popular songs use the same four chords: I, V, vi and IV. Learn them in a few keys with smooth inversions and you can accompany a great many tunes."),
        text("In C major they are C, G, Am and F. Play C in root position, then G with B at the bottom, then A minor in root position, then F with C at the bottom. Each change moves the hand very little."),
        chords([chord("C"), chord("G", "major", 1), chord("A", "minor"), chord("F", "major", 2)], ["C", "G/B", "Am", "F/C"]),
        progression("Play I–V–vi–IV in C with these inversions.", [chord("C"), chord("G", "major", 1), chord("A", "minor"), chord("F", "major", 2)],
                    ["C", "G/B", "Am", "F/C"]),
        text("In G major the same four chords are G, D, Em and C."),
        progression("Play I–V–vi–IV in G: G, then D with F♯ at the bottom, then E minor, then C with G at the bottom.",
                    [chord("G"), chord("D", "major", 1), chord("E", "minor"), chord("C", "major", 2)], ["G", "D/F♯", "Em", "C/G"]),
        text("In F major they are F, C, Dm and B♭."),
        progression("Play I–V–vi–IV in F: F, then C with E at the bottom, then D minor, then B♭ with F at the bottom.",
                    [chord("F"), chord("C", "major", 1), chord("D", "minor"), chord("Bb", "major", 2)], ["F", "C/E", "Dm", "B♭/F"]),
        gen("romanPlay", 6, "Play the chord for each numeral. Any position is fine.", keys=["C", "G", "F", "D"], degrees=[1, 4, 5, 6]),
    ]),
    lesson("p5.4", "Left-hand patterns to play", "Block chords, root and fifth, broken chords and the waltz bass, each on C, F, G, C.", 15, ["p.leadSheet", "p.brokenChords"], [
        text("Here are the four patterns from P5.2, written out on the same chords: C, F, G and back to C. The F and G chords are the inversions nearest to C (F with C at the bottom, G with B at the bottom), so the hand hardly moves and you can watch the music, not your hand."),
        text("Play each one at your own pace first: the music waits for every note. The finger numbers are a suggestion; a teacher has not checked them."),
        pattern("Block chords on C, F, G, C", "[C3 E3 G3]:w | [C3 F3 A3]:w | [B2 D3 G3]:w | [C3 E3 G3]:w",
                caption="1. Block chords: all three notes together, held for the bar."),
        pattern("Root and fifth on C, F, G, C", "[C3 G3]:w | [F2 C3]:w | [G2 D3]:w | [C3 G3]:w",
                caption="2. Root and fifth: the two outer notes of each chord, with the root at the bottom. The hand moves a little for F and G."),
        pattern("Broken chords on C, F, G, C", "C3:q/5 E3/3 G3/1 E3/3 | C3/5 F3/2 A3/1 F3/2 | B2/5 D3/3 G3/1 D3/3 | [C3 E3 G3]:w",
                caption="3. Broken chord: the chord's notes one at a time, up and back down. Keep the notes joined, like a soft harp."),
        pattern("Waltz bass on C, F, G, C", "C3:q/5 [E3 G3]:q [E3 G3]:q | C3:q/5 [F3 A3]:q [F3 A3]:q | B2:q/5 [D3 G3]:q [D3 G3]:q | C3:q/5 [E3 G3]:h",
                time="3/4", caption="4. Root then chord, in three-time: the bass note on beat 1, a lighter chord on beats 2 and 3. Oom-pah-pah."),
        text("Now put a tune over the broken chords. The right hand stays in the C position (thumb on middle C). Keep the left hand softer than the tune."),
        pattern("A tune over broken chords", "C3:q/5 E3/3 G3/1 E3/3 | C3/5 F3/2 A3/1 F3/2 | B2/5 D3/3 G3/1 D3/3 | [C3 E3 G3]:w", rh="E4:q/3 F4/4 G4:h/5 | F4:q/4 G4/5 F4:h/4 | D4:q/2 E4/3 F4/4 D4/2 | C4:w/1", hand="both",
                caption="Both hands, at your own pace."),
        pattern("Broken chords in time", "C3:q/5 E3/3 G3/1 E3/3 | C3/5 F3/2 A3/1 F3/2 | B2/5 D3/3 G3/1 D3/3 | [C3 E3 G3]:w", mode="rhythm", tempo=72, tempo_percent=80,
                caption="Last, the broken chords with the metronome. Count yourself in during the clicks."),
    ]),
    lesson("p5.5", "Alberti, stride and boogie", "Three classic left-hand patterns: the Alberti bass, the stride bass of ragtime, and the boogie-woogie walking bass.", 15, ["p.leadSheet", "p.brokenChords"], [
        text("Three more ways to play the same chords, each with its own style. They are harder than the patterns in P5.4: take them slowly, at your own pace first."),
        text("Alberti bass: lowest note, highest, middle, highest, in even eighth notes. Mozart and Haydn used it all the time. The thumb plays every other note, so keep it light, and let the lowest note of each group sound a little more."),
        pattern("Alberti bass on C, F, G, C", "C3:e/5 G3/1 E3/3 G3/1 C3/5 G3/1 E3/3 G3/1 | C3/5 A3/1 F3/2 A3/1 C3/5 A3/1 F3/2 A3/1 | B2/5 G3/1 D3/3 G3/1 B2/5 G3/1 D3/3 G3/1 | C3:e/5 G3/1 E3/3 G3/1 [C3 E3 G3]:h"),
        pattern("Alberti bass in time", "C3:e/5 G3/1 E3/3 G3/1 C3/5 G3/1 E3/3 G3/1 | C3/5 A3/1 F3/2 A3/1 C3/5 A3/1 F3/2 A3/1 | B2/5 G3/1 D3/3 G3/1 B2/5 G3/1 D3/3 G3/1 | C3:e/5 G3/1 E3/3 G3/1 [C3 E3 G3]:h",
                mode="rhythm", tempo=72, tempo_percent=70, caption="The same, with the metronome: even eighth notes, no bumps."),
        text("Stride bass: a low bass note on beats 1 and 3 and a chord in the middle of the keyboard on beats 2 and 4. The hand jumps every beat. Look at the next keys as soon as you have played, then move your whole hand across in a low arc. Try to touch the new keys before you play them. Ragtime is built on this pattern."),
        pattern("Stride bass on C, F, G7, C", "C2:q/5 [E3 G3 C4]:q G2:q/5 [E3 G3 C4]:q | F2:q/5 [F3 A3 C4]:q C2:q/5 [F3 A3 C4]:q | G2:q/5 [F3 G3 B3]:q D2:q/5 [F3 G3 B3]:q | C2:q/5 [E3 G3 C4]:q C2:h/5"),
        song("penny-rag", "Penny Rag uses a gentle stride bass."),
        text("Boogie-woogie bass: the chord's notes walking up and back in eighth notes: root, third, fifth, sixth, flat seventh, and down again. It is the left hand of countless blues pieces. Keep the eighths even here, as the app checks them; once it is easy, try them long-short (swung) on your own."),
        pattern("Boogie bass on C, F, G, C", "C3:e/5 E3/4 G3/3 A3/2 Bb3/1 A3/2 G3/3 E3/4 | F2/5 A2/4 C3/3 D3/2 Eb3/1 D3/2 C3/3 A2/4 | G2/5 B2/4 D3/3 E3/2 F3/1 E3/2 D3/3 B2/4 | C3:e/5 E3/4 G3/3 A3/2 [C3 G3]:h"),
        song("neon-pinwheel-boogie", "Neon Pinwheel Boogie has a boogie left hand under a twelve-bar blues."),
    ], sources=["Pattern names and descriptions: standard accompaniment patterns (Alberti bass, stride, boogie-woogie bass); the exercises here are written for this app."]),
])

unit("P4", "pianoTechnique", 5, "Touch, balance and pedal", "Joining notes, keeping the melody on top, and using the right pedal cleanly.", [
    lesson("p4.1", "Legato: joining the notes", "Release each key as the next one goes down.", 8, ["p.legato"], [
        text("Legato means smoothly connected. On the piano you get it by releasing each key at the moment the next key goes down, so the sounds join with no gap and no blur."),
        text("The app measures this directly: for each pair of notes it compares when you released the first with when you pressed the second. A small overlap is legato. A gap means the notes were detached. A long overlap means two notes were sounding at once."),
        play_scale("Play C major, right hand, as smoothly as you can. Then read the legato figure in the result.", "C", "major", "right"),
        text("If the result shows gaps, hold each key until the next note sounds, then let it go. If it shows long overlaps, let go a little sooner. Play it again and listen: no gap, and no blur."),
        text("Staccato is the opposite of legato: a small gap between the notes, so each one sounds short and detached. Release the key sooner. Do not hit harder. A piece can mix the two. In the Minuet in G the quarter notes are lightly detached and the eighth notes stay smooth."),
        song("amazing-grace", "Amazing Grace is a good piece for a singing, joined-up melody."),
    ]),
    lesson("p4.2", "Melody over accompaniment", "Make one hand louder than the other on purpose.", 8, ["p.dynamics"], [
        text("In most pieces one hand carries the tune and the other supports it. The tune should be clearly louder. This is hard at first because the hands want to do the same thing."),
        text("Practise it away from a piece. Play the same five notes in both hands, and let the right hand sink into the keys with more arm weight while the left hand stays close to the keys and plays lightly."),
        text("After you play a piece with both hands, the app shows the balance: the average loudness of the right hand minus the left. For a right-hand tune this should be clearly positive. The number depends on your piano's Key Touch setting, so compare it only with your own earlier results."),
        choice("You play a piece where the right hand has the tune. The app reports a balance of −12. What does that mean?",
               ["The right hand was louder, as it should be", "The left hand was louder than the tune", "You played 12 wrong notes", "The tempo was 12% slow"], 1,
               "Balance is right-hand loudness minus left-hand loudness. A negative number means the left hand was louder than the tune, so lighten the left hand."),
        song("auld-lang-syne", "In Auld Lang Syne the left-hand broken chords should stay well under the tune."),
        song("brahms-lullaby", "In the Lullaby the two soft chords in each bar must be quieter than the melody."),
    ]),
    lesson("p4.3", "The right pedal", "Change the pedal just after the new chord, not before.", 8, ["p.pedal"], [
        text("The right pedal lifts the dampers so notes keep sounding after you release the keys. It joins chords that the hands cannot join, but if you hold it through a change of chord the two harmonies blur together."),
        text("The clean way is called legato pedaling. Keep your heel on the floor. Play the new chord, and as it sounds, or a split second after, let the pedal come all the way up and press it straight down again. The foot goes up as the hands go down. Listen: the old chord should be gone."),
        text("The common mistake is to lift and press the pedal before the new chord, which leaves a gap in the sound, or not to lift it at all. The app can time your pedal against the chord changes when your pedal is connected."),
        choice("When should the pedal come up in legato pedaling?",
               ["Just before the new chord, to clear the old one", "As the new chord sounds, or just after", "Half-way through the bar", "Never; hold it down"], 1,
               "Lift as the new chord sounds and press again straight away. That clears the old harmony while the new one is held by your fingers."),
        song("gymnopedie-1", "Gymnopédie No. 1 needs one pedal change on each bass note."),
    ]),
    lesson("p4.5", "Changing fingers on a repeated note", "Play the same key again with a different finger, to move the hand without a jump.", 8, ["p.legato"], [
        text("Up to level 3 the music keeps one finger on a repeated note. From level 4 the finger numbers sometimes "
             "change on a repeated key, for example 3 then 1. That is not a mistake: the second finger puts the hand "
             "where the next notes need it, so the hand never has to jump."),
        keyboard([64], ["3→1"], "The same E twice: first with finger 3, then with the thumb."),
        text("To change fingers on a repeat, play the first note, let the key rise, and have the new finger ready right "
             "above it. Move the hand while the key is coming up, not after."),
        text("A second kind is a silent change. Hold the key down with one finger, slide another finger onto it, and "
             "lift the first one, all without letting the key rise. The note keeps sounding and the hand is now free "
             "to move. Pianists use it to join notes legato when no other fingering can."),
        checklist([
            "Practise slowly: say the new finger number out loud before you play the repeat.",
            "Keep your wrist loose. The change comes from the fingers and a small sideways move of the hand.",
            "On a silent change, the key must not come up: listen for an unbroken note.",
            "If a change feels awkward, ask a teacher. The app's finger numbers are drafts.",
        ]),
        song("old-french-song", "Tchaikovsky's Old French Song changes fingers on a repeated note four times."),
        song("traumerei", "Träumerei's slow, joined-up melody is the place to try a silent change."),
        song("fur-elise-complete", "Für Elise (complete) changes fingers on repeated notes in its quicker passages."),
    ], sources=["Fingering guide (owner's research, corrected): planned finger substitution before Träumerei, a hypothesis to check with a teacher."]),
])

# ---------------------------------------------------------------- Music theory

unit("M1", "musicTheory", 1, "Rhythm and meter", "How long notes last and how beats are grouped.", [
    lesson("m1.1", "Note values and time signatures", "Whole, half, quarter, eighth, and what the two numbers mean.", 8, ["m.rhythm"], [
        text("Each note value lasts half as long as the one before: a whole note equals two half notes, a half note equals two quarter notes, a quarter note equals two eighth notes, and an eighth equals two sixteenths."),
        text("A dot after a note adds half of its length again. A dotted half note lasts three quarter notes; a dotted quarter lasts three eighths."),
        text("A time signature has two numbers. The top number says how many beats are in each bar (also called a measure). The bottom number says which note value gets one beat: 4 means a quarter note. So 3/4 means three quarter-note beats in each bar."),
        choice("How many quarter notes last as long as one dotted half note?", ["Two", "Three", "Four", "Six"], 1, "A half note is two quarters, and the dot adds half again: three."),
        choice("In 4/4 time, how many eighth notes fill one bar?", ["Four", "Six", "Eight", "Sixteen"], 2, "Four quarter-note beats, two eighths in each: eight."),
        choice("A piece is in 3/4. Which of these fills exactly one bar?", ["A whole note", "A dotted half note", "Two half notes", "Four quarter notes"], 1, "Three quarter beats equal one dotted half note."),
        text("Some tunes begin before the first full bar. Those opening notes are called a pickup, and the last bar of the piece is shortened to make up for them."),
        song("amazing-grace", "Amazing Grace is in 3/4 and starts with a one-beat pickup."),
    ]),
    lesson("m1.2", "Six-eight time", "Two big beats, each divided in three.", 6, ["m.compoundMeter"], [
        text("In 6/8 there are six eighth notes in a bar, but they are felt in two groups of three. You count two beats per bar, and each beat is a dotted quarter note."),
        text("That grouping is what separates 6/8 from 3/4. Both hold six eighth notes, but 3/4 has three beats divided in two, and 6/8 has two beats divided in three."),
        choice("How many main beats do you feel in a bar of 6/8?", ["Two", "Three", "Six", "Eight"], 0, "Two dotted-quarter beats, each made of three eighths."),
        choice("Which note gets one main beat in 6/8?", ["An eighth note", "A quarter note", "A dotted quarter note", "A half note"], 2, "Three eighths make a dotted quarter."),
        song("greensleeves", "Greensleeves is in 6/8: listen for long–short, long–short in each beat."),
    ]),
])

unit("M2", "musicTheory", 2, "Intervals", "The distance between two notes, by name and by ear.", [
    lesson("m2.1", "Naming intervals", "Count the letter names, then count the half steps.", 10, ["m.intervals"], [
        text("An interval is the distance from one note to another. Its number comes from counting letter names, including both ends: C up to E is C, D, E, so it is a third. C up to G is a fifth."),
        text("The number alone is not enough, because thirds come in two sizes. Count half steps to find the quality. A major third is four half steps; a minor third is three. A perfect fifth is seven half steps; a perfect fourth is five."),
        keyboard([60, 64, 67], ["C", "E", "G"], "C to E is a major third. C to G is a perfect fifth."),
        choice("What is the interval from C up to E?", ["Major second", "Minor third", "Major third", "Perfect fourth"], 2, "Three letter names (C, D, E) and four half steps: a major third."),
        choice("How many half steps are in a perfect fifth?", ["Five", "Six", "Seven", "Eight"], 2, "Seven half steps, for example C up to G."),
        gen("intervalName", 6, "Name each interval.", semitones=[2, 3, 4, 5, 7, 12]),
        gen("intervalPlay", 5, "Now play the note the app asks for.", semitones=[2, 3, 4, 5, 7]),
    ]),
    lesson("m2.2", "Hearing intervals", "Tell a third from a fifth by sound.", 8, ["m.intervals"], [
        text("Each interval has its own sound. A major third sounds bright and settled, like the start of a major chord. A minor third sounds darker. A perfect fifth sounds open and hollow. An octave sounds like the same note, higher."),
        text("The app plays two notes, one after the other and then together. Choose the interval you hear. You can listen as many times as you like."),
        gen("earInterval", 8, semitones=[3, 4, 7, 12]),
        text("When you can tell these four apart reliably, the next step is to add the perfect fourth and the major second."),
        gen("earInterval", 8, semitones=[2, 3, 4, 5, 7, 12]),
    ]),
])

unit("M3", "musicTheory", 3, "Keys", "Major and minor scales, key signatures, and how keys are related.", [
    lesson("m3.1", "How a major scale is built", "One pattern of whole and half steps gives every major scale.", 8, ["m.majorKeys"], [
        text("Every major scale follows the same pattern of steps: whole, whole, half, whole, whole, whole, half. Start on C and the pattern lands on white keys only. Start on any other note and you need black keys to keep the pattern."),
        scale("C", "major", "right"),
        text("Each letter name is used exactly once. That is why G major has F♯ rather than G♭: the scale already has a G, and it needs some kind of F."),
        scale("G", "major", "right", "G major: the seventh note is F♯."),
        choice("Where are the half steps in a major scale?", ["Between notes 2–3 and 6–7", "Between notes 3–4 and 7–8", "Between notes 1–2 and 5–6", "Between notes 4–5 and 7–8"], 1,
               "Whole, whole, half, whole, whole, whole, half: the half steps fall between 3–4 and 7–8."),
        gen("scaleNotes", 6, "Work out the note from the pattern.", keys=["C", "G", "D", "F", "Bb", "A"]),
    ]),
    lesson("m3.2", "Key signatures", "Sharps and flats arrive in a fixed order.", 8, ["m.majorKeys"], [
        text("A key signature at the start of each line tells you which notes are sharp or flat throughout the piece, so they do not have to be marked every time."),
        text("Sharps are always added in the same order: F, C, G, D, A, E, B. Each new sharp key starts a fifth higher than the last: C (none), G (one), D (two), A (three), E (four)."),
        text("Flats are added in the opposite order: B, E, A, D, G, C, F. Each new flat key starts a fifth lower: C (none), F (one), B♭ (two), E♭ (three), A♭ (four). Arranged in a ring, this is the circle of fifths."),
        choice("Which sharp is added first?", ["C♯", "F♯", "G♯", "B♯"], 1, "The order of sharps starts with F♯. G major has just that one."),
        choice("D major has two sharps. Which are they?", ["F♯ and C♯", "F♯ and G♯", "C♯ and D♯", "B♭ and E♭"], 0, "The first two sharps in order: F♯ and C♯."),
        gen("keySignature", 8, keys=["C", "G", "D", "A", "E", "F", "Bb", "Eb"]),
    ]),
    lesson("m3.3", "Minor keys", "Every major key has a minor partner with the same signature.", 8, ["m.minorKeys"], [
        text("Each major key shares its key signature with one minor key, called its relative minor. The relative minor starts on the sixth note of the major scale, which is three half steps below the major keynote. C major and A minor share a signature; so do G major and E minor."),
        scale("A", "naturalMinor", "right", "A natural minor: the notes of C major, starting on A."),
        text("Minor-key music usually raises the seventh note by a half step so that it leads firmly back to the keynote. The key signature does not show this, so it appears as a sharp or natural written in the music. In A minor it is G♯."),
        choice("What is the relative minor of C major?", ["C minor", "E minor", "A minor", "D minor"], 2, "The sixth note of C major is A."),
        choice("What is the relative minor of G major?", ["E minor", "B minor", "G minor", "D minor"], 0, "The sixth note of G major is E. Both keys have one sharp."),
        gen("keySignature", 5, "Minor keys use their relative major's signature.", keys=["Am", "Em", "Dm", "Bm", "Gm"]),
        song("greensleeves", "Greensleeves is in A minor."),
        song("fur-elise", "Für Elise is in A minor too: look for the raised seventh, G♯."),
    ]),
])

unit("M4", "musicTheory", 4, "Chords", "How chords are built, how they belong to a key, and the progressions you meet most.", [
    lesson("m4.1", "Four kinds of triad", "Major, minor, diminished and augmented.", 10, ["m.triads"], [
        text("A triad stacks two thirds. The order of the thirds gives its quality. Major: a major third with a minor third on top. Minor: a minor third with a major third on top. Diminished: two minor thirds. Augmented: two major thirds."),
        chords([chord("C"), chord("C", "minor"), chord("C", "diminished"), chord("C", "augmented")], ["major", "minor", "diminished", "augmented"]),
        text("Chord symbols name the root and the quality. A letter alone means major (C). A small m means minor (Cm). Then dim and aug."),
        choice("Which notes make a D minor chord?", ["D – F♯ – A", "D – F – A", "D – F – A♭", "D – G – A"], 1, "A minor third above D is F, and a major third above F is A."),
        gen("chordSpell", 6, "Choose the notes of each chord.", keys=["C", "G", "F", "D", "A", "E", "Bb"], qualities=["major", "minor"]),
        text("Now by ear. The app plays a chord; decide whether it is major or minor."),
        gen("earChord", 8, qualities=["major", "minor"]),
    ]),
    lesson("m4.2", "Chords in a key", "Build a triad on each note of the scale and number them.", 10, ["m.roman"], [
        text("Build a triad on each note of a major scale, using only notes of that scale, and you get seven chords. They are numbered with Roman numerals. Capital numerals are major chords and small ones are minor."),
        chords([chord("C"), chord("D", "minor"), chord("E", "minor"), chord("F"), chord("G"), chord("A", "minor"), chord("B", "diminished")],
               ["I", "ii", "iii", "IV", "V", "vi", "vii°"], "The seven chords of C major."),
        text("The pattern is the same in every major key: I, IV and V are major; ii, iii and vi are minor; vii is diminished. So if you know a song as I–IV–V, you can play it in any key."),
        text("I is home. V pulls strongly back to I. IV moves away from home more gently."),
        choice("In any major key, which three chords are major?", ["I, ii and iii", "I, IV and V", "ii, iii and vi", "IV, V and vi"], 1, "I, IV and V are the three major chords."),
        gen("romanName", 6, keys=["C", "G", "F", "D"], degrees=[1, 2, 4, 5, 6]),
        gen("romanPlay", 6, "Play each chord. Any position is fine.", keys=["C", "G", "F", "D"], degrees=[1, 4, 5, 6]),
    ]),
    lesson("m4.3", "Progressions you will meet everywhere", "I–IV–V–I and I–V–vi–IV.", 10, ["m.cadences", "m.roman"], [
        text("A few chord patterns turn up in thousands of pieces. The most basic is I–IV–V–I: leave home, move away, build tension, come back."),
        progression("Play I–IV–V–I in C major.", [chord("C"), chord("F"), chord("G"), chord("C")], ["I", "IV", "V", "I"],
                    "C – F – G – C. The move from V to I at the end is called an authentic cadence, the strongest ending in tonal music."),
        text("The ending V–I sounds finished. Ending on V instead sounds like a question and is called a half cadence. IV–I is the gentle plagal cadence, the sound of Amen."),
        progression("Play I–IV–V–I in G major.", [chord("G"), chord("C"), chord("D"), chord("G")], ["I", "IV", "V", "I"]),
        text("A second pattern, I–V–vi–IV, is behind a great many popular songs."),
        progression("Play I–V–vi–IV in C major.", [chord("C"), chord("G"), chord("A", "minor"), chord("F")], ["I", "V", "vi", "IV"], "C – G – Am – F."),
        choice("Which pair of chords makes the strongest ending?", ["IV to I", "V to I", "I to V", "ii to iii"], 1, "V to I is the authentic cadence."),
        song("canon-in-d", "The Canon in D repeats one eight-chord pattern throughout: I–V–vi–iii–IV–I–IV–V."),
    ]),
    lesson("m4.5", "Chords in a minor key", "Why V is major in a minor key.", 8, ["m.roman", "m.minorKeys"], [
        text("Build triads on the notes of a minor key and you get i, iv and v as minor chords. But music in minor almost always raises the seventh note, which turns v into a major chord, V. That major V pulls strongly home to i, just as in a major key."),
        chords([chord("A", "minor"), chord("D", "minor"), chord("E"), chord("A", "minor")], ["i", "iv", "V", "i"], "A minor: Am – Dm – E – Am. The G♯ in the E chord is the raised seventh."),
        progression("Play i–iv–V–i in A minor.", [chord("A", "minor"), chord("D", "minor"), chord("E"), chord("A", "minor")], ["i", "iv", "V", "i"]),
        choice("In A minor, which note makes the V chord major?", ["G", "G♯", "F♯", "C♯"], 1, "E major is E – G♯ – B. G♯ is the raised seventh of A minor."),
        gen("romanName", 6, keys=["Am", "Em", "Dm"], degrees=[1, 4, 5, 6]),
        song("greensleeves", "Greensleeves moves between A minor and E major."),
    ]),
    lesson("m4.4", "Seventh chords", "Add one more third on top of a triad.", 8, ["m.seventhChords"], [
        text("Stack one more third on a triad and you get a four-note seventh chord. The most important is the dominant seventh, built on the fifth note of the key: a major triad with a minor seventh above the root. In C major it is G7: G, B, D, F."),
        chords([chord("G", "dominant7"), chord("C")], ["V7", "I"], "G7 pulls to C even more strongly than plain G."),
        text("Two others are common. A major seventh chord (Cmaj7: C, E, G, B) sounds soft and open. A minor seventh chord (Dm7: D, F, A, C) is the usual chord on ii."),
        choice("Which notes make G7?", ["G – B – D – F♯", "G – B♭ – D – F", "G – B – D – F", "G – B – D♯ – F"], 2, "A G major triad (G, B, D) plus F, a minor seventh above G."),
        play_chord("Play G7.", chord("G", "dominant7")),
        play_chord("Play C major seventh (Cmaj7).", chord("C", "major7")),
        play_chord("Play D minor seventh (Dm7).", chord("D", "minor7")),
        gen("chordSpell", 5, keys=["C", "G", "D", "F", "A"], qualities=["dominant7", "major7", "minor7"]),
        song("prelude-in-c", "Bach's Prelude in C spells out one chord per bar. The second bar is a D minor seventh chord over C."),
        song("gymnopedie-1", "The opening of Gymnopédie No. 1 rocks between two major seventh chords."),
    ]),
])

# The owner asked for a tutorial on hand positions, moving the hand and playing common chord patterns, with
# examples from the songs. Every example bar was checked with `pianotool positions <song>`: the five keys each hand
# covers, where the music's finger numbers make it move, and the chord fingers the hint strip shows.
unit("P6", "pianoTechnique", 2, "Hand positions and moving the hand",
     "Five fingers over five keys, moving the whole hand to a new place, and changing chords with the least motion, all in songs from the list.", [
    lesson("p6.1", "Five fingers, five keys", "A hand position: one finger over each of five neighbouring keys.", 7, ["p.handPositions", "p.keyboard"], [
        text("Most easy pieces keep each hand over five neighbouring white keys, one finger per key, and leave it there. "
             "That is a hand position. The fingers are numbered the same way in both hands: 1 is the thumb, 5 the little finger."),
        keyboard([60, 62, 64, 65, 67], ["1", "2", "3", "4", "5"], "Right hand in C position: thumb on middle C."),
        keyboard([48, 50, 52, 53, 55], ["5", "4", "3", "2", "1"], "Left hand in C position, an octave lower: little finger on C, thumb on G."),
        text("A position is named after its lowest key. In the right hand the thumb plays it; in the left hand the little finger does."),
        checklist([
            "Rest every fingertip on its key, even the fingers that are not playing yet.",
            "Let your fingers keep their natural curve, neither flat nor curled up tight. The thumb rests on its side corner.",
            "Start with your wrist about level with your hand, not sagging and not arched. Keep it loose, so it can move as you play.",
            "Play from the key's surface: let each finger fall, then let the key come back up under it.",
        ], "At the piano, put your right hand in C position and check:"),
        text(HEARS),
        text("In the app, choose Hands, then Drawn hands, and the practice screen draws each hand where the music's finger numbers put it. "
             "The numbers sit on the keys, and the finger that plays next is filled in. It is advice from the music, not a picture of your hands."),
        song("first-spark", "First Spark keeps the right hand in C position for the whole song, and the left hand holds one note or a fifth each bar."),
        text("Play the first four bars of First Spark with the right hand. Find the position before you start, then keep it: every note is under a finger already."),
        phrase("first-spark", 0, 3, "right"),
        text("Now the left hand: a fifth, C and G together, with fingers 5 and 1, then single notes. Then both hands together, still at your own pace."),
        phrase("first-spark", 0, 3, "left"),
        phrase("first-spark", 0, 3, "both"),
        choice("Your right hand is in C position. Which finger plays E?", ["Finger 2", "Finger 3", "Finger 4", "The thumb"], 1,
               "C D E F G under fingers 1 2 3 4 5: E is the third key, so finger 3."),
        choice("Your left hand is in C position, from C up to G. Which finger plays G?", ["Finger 5", "Finger 3", "Finger 1, the thumb", "Finger 2"], 2,
               "In the left hand the little finger is on the lowest key, C, so the thumb is on the highest, G."),
        song("when-the-saints", "When the Saints keeps the right hand in C position all the way through."),
    ]),
    lesson("p6.2", "Moving to a new position", "When the tune leaves the five keys, move the whole hand early and land on the right finger.", 8, ["p.handPositions"], [
        text("Tunes do not stay on five keys for ever. There are three ways to reach a key outside the position: move the whole hand "
             "(this lesson), pass the thumb under or cross a finger over it, as in a scale (lesson \"C major and the thumb crossing\"), "
             "or change fingers on a repeated note (lesson \"Changing fingers on a repeated note\")."),
        text("A move has three parts. Know where: which finger goes on which key. Know when: on the note before, a long note or a rest, "
             "not in the middle of quick notes. Then move the whole hand at once, keeping its shape, so the named finger lands on its key "
             "and the others fall over the next keys. Do not reach for the note with one finger stretched out."),
        text("The practice screen shows each move one note early, under the music: the hand (R or L), an arrow the way it goes, "
             "and the finger on its key, for example \"R ← Move ① to G\". The hint strip shows the same picture for the bar."),
        text("Ode to Joy has one move away and one back. In bar 12 the melody drops to the G below middle C: the right hand moves down so "
             "the thumb plays it. In bar 13 the tune starts again on E, and the hand moves back to C position, finger 3 on E."),
        keyboard([55, 57, 59, 60, 62], ["1", "2", "3", "4", "5"], "Bar 12: the right hand moved down, thumb on G."),
        keyboard([60, 62, 64, 65, 67], ["1", "2", "3", "4", "5"], "Bar 13: back in C position, finger 3 on E."),
        text("Play bars 11 to 13 with the right hand at your own pace. Move during the half note G, so you are ready for E."),
        phrase("ode-to-joy", 10, 12, "right"),
        text("Now the same bars in time, a little slower than the song. The move has to happen during the long note, not after it."),
        phrase("ode-to-joy", 10, 12, "right", "rhythm", 70),
        text("Amazing Grace moves at the start of bar 5: the tune leaps up from D to G, and finger 2 takes the G. Move on the D before, "
             "which lasts a whole bar."),
        phrase("amazing-grace", 4, 5, "right"),
        choice("The screen shows \"R ← Move ⑤ to G\". What do you do?",
               ["Stretch the little finger out to G and leave the hand where it is",
                "Move the whole right hand to the left so the little finger lands on G",
                "Play G with whichever finger is nearest",
                "Wait until the G is due, then look for it"], 1,
               "Move the whole hand, keeping its shape, so finger 5 lands on G and the other fingers are over the next keys. The arrow shows the way."),
        choice("When is the best moment to move the hand?",
               ["In the middle of quick notes", "On the note before, a long note or a rest", "After the new note is due", "Only at the start of a bar"], 1,
               "Moving early, during a note that gives you time, means the next note is not late."),
        text("Looking ahead helps: a big leap in the notes, or finger numbers that jump (3 followed by 1 on a lower note, say), mark a move "
             "in the music before you get there."),
    ]),
    lesson("p6.3", "Common chord patterns in the left hand", "Play a chord well, and change chords keeping the notes that stay.", 10, ["p.handPositions", "p.blockChords", "p.inversions"], [
        text("In many songs from the list the left hand plays a chord or a fifth each bar while the right hand plays the tune. Playing a chord well:"),
        checklist([
            "Find the shape before the beat: rest your fingertips on the keys.",
            "Let the weight of your arm sink in, so every note sounds at the same moment.",
            "Hold it for its full length, and let it go as the next chord goes down.",
            "Keep it softer than the tune.",
        ]),
        text("The simplest chord is the open fifth: a root and the note five keys up, with fingers 5 and 1. Changing fifths is a whole-hand move: keep the shape "
             "and move it as one, little finger to the new root."),
        keyboard([43, 50], ["5", "1"], "G and D, fingers 5 and 1."),
        keyboard([48, 55], ["5", "1"], "C and G: the same shape, four keys higher."),
        song("amazing-grace", "Amazing Grace's left hand plays open fifths: G and D, then C and G, then D and A."),
        phrase("amazing-grace", 2, 4, "left"),
        text("Three-note chords sit closer together when the hand keeps the notes two chords share. When the Saints uses three shapes in the left hand. "
             "C with fingers 5 3 1. G with B at the bottom (B D G), also 5 3 1. F with C at the bottom (C F A), 5 2 1."),
        chords([chord("C"), chord("G", "major", 1), chord("F", "major", 2)], ["C (5 3 1)", "G with B at the bottom (5 3 1)", "F with C at the bottom (5 2 1)"],
               "The three chords of When the Saints, as the left hand plays them."),
        text("From C to G: the thumb stays on G, finger 3 steps down from E to D, finger 5 steps down from C to B. From C to F: finger 5 stays on C, "
             "and the other two fingers step up, E to F with finger 2 and G to A with the thumb. Before each change, find the note that stays and keep that finger down."),
        progression("Play the left hand's chords of When the Saints in order: C, G with B at the bottom, C, F with C at the bottom, C.",
                    [chord("C"), chord("G", "major", 1), chord("C"), chord("F", "major", 2), chord("C")], ["C", "G/B", "C", "F/C", "C"],
                    "These are the three main chords of C major, I, V and IV, with the hand hardly moving."),
        phrase("when-the-saints", 6, 9, "left"),
        phrase("when-the-saints", 10, 13, "left"),
        text("Now bars 6 to 9 with both hands, at your own pace. The right hand stays in C position; only the left hand changes chord."),
        phrase("when-the-saints", 6, 9, "both"),
        choice("From C (C E G) to G with B at the bottom (B D G), which note stays?", ["C", "E", "G", "None"], 2,
               "G is in both chords, so the thumb stays on it while the other two fingers step down."),
        choice("Which finger plays the lowest note of a left-hand chord?", ["The thumb", "Finger 2", "Finger 3", "Finger 5"], 3,
               "The little finger is on the left of the left hand, so it plays the lowest note."),
        song("ode-to-joy", "Ode to Joy's left hand changes between the same C and G shapes."),
        text("The hint strip under the music shows each bar's chord on a small keyboard, the chord's fingers, the next chord and the notes to keep, "
             "so you can see the change coming without reading."),
    ]),
])

# New work goes at the end. Existing answers refer to a lesson ID and a block index.
# Sheets N1, N2, N5, N3, N6, N4. The suggestions for extra tries are not extra tasks.
def drill(title, level, tempo, lh, rh=None, *, hand="both", mode="rhythm", time="4/4", fifths=0, intent=None, loud=None):
    block = pattern(title, lh, rh, hand=hand, time=time, tempo=tempo, mode=mode)
    block["notation"].update(keyFifths=fifths, composer="Original exercise written for this lesson")
    block["patternLevel"] = level
    # No whole-piece legato, balance or dynamics target. The learner listens for these.
    # {"touch": "mixed"}: only slurred notes are joined, and a slur's last note may end early.
    block["patternIntent"] = intent or {}
    if loud: block["loudness"] = loud
    return block

def technique_intro(level, after):
    return text(f"Level {level} · Draft, not reviewed by a piano teacher. Try this after {after}.")

TECHNIQUE_SOURCES = ["Original music written for this app.",
                     "The speeds and number of tries are suggestions."]

C_POSITION = "Put your right thumb on middle C (C4) and your left little finger on the C below (C3). Rest one finger on each white key up to G. The thumb is 1 and the little finger is 5."
CHECKS = "The app checks the notes in exercise 1 and the notes and beat in exercises 2 and 3. Try each three times if comfortable."
# For lessons whose second exercise is also at the learner's own pace.
PAIR_CHECKS = "The app checks the notes in exercises 1 and 2, and the notes and beat in exercise 3. Try each three times if comfortable. Slower tries of exercise 3 are good practice. To get a tick, play it at 100% speed or faster."
# After BAPAM's factsheet for pianists: stop at once for pain; numbness, pins and needles or pain may need early medical advice.
STOP = "Stop right away for pain, numbness, tingling or growing stiffness, and rest your hands in your lap. If pain, numbness or tingling stays or comes back, ask a doctor soon."

unit("P7", "pianoTechnique", 8, "Independent hands, leaps, slurs and speed",
     "Give each hand its own job, prepare a leap, build speed, shape a slur and play arpeggios.", [
    # N1 findings in docs/technique/LESSON-SHEETS.md: F3, F4, F13, F15, F16, F23, F28.
    lesson("p7.1", "One hand holds while the other moves",
           "Keep a note or chord soft and steady under a smooth, even tune.", 8, ["p.handIndependence"], [
        technique_intro(3, "Five fingers, five keys"),
        text(C_POSITION),
        text("Let the long note ring under the moving notes. Once the key is down, use just enough weight to keep it there. Listen for a smooth line above it."),
        text("Keep your shoulders low and wrists loose. " + STOP),
        text(CHECKS + " Listen for the length of the held note and the joins in the tune yourself."),
        text("1. Hold the low note for four beats. Let the right hand play one note per beat until the last bar. Start at your own pace. Aim for 60 beats a minute."),
        drill("Left hand holds, right hand moves", 3, 60,
              "C3:w/5 | G3:w/1 | C3:w/5 | C3:w/5",
              "C4:q/1 D4/2 E4/3 F4/4 | G4:q/5 F4/4 E4/3 D4/2 | E4:q/3 D4/2 C4/1 D4/2 | C4:w/1", mode="wait"),
        text("2. Swap jobs at 60 beats a minute. Keep the high note quiet so you can hear the moving bass."),
        drill("Right hand holds, left hand moves", 3, 60,
              "C3:q/5 D3/4 E3/3 F3/2 | G3:q/1 F3/2 E3/3 D3/4 | C3:q/5 D3/4 E3/3 D3/4 | C3:w/5",
              "E4:w/3 | G4:w/5 | E4:w/3 | C4:w/1"),
        text("3. At 66 beats a minute, rest your fingertips on the three keys before sounding them together. In bar 3 change the chord on beat 3."),
        drill("Left hand holds a chord, right hand moves", 3, 66,
              "[C3/5 E3/3 G3/1]:w | [D3/4 F3/2 G3/1]:w | [C3/5 E3/3 G3/1]:h [D3/4 F3/2 G3/1]:h | [C3/5 E3/3 G3/1]:w",
              "E4:q/3 G4/5 F4/4 E4/3 | D4:q/2 F4/4 E4/3 D4/2 | E4:q/3 G4/5 F4/4 D4/2 | C4:w/1"),
        text("Can you hear the long sound through the bar? Check for extra pressure on each beat. If the tune wobbles, try the bar once with each hand alone, then together."),
        text("Easier, away from the app’s check. Try exercise 1 at 50 with C3 in every bar. If a chord feels tight in exercise 3, play just its lowest note, C3 or D3. The app expects all three notes."),
        text("Harder. Set exercise 3 to 115% (about 76 beats a minute). Play the tune a little louder than the chords."),
    ], sources=TECHNIQUE_SOURCES),

    # N2 findings in docs/technique/LESSON-SHEETS.md: F3, F4, F13, F15, F16, F24, F28.
    lesson("p7.2", "One hand short, the other joined",
           "Listen for light, short notes against a smooth line. Then swap hands.", 8, ["p.handIndependence", "p.legato"], [
        technique_intro(3, "One hand holds while the other moves"),
        text(C_POSITION),
        text("A dot over or under a note means short. Start close to the key and let it spring back well before the next beat. For a joined line, release each key just as the next note sounds."),
        text("Keep a natural curve in your fingers and let your wrist move freely. " + STOP),
        text(CHECKS + " Listen for the contrast yourself. In each exercise use the two touches for bars 1 to 3. Hold both final notes for all of bar 4."),
        text("1. Play the repeated low notes short and light. Join the high notes. Start at your own pace. Aim for 56 beats a minute."),
        drill("Left hand short, right hand joined", 3, 56,
              "C3:q!/5 C3!/5 C3!/5 C3!/5 | G3:q!/1 G3!/1 G3!/1 G3!/1 | C3:q!/5 C3!/5 G3!/1 G3!/1 | C3:w/5",
              "C4:h/1 E4/3 | D4:h/2 F4/4 | E4:q/3 G4/5 F4/4 D4/2 | C4:w/1", mode="wait"),
        text("2. Swap touches at 56 beats a minute. Listen for a smooth bass line under the bouncing notes."),
        drill("Right hand short, left hand joined", 3, 56,
              "C3:q/5 D3/4 E3/3 D3/4 | E3:q/3 F3/2 G3/1 F3/2 | E3:q/3 C3/5 D3/4 G3/1 | C3:w/5",
              "E4:q!/3 E4!/3 E4!/3 E4!/3 | G4:q!/5 G4!/5 G4!/5 G4!/5 | E4:q!/3 E4!/3 F4!/4 F4!/4 | E4:w/3"),
        text("3. Move both hands to G through D. Put left finger 5 on G3 and right finger 1 on G4. Count three beats per bar at 66. Keep the left notes short and the right notes joined."),
        drill("A waltz with two touches", 3, 66,
              "G3:q!/5 B3!/3 D4!/1 | G3:q!/5 B3!/3 D4!/1 | G3:q!/5 C4!/2 D4!/1 | G3:h./5",
              "G4:q/1 A4/2 B4/3 | D5:h/5 C5:q/4 | B4:q/3 C5/4 A4/2 | G4:h./1", time="3/4", fifths=1),
        text("Can you hear two different sounds? If both sound choppy, follow the joined line. If both sound heavy, let the short keys up sooner. Try one bar with each hand alone, then together. Check for easy wrists and low shoulders."),
        text("Easier, away from the app’s check. Try exercise 1 at 48. In bars 1 to 3 play the left hand only on beats 1 and 3. Rest on 2 and 4."),
        text("Harder. Try the waltz at 115% (about 76 beats a minute). Or, away from the app’s check, join the left notes and play the right notes short. Still hold the last bar."),
    ], sources=TECHNIQUE_SOURCES),

    # N5 findings in docs/technique/LESSON-SHEETS.md: F3, F4, F22, F23, F28.
    lesson("p7.3", "A left-hand leap, prepared early",
           "Move during the rest so the next note or chord can land on the beat.", 8, ["p.handPositions", "p.blockChords"], [
        technique_intro(4, "Moving to a new position"),
        text("Look at the next key as soon as the low note sounds. Keep the note for its full length. During the rest, carry your whole hand in a low arc. Touch the new keys silently and wait for the beat."),
        text("Use the black keys to find your place. Keep your shoulder low and wrist loose. Move the whole hand without stretching across the leap. " + STOP),
        text(CHECKS + " Check the silent preparation yourself. The app does not judge the leap separately."),
        text("1. Use left finger 5 for C3, the C below middle C, and for G3 a fifth higher. Shift all five fingers from the C–G position to the G–D position and back. Move on beats 3 and 4 in the first two bars, then on beats 2 and 4 in bar 3. Aim for 60 beats a minute at your own pace."),
        drill("A leap of a fifth", 4, 60, "C3:h/5 r:h | G3:h/5 r:h | C3:q/5 r:q G3:q/5 r:q | C3:w/5",
              hand="left", mode="wait"),
        text("2. Start an octave lower on C2. Use the same rests to move between C2 and a chord one octave higher. Set fingers 5, 3 and 1 on C3, E3 and G3 before the beat. Play at 60."),
        drill("An octave leap to a chord", 4, 60,
              "C2:h/5 r:h | [C3/5 E3/3 G3/1]:h r:h | C2:q/5 r:q [C3/5 E3/3 G3/1]:q r:q | C2:w/5", hand="left"),
        text("3. Hold one high note per bar at 56 beats a minute. Keep your right thumb over middle C and finger 5 over G4. Move the left hand during beats 3 and 4 of bars 1 to 3. Hold the last chord for four beats."),
        drill("An octave leap under a tune", 4, 56,
              "C2:h/5 r:h | [C3/5 E3/3 G3/1]:h r:h | C2:h/5 r:h | [C3/5 E3/3 G3/1]:w",
              "E4:w/3 | G4:w/5 | E4:w/3 | C4:w/1"),
        text("Is there time to wait on the new keys? For a late or missed note, look ahead sooner. For a loud or uneven chord, start with all three fingertips touching the keys. Keep your eyes on the left target when both hands play."),
        text("Easier, away from the app’s check. At 48, replace each chord in exercises 2 and 3 with C3 under finger 5. Use this if the chord feels tight. The app expects the full chord."),
        text("Harder, away from the app’s check. Try exercise 3 at 72. In bars 1 to 3 play C2 on beat 1 and the chord on beat 3. Rest on beats 2 and 4. Keep the high notes long."),
    ], sources=TECHNIQUE_SOURCES),

    # N3 findings in docs/technique/LESSON-SHEETS.md: F3, F4, F10–F13, F17, F28.
    lesson("p7.4", "Getting faster, with slow tries and short fast bursts",
           "Try a short burst. Listen for the same even sound and ease as at a slow speed.", 8, ["p.practice"], [
        technique_intro(3, "How to practise"),
        text(C_POSITION + " Play one hand at a time. Start slowly. A faster speed may feel different."),
        text("In a burst, play eight notes in one bar, two per beat. Land on C on the next beat. Hold it for two beats, then rest for two. Let your wrist, arm and shoulders relax."),
        text("Stop speeding up if the notes turn uneven, you miss twice in a row or you feel stiff. Take a break. If comfortable, lower the speed by two steps (about 8 to 10 beats a minute) and finish with one easy try."),
        text(STOP),
        text("The app checks notes and timing. Slower tries are good practice. To get a tick, play the exercise at 100% or faster. Listen for even spacing and loudness yourself."),
        text("1. Try the right hand twice at 100% (60 beats a minute). Keep the second bar moving until the long C."),
        drill("A slow start", 3, 60, "r:w | r:w",
              "C4:e/1 D4/2 E4/3 F4/4 G4/5 F4/4 E4/3 D4/2 | E4:e/3 D4/2 E4/3 D4/2 C4:h/1", hand="right"),
        text("2. Try up to three right-hand bursts at 100% (92 beats a minute). If the middle notes bunch up, try a slow burst at 65% (about 60 beats a minute). Alternate slow and fast tries if helpful."),
        drill("A short right-hand burst", 3, 92, "r:w | r:w",
              "C4:e/1 D4/2 E4/3 F4/4 G4/5 F4/4 E4/3 D4/2 | C4:h/1 r:h", hand="right"),
        text("3. Give the left hand its own speed. Try once at 75% (60 beats a minute). Then try up to three bursts at 100% (80 beats a minute). Stay at 90% (72 beats a minute) for a few days if that feels easier."),
        drill("A short left-hand burst", 3, 80,
              "C3:e/5 D3/4 E3/3 F3/2 G3/1 F3/2 E3/3 D3/4 | C3:h/5 r:h", hand="left"),
        text("Is the sound even all the way to C? Can you let go completely in the rest? Keep your fingers comfortably curved without stretching."),
        text("Easier, away from the app’s check. Play only the first five notes, C to G, then rest. Aim for 72 beats a minute on the right (80% gives about 74) or 68 on the left (85%)."),
        text("Harder. If the bursts feel easy, try each hand separately. Aim for 104 beats a minute on the right (115% gives about 106). Try 92 on the left (115%). Stop at the first sign of tension or uneven sound."),
    ], sources=TECHNIQUE_SOURCES),

    # N6 findings in docs/technique/LESSON-SHEETS.md: F3, F4, F13, F24, F25, F28.
    lesson("p7.5", "The two-note slur",
           "Lean on the first note, let the second be light, and leave a small breath.", 8, ["p.legato", "p.dynamics"], [
        technique_intro(3, "the touch lesson Joined notes"),
        text("A slur is a curved line over or under the notes. Two notes under one curve belong together, like a sigh. The first is a little heavier. The second is lighter and ends a little early."),
        text("Rest your fingertip on the first key and let the weight of your arm sink in. Keep that key down until the second one sounds. Then let your wrist float up, so the second note is soft and its key comes up early."),
        text("Keep your fingers curved and your wrist loose. Once a key is down, don’t press harder. " + STOP),
        text(PAIR_CHECKS + " The app does not judge heavy and light, or the breath after each pair. Listen for those yourself."),
        text("The Listen button plays every note equally loud. To hear heavy then light, open the touch lesson Louder and softer. It is under Theory, At the piano, on the Touch lessons card below the other lessons. Its second part plays you two versions of one pair, and then checks a pair of yours."),
        text("1. Right hand. Put your thumb on middle C (C4) and one finger on each white key up to G. The thumb is 1 and the little finger is 5. Start with finger 3 on E. Join beats 1 and 2, then lift off into the rest on beat 3. Go at your own pace. Aim for 60 beats a minute."),
        drill("Falling pairs", 3, 60, "r:h. | r:h. | r:h. | r:h.",
              "(E4:q/3 D4/2) r:q | (F4:q/4 E4/3) r:q | (G4:q/5 F4/4) r:q | (D4:q/2 C4/1) r:q",
              hand="right", mode="wait", time="3/4", intent={"touch": "mixed"}),
        text("2. Left hand. Put your little finger on the C below middle C (C3) and one finger on each white key up to G. Start with your thumb on G. Shape each pair as before, again at your own pace. Aim for 60."),
        drill("Falling pairs in the bass", 3, 60,
              "(G3:q/1 F3/2) r:q | (F3:q/2 E3/3) r:q | (E3:q/3 D3/4) r:q | (D3:q/4 C3/5) r:q",
              hand="left", mode="wait", time="3/4", intent={"touch": "mixed"}),
        text("3. Right hand, with the thumb on middle C again. Start with finger 3 on E. Now the pairs follow each other without rests. Let go of each second note just before the next pair, and keep the beat steady at 66 beats a minute."),
        drill("Pairs in a phrase", 3, 66, "r:w | r:w | r:w | r:w",
              "(E4:q/3 D4/2) (F4/4 E4/3) | (G4:q/5 F4/4) (E4/3 D4/2) | (C4:q/1 E4/3) (F4/4 E4/3) | (D4:q/2 C4/1) r:h", hand="right", intent={"touch": "mixed"}),
        text("Can you hear heavy, light, breath? If both notes sound the same, lean much more on the first and press the second key more slowly. If the first sounds harsh, start with your fingertip already touching the key. If the pairs run together in exercise 3, let each second note go a little sooner. Check for a loose wrist and low shoulders."),
        text("Easier, away from the app’s check. Play only the first bar of exercise 1, four times in a row, at about 50 beats a minute."),
        text("Harder. Set exercise 3 to 115% (about 76 beats a minute). Or, away from the app’s check, play it with your left hand an octave lower. Put your little finger on C3 and start with finger 3 on E. The fingers are 3 4 2 3, then 1 2 3 4, then 5 3 2 3, then 4 5."),
    ], sources=TECHNIQUE_SOURCES),

    # N4 findings in docs/technique/LESSON-SHEETS.md: F3, F4, F17, F18, F19, F28.
    lesson("p7.6", "An arpeggio, one hand at a time",
           "Play a broken chord over two octaves with no bump where the hand changes place.", 10, ["p.arpeggios"], [
        technique_intro(4, "Broken chords and arpeggios"),
        text("An arpeggio plays the notes of a chord one at a time and carries on into the next octave. On the way your hand changes from a low place to a high place, and back again."),
        text("There are two ways to get across, and teachers differ. The thumb can pass under, as in the scale lessons. Or the whole hand can glide sideways and land in its new place, with a tiny gap in the sound. Use the one that feels comfortable. Either way, let your forearm travel sideways and start early. Don’t twist your wrist or lift your elbow. The hint above the keys may name only one of the two ways. Both are right."),
        text("Let go of each key as the next one sounds, so your hand never has to stretch over the whole chord. " + STOP),
        text(PAIR_CHECKS + " The app does not judge the crossing separately. Listen for it yourself. The note after the crossing should be as loud and as evenly spaced as the others."),
        text("1. Right hand, C major. Put your thumb on middle C (C4), finger 2 on E and finger 3 on G. After G your thumb takes the next C (C5). Then fingers 2, 3 and 5 take E, G and the top C. Coming down, finger 3 goes over the thumb to G. Go at your own pace. Aim for 58 beats a minute."),
        drill("C major arpeggio", 4, 58, "r:w | r:w | r:w | r:w",
              "C4:q/1 E4/2 G4/3 C5/1 | E5:q/2 G5/3 C6/5 G5/3 | E5:q/2 C5/1 G4/3 E4/2 | C4:w/1", hand="right", mode="wait"),
        text("2. Left hand, C major. Start with your little finger on the C two octaves below middle C (C2). Finger 4 is on E, finger 2 on G and the thumb on the next C (C3). Then finger 4 goes over the thumb to E, finger 2 takes G and the thumb takes middle C. Coming down, the thumb takes C3 again after finger 4 on E. Go at your own pace. Aim for 58."),
        text("If fingers 5 and 4 feel tight, play 5 3 2 1 and use finger 3 on both E’s. The keys are the same, so the app accepts it. The numbers on the screen will still say 4."),
        drill("C major arpeggio in the bass", 4, 58,
              "C2:q/5 E2/4 G2/2 C3/1 | E3:q/4 G3/2 C4/1 G3/2 | E3:q/4 C3/1 G2/2 E2/4 | C2:w/5", hand="left", mode="wait"),
        text("3. Right hand, A minor. Put your thumb on the A below middle C (A3), finger 2 on middle C and finger 3 on E. After E your thumb takes the next A (A4). Then fingers 2, 3 and 5 take C, E and the top A. Come down as in exercise 1. Play in time at 63 beats a minute."),
        drill("A minor arpeggio", 4, 63, "r:w | r:w | r:w | r:w",
              "A3:q/1 C4/2 E4/3 A4/1 | C5:q/2 E5/3 A5/5 E5/3 | C5:q/2 A4/1 E4/3 C4/2 | A3:w/1", hand="right"),
        text("Can you hear where your hand changes place? If that note thumps or comes late, start moving your forearm sooner and let the finger land lightly. If your hand feels stretched, let go of each key a little sooner and move the whole hand. Check for a straight wrist and a quiet elbow."),
        text("Easier, away from the app’s check. Cross only once, at about 48 beats a minute. With your right hand play C4 E4 G4 C5, then G4 E4 C4. The fingers are 1 2 3 1, then 3 2 1. Hold the last C for two beats."),
        text("Harder. Set exercise 3 to 115% (about 72 beats a minute). Or, away from the app’s check, play any of the three with two notes to each beat at 63."),
    ], sources=TECHNIQUE_SOURCES),
])

# "Shaping a phrase": the wording with its sources and grades is docs/technique/PHRASE-LESSONS.md, the same word for word
# (PhraseLessonTests). Only slurred notes are joined, the loudness changes on purpose, and in p8.3 the right hand has the tune.
SHAPED = {"touch": "mixed", "dynamics": "shaped"}
SHAPED_TUNE = {**SHAPED, "melody": "right"}
# For the Listen button only: one loudness (of 127) for each moment a hand plays. Our own choice, not from a source.
HILL = [46, 56, 67, 78, 90, 76, 66, 56, 46]

def shaped_phrase(song_id, first, last, hand, tempo, loud):
    return {**phrase(song_id, first, last, hand, "rhythm", tempo), "loudness": loud}

unit("P8", "pianoTechnique", 9, "Shaping a phrase",
     "Find where a phrase leads, let it grow and fade, and keep the left hand under it.", [
    # Jones and Friberg 2023; Meissner and Timmers 2019 and 2020 (docs/technique/PHRASE-LESSONS.md, part 4).
    lesson("p8.1", "Where a phrase begins, peaks and ends",
           "Find the start, the peak and the end before you play.", 8, ["p.dynamics", "p.legato"], [
        technique_intro(3, "the touch lesson “Joined notes”"),
        text("A phrase is a musical sentence, often short enough to sing in one breath. Often it leads to one note, the peak, and then comes to rest. A long curve over the notes often shows a phrase."),
        text("Put your right thumb on middle C (C4) and one finger on each white key up to G. The thumb is 1 and the little finger is 5. All three exercises stay there."),
        text("The app checks the notes in exercise 1, and the notes and beat in exercises 2 and 3. It does not check your breath or your peak. Play each exercise your own way first. Then press Listen to hear one way to shape it. It is not the only one."),
        text("1. One phrase. To find the peak, look first for a high note. Here it is the G in bar 2. Hum the tune, or hear it in your head. Then play, and think ahead to that G from the first note on. Go at your own pace. Aim for 60 beats a minute."),
        drill("One phrase", 3, 60, "r:w | r:w | r:w | r:w",
              "(C4:q/1 D4/2 E4/3 F4/4 | G4:h/5 F4:q/4 E4/3 | D4:q/2 F4/4 E4/3 D4/2 | C4:w/1)", hand="right", mode="wait", intent=SHAPED,
              loud={"right": [50, 58, 66, 75, 84, 72, 67, 62, 58, 54, 50, 46]}),
        text("To find where a phrase ends, ask where you would breathe. Often that is a long note."),
        choice("Look at exercise 2 below. Where does its first phrase end?",
               ["On the G in bar 1", "On the long D in bar 2", "On the C in bar 4"], 1,
               "The curve ends on the long D, and a rest follows. The G is the peak. The C ends the second phrase."),
        text("2. Two phrases, like a question and an answer. The first stops on D and sounds unfinished. The second comes home to C. Lift your hand in each rest, as if you took a breath. Play in time at 63 beats a minute."),
        drill("A question and an answer", 3, 63, "r:w | r:w | r:w | r:w",
              "(E4:q/3 F4/4 G4/5 E4/3 | D4:h./2) r:q | (D4:q/2 E4/3 F4/4 D4/2 | C4:h./1) r:q", hand="right", intent=SHAPED,
              loud={"right": [62, 72, 84, 70, 56, 58, 66, 76, 62, 48]}),
        text("3. Now a real tune: Ode to Joy, bars 1 to 8, right hand, at 70 beats a minute. No curves are drawn here. Hum it first. Where do you breathe? Which note does each phrase lead to? If there are several high notes, lead to one, then to another, and keep the one you like. Players can choose different peaks, and you may choose too. Then play it with your answer in mind."),
        shaped_phrase("ode-to-joy", 0, 7, "right", 70,
                      {"right": [58, 62, 70, 80, 82, 74, 68, 62, 56, 56, 60, 64, 60, 54, 50,
                                 58, 62, 70, 80, 82, 74, 68, 62, 56, 56, 60, 64, 58, 52, 46]}),
        text("One good answer for Ode to Joy: breathe after the long D in bar 4, and finish on the long C in bar 8. Each phrase leads to its two high G’s. Did you choose something else? Play both and keep the one you like."),
        text("Does each phrase sound like one breath? If it sounds like single notes, hum it again and think of the peak while you play the first note. If two phrases run together, let the last note end a little sooner. The next phrase still starts on the beat."),
        text("Easier, away from the app’s check. Play only bars 1 and 2 of exercise 2. Stop on D and listen: does it sound finished?"),
        text("Harder, away from the app’s check. Open Amazing Grace. Play the right hand from the first note to the long D in bars 7 and 8. Here the peak is at the very end. Where would you breathe on the way?"),
    ], sources=[
        "Exercises 1 and 2 are original music written for this app.",
        "High notes are often the loud ones: G. Jones and A. Friberg, 2023, with 20 pianists.",
        "The speeds, and how loud Listen plays each note, are our own choice.",
    ]),

    # Jones and Friberg 2023; KTH's phrase rule; Demos and others 2016; Goebl 2001; Nusseck and others 2025 (docs/technique/PHRASE-LESSONS.md, part 4).
    lesson("p8.2", "Grow to the peak, then fade",
           "Make one hand rise to the peak and settle again.", 8, ["p.dynamics", "p.legato"], [
        technique_intro(3, "“Where a phrase begins, peaks and ends” and the touch lesson “Louder and softer”"),
        text("Now make the shape heard. This is one common shape, not a rule for every phrase. Start softly. Make each note a little louder until you reach the peak. Then make each note a little softer until the phrase comes to rest."),
        text("A key that goes down faster sounds louder. Pressing harder afterwards changes nothing, so let go of the extra weight. The peak is the fullest note. It is not a thump."),
        text("Keep the beat here, and change only the loudness. Skilled players often move a little faster in the middle of a phrase and slower at its end. That can come later."),
        text(STOP),
        text("The app checks the notes in exercise 1, and the notes and beat in exercises 2 and 3. It does not judge the rise and fall. Play each exercise your own way first. Then press Listen to hear one way to shape it. It is not the only one. After a run, press Hear my run. It plays back your own notes as loud or soft as you played them. Listen as if someone else were playing. Is the shape there?"),
        text("1. Right hand, thumb on middle C (C4). Play the first C softest. Make each note a little louder, up to the G in bar 2, the fullest. Then make each note a little softer, back down to C. Go at your own pace. Aim for 60 beats a minute."),
        drill("Up the hill and down", 3, 60, "r:w | r:w | r:w",
              "(C4:q/1 D4/2 E4/3 F4/4 | G4:q/5 F4/4 E4/3 D4/2 | C4:w/1)", hand="right", mode="wait", intent=SHAPED,
              loud={"right": HILL}),
        text("2. Left hand, little finger on the C below middle C (C3). The same shape: softest on C, fullest on G. Here your thumb plays the G, so let it sound full without a bump. Play in time at 60 beats a minute."),
        drill("The same hill", 3, 60,
              "(C3:q/5 D3/4 E3/3 F3/2 | G3:q/1 F3/2 E3/3 D3/4 | C3:w/5)", hand="left", intent=SHAPED,
              loud={"left": HILL}),
        text("3. Right hand, thumb on G4 and little finger on D5. The peak comes late, on the D in bar 3. The tune dips twice on the way up. Keep growing through the dips. Then only two notes are left to fade. Play in time at 72 beats a minute."),
        drill("A late peak", 3, 72, "r:h. | r:h. | r:h. | r:h.",
              "(G4:h/1 B4:q/3 | A4:h/2 C5:q/4 | D5:h/5 B4:q/3 | G4:h./1)", hand="right", time="3/4", fifths=1, intent=SHAPED,
              loud={"right": [46, 56, 64, 76, 92, 70, 50]}),
        text("Can you hear one hill, or several bumps? If it sounds flat, start much softer than you think you need. If the peak jumps out, make the notes before it louder. If the last note pops out, let the finger sink slowly into the key. A long note fades by itself, so after the peak start the next note softer, too."),
        text("Easier, away from the app’s check. Split the hill. Play C to G and only grow. Stop. Then play G to C and only fade."),
        text("Harder. Set exercise 3 to 115% (about 83 beats a minute). Or, away from the app’s check, move the peak: lead to the C in bar 2 instead, and fade from there. Which one do you like better?"),
    ], sources=[
        "Original music written for this app.",
        "Growing and fading, and a soft last note: Jones and Friberg, 2023, and the music group at KTH in Stockholm. The beat: A. Demos and others, 2016, with one pianist and one cellist.",
        "The speeds, and how loud Listen plays each note, are our own choice.",
    ]),

    # Goebl 2001; Nusseck and others 2025 (docs/technique/PHRASE-LESSONS.md, part 4).
    lesson("p8.3", "A shaped tune over a soft left hand",
           "Keep the shape while the left hand stays soft, and breathe between phrases.", 9, ["p.dynamics", "p.handIndependence"], [
        technique_intro(4, "“Grow to the peak, then fade” and the touch lesson “The tune on top”"),
        text("The right hand has the phrase. The left hand stays softer than the tune’s softest note. When the tune grows, the left hand may grow a little too, but it stays below."),
        text("Between two phrases, only the right hand breathes. Let its last note end a little early and lift. The left hand plays on."),
        text("Keep your shoulders low and your wrists loose. " + STOP),
        text("The app checks the notes in exercise 1, and the notes and beat in exercises 2 and 3. Play each exercise your own way first. Then press Listen to hear one way to shape it. It is not the only one. After a run, Details may show Balance, right minus left. Above zero means the right hand was louder on average. It is one number for the whole run, so it cannot show the shape or the breath. It also depends on your piano, so compare it only with your own runs. For the shape, press Hear my run."),
        text("Right thumb on middle C (C4), left little finger on the C below (C3), one finger on each white key up to G."),
        text("1. You know this tune from the first lesson. The left hand holds two soft notes in each bar and keeps them down while the right hand breathes. Go at your own pace. Aim for 60 beats a minute."),
        drill("Breathe over held notes", 4, 60,
              "[C3/5 G3/1]:w | [D3/4 G3/1]:w | [D3/4 G3/1]:w | [C3/5 G3/1]:w",
              "(E4:q/3 F4/4 G4/5 E4/3 | D4:h./2) r:q | (D4:q/2 E4/3 F4/4 D4/2 | C4:h./1) r:q", mode="wait", intent=SHAPED_TUNE,
              loud={"right": [68, 78, 90, 76, 62, 64, 72, 82, 70, 58], "left": [46, 48, 48, 44]}),
        text("2. One long phrase over a moving left hand. The tune dips and climbs. Lead it to the G in bar 3. The left thumb plays every second note, so keep it very light. Play in time at 63 beats a minute."),
        drill("One long line", 4, 63,
              "(C3:q/5 G3/1 E3/3 G3/1 | D3/4 G3/1 F3/2 G3/1 | C3/5 G3/1 D3/4 G3/1 | C3:w/5)",
              "(E4:h/3 C4/1 | F4:h/4 D4/2 | G4:h/5 F4:q/4 D4/2 | C4:w/1)", intent=SHAPED_TUNE,
              loud={"right": [62, 66, 72, 78, 90, 76, 66, 58],
                    "left": [46, 38, 44, 38, 48, 40, 48, 40, 50, 40, 46, 38, 42]}),
        text("3. Auld Lang Syne, from the first note to bar 8, both hands, at 66 beats a minute. Your hands move here, so play the right hand alone first. The first phrase grows all the way to the long D in bar 4. Breathe before the next D. The second phrase starts near the top and fades to the long F in bar 8. The last D belongs to the next phrase, so play it softly."),
        shaped_phrase("auld-lang-syne", 0, 8, "both", 75,
                      {"right": [56, 60, 61, 64, 70, 72, 72, 76, 80, 80, 80, 86, 92, 98, 90,
                                 88, 84, 83, 79, 77, 74, 73, 72, 70, 66, 64, 61, 58, 56],
                       "left": [46, 42, 44, 42, 47, 43, 45, 43, 49, 44, 46, 44, 52, 46, 48, 46,
                                50, 45, 47, 45, 48, 43, 45, 43, 46, 42, 44, 42, 44, 42, 42]}),
        text("Can you hear the tune at its softest? If not, play the tune a little louder, or the left hand softer. Does the left hand swell or stop when the right hand breathes? Play the left hand alone once, evenly, then add the tune. If the breath makes the next note late, shorten the last note and don’t wait."),
        text("Easier, away from the app’s check. In exercise 1 let the left hand play only its lowest note, C or D. The app expects both notes."),
        text("Harder. Set exercise 2 to 115% (about 72 beats a minute). Or play the Lullaby, right hand first. Its phrase that begins with the two quick C’s at the end of bar 8 reaches its peak on the very next note. Can you still make it come to rest gently in bar 12?"),
    ], sources=[
        "Exercises 1 and 2 are original music written for this app.",
        "The tune louder than the rest: W. Goebl, 2001, with 22 pianists.",
        "The speeds, and how loud Listen plays each note, are our own choice.",
    ]),
])

# The next step in scales: docs/technique/SCALE-LESSONS.md has every source and how sure it is.
SCALE_SOURCES = ["Scale notes and fingers: the usual ones, compared with a printed exam booklet and with the app's own scale table.",
                 "The speeds, the order and the number of tries are suggestions."]

def scale_drill(title, level, tempo, lh, rh=None, *, hand="both", mode="rhythm", fifths=0, minor=False):
    """A scale written out, joined and even, so that the details of a result show how even it was."""
    block = drill(title, level, tempo, lh, rh, hand=hand, mode=mode, fifths=fifths, intent={"touch": "legato", "dynamics": "even"})
    if minor: block["notation"]["minor"] = True
    return block

unit("P9", "pianoTechnique", 10, "Scales, the next step", "Both hands, two octaves, two minor scales, and a little speed.", [
    lesson("p9.1", "A scale in opposite directions", "Both hands use the same fingers at the same time, away from each other and back.", 8, ["p.scales"], [
        technique_intro(3, "“C major and the thumb crossing” and “G, D and F major”"),
        text("Did both hands together feel tangled in your first scale lesson? Start here. That exercise can wait."),
        text("When your hands move apart, they mirror each other. Both thumbs play together, then both second fingers, and so on."),
        text("Put your right thumb on middle C and your left thumb on the C below. Both hands play 1 2 3, then 1 2 3 4 5."),
        text("After finger 3, pass both thumbs under. Your right thumb goes to F, your left thumb to G. On the way back, finger 3 goes over the thumb in both hands."),
        text("Keep your shoulders low and your wrists loose. " + STOP),
        text("The app checks the notes in exercises 1 and 2, and the notes and beat in exercise 3. Listen for the two hands sounding as one yourself."),
        text("1. C major, one key to a beat. Go at your own pace. Aim for 60 beats a minute."),
        scale_drill("C major, away and back", 3, 60,
                    "C3:q/1 B2/2 A2/3 G2/1 | F2:q/2 E2/3 D2/4 C2/5 | D2:q/4 E2/3 F2/2 G2/1 | A2:q/3 B2/2 C3:h/1",
                    "C4:q/1 D4/2 E4/3 F4/1 | G4:q/2 A4/3 B4/4 C5/5 | B4:q/4 A4/3 G4/2 F4/1 | E4:q/3 D4/2 C4:h/1",
                    hand="both", mode="wait"),
        text("2. G major. Put your right thumb on the G above middle C and your left thumb on the G below. The fingers stay the same. F♯ is the only black key. Your left hand meets it first, with finger 2. Your right hand meets it near the top, with finger 4."),
        scale_drill("G major, away and back", 3, 60,
                    "G3:q/1 F#3/2 E3/3 D3/1 | C3:q/2 B2/3 A2/4 G2/5 | A2:q/4 B2/3 C3/2 D3/1 | E3:q/3 F#3/2 G3:h/1",
                    "G4:q/1 A4/2 B4/3 C5/1 | D5:q/2 E5/3 F#5/4 G5/5 | F#5:q/4 E5/3 D5/2 C5/1 | B4:q/3 A4/2 G4:h/1",
                    hand="both", mode="wait", fifths=1),
        text("3. C major again, now two keys to a beat, at 60 beats a minute. Start at 65% if you like."),
        scale_drill("C major, two notes to a beat", 3, 60,
                    "C3:e/1 B2/2 A2/3 G2/1 F2/2 E2/3 D2/4 C2/5 | D2:e/4 E2/3 F2/2 G2/1 A2/3 B2/2 C3:q/1",
                    "C4:e/1 D4/2 E4/3 F4/1 G4/2 A4/3 B4/4 C5/5 | B4:e/4 A4/3 G4/2 F4/1 E4/3 D4/2 C4:q/1",
                    hand="both"),
        text("Listen. Do your hands land as one sound? If one comes early, play only the first four keys and back."),
        text("Easier. Play each hand alone once. Then play both, one key to a beat."),
        text("Harder. Set exercise 3 to 115% (about 69 beats a minute). Or open warm-up 11, “Two octaves in opposite directions”."),
    ], sources=SCALE_SOURCES),
    lesson("p9.2", "Two octaves with one hand", "Carry a scale past the first octave without a bump in the middle.", 10, ["p.scales"], [
        technique_intro(3, "“A scale in opposite directions”"),
        text("In one octave, your right hand ends on finger 5. To go on, your thumb takes that key instead, and the pattern starts again."),
        text("The right hand plays 1 2 3, 1 2 3 4, 1 2 3, 1 2 3 4 5."),
        text("The left hand starts 5 4 3 2 1. Then finger 3 goes over the thumb, then finger 4, then finger 3 again."),
        text("Let your forearm travel sideways with your hand. Start early. Don’t twist your wrist. " + STOP),
        text("The app checks the notes in exercises 1 and 3, and the notes and beat in exercises 2 and 4. It does not judge the crossing separately. Listen for that yourself."),
        text("1. Right hand, just the middle. Start with finger 2 on the G above middle C. Finger 4 plays B, then your thumb passes under to C. On the way back, finger 4 goes over the thumb to B. Go at your own pace. Aim for 60 beats a minute."),
        scale_drill("The middle of the scale", 3, 60,
                    "r:w | r:w | r:w | r:w",
                    "G4:q/2 A4/3 B4/4 C5/1 | D5:q/2 E5/3 D5/2 C5/1 | B4:q/4 A4/3 G4/2 A4/3 | B4:q/4 C5:h./1",
                    hand="right", mode="wait"),
        text("2. Right hand, the whole scale, from middle C. Play two keys to a beat, at 60 beats a minute. Start at 65% if you like."),
        scale_drill("C major over two octaves", 3, 60,
                    "r:w | r:w | r:w | r:w",
                    "C4:e/1 D4/2 E4/3 F4/1 G4/2 A4/3 B4/4 C5/1 | D5:e/2 E5/3 F5/1 G5/2 A5/3 B5/4 C6/5 B5/4 | A5:e/3 G5/2 F5/1 E5/3 D5/2 C5/1 B4/4 A4/3 | G4:e/2 F4/1 E4/3 D4/2 C4:h/1",
                    hand="right"),
        text("3. Left hand, just the middle. Start with finger 3 on the A below middle C. Your thumb plays middle C, then finger 4 goes over it to D. Go at your own pace. Aim for 60."),
        scale_drill("The middle of the scale, lower down", 3, 60,
                    "A3:q/3 B3/2 C4/1 D4/4 | E4:q/3 F4/2 E4/3 D4/4 | C4:q/1 B3/2 A3/3 B3/2 | C4:w/1",
                    hand="left", mode="wait"),
        text("4. Left hand, the whole scale, from the C below middle C. Two keys to a beat, at 60 again."),
        scale_drill("C major over two octaves, lower down", 3, 60,
                    "C3:e/5 D3/4 E3/3 F3/2 G3/1 A3/3 B3/2 C4/1 | D4:e/4 E4/3 F4/2 G4/1 A4/3 B4/2 C5/1 B4/2 | A4:e/3 G4/1 F4/2 E4/3 D4/4 C4/1 B3/2 A3/3 | G3:e/1 F3/2 E3/3 D3/4 C3:h/5",
                    hand="left"),
        text("Listen. Is the middle as even and as quiet as the rest? If it bumps, go back to exercise 1 or 3 for a few tries."),
        text("Easier. Away from the app’s check, play only the way up and stop on the top C."),
        text("Harder. Set exercises 2 and 4 to 110% (66 beats a minute)."),
        text("Another key. Away from the app’s check, start on G. The fingers stay the same, and F becomes F♯. It is no harder than C. The black key may even make the crossing easier."),
        song("gershwin-rhapsody-highlights-easier", "The big run up at the start is C major, with these fingers."),
        song("saint-saens-the-swan", "In bar 4 the right hand climbs the G major scale."),
    ], sources=SCALE_SOURCES),
    lesson("p9.3", "Both hands the same way", "Play a scale with both hands an octave apart, and know where your fingers meet.", 10, ["p.scales"], [
        technique_intro(4, "“Two octaves with one hand”"),
        text("This is harder than opposite directions, because your thumbs now pass at different moments."),
        text("Here is a signpost. In C major both third fingers play together, on E and on A. Look for those two keys and let the others fit between them."),
        text(STOP),
        text("The app checks the notes in exercises 1 and 2, and the notes and beat in exercise 3. Listen for the hands landing together yourself."),
        text("1. From one signpost to the next. Put your right third finger on the A above middle C and your left third finger on the A below. Play up to E and back. Both thumbs meet on C. Go at your own pace. Aim for 60 beats a minute."),
        scale_drill("From third finger to third finger", 4, 60,
                    "A3:q/3 B3/2 C4/1 D4/4 | E4:q/3 D4/4 C4/1 B3/2 | A3:w/3",
                    "A4:q/3 B4/4 C5/1 D5/2 | E5:q/3 D5/2 C5/1 B4/4 | A4:w/3",
                    hand="both", mode="wait"),
        text("2. G major over one octave. Start with your right thumb on the G above middle C and your left little finger on the G below. The third fingers meet on B and on E. Go at your own pace. Aim for 60."),
        scale_drill("G major, together", 4, 60,
                    "G3:q/5 A3/4 B3/3 C4/2 | D4:q/1 E4/3 F#4/2 G4/1 | F#4:q/2 E4/3 D4/1 C4/2 | B3:q/3 A3/4 G3:h/5",
                    "G4:q/1 A4/2 B4/3 C5/1 | D5:q/2 E5/3 F#5/4 G5/5 | F#5:q/4 E5/3 D5/2 C5/1 | B4:q/3 A4/2 G4:h/1",
                    hand="both", mode="wait", fifths=1),
        text("3. C major over two octaves, one key to a beat, at 72 beats a minute. Start with your right thumb on middle C and your left little finger on the C below."),
        scale_drill("C major over two octaves, together", 4, 72,
                    "C3:q/5 D3/4 E3/3 F3/2 | G3:q/1 A3/3 B3/2 C4/1 | D4:q/4 E4/3 F4/2 G4/1 | A4:q/3 B4/2 C5/1 B4/2 | A4:q/3 G4/1 F4/2 E4/3 | D4:q/4 C4/1 B3/2 A3/3 | G3:q/1 F3/2 E3/3 D3/4 | C3:w/5",
                    "C4:q/1 D4/2 E4/3 F4/1 | G4:q/2 A4/3 B4/4 C5/1 | D5:q/2 E5/3 F5/1 G5/2 | A5:q/3 B5/4 C6/5 B5/4 | A5:q/3 G5/2 F5/1 E5/3 | D5:q/2 C5/1 B4/4 A4/3 | G4:q/2 F4/1 E4/3 D4/2 | C4:w/1",
                    hand="both"),
        text("Listen. Do you hear one sound on each beat, or two close together? If two, play the signposts alone first: E, A, E, A."),
        text("Easier. Play each hand alone once, then both hands slowly. Or stay with exercise 1 today."),
        text("Harder. Set exercise 3 to 115% (about 83 beats a minute). Or, away from the app’s check, try D major over one octave. The fingers stay the same, and the third fingers meet on F♯ and B."),
        text("Now go back. Try the last exercise of “C major and the thumb crossing” again. It is the same skill over one octave."),
        song("minuet-in-g-complete", "In bars 29 and 30 the right hand climbs the G major scale from D."),
    ], sources=SCALE_SOURCES),
    lesson("p9.4", "Two minor scales", "A minor and D minor, with the wide step near the top.", 10, ["p.scales"], [
        technique_intro(4, "“A minor” and “Both hands the same way”"),
        text("Many songs in this app are in A minor or D minor. Both scales use the fingers of C major."),
        text("The seventh note is raised by a half step. That is G♯ in A minor and C♯ in D minor. It leaves a wide step just before it."),
        text("The right hand takes the wide step with fingers 3 and 4. The left hand takes it with 3 and 2. Let your hand open a little, and don’t twist it. " + STOP),
        text("The app checks the notes in exercises 1, 3 and 4, and the notes and beat in exercise 2."),
        text("1. A minor, left hand. Start with your little finger on the A below middle C. Go at your own pace. Aim for 60 beats a minute."),
        scale_drill("A minor", 4, 60,
                    "A3:q/5 B3/4 C4/3 D4/2 | E4:q/1 F4/3 G#4/2 A4/1 | G#4:q/2 F4/3 E4/1 D4/2 | C4:q/3 B3/4 A3:h/5",
                    hand="left", mode="wait", minor=True),
        text("2. A minor, both hands, at 60. Your right thumb starts on the A above middle C. The third fingers meet on C and on F."),
        scale_drill("A minor, together", 4, 60,
                    "A3:q/5 B3/4 C4/3 D4/2 | E4:q/1 F4/3 G#4/2 A4/1 | G#4:q/2 F4/3 E4/1 D4/2 | C4:q/3 B3/4 A3:h/5",
                    "A4:q/1 B4/2 C5/3 D5/1 | E5:q/2 F5/3 G#5/4 A5/5 | G#5:q/4 F5/3 E5/2 D5/1 | C5:q/3 B4/2 A4:h/1",
                    hand="both", minor=True),
        text("3. D minor, right hand. Start with your thumb on the D next to middle C. Finger 3 plays B♭, and finger 4 plays C♯. Go at your own pace. Aim for 60."),
        scale_drill("D minor", 4, 60,
                    "r:w | r:w | r:w | r:w",
                    "D4:q/1 E4/2 F4/3 G4/1 | A4:q/2 Bb4/3 C#5/4 D5/5 | C#5:q/4 Bb4/3 A4/2 G4/1 | F4:q/3 E4/2 D4:h/1",
                    hand="right", mode="wait", fifths=-1, minor=True),
        text("4. D minor, left hand. Start with your little finger on the D below middle C. Finger 3 plays B♭, and finger 2 plays C♯. Go at your own pace. Aim for 60."),
        scale_drill("D minor, lower down", 4, 60,
                    "D3:q/5 E3/4 F3/3 G3/2 | A3:q/1 Bb3/3 C#4/2 D4/1 | C#4:q/2 Bb3/3 A3/1 G3/2 | F3:q/3 E3/4 D3:h/5",
                    hand="left", mode="wait", fifths=-1, minor=True),
        text("Listen. Does the wide step sound as smooth as the small ones? If it jumps out, play just those two keys a few times, softly."),
        text("Easier. Play only the top four keys, up and down."),
        text("Harder. Away from the app’s check, play D minor with both hands. The third fingers meet on F and on B♭."),
        song("greensleeves", "A minor, with both G and G♯."),
        song("bach-toccata-d-minor", "Near the start the right hand comes down the D minor scale, from A to C♯."),
    ], sources=SCALE_SOURCES),
    lesson("p9.5", "Even first, then a little faster", "Raise the speed only while the sound stays even.", 10, ["p.scales"], [
        technique_intro(4, "“Both hands the same way” and “Getting faster, with slow tries and short fast bursts”"),
        text("First even, then faster."),
        text("In exercises 1 and 2, play nine keys and then rest. The rest is part of the exercise. Let your arm go loose in it."),
        text("Start slowly. After three even tries in a row, go up one step (5%). If you hear a bump, miss twice or feel stiff, go down two steps. Finish with one easy try. " + STOP),
        text("The app checks the notes and the beat. The details of a result also show “Evenness of timing”. Lower is more even. Compare it only with your own tries at the same speed."),
        text("1. Right hand, from middle C up to D and back. Set the speed to 75% first (60 beats a minute). Aim for 80, two keys to a beat."),
        scale_drill("Nine keys and a rest", 4, 80,
                    "r:w | r:w | r:w | r:w",
                    "C4:e/1 D4/2 E4/3 F4/1 G4/2 A4/3 B4/4 C5/1 | D5:h/2 r:h | D5:e/2 C5/1 B4/4 A4/3 G4/2 F4/1 E4/3 D4/2 | C4:h/1 r:h",
                    hand="right"),
        text("2. Left hand, from the C below middle C up to D and back. Set the speed to 85% first (about 60). Aim for 72."),
        scale_drill("Nine keys and a rest, lower down", 4, 72,
                    "C3:e/5 D3/4 E3/3 F3/2 G3/1 A3/3 B3/2 C4/1 | D4:h/4 r:h | D4:e/4 C4/1 B3/2 A3/3 G3/1 F3/2 E3/3 D3/4 | C3:h/5 r:h",
                    hand="left"),
        text("3. Right hand, C major over two octaves. Aim for 72."),
        scale_drill("A little faster", 4, 72,
                    "r:w | r:w | r:w | r:w",
                    "C4:e/1 D4/2 E4/3 F4/1 G4/2 A4/3 B4/4 C5/1 | D5:e/2 E5/3 F5/1 G5/2 A5/3 B5/4 C6/5 B5/4 | A5:e/3 G5/2 F5/1 E5/3 D5/2 C5/1 B4/4 A4/3 | G4:e/2 F4/1 E4/3 D4/2 C4:h/1",
                    hand="right"),
        text("4. Left hand, the same. Aim for 72."),
        scale_drill("A little faster, lower down", 4, 72,
                    "C3:e/5 D3/4 E3/3 F3/2 G3/1 A3/3 B3/2 C4/1 | D4:e/4 E4/3 F4/2 G4/1 A4/3 B4/2 C5/1 B4/2 | A4:e/3 G4/1 F4/2 E4/3 D4/4 C4/1 B3/2 A3/3 | G3:e/1 F3/2 E3/3 D3/4 C3:h/5",
                    hand="left"),
        text("Listen. Can you hear where your thumb passes? The best try is the one where you can’t."),
        text("Easier. Stay at 60. An even scale at 60 is a good place to stop for this week."),
        text("Harder. Set exercises 3 and 4 to 110% (about 80 beats a minute)."),
        text("Five minutes of scales."),
        text("1. One minute: a scale you know, slowly. Listen."),
        text("2. Two minutes: this week’s new thing."),
        text("3. One minute: one scale a little faster."),
        text("4. One minute: a few bars of a song in the same key."),
        text("Pick the scale from your song. If your song is in G, play G. On those days you can skip the warm-up in Today’s lesson. When time is short, leave the scales out and play the song."),
    ], sources=SCALE_SOURCES),
])

# ---- Stay, open, move or pass: how to decide (docs/technique/MOVING-ALONG.md has the reasons and the sources, and
# MOVING-LESSONS.md these lessons' words). They belong to unit P2, after "Choosing fingers", and stand here at the end
# so that no earlier question's number changes.
MOVING_SOURCES = ["Original exercises and lines written for this app; the other bars are from songs in the app.",
                  "The four moves and the thumb crossing: M. Clementi, Introduction to the Art of Playing on the Piano Forte, 1801; ABRSM, Piano Star Skills Builder, sample pages.",
                  "How often pianists agree: E. Nakamura, Y. Saito, K. Yoshii, Statistical Learning and Estimation of Piano Fingering, 2019.",
                  "The order of the four questions and the counting back are this app's own, and a draft."]

def about_bars(question, song_id, first, last, hand="right"):
    """The bars a question asks about: drawn without finger numbers, and with the song's own once it is answered."""
    question.update(songId=song_id, measures=[first, last], hand=hand)
    return question

def about_line(question, title, rh, fifths=0):
    """The same for a line of our own, for the right hand."""
    bars = rh.count("|") + 1
    question.update(measures=[0, bars - 1], hand="right",
                    notation=dict(title=title, composer="A line for this lesson", keyFifths=fifths, minor=False, time="4/4", tempo=72,
                                  pickup=False, rh=rh, lh=" | ".join(["r:w"] * bars)))
    return question

MOVES = ["Stay: every key is under a finger", "Open the hand a little", "Move the whole hand", "Pass the thumb under"]
STAY, OPEN, MOVE, PASS = range(4)
def which_move(prompt, answer, explanation): return choice(prompt, MOVES, answer, explanation)

def moving_drill(title, rh, *, hand="right", lh=None, fifths=0, level=2):
    bars = (rh or lh).count("|") + 1
    rest = " | ".join(["r:w"] * bars)
    return drill(title, level, 60, lh or rest, rh, hand=hand, mode="wait", fifths=fifths)

next(u for u in UNITS if u["id"] == "P2")["lessons"] += [
    lesson("p2.6", "Stay, open, move or pass?", "Four questions that tell your hand what to do next.", 10, ["p.handPositions", "p.scales"], [
        technique_intro(2, "“Moving to a new position” and “C major and the thumb crossing”"),
        text("You know how to move your hand, and how to pass the thumb under. This lesson is about when to do which."),
        text("Look along the line as far as the next gap. A gap is a rest, a long note or the end of a curve. Then ask these four questions, in this order. Stop at the first yes."),
        text("1. Do all the keys lie under my five fingers? Then stay."),
        text("2. Does only a key or two lie outside? Then open the hand a little. If that pulls, go on to the next question."),
        text("3. Is there a gap, or a big jump? Then move the whole hand."),
        text("4. Three times no? Then the line runs on without a gap. Pass the thumb under, or cross a finger over it. That gives you a new set of fingers."),
        text("In four words: stay, open, move, pass."),
        text("Teachers and method books teach all four. The order of the questions is this app's own. It is a good first choice, not a law."),
        text("Now try them. Put your right thumb on middle C. Play each exercise at your own pace. " + HEARS),
        text("1. Stay, then open. In bars 1 and 2 every key is under a finger, so your hand stays. In bar 3 the A is one key outside. Open your hand a little until finger 5 reaches it, then let it close again."),
        moving_drill("Stay, then open", "C4:q/1 D4/2 E4/3 F4/4 | G4:q/5 E4/3 C4:h/1 | C4:q/1 E4/2 G4/4 A4/5 | G4:q/4 E4/2 C4:h/1"),
        text("2. Eight keys with a gap. The five keys from C to G are under your hand. Then there is a rest. Use it: lift your hand and set it down with the thumb on A. On the way back, use the rest in bar 4 in the same way."),
        moving_drill("Eight keys with a gap", "C4:q/1 D4/2 E4/3 F4/4 | G4:h/5 r:h | A4:q/1 B4/2 C5:h/3 | B4:q/2 A4/1 r:h | G4:q/5 F4/4 E4/3 D4/2 | C4:w/1"),
        text("3. The same eight keys without a gap. Now there is no time to lift your hand. After finger 3, pass the thumb under to F. On the way back, cross finger 3 over the thumb to E."),
        moving_drill("Eight keys without a gap", "C4:q/1 D4/2 E4/3 F4/1 | G4:q/2 A4/3 B4/4 C5/5 | B4:q/4 A4/3 G4/2 F4/1 | E4:q/3 D4/2 C4:h/1"),
        text("Play exercises 2 and 3 again, one after the other, and listen. In exercise 2 the sound stops, and your hand travels in the silence. In exercise 3 the eight notes can sound like one line. The keys are the same. The gap decides what your hand does."),
        text(STOP),
        text("Now four short lines for the right hand, without finger numbers. Look along each line, ask the questions, and choose. “Listen” plays the line. The numbers appear when you have answered."),
        about_line(which_move("Line 1 starts with the thumb on D. What does your hand do on the way to the last note?", PASS,
                              "From D to D there are eight keys, and there is no gap. So three times no, and the thumb passes under. Here it takes G, after finger 3."),
                   "Which move, line 1", "D4:q/1 E4/2 F4/3 G4/1 | A4:q/2 B4/3 C5/4 D5/5"),
        about_line(which_move("Line 2 starts with the thumb on C. What does your hand do?", STAY,
                              "From C to G there are five keys, one for each finger. The notes skip, but your hand does not need to go anywhere."),
                   "Which move, line 2", "C4:q/1 D4/2 E4/3 G4/5 | F4:q/4 D4/2 C4:h/1"),
        about_line(which_move("Line 3 starts on E with finger 3. What does your hand do before the A?", MOVE,
                              "From C to C there are eight keys, too many for your hand. But the low C is long, and a rest follows. That is a gap, so lift your hand and set it down with finger 3 on A."),
                   "Which move, line 3", "E4:q/3 D4/2 C4:h/1 | r:h A4:q/3 B4/4 | C5:w/5"),
        about_line(which_move("Line 4 starts with the thumb on G. What does your hand do?", OPEN,
                              "From G to E there are six keys. Only the E is outside your hand, by one key, and the line comes straight back. So open your hand a little: fingers 1, 2, 4 and 5."),
                   "Which move, line 4", "G4:q/1 B4/2 D5/4 E5/5 | D5:q/4 B4/2 G4:h/1"),
        text("The next lesson on this, “Which finger before the thumb?”, is about the fourth question."),
    ], sources=MOVING_SOURCES),
    lesson("p2.7", "Which finger before the thumb?", "Look at where the run ends, and count back.", 10, ["p.scales"], [
        technique_intro(3, "“Stay, open, move or pass?” and “G, D and F major”"),
        text("You want to pass the thumb under. After which finger? If you pass too early, you run out of fingers before the run ends, and have to pass again."),
        text("So look at the end first. Think of your little finger on the last key. Count five keys back, and count the last key as one. Your thumb can land there. The finger just before it is the one you are looking for. Mostly it is finger 3 or 4."),
        text("Then check the colour of that key. The thumb is short, so in a run it is best on a white key. If you landed on a black key, take the next white key towards the end of the run. The fingers that are left are still enough."),
        text("That the end of the run decides is old advice: in a piano book from 1801, a long C major scale keeps the little finger for the very last key. Counting five back is this app's way to find the place."),
        text("Put your right thumb on middle C. Play each exercise at your own pace. " + HEARS),
        text("1. Nine keys, from C up to D. Count five back from D: D, C, B, A, G. So the thumb lands on G, and finger 4 plays F just before it. In the C major scale the thumb passes after finger 3. This run is one key longer, so it passes one finger later."),
        moving_drill("Nine keys, one pass", "C4:q/1 D4/2 E4/3 F4/4 | G4:q/1 A4/2 B4/3 C5/4 | D5:h/5 C5:q/4 B4/3 | A4:q/2 G4/1 F4/4 E4/3 | D4:q/2 C4:h./1", level=3),
        text("You could also keep the scale's fingers and pass the thumb twice. That works too. One pass is less to do."),
        text("2. Now with a black key. Move your thumb to the F above middle C. From F up to F there are eight keys, and B is flat. Count five back from F: F, E, D, C, B♭. That key is black, so the thumb takes the next white key, C. Finger 4 plays B♭ just before it. At the top, finger 4 is enough."),
        moving_drill("Around the black key", "F4:q/1 G4/2 A4/3 Bb4/4 | C5:q/1 D5/2 E5/3 F5/4 | E5:q/3 D5/2 C5/1 Bb4/4 | A4:q/3 G4/2 F4:h/1", fifths=-1, level=3),
        text("3. The left hand is a mirror. To the left it passes the thumb under, and you count in the same way. To the right it crosses a finger over the thumb. Then count the keys that are still to come. Three keys: cross finger 3 over. Four keys: cross finger 4 over. Here are nine keys, from the C below middle C up to D. After the thumb on G there are four more, so finger 4 crosses over."),
        moving_drill("Nine keys, lower down", None, hand="left", level=3,
                     lh="C3:q/5 D3/4 E3/3 F3/2 | G3:q/1 A3/4 B3/3 C4/2 | D4:h/1 C4:q/2 B3/3 | A3:q/4 G3/1 F3/2 E3/3 | D3:q/4 C3:h./5"),
        text(STOP),
        text("Three questions. Look at the end of the run first."),
        about_line(choice("This line has nine keys, and you want to pass the thumb only once. The thumb plays the first G. Which finger plays C, just before the thumb passes?",
                          ["Finger 2", "Finger 3", "Finger 4", "Finger 5"], 2,
                          "Count five back from the last A: A, G, F, E, D. The thumb lands on D, and finger 4 plays C just before it. After finger 3 you would have no finger left for the last A."),
                   "Nine keys from G", "G4:q/1 A4/2 B4/3 C5/4 | D5:q/1 E5/2 F5/3 G5/4 | A5:w/5"),
        about_bars(choice("Minuet in G (complete), bars 29 and 30. The run starts on D with the thumb and goes up to C. Count five back from C, and check the colour. Which key does the thumb take?",
                          ["E", "F♯", "G", "B"], 2,
                          "Five back from C is F♯, a black key. So the thumb takes the next white key, G, after finger 3 on F♯. Finger 4 is there for the C."),
                   "minuet-in-g-complete", 28, 29),
        choice("You passed the thumb after finger 3, and now there is no finger left for the last key. What do you try next?",
               ["Stretch the little finger further", "Pass one finger later, after finger 4", "Play the last key a little late", "Start the run with finger 2"], 1,
               "One finger later gives you one more key at the end. If that puts the thumb on a black key, go one more key, or pass twice."),
        text("Teachers differ here. Some pass the thumb under the hand. Others let the whole hand glide across and set the thumb down. The finger numbers are the same, so use the way that feels comfortable."),
        text("The thumb is not forbidden on black keys. In an arpeggio with only black keys it has to play one. In a run, a white key is the first choice."),
    ], sources=MOVING_SOURCES),
    lesson("p2.8", "Which would you do here?", "Bars from songs in the app. You choose, and then the song shows its fingers.", 9, ["p.handPositions", "p.scales"], [
        technique_intro(2, "“Stay, open, move or pass?”"),
        text("These bars come from songs in the app, here without their finger numbers. Look along them, ask the four questions, and choose. “Listen” plays them. Then the song's numbers appear."),
        text("Do all the keys lie under my five fingers? Stay. Only a key or two outside? Open. A gap or a big jump? Move. Three times no? Pass."),
        text("After most of them you play the bars. " + HEARS),
        about_bars(which_move("Letters on the Stairs, bars 2 and 3, right hand. What does your hand do before the G?", MOVE,
                              "From the high D to the low D there are eight keys. But the last note of bar 2 is long, and a rest follows. That is a gap, so lift your hand and set it down with finger 3 on G."),
                   "letters-on-the-stairs", 1, 2),
        text("Play these bars. Let your hand travel in the rest."),
        phrase("letters-on-the-stairs", 1, 2, "right"),
        about_bars(which_move("Ode to Joy, bars 1 and 2, right hand, with finger 3 on the first E. What does your hand do?", STAY,
                              "The lowest key is D and the highest is G. Both are under your hand, and so is every key between them."),
                   "ode-to-joy", 0, 1),
        about_bars(which_move("Hatikvah, bars 1 and 2, right hand, with the thumb on the first D. What does your hand do on the way to the high D?", PASS,
                              "From D to D there are eight keys, and there is no rest or long note on the way. So the thumb passes under. Count five back from the high D: D, C, B♭, A, G. The thumb takes G, after finger 3."),
                   "hatikvah", 0, 1),
        text("Play these bars. Start to bring your thumb along while fingers 2 and 3 are playing."),
        phrase("hatikvah", 0, 1, "right"),
        about_bars(which_move("Auld Lang Syne, bars 3 and 4, right hand, with the thumb on the first F. What does your hand do?", OPEN,
                              "From F to D there are six keys. Only the D is outside your hand, by one key. So open your hand a little: fingers 1, 2, 4 and 5."),
                   "auld-lang-syne", 3, 4),
        text("Play these bars. Open only as far as feels easy, and let your arm go along with your hand."),
        phrase("auld-lang-syne", 3, 4, "right"),
        about_bars(which_move("Letters on the Stairs, bars 1 and 2, left hand. What does your hand do between the two bars?", MOVE,
                              "There is no rest here, but the low G is far outside your hand. That is a big jump, so the whole hand goes, with finger 5 to G. Look at the G before you leave the C."),
                   "letters-on-the-stairs", 0, 1, "left"),
        text("Play these bars with your left hand. Look first, then go."),
        phrase("letters-on-the-stairs", 0, 1, "left"),
        text(STOP),
        text("Now do it with a song of your own. Take two bars, and choose before you look at the numbers. Is your choice different? If it feels easy and sounds right, it can be just as good. In one large collection, two pianists chose the same finger for only 60 to 80 of every 100 notes."),
        text("When you have chosen, write it down and use the same fingers every time."),
    ], sources=MOVING_SOURCES),
]

os.makedirs(os.path.join(ROOT, "lessons"), exist_ok=True)
for f in os.listdir(os.path.join(ROOT, "lessons")):
    if f.endswith(".json"): os.remove(os.path.join(ROOT, "lessons", f))
with open(os.path.join(ROOT, "skills.json"), "w") as f:
    json.dump([dict(id=i, track=t, title=n, prerequisites=p) for i, t, n, p in SKILLS], f, indent=2, ensure_ascii=False); f.write("\n")
for u in UNITS:
    with open(os.path.join(ROOT, "lessons", u["id"] + ".json"), "w") as f:
        json.dump(u, f, indent=2, ensure_ascii=False); f.write("\n")
print(len(UNITS), "units,", sum(len(u["lessons"]) for u in UNITS), "lessons written")
