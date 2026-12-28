# A plan for better teaching

The owner's words (27 December 2026): "do some research and think about how other apps that teach instruments generally work most effectively … some materials from music schools … how to teach technique and how to break down songs and how to teach them. Draw all of those lessons and then come up with a plan to improve the teaching features of the app."

**Status: the owner said yes on 27 December 2026. All three parts are in the app since 28 December (`docs/THE-APP-LEADS.md`, `docs/TOUCH-LESSONS.md`, `docs/WHOLE-LESSON.md`), checked by automated tests and the simulator only.** Picture: `docs/design/teaching-plan/teaching-plan.jpg` (drawings, not app screens). It takes in the earlier idea "the app leads, you play".

## In short

The app has most of a good teacher's tools, but the learner must know which one to pick, and when. And it measures touch without teaching it. So, in this order:

1. **The app leads.** One button on a song. The app plays a line, you play it, and what you just played decides what comes next. The first part, and the biggest change.
2. **Touch lessons.** Short lessons in how to make the sound: even, joined, short, louder and softer, the tune on top, the hands together, the pedal.
3. **A whole lesson.** Today's lesson shaped like one at a music school, with warm-ups that grow.

## What the research says

**How sure:** *read* means the paper, syllabus or book was read (whole, or the parts used here). *Summary* means only a search summary was seen, because the cloud machine cannot open most sites. No study tests this app, few are with adult beginners at a piano, and most are small. So nothing in the app may say "proven".

### Other apps

