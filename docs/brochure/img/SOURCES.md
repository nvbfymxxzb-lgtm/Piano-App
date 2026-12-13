# Where the brochure's pictures come from

Every picture is a crop of a real iPad simulator screenshot taken by the cloud build (branch `ci-screenshots`); nothing is drawn or mocked up. `icon.png` is the app icon (`App/PianoTutor/Assets.xcassets/AppIcon.appiconset/AppIcon.png`), resized.

| Picture | Screenshot | Crop (x0, y0, x1, y1 of 1050 × 1400) |
|---|---|---|
| `practice.jpg` | `14-play-wait-one-slip` | 0, 30, 1050, 1400 |
| `hands.jpg` | `45-hands-clair-landscape` | 400, 845, 1000, 993 |
| `song.jpg` | `03-song-detail` | 0, 98, 1050, 1040 |
| `progress.jpg` | `09-progress` | 0, 40, 1050, 1000 |

Taken from the cloud build of 13 December, early morning (`ci-screenshots` commit 97ed89e). The Progress picture predates the "Your week at the piano" card (PR #69), so its caption describes only what it shows.
