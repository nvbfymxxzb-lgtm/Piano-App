# Rough draft for the captions audit (delete this folder in the first commit)

Scratch tools the plan's figures came from (`docs/CAPTION-AUDIT.md`). They show the idea and the traps. They are not finished code.

To try them: copy each `X.swift.txt` to `PianoCore/Sources/pianotool/X.swift` and add these cases before `case "hand-cues":` in `main.swift`:

```swift
case "captions": CaptionAudit.run(Array(args.dropFirst()), pack: pack)
case "caption-draft": CaptionDraft.run(Array(args.dropFirst()), pack: pack)
case "caption-draft-stats": CaptionDraft.stats(Array(args.dropFirst()), pack: pack)
case "caption-timing": CaptionTiming.run(Array(args.dropFirst()), pack: pack)
case "caption-cross": CaptionCross.run(pack: pack)
case "caption-line": CaptionLine.run(Array(args.dropFirst()), pack: pack)
```

- `captions fur-elise-complete 60 61 right`: today's lines at every moment, beside the notes and the drawn hand (the clip).
- `caption-draft fur-elise-complete 60 61 right`: today's line and the draft's, moment by moment.
- `caption-draft-stats [song-id] [-show=8] [-old]`: the checker's counts for both, with samples of one kind of fault (`-old`: of today's lines).
- `caption-timing`: how long each line is on screen in time at 100%.
- `caption-cross`: "pass the thumb under" and "cross over", and how many are really one single note to the next.
- `caption-line right "C4/1 D4/2 E4/3 C4/1 E4/1 F4/2 G4/3"`: a made-up line (`C4/1+E4/3` for a chord).

What the draft does not do: the closer rule for thumb passes (5), the stride's words (8), In time (9), the empty line at the end (10), a rest of a bar (4), notes without numbers (12), the short style, short stretches of a song. Its checker still shares the app's places for "where was this finger before", which the real one must not.