| Lesson | Where from | How sure |
|---|---|---|
| The good beginner apps share one shape: hear it, play it while it waits, one hand, small sections, faster, all of it. | `docs/research/app-comparative-study.md` (14 November) | Listings and help pages read, apps not tried |
| The practice tools singled out most take one hard spot, slow it down and speed it up again by themselves. | [Rocksmith](https://gamespot.com/reviews/rocksmith-2014-edition-review/1900-6415495/) (review), [Melodics](https://melodics.com/how-it-works) (its own words) | Summary |
| They lead well at the start and thin out later. Little is said about touch: none of the five big piano apps advertises marking it, and a review of Playground Sessions found that only the right key at the right time counts. Duolingo Music explains nothing first, and a reviewer notes that it will not teach ten fingers. | The November study; [a learner's review](https://icanpiano.net/en/articles/duolingo-music-piano-review) | Partly |
| Comments between weekly classes, from an app or written by a teacher, both beat practising alone; there was no clear difference between the two (216 adult beginners, 12 weeks; still ahead five weeks later, by less). All of them had a weekly class, so this is not "an app instead of a teacher". | [Hao, 2026](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2026.2028696/full) | Summary |
| Students who left the listening to the app looked after their own practice less and played slightly worse at the end of term (385 piano students; it shows a link, not a cause). The author's advice, not tested: let the learner judge first, then show the marks. | [Mao, 2026](https://pmc.ncbi.nlm.nih.gov/articles/PMC13842008/) | Read in part |
| Hardly anyone checks what lasts: of 26 studies of such feedback, 3 tested the players in a later session. | [Zhang and Liu, 2026](https://pmc.ncbi.nlm.nih.gov/articles/PMC13710021/) | Read in part |

### Music schools and teachers

| Lesson | Where from | How sure |
|---|---|---|
| **One thing at a time, within reach.** Three renowned teachers stop at the slip, stay with it until it is right, and put it back into the music. Suzuki teachers call it "one point". | [Duke and Simmons, 2006, retold](https://www.creativitypost.com/article/19_things_that_great_music_teachers_do); [European Suzuki](https://europeansuzuki.org/assets/Uploads/Inspiring-and-Effective-Lessons.pdf) | Summary |
| **Sound first, then feel, then the sign, then its name** (Frances Clark). Kodály teachers prepare, present, practise. Suzuki pupils hear the piece every day. | [New School for Music Study](https://pianoinspires.com/six-reasons-you-should-apply-to-the-postgraduate-teaching-program-at-the-new-school-for-music-study/), [Kodály notes](https://milnepublishing.geneseo.edu/music-and-the-child/chapter/chapter-4/) | Summary |
| **Technique grows in small, fixed steps.** Five keys joined, then short, each hand, ending on a chord; then one-octave scales, one hand; both hands in opposite directions; chords in three positions; two octaves; both hands together. From memory, slowly first. | [Royal Conservatory syllabus, 2022](https://rcmusic-kentico-cdn.s3.ca-central-1.amazonaws.com/rcm/media/main/about%20us/rcm%20publishing/piano-syllabus-2022-edition.pdf), Preparatory A to Level 3 | Read |
| **Every level has a little of everything:** technique, pieces, rhythm, ear and reading, never one without the others. | The same | Read |
| **Judge the sound, not the hand.** British examiners mark steadiness, flow, tone and shape. | [ABRSM piano syllabus](https://www.abrsm.org/sites/default/files/2024-06/Piano%202025%20&%202026%20Prac%20syllabus%2020240524_access.pdf) | Summary |
| **To break a piece down:** look for its parts and patterns, tap the rhythm, play each hand shape as one chord, each hand, both slowly, then join. | [Alfred](https://www.alfred.com/blogs/alfred-music-blog/how-strategically-introduce-new-piece-piano-student), [Pianist magazine](https://www.pianistmagazine.com/blogs/how-to-learn-a-new-piano-piece-part-2/) (teachers' advice, not studies) | Summary |
| **The old masters agree.** In Wieck's sample lessons touch, chords and scales come first, then a few bars of the piece, one hand while the other is not sure: "the object is not to practise much, but to practise correctly". Hofmann: exercises are for warming up, half an hour a day at most; when stuck, play only that place, then go back; slow practice is the basis, but try it faster now and then. | F. Wieck, *Piano and Song*; J. Hofmann, *Piano Playing with Piano Questions Answered* (both out of copyright in the US) | Parts read |

### How practice works

| Lesson | Where from | How sure |
|---|---|---|
| Right tries count, not minutes. The best of 17 piano students found the exact spot, changed the speed on purpose, and stayed until it was right. | [Duke, Simmons and Cash, 2009](https://journals.sagepub.com/doi/10.1177/0022429408328851) | Summary |
| **Help that fades beats help that stays.** A drawn hand that faded when the player did well, and came back after a slip, gave 99.6% right notes ten minutes later, against 87.8% with a hand always shown; right fingers 96.5% against 76.7%. Timing was no better. (30 people, virtual reality, right hand, short phrases.) | [Hsieh and others, 2026](https://arxiv.org/pdf/2603.06253) | Read |
| Come back the next day: accuracy grew only in the group that waited 24 hours (29 musicians, nine notes). | [Simmons, 2012](https://journals.sagepub.com/doi/10.1177/0022429411424798) | Summary |
| Going back and forth between two pieces did a little better the next day than finishing one first. Ten clarinettists; the judges did not all agree; six of the ten still liked the plain way better. So the app has to say why. | [Carter and Grahn, 2016](https://pmc.ncbi.nlm.nih.gov/articles/PMC4989027/) | Read |
| Hear it before playing it: students who heard an example played better in rhythm and speed (60 students). | [Henley, 2001](https://repository.lsu.edu/gradschool_disstheses/6992) | Summary |
| A plan before and a look back after help (31 studies, 7 with figures: a medium gain). | [Wang and others, 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC12734040/) | Read in part |
| Music you chose yourself keeps you going (one clarinet pupil watched closely; 15 older beginners at the piano). | [Renwick and McPherson, 2002](https://findanexpert.unimelb.edu.au/scholarlywork/1369062-interest-and-choice--student-selected-repertoire-and-its-effect-on-practising-behaviour); [MacRitchie and others, 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC6968490/) | Summary; read in part |

## The app today, held against that

| A good teacher | The app today | Missing |
|---|---|---|
| decides what comes next | A fixed list for every song: 29 steps for Ode to Joy, 106 for Clair de Lune, 216 for The Entertainer. Teach me, Help me fix this, hard parts, By heart, Just play and hands-free are all there, each behind its own button | It never decides |
| skips what you can do | The list asks for all of it. 84 of the 517 phrases in the 65 songs are, note for note, an earlier phrase of the same song; in The Entertainer 17 of 38, so 85 of its 216 steps (counted 27 December). Teach me skips them, the list does not | No skipping |
| goes to the slip at once | "Try again", and a button for Help me fix this. After three misses in a row, a shorter loop, a slower speed or one hand | Late, and by your choice |
| plays it for you first | "Listen" is a button | Not part of the lesson |
| helps less as you improve | Help grows after wrong keys. After two clean runs the app offers one check without help; for good it gets less only when you change the setting, and in By heart | It does not step back |
| teaches touch | Measures evenness, joined notes, balance, hands together and pedal; shows one hint after a clean run, and charts. One lesson asks you to play for touch (a scale, for joined notes); those on balance and pedal end in a question on the screen | Nothing to practise |
| shapes the hour | Today's lesson: a review, a warm-up, the song, a check. Rhythm, ear and reading are elsewhere; warm-ups are the song's scale and chords and do not grow | One thing after another |

What is good and stays: exact grading, sentences about every song that a program checks against the notes, the later checks, nothing locked, no points or streaks.

## Part 1: the app leads

**What you notice.** One big button on the song's page. The app plays the line, then it is your turn, starting with the first chord you play. Right the first time: it moves on. A slip: only that spot, until it is right twice, then back into the line. The dots on the keys go where you know the notes, and come back after a slip. You end by playing what you know, unmarked. Tomorrow begins with yesterday's line.

**One lesson is one part of the song**, as in Teach me (`docs/TEACH-ME.md`), with the same cards and patterns. New is who decides:

| You just played | The app goes on with |
|---|---|
| Right (a pass with no mistakes) | the next thing: the other hand, both hands, or the next line. No second time for its own sake |
| A slip in one spot | that spot: it plays it, you play from just before to just after, right twice in a row, then the bars around it |
| The same spot, a third time | something easier, never the same again: the hand shapes as chords, one hand, or slower. If it still will not go: "Leave bar 4 for tomorrow", and tomorrow begins there |
| Many slips | half the line, or one hand |
| Right keys, uneven time | the rhythm tapped once, then a little slower with the beat |
| Late into the next bar | the join alone: the last notes and the first ones |
| Two lines you can play | back and forth between them, once each, with one sentence why |

**Help steps back by itself.** Three levels for each bar and hand: dots, numbers and names; then only where the hands go; then the music alone. One level less after a right try, one more after a slip in that bar. Choosing the hints by hand turns this off for the song.

**Rules**
- Every turn can be skipped, repeated or left. "More ways to practise" holds all that is there today. Nothing is locked or removed.
- **Changes one rule of Teach me**, "it opens only from its button": the song page's main button opens the lesson. The owner said yes to that.
- One progress, not two: a turn that is a step of the song earns that step's tick by the usual rules (`docs/GRADING.md`). A step you never needed says "not needed", and never "passed". It is worked out when shown; saved files do not change.
- No new grading, player, keyboard or music view. No scolding, no "proven", no word about the hand itself: the app hears keys.
- A switch, off at first, to say each short line aloud, so that the eyes stay on the music. (Spoken words with pictures help mostly when they are short; summary only, not music.)

**Built from:** `TeachPlan` and its cards, `HardParts.drillEntry`, `PitchDrill`, `TransitionDrill`, the mix, `PracticePreset`, the unassisted check, Just play's "begin with the first key". New: one part that decides (`Curriculum/Lead/`: pure, no screen), the turns' screens, the song page's head, one small hook after a graded run in `PracticeViewModel`.

**How it is checked**
1. Made-up learners play all 65 songs in the core tests: right the first time; always one bar wrong; a weak left hand; right keys but uneven; slips by lot. Every lesson ends, no request comes four times running, a weak bar gets its stop, and the number of tries is counted against today's list.
2. The runs, grades, ticks and saved files of everything else stay as they are, and the speed budget holds (`docs/UX-PLAN.md`).
3. The owner sees real simulator pictures of two songs before anything is merged, then learns one new song with it.

## Part 2: touch lessons

*At work since 27 December 2026, everything except the screens: `docs/TOUCH-LESSONS.md`.*

**What you notice.** Seven lessons of three to four minutes. Each goes the same way: hear two versions and say which is joined; one sentence on how; five notes, with **a picture of your sound beside the one to aim for**; one goal, twice in a row; then the same touch in two bars of your song.

| Lesson | The goal | Measured today? |
|---|---|---|
| Even | five notes equally loud, equally spaced | yes |
| Joined | no gap between one key and the next | yes |
| Short and light | each key up again at once, no louder | small addition |
| Louder and softer | five notes that grow; two notes, heavy then light | small addition |
| The tune on top | the tune's hand clearly louder | yes |
| Hands together | both land as one sound | yes |
| The pedal | up as the new chord sounds, down again | yes |

- **It comes when it is needed.** The hint after a clean run gets a button: "There were gaps in bar 5. Joined notes, 3 min." Also in the warm-ups, and listed under Theory, At the piano.
- **You listen first.** Before the picture: "Were they joined?" One tap, then the picture. Never on ordinary runs.
- **Words about moving are drafts.** The app cannot see a hand, wrist or shoulder. It says what to listen for, and keeps advice on moving short and apart. An hour with a real teacher does what no app here can: look at the hands.
- **The limits need the owner's piano.** What counts as a gap, or as louder, has to be set from about ten minutes of playing on it (five notes, each way, three times). Until then the lessons say "draft".

**Built from:** `TechniqueMetrics`, `PedalCue`, `ExerciseChecker`, `TheoryScores`, `ComparisonPlayback`. New: two measures, the picture of the sound, seven lessons in `tools/build_lessons.py`. **Checked by** made-up playing with known gaps and loudness (each goal must be met and missed when it should), simulator pictures, then the owner's ten minutes.

## Part 3: a whole lesson

**What you notice.** Today's lesson runs from start to end by itself:

| 20 minutes | 10 minutes | |
|---|---|---|
| 2 | 1 | Warm up: today's rung, in the song's key when it can be |
| 2 | 1 | What stayed from yesterday? The line, before any practice. It decides what comes next |
| 10 | 7 | Something new, or the spot that did not stay: the app leads (Part 1) |
| 1 | – | A minute of rhythm, of playing by ear, or of reading, by turns |
| 5 | 1 | Something you know. Nothing is marked |

**Warm-ups that grow, a draft of twelve rungs** (own words and speeds, in the order of the syllabus above; rung 8 is our own): 1 five keys, joined, each hand; 2 five keys, short and light; 3 five keys, then the chord, in new keys; 4 C major scale, one hand; 5 C major scale, both hands in opposite directions; 6 one chord in three places; 7 scales in G, F and A minor, one hand; 8 five keys, louder and softer; 9 two octaves, one hand; 10 the scale with every key, one hand; 11 two octaves in opposite directions; 12 two octaves, both hands the same way. A rung is done from memory, slowly, twice on different days. Any rung can be skipped.

**Built from:** `SessionPlan`, `PassageReview`, `WarmUp`, `RhythmProgress`, `EarMelody`, `SightReading`, Just play. New: the rungs, the order, the run from one part to the next. It comes last because it uses the other two.

## How we will know that it teaches better

Not by minutes or ticks, but by three things the app can show from runs it already saves: **the first try the next day**; **how many tries a line took**; and what the owner says after a week. A fair first test: two new songs of the same level, one with the step list and one with the app leading.

## Left out on purpose

Points and streaks, falling notes, a path that locks, a camera or microphone, free-tempo following, chatting with an AI teacher. Some are out of scope by the owner's choice (`AGENTS.md`), the others add show rather than teaching. A minute of playing in one's head may come later (the studies are of experts).

## Order, size and risks

- **1, then 2, then 3**, each in one chat and useful by itself. 2 could run beside 1: they share only the hint after a run.
- **Size:** Teach me, the nearest in size to Part 1, took its chat 7 hours from the first commit to the merge, cloud builds included; By heart took 3.5.
- **Risk: it feels bossy, or moves on too soon.** So everything can be skipped, and each line comes back twice, in the join and the next day, which catches a lucky try.
- **Risk: built on things never tried.** Nothing built since early December has been tried on the owner's iPad and piano. Fifteen minutes with Teach me on an unknown song would tell more than another study.
- **Risk: the practice screen's code is large** (`PracticeViewModel.swift`). So the deciding part stays outside it, tested on its own.
