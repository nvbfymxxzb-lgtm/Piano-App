"""Jewish songs for the owner, an advanced beginner.

Each tune is traditional or was published before 1931, so it is public domain in the
United States. The piano parts are simple drafts written for this app from those
melodies. They are not copies of a modern published arrangement, and no musician
has checked them.

This file is separate from build_songs.py so another repertoire pass can edit that
script without rewriting these arrangements. build_songs.py calls register().
"""

CHECKS = {k: "pending" for k in
          ["pitches", "rhythm", "bass", "accidentals", "repeats", "ties", "phrases", "physicalSpans"]}

DRAFT = ("Suggested finger numbers are an unchecked draft made by a program. "
         "No musician has checked them, or the notes.")


def register(song):
    # Level 1. Five notes, one chord to a bar. The round's three little phrases, played twice.
    song("hineh-ma-tov", 1, "Hineh Ma Tov", "Traditional, arr.",
         "A traditional round on the first line of Psalm 133: how good it is when people sit together. The tune stays under five fingers, with one left-hand chord to a measure.",
         ["p.blockChords", "p.legato", "m.minorKeys"], -1, "4/4", 84,
         """D4:e D4 D4 D4 D4:h | D4:e G4 F4 E4 D4:h | E4:e F4 E4 D4 D4:h | D4:w |
            D4:e D4 D4 D4 D4:h | D4:e G4 F4 E4 D4:h | E4:e F4 E4 D4 D4:h | D4:w""",
         """[D3 F3 A3]:w | [G2 Bb2 D3]:w | [A2 C3 E3]:h [D3 F3 A3]:h | [D3 F3 A3]:w |
            [D3 F3 A3]:w | [G2 Bb2 D3]:w | [A2 C3 E3]:h [D3 F3 A3]:h | [D3 F3 A3]:w""",
         minor=True,
         rights="Traditional round, public domain. Arrangement written for this app; a draft, not copied from a published piano arrangement.")

    # Level 1. Opening checked against the hymnary incipit; the rest is the usual closing descent.
    song("hevenu-shalom", 1, "Hevenu Shalom Aleichem", "Traditional, arr.",
         "A short greeting, 'we brought you peace,' sung at weddings and celebrations. The melody is a Hasidic folk tune; nobody knows who wrote it.",
         ["p.blockChords", "m.minorKeys", "m.rhythm"], -1, "4/4", 96,
         """A4:q D5 F5:e A5:e F5:q | E5:e E5 D5 D5 F5:h | A5:q D5:e Bb4:e A4:q A4 | A4:h G4:h |
            G4:q A4 Bb4 A4 | E5:q A4 G4:h | F4:q E4 F4 G4 | A4:q G4 F4 E4 |
            A4:q D5 F5:e A5:e F5:q | E5:e E5 D5 D5 F5:h | A5:q D5:e Bb4:e A4:q A4 | D4:w""",
         """[D3 F3 A3]:w | [C3 E3 G3]:w | [Bb2 D3 F3]:w | [D3 F3 A3]:h [G2 Bb2 D3]:h |
            [Bb2 D3 F3]:w | [A2 C3 E3]:h [G2 Bb2 D3]:h | [F2 A2 C3]:w | [A2 C3 E3]:h [D3 F3 A3]:h |
            [D3 F3 A3]:w | [C3 E3 G3]:w | [Bb2 D3 F3]:w | [D3 F3 A3]:w""",
         minor=True,
         rights="Traditional melody, public domain. Arrangement written for this app; a draft, not copied from a published piano arrangement.")

    # Level 2. The Havdalah refrain, in three-time.
    song("eliyahu-hanavi", 2, "Eliyahu HaNavi", "Traditional, arr.",
         "The refrain asking Elijah to come, sung when Shabbat ends and when the door is opened at the seder. An old Ashkenazi folk tune, one chord to a bar.",
         ["p.legato", "p.blockChords", "m.minorKeys"], -1, "3/4", 92,
         """D4:q F4 A4 | A4 G4 F4 | G4 A4 Bb4 | A4 G4 F4 |
            D4:q F4 A4 | A4 G4 F4 | E4 D4 E4 | D4:h. |
            D4:q D4 D4 | F4 E4 D4 | C4 D4 E4 | F4:h. |
            G4:q F4 E4 | D4 E4 F4 | E4 D4 C4 | D4:h.""",
         """[D3 F3 A3]:h. | [Bb2 D3 F3]:h. | [G2 Bb2 D3]:h. | [Bb2 D3 F3]:h. |
            [D3 F3 A3]:h. | [Bb2 D3 F3]:h. | [A2 C3 E3]:h. | [D3 F3 A3]:h. |
            [D3 F3 A3]:h. | [Bb2 D3 F3]:h. | [C3 E3 G3]:h. | [F2 A2 C3]:h. |
            [C3 E3 G3]:h. | [Bb2 D3 F3]:h. | [A2 C3 E3]:h. | [D3 F3 A3]:h.""",
         minor=True,
         rights="Traditional melody, public domain. Arrangement written for this app; a draft, not copied from a published piano arrangement.")

    # Level 2. The Hanukkah hymn in the form families sing, with the passing notes written out.
    song("maoz-tzur", 2, "Ma'oz Tzur", "Traditional, arr.",
         "The Hanukkah hymn 'Rock of Ages.' The poem is from the 13th century; the tune is a German folk melody known among Jews by the 15th century. The left hand changes chord under a steady tune.",
         ["p.blockChords", "m.majorKeys", "m.rhythm"], 0, "4/4", 96,
         """C4:q G4 C5 F4 | E4:q D4 C4:h | G4:q G4 A4 D5 | E5:e F5 E5 D5 C5:h |
            C4:q G4 C5 F4 | E4:q D4 C4:h | G4:q G4 A4 D5 | E5:e F5 E5 D5 C5:h |
            G4:q G4 A4 B4 | C5:q G4:h r:q | D5:q C5 B4 G4 | G4:e F4 E4 F4 D4:h |
            E4:q F4 G4 E4 | D4:q E4 F4:h | F4:q E4 D4 C4 | F4:e E4 D4:q C4:h""",
         """[C3 E3 G3]:h [F2 A2 C3]:h | [G2 B2 D3]:h [C3 E3 G3]:h | [G2 B2 D3]:w | [F2 A2 C3]:h [C3 E3 G3]:h |
            [C3 E3 G3]:h [F2 A2 C3]:h | [G2 B2 D3]:h [C3 E3 G3]:h | [G2 B2 D3]:w | [F2 A2 C3]:h [C3 E3 G3]:h |
            [G2 B2 D3]:w | [C3 E3 G3]:w | [G2 B2 D3]:w | [G2 B2 D3]:h [D3 F3 A3]:h |
            [C3 E3 G3]:w | [G2 B2 D3]:h [F2 A2 C3]:h | [F2 A2 C3]:w | [F2 A2 C3]:h [C3 E3 G3]:h""",
         rights="Traditional melody, public domain. Arrangement written for this app; a draft, not copied from a published piano arrangement.")

    # Level 3. C minor, with the leading tone B natural. Opening follows the hymnary incipit.
    song("adon-olam", 3, "Adon Olam", "Traditional, arr.",
         "A hymn to the eternal God, often the last thing sung at a service. This is the old melody printed in 1897 as an 'old tune,' not a modern setting. The opening sits low; the second strain lifts.",
         ["p.legato", "p.blockChords", "m.minorKeys"], -3, "4/4", 76,
         """G4:e G4 Ab4 G4 F4:h | Eb4:q D4:e C4:e G4:q G4 | D4:q C4 B3 C4 | C4:w |
            C5:q C5 D5 Eb5 | F5:q G5 Ab5 G5 | F5:q Eb5 D5 C5 | D5:q C5 B4 C5 |
            G4:e G4 Ab4 G4 F4:h | Eb4:q D4:e C4:e G4:q G4 | D4:q C4 B3 C4 | C4:w""",
         """[C3 Eb3 G3]:w | [C3 Eb3 G3]:w | [G2 B2 D3]:h [C3 Eb3 G3]:h | [C3 Eb3 G3]:w |
            [C3 Eb3 G3]:w | [Ab2 C3 Eb3]:w | [F2 Ab2 C3]:h [C3 Eb3 G3]:h | [G2 B2 D3]:h [C3 Eb3 G3]:h |
            [C3 Eb3 G3]:w | [C3 Eb3 G3]:w | [G2 B2 D3]:h [C3 Eb3 G3]:h | [C3 Eb3 G3]:w""",
         minor=True,
         rights="Traditional melody, printed 1897, public domain. Arrangement written for this app; a draft, not copied from a published piano arrangement.")

    # Level 3. The anthem melody over plain chords. G sharp is the one accidental.
    song("hatikvah", 3, "Hatikvah", "Traditional melody, arr.",
         "Israel's anthem, 'The Hope.' The words are from the 1870s; the tune is far older, a folk melody also heard in Smetana's Moldau. Let the right hand sing and keep the left hand quieter.",
         ["p.legato", "m.minorKeys", "p.dynamics"], 0, "4/4", 72,
         """A4:q A4 C5 B4 | A4 G4 A4 B4 | C5:h D5:q E5 | D5:q C5 B4:h |
            E5:q E5 G5 F5 | E5 D5 E5 F5 | G5:q F5 E5 D5 | C5:q B4 A4:h |
            C5:q C5 E5 E5 | D5 C5 B4 A4 | B4:q B4 D5 D5 | C5 B4 A4 G4 |
            G4:q G4 B4 B4 | A4 G4 F4 E4 | A4:q A4 G4 F4 | E4:e D4 C4 B3 A3:h""",
         """A2:h [C3 E3 A3]:h | D2:h [D3 F3 A3]:h | C3:h [E3 G3 C4]:h | E2:h [E3 G#3 B3]:h |
            A2:h [C3 E3 A3]:h | D2:h [D3 F3 A3]:h | C3:h [E3 G3 C4]:h | E2:q [E3 G#3 B3]:q A2:q [C3 E3 A3]:q |
            C3:h [E3 G3 C4]:h | E2:q [E3 G#3 B3]:q A2:q [C3 E3 A3]:q | G2:h [B2 D3 G3]:h | C3:h [E3 G3 C4]:h |
            G2:h [B2 D3 G3]:h | D2:h [D3 F3 A3]:h | F2:h [A2 C3 F3]:h | [E2 G#2 B2]:h [A2 C3 E3]:h""",
         minor=True,
         rights="Folk melody (16th century and later), public domain. Words by Naftali Herz Imber (died 1909), public domain. Arrangement written for this app; a draft, not an official or published piano arrangement.")

    # Level 3. Freygish: the signature looks like D minor, but the home chord is D major, with E flat and F sharp in the tune.
    song("shalom-aleichem", 3, "Shalom Aleichem", "Israel Goldfarb, arr.",
         "The Friday-night welcome to the Sabbath angels. The words are from the 17th century; this melody was written in New York in 1918. It opens with a leap, then the raised and lowered notes that give the tune its sound.",
         ["p.legato", "p.blockChords", "m.minorKeys"], -1, "3/4", 69,
         """D4:q Bb4 A4 | G4 Eb4 F#4 | G4 A4 Bb4 | A4 G4 F4 |
            D4:q Bb4 A4 | G4 Eb4 F#4 | G4 F4 E4 | D4:h. |
            A4:q A4 C5 | Bb4 A4 G4 | A4 Bb4 C5 | D5:h. |
            A4:q Bb4 C5 | D5 C5 Bb4 | A4 G4 F4 | E4:q D4:h""",
         """[D3 F#3 A3]:h. | [Eb3 G3 Bb3]:h. | [G2 Bb2 D3]:h. | [Bb2 D3 F3]:h. |
            [D3 F#3 A3]:h. | [Eb3 G3 Bb3]:h. | [C3 E3 G3]:h. | [D3 F#3 A3]:h. |
            [A2 C3 E3]:h. | [Bb2 D3 F3]:h. | [Bb2 D3 F3]:h. | [D3 F#3 A3]:h. |
            [F2 A2 C3]:h. | [Bb2 D3 F3]:h. | [G2 Bb2 D3]:h. | [D3 F#3 A3]:h.""",
         minor=True,
         rights="Melody by Israel Goldfarb, published 1918, public domain in the United States. Arrangement written for this app. Where copyright lasts for the author's life plus 70 years, it may still be protected: Samuel E. Goldfarb, who published it with him, died in 1978.")

    # Level 4. The hora: a repeated tune, then a faster 'uru achim.'
    song("hava-nagila", 4, "Hava Nagila", "Traditional Hasidic niggun, arr.",
         "The wedding hora, 'let us rejoice.' The tune is a Hasidic niggun from Sadigura; Hebrew words were set to it in Jerusalem around 1918. Learn the even tune first, then the quicker phrase at the end.",
         ["p.handIndependence", "m.rhythm", "m.minorKeys"], 0, "4/4", 100,
         """E4:q E4 A4 A4 | B4 C5 B4 A4 | G4:q F4 E4 E4 | E4:w |
            E4:q E4 A4 A4 | B4 C5 B4 A4 | G4:q F4 E4 E4 | E4:w |
            E4:q E4 A4 A4 | B4 C5 D5 E5 | D5:q C5 B4 B4 | A4:w |
            A4:e C5 E5 E5 E5 D5 C5 B4 | A4:e C5 E5 E5 E5 D5 C5 B4 | A4:e C5 E5 G5 F5 E5 D5 C5 | B4:e B4 B4 B4 A4:h""",
         """A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | D2:q [F3 A3 D4] [F3 A3 D4] [F3 A3 D4] | A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] |
            A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | D2:q [F3 A3 D4] [F3 A3 D4] [F3 A3 D4] | A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] |
            A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | C3:q [E3 G3 C4] [E3 G3 C4] [E3 G3 C4] | G2:q [B2 D3 G3] [B2 D3 G3] [B2 D3 G3] | A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] |
            A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | A2:q [E3 A3 C4] [E3 A3 C4] [E3 A3 C4] | D2:q [F3 A3 D4] [F3 A3 D4] [F3 A3 D4] | E2:q [E3 G#3 B3]:q A2:q [E3 A3 C4]:q""",
         minor=True,
         rights="Traditional Hasidic melody, printed by 1922, public domain. Arrangement written for this app; a draft, not copied from a later piano arrangement.")


