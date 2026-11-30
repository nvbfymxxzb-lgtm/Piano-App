# Working plan (running list between the owner and Claude)

**Rule for now:** nothing is pushed to GitHub until the owner says so. Work and commits stay on this machine. When there
is something worth pushing, the owner says "push", and everything waiting goes up in one push (one cloud build).
Last pushed commit: `c48b1d5`. Everything after it is local.

## Done since the last push (local only)

- Five more public-domain pieces converted from Mutopia scores and added: Morning Prayer, Old French Song, March of the
  Wooden Soldiers, Träumerei, Rondo alla Turca (Turkish March). The library now has 18 songs.
- Converter improvements: grace notes dropped with the previous note's length restored, one tempo for files with many tempo
  changes, tempo and pickup options, and a tie check that matches ties by time.
- Levels: The Entertainer moved to level 6 and Old French Song set to level 4, by comparing difficulty scores with the
  existing songs.
- Tests: 239 core tests pass. The browser test finds every graded note of all 18 songs. Not yet run on the cloud build.

## Next up

1. **More songs to learn** (owner's request). Candidates: Schumann's other Kinderszenen, Tchaikovsky's other Album for the
   Young pieces, Joplin's other rags, Grieg's Troldtog, Debussy's Arabesques.
2. **Hand guide, Full level:** the keyboard band showing the hand's five keys. Also suggested fingerings for the converted
   pieces (the drafter works on the compact notation only, so it needs a version that reads the converted scores).
3. **Riff-style original pieces** (rock and metal feel), written from scratch.
4. **Teacher check** of the drafted fingerings, the song intents and the arrangements.

## Needs a decision from the owner

- **In the Hall of the Mountain King** (the owner said not to worry about it). Parked. It needs the LilyPond source read
  or compiled; see `docs/WISHLIST.md`.
- **Cheaper cloud builds** (see the budget notes below): move the core tests to a cheaper Linux runner, and run the
  iPad build only when asked or when app files change. Proposed, not made.

## On the real iPad and piano (owner)

- Pull the latest code and run from Xcode to see the new songs. Report if a long score is slow to draw.
- Work through `docs/PIANO-SESSION.md` with the Roland FRP-1.
- The free Apple ID install lasts 7 days, then it needs a fresh Run from Xcode.

## GitHub budget notes

- The repository is private, so each push that touches code starts a cloud build on macOS machines. A build takes about
  10 to 12 minutes in total, and GitHub counts macOS minutes at ten times their length.
- Pushes that change only documents, pictures or PDFs do not start a build.
- Reading from GitHub (checking a build, downloading screenshots) does not use the allowance.