INTENT = {
    "hineh-ma-tov": {"melody": "right", "touch": "legato"},
    "hevenu-shalom": {"melody": "right", "touch": "legato"},
    "eliyahu-hanavi": {"melody": "right", "touch": "legato"},
    "maoz-tzur": {"melody": "right"},
    "adon-olam": {"melody": "right", "touch": "legato"},
    "hatikvah": {"melody": "right", "touch": "legato"},
    "shalom-aleichem": {"melody": "right", "touch": "legato"},
    "hava-nagila": {"melody": "right"},
}


def _prov(source, changes):
    return {
        "melodySource": source,
        "referenceEdition": None,
        "measureMap": None,
        "arrangementChanges": changes + [DRAFT],
        "checks": dict(CHECKS),
        "signedOffBy": None,
        "signedOffOn": None,
    }


PROVENANCE = {
    "hineh-ma-tov": _prov(
        "Traditional Hebrew round on Psalm 133:1. Hymnaries list the tune as a folk song in the public domain (incipit 11111 14321 23211, in D minor). The composer is unknown.",
        [
            "Written for this app from the traditional melody, not taken from a published arrangement.",
            "In D minor. The round is written as one line, played twice, rather than as several voices at once.",
            "Left hand holds Dm, Gm and Am, so each measure spells a chord.",
        ]),
    "hevenu-shalom": _prov(
        "Traditional Hebrew folk song, composer unknown. Scholars describe the melody as Hasidic, and hymnaries mark it public domain (tune ISRAELI, incipit 51353 22113 51655, in D minor). One account says the tune spread through a German piece around 1920; a publication from that year is also public domain in the United States.",
        [
            "Written for this app from the traditional melody, not taken from a published arrangement.",
            "The first three measures follow the hymnary incipit. The rest is the usual descent on 'shalom, shalom, shalom,' drafted from the tune as it is sung.",
            "In D minor, with block chords in the left hand.",
        ]),
    "eliyahu-hanavi": _prov(
        "Traditional Ashkenazi folk tune for the Havdalah refrain 'Eliyahu haNavi.' A related form is in the Braunschweig temple hymnbook (1835). A. Z. Idelsohn printed the tune among Eastern Ashkenazi folk songs in Jewish Music in Its Historical Development (1929). Public domain.",
        [
            "Written for this app from that traditional melody, not taken from a published arrangement.",
            "In D minor and three-four time: the refrain, then 'bimheira v'yameinu.'",
            "Left hand holds one chord per measure.",
        ]),
    "maoz-tzur": _prov(
        "Ashkenazi Hanukkah melody, adapted from the German folk song 'So weiss ich eins, dass mich erfreut,' known among German Jews by about 1450 (Jewish Encyclopedia; Birnbaum). Hymnaries mark it public domain (incipit 15142 15624 32115). The poem is medieval.",
        [
            "Written for this app from the melody families sing, not taken from a published arrangement.",
            "The hymnary outline leaves out the neighboring notes (E between F and D, and the same kind of note later). Those passing notes are written in here, because they are part of the tune as it is sung.",
            "In C major. Left-hand chords are C, F, G and Dm.",
        ]),
    "adon-olam": _prov(
        "A traditional setting of Adon Olam. The tune most widely sung was printed by Eliezer Gerovitsch (1844–1914) in 1897, marked 'alte Weise' (old melody). Hymnaries list it as public domain (incipit 55654 32155 217, in C minor).",
        [
            "Written for this app from that melody, not taken from a published arrangement.",
            "The first three measures follow the hymnary incipit, and the phrase then resolves to C. The second strain is the usual lift of this setting, drafted from memory: check it against an old printing.",
            "In C minor. The B natural is the leading tone, not in the key signature.",
        ]),
    "hatikvah": _prov(
        "The melody of Hatikvah. Samuel Cohen adapted it in 1888 from the Moldavian folk song 'Carul cu boi,' a form of the 16th-century tune 'La Mantovana' (Giuseppino del Biado, died 1616). The same tune family is in Bedřich Smetana's Vltava (The Moldau, 1874). The poem 'Tikvatenu' is by Naftali Herz Imber (died 1909). Melody and words are public domain.",
        [
            "Written for this app from the anthem melody, not taken from an official score or from a published piano arrangement.",
            "In A minor. The verse, then the refrain 'Od lo avda.' The left hand plays a low bass note, then the chord: Am, Dm, C, E and G.",
            "G sharp belongs to the E chord. It is written as G sharp, not A flat.",
        ]),
    "shalom-aleichem": _prov(
        "Melody composed by Israel Goldfarb (1879–1967) on 10 May 1918 and published that year, with Samuel E. Goldfarb (1891–1978), in Friday Evening Melodies (New York: Bureau of Jewish Education). Public domain in the United States because it was published in 1918. The hymn text is from the 17th century (first printed Prague, 1641).",
        [
            "A draft of the 1918 melody, written from the tune as it is sung. It is not the 1918 piano accompaniment, and not a later arrangement. Check the pitches against Friday Evening Melodies (1918).",
            "The tune is in the Ahava Rabbah (freygish) mode: it opens with a leap of a minor sixth, and the second measure has the augmented second from E flat to F sharp. The key signature shows one flat, as for D minor, but the home chord is D major.",
            "In three-four time. Left-hand chords were chosen for this app.",
            "Outside the United States, a country that protects a work for the author's life plus 70 years may still protect this melody, because Samuel E. Goldfarb died in 1978.",
        ]),
    "hava-nagila": _prov(
        "Hasidic niggun of the Sadigura community. Abraham Zevi Idelsohn (1882–1938) collected it around 1915 and printed it with the Hebrew words by 1922; it also appears in Thelma Goldfarb, Echoes of Palestine (Brooklyn, 1929). Public domain in the United States (published before 1931). Idelsohn died in 1938, so it is also public domain where copyright lasts for the author's life plus 70 years.",
        [
            "Written for this app from that melody, not taken from a later arrangement.",
            "In A minor. The even 'Hava nagila' tune comes twice, then 'venismecha,' then the quicker 'uru achim.' The left hand keeps a bass note and a chord, the usual hora pattern, written out here in close position.",
            "The words are sometimes also credited to Moshe Nathanson. This arrangement uses the melody only.",
        ]),
}
