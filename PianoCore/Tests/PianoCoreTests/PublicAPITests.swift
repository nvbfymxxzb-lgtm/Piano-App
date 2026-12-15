import XCTest
import Foundation
import PianoCore   // deliberately not @testable: this file sees only what the iPad app sees

/// Uses the core the same way the app does, so a missing `public` breaks this test instead of the app build.
final class PublicAPITests: XCTestCase {
    func testAppUsage() throws {
        let pack = ContentPack.loadBundled()
        let song = try XCTUnwrap(pack.songs.first)
        _ = ContentPack.ranked(pack.songs)
        _ = (song.title, song.composer, song.level, song.levelIsEstimated, song.about, song.skillIds, song.reviewState, song.origin, song.displayXML)
        _ = (song.difficulty.topReasons, song.difficulty.score, song.score.warnings.first?.message, song.score.baseTempo, song.score.measures.first?.number)
        _ = (pack.lessons(for: song), pack.units(in: .musicTheory), pack.skill("m.triads")?.title, pack.lesson("m1.1")?.blocks.first?.type)
        let lesson = try XCTUnwrap(pack.lessons.first)
        _ = pack.songs(for: lesson)
        _ = Track.allCases.map { $0.title }
        // "New in this piece": a practice spot in the song for each skill (Songs/SongsView.swift).
        for (_, drill) in PieceDrills.all(for: song) {
            switch drill.kind {
            case .play(let hand), .tapRhythm(let hand): _ = (hand, drill.first, drill.last, drill.reason, drill.skillId)
            case .warmUp: break
            }
            _ = PieceDrills.barsText(drill, in: song.score)
            _ = PieceDrill(skillId: drill.skillId, kind: drill.kind, first: drill.first, last: drill.last, reason: drill.reason)
        }
        _ = (PieceDrills.noSpotText("p.pedal"), PieceDrills.drill(for: "m.rhythm", in: song.score))
        // "Learn the hard parts first": the parts, their steps, drills and ticks (screens to come).
        let hard = HardParts.plan(for: song, familiarChords: HardParts.familiarChords(progress: AppProgress(), except: song.id))
        _ = (hard.songId, hard.minutes, hard.stages.count, HardParts.maxParts(level: song.level))
        for part in hard.parts {
            _ = (part.id, part.kind, part.title, part.why, part.hand, part.first, part.last, part.minutes, HardParts.barsText(part.first, part.last, in: song.score))
            _ = part.keys.map { $0.map { ($0.pitch.name, $0.finger) } }
            _ = HardParts.drillEntry(for: part, in: song)?.score
            for stage in part.stages {
                _ = (stage.id, stage.title, stage.detail, stage.source == .drill, stage.kind == .tap, stage.first, stage.last, stage.hand, stage.mode, stage.tempoPercent, stage.minutes)
            }
            _ = (HardParts.isDone(part, done: []), HardParts.nextStage(part, done: []), HardParts.partCredit(part, done: []))
            if let stage = part.stages.first {
                _ = (HardParts.stageCredit(stage, done: []), HardParts.savedId(stage, .slower(percent: 80)), HardParts.slowestTick)
                let report = AttemptReport(mode: .wait, evaluations: [], scoredCount: 1, matchedCount: 1, missedCount: 0, extraCount: 0, wrongCount: 0,
                                           onTimeCount: 1, excludedCount: 0, assisted: false, result: .pass, troubleMeasures: [], meanOnsetErrorUs: nil)
                let spec = AttemptSpec(songId: song.id, firstMeasure: stage.first, lastMeasure: stage.last, hand: stage.hand, mode: stage.mode,
                                       tempoPercent: stage.tempoPercent, helpLevel: "some")
                _ = (HardParts.credit(stage, part: part, song: song, report: report, spec: spec),
                     HardParts.creditTap(stage, report: report, tempoPercent: 70))
                var p = AppProgress()
                _ = p.markHardPartStage(songId: song.id, stage: stage, credit: .full)
            }
        }
        var hardProgress = AppProgress()
        hardProgress.markHardPartsOffered(songId: song.id)
        _ = (hardProgress.hardPartsDone, hardProgress.hardPartsOffered, HardParts.playerLevel(progress: hardProgress, songs: pack.songs),
             HardParts.offerBeforeStarting(song, plan: hard, progress: hardProgress, songs: pack.songs))

        var progress = AppProgress()
        var sp = SongProgress(songId: song.id)
        sp.completedSteps.insert(song.steps[0].id); sp.userRating = 3; sp.lastPracticed = Date(); sp.attempts += 1
        _ = (sp.fraction(of: song.steps), sp.nextStep(in: song.steps)?.title, sp.bestFullTempoPercent)
        progress.songs[song.id] = sp
        progress.lessons[lesson.id] = LessonProgress()
        progress.record(skills: ["m.triads"], success: true)
        _ = progress.skills["m.triads"]?.isDue()
        _ = progress.skills["m.triads"]?.isSecure
        progress.settings.strictChords = false
        progress.settings.calibrationOffsetMs = 10
        _ = (progress.settings.demoThroughPiano, progress.settings.metronomeOn, progress.settings.showNoteNames, progress.settings.accompanyOtherHand, progress.settings.keyTouchNote)

        var tolerances = Tolerances(); tolerances.strictChords = true; tolerances.calibrationOffsetUs = 0
        let step = song.steps[1]
        _ = (step.id, step.kind, step.title, step.detail, step.firstMeasure, step.lastMeasure, step.hand, step.mode, step.tempoPercent)
        let timeline = song.score.timeline(passage: song.score.passage(measures: step.firstMeasure, step.lastMeasure), tempoPercent: 80)
        _ = (timeline.totalUs, timeline.beatTimesUs, timeline.downbeatTimesUs, timeline.measureIndex(atUs: 0), timeline.passage, timeline.otherHandAttacks(for: .right))
        var wait = WaitModeSession(timeline: timeline, hand: .both, tolerances: tolerances)
        let first = try XCTUnwrap(wait.currentGroup)
        _ = (first.attacks.map { $0.matchKey }, wait.remainingPitches, wait.groups.count, wait.index, wait.needsHint, wait.isFinished)
        let feedback = wait.handle(PerformanceEvent(seq: 1, type: .noteOn, pitch: first.attacks[0].midi, velocity: 70, channel: 1, pedalValue: nil, timeUs: 0, source: .bleMidi))
        if case .correct(_, let complete) = feedback { _ = complete }
        let report = RhythmEvaluator.evaluate(timeline: timeline, hand: .both, events: [], tolerances: tolerances)
        _ = (report.result, report.matchedCount, report.scoredCount, report.onTimeCount, report.missedCount, report.wrongCount, report.extraCount,
             report.excludedCount, report.assisted, report.troubleMeasures, report.mode, report.evaluations.first?.matchKey, report.evaluations.first?.classification)
        let technique = TechniqueMetrics.measure(timeline: timeline, report: report, events: [])
        _ = (technique.timingSpreadMs, technique.velocitySpread, technique.legatoShare, technique.legatoOverlapMs, technique.handBalance, technique.handSyncMs,
             technique.outliers.first?.reason, technique.outliers.first?.measureIndex)
        progress.techniqueHistory.append(AppProgress.TechniqueSample(date: Date(), songId: song.id, report: technique))
        var coach = Coach()
        let suggestion = coach.record(report, score: song.score, firstMeasure: 0, lastMeasure: 1, hand: .both, tempoPercent: 80)
        _ = (suggestion.action, suggestion.message, suggestion.tempoPercent, suggestion.firstMeasure, suggestion.lastMeasure, suggestion.hand)
        _ = Suggestion(action: .nextStep, message: "x")
        coach.reset()
        let trace = PerformanceTrace(header: TraceHeader(songId: song.id, passage: timeline.passage, hand: .both, mode: .rhythm, tempoPercent: 80,
                                                         calibrationOffsetUs: 0, inputName: "Piano"), events: [])
        _ = try trace.jsonLines()

        var active = ActiveNotes()
        active.apply(PerformanceEvent(seq: 0, type: .disconnect, pitch: nil, velocity: nil, pedalValue: nil, timeUs: 0))
        _ = active.held
        let message = try XCTUnwrap(MIDIDecoder.decode(umpWord: 0x2090_3C64))
        _ = (message.type, message.pitch, message.velocity, message.channel, message.pedalValue)

        let tonic = try XCTUnwrap(NoteName("F#"))
        let scale = TheoryScores.scale(tonic: tonic, type: .major, hand: .both, octaves: 1)
        _ = MusicXMLWriter.write(scale)
        _ = SongEntry(id: "scale", origin: .bundled, level: 1, score: scale)
        _ = TheoryScores.chords([ChordSpec(root: "C")])
        _ = (Theory.scale(NoteName(.c), .major).map { $0.description }, Theory.keyName(fifths: 1, minor: false), tonic.ascii, ScaleType.major.title)
        let chord = ChordSpec(root: "C", quality: .major, inversion: 1)
        _ = (chord.symbol, chord.pitches(above: 55).map { $0.midi }, chord.title)
        let exercises = ExerciseGenerator.make(GeneratorSpec(kind: .chordPlay, count: 2), seed: 1, idPrefix: "x")
        let e = try XCTUnwrap(exercises.first)
        _ = (e.usesPiano, e.kind, e.prompt, e.chord, e.requireInversion, e.chords, e.labels, e.rootMidi, e.semitones, e.options, e.answer, e.explanation, e.scaleTonic, e.scaleType, e.hand, e.octaves, e.id)
        _ = ExerciseChecker.chord(held: [60, 64, 67], spec: ChordSpec(root: "C"), requireInversion: false) == .correct
        _ = ExerciseChecker.interval(held: [62], rootMidi: 60, semitones: 2)
        _ = ExerciseChecker.choice(e, picked: 0)
        _ = (MIDINote.name(60), SpelledPitch.from(midi: 61).name)

        // Stage A additions used by the app.
        let made = AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 4, matchedCount: 4, missedCount: 0, extraCount: 0, wrongCount: 0,
                                 onTimeCount: 4, excludedCount: 0, assisted: false, result: .pass, troubleMeasures: [], meanOnsetErrorUs: nil)
        var sp2 = SongProgress(songId: song.id)
        sp2.record(made, now: Date()); sp2.recordFullRun(passed: true, now: Date())
        _ = (sp2.passRatio, sp2.errorFreeRatio, sp2.isReviewDue(), sp2.reviewBox, sp2.nextReview, sp2.passedRuns, sp2.errorFreeRuns, sp2.gradedRuns, sp2.interruptedRuns, sp2.legacyRunsWithoutErrorFreeData)
        let ctx = RunContext(firstMeasure: 0, lastMeasure: 1, hand: .both, mode: .rhythm, tempoPercent: 100, helpLevel: "some")
        sp2.record(made, context: ctx, now: Date())
        _ = (sp2.mainContext?.span, sp2.errorTrend(for: ctx)?.recent, made.isErrorFree, made.mistakeCount, made.allOnTime, made.result.isGraded, RunLabel(made).title, RunLabel(made).facts)
        _ = (progress.overallErrorFreeRatio, progress.totalGradedRuns, progress.totalPassedRuns, progress.totalErrorFreeRuns, progress.totalErrorFreeTrackedRuns, progress.songsDueForReview())
        _ = song.chordChanges.map { ($0.measureIndex, $0.onset) }
        let changes = TechniqueMetrics.pedalChanges(timeline: timeline, report: report, events: [], changes: song.chordChanges)
        let pedalReport = TechniqueMetrics.pedal(changes: changes, events: [])
        _ = (pedalReport.cleanChanges, pedalReport.checkedChanges, pedalReport.details, pedalReport.problemMeasures, TechniqueMetrics.usedPedal([]))
        _ = timeline.passage == song.score.wholePassage
        let traceStore = TraceStore(folder: FileManager.default.temporaryDirectory.appendingPathComponent("api-traces-\(UUID().uuidString)"))
        try traceStore.save(trace, songId: song.id, at: Date())
        _ = traceStore.allFiles().count
        let diag = DiagnosticsBundle.collect(from: traceStore, appVersion: "1", device: "iPad", system: "iPadOS", midiInputs: [], midiOutputs: [], settings: progress.settings)
        _ = try diag.encoded()
        _ = try ProgressStore.decodeBackup(try ProgressStore.encodeBackup(progress))
        _ = (ProgressStore.ImportError.notProgressFile as ProgressStore.ImportError).description
        _ = PerformanceEvent(seq: 1, type: .reconnect, timeUs: 0)
        _ = PerformanceEvent(seq: 2, type: .seek, timeUs: 0)
        let idleTap = ScoreSeek.decide(tappedMeasure: 0, playing: false, passageFirst: step.firstMeasure, passageLast: step.lastMeasure,
                                      playheadUs: 0, timeline: timeline, hand: .both)
        _ = (idleTap, ScoreSeek.countInBeats(for: song.score.measures[0]), ScoreSeek.sameMeasureSlackUs)

        // Stage E additions used by the app.
        _ = HelpLevel.allCases.map { ($0.title, $0.explanation, $0.hintAfterWrongNotes, $0.describesEachSlip) }
        _ = (HelpLevel.some.shortExplanation, MusicSize.stand.shortExplanation, HandGuideLevel.light.shortExplanation, HandSize.average.shortExplanation)
        progress.settings.helpLevel = .little
        tolerances.hintAfterWrongNotes = progress.settings.helpLevel.hintAfterWrongNotes
        _ = TechniqueMetrics.cue(for: technique, intent: MusicalIntent(melody: .right), bothHands: true)?.message
        _ = sp2.focusWindow(measureCount: song.score.measures.count)
        _ = (technique.heldFullShare, technique.shortNoteMeasures)
        var mixPlan = MixPlan(segmentCount: 2, rounds: 2, seed: 1)
        _ = (mixPlan.current, mixPlan.isFinished, mixPlan.remaining, mixPlan.position, mixPlan.order.count)
        mixPlan.record(passed: true)
        _ = mixPlan.succeeded(segmentCount: 2)
        _ = song.steps.first { $0.kind == .mix }?.segments
        _ = (song.displayXMLWithChords, song.chordNames.map { ($0.position, $0.chord.symbol, $0.chord.inversion, $0.chord.quality.isSeventh) })
        progress.settings.showChordNames = false
        _ = ChordFinder.harmonyLabels(for: song.score)
        _ = LearningStep(id: "focus", kind: .trouble, title: "t", detail: "d", firstMeasure: 0, lastMeasure: 1, hand: .both, mode: .rhythm, tempoPercent: 70)

        // Review batch 1 additions used by the app.
        let outcome = LessonScoring.evaluate(lesson, results: [0: TaskResult(score: 1, assisted: false)], checklistsDone: [])
        _ = (outcome.required, outcome.answered, outcome.selfChecks, outcome.selfChecksDone, outcome.score, outcome.assisted, outcome.isComplete, outcome.earnsMastery, outcome.state)
        _ = (LessonScoring.requiredTasks(lesson), LessonScoring.selfChecks(lesson))
        var lp = LessonProgress()
        lp.taskResults = ["0": TaskResult(score: 0.5, assisted: true)]; lp.checklistsDone = [1]; lp.firstViewed = Date(); lp.completedAt = nil
        _ = (lp.results[0]?.score, lp.results[0]?.assisted, lp.completed, lp.bestScore)
        _ = (AttemptResult.interrupted.isGraded, InputSource.midi, InputSource.virtual)
        let fullTrace = PerformanceTrace(header: TraceHeader(songId: song.id, passage: timeline.passage, hand: .both, mode: .rhythm, tempoPercent: 80,
                                                             inputName: "Piano", tolerances: tolerances, helpLevel: "some", score: song.score,
                                                             originalReport: report, source: .midi), events: [])
        let replayed = Replay.run(fullTrace, fallbackScore: nil)
        _ = (replayed?.report.result, replayed?.matchesOriginal, replayed?.limitations, replayed?.isExperiment, replayed?.usedRecordedScore, Replay.hash(song.score))
        _ = (song.score.tempoMark(atMeasure: 0).unit, song.score.tempoMark(atMeasure: 0).perMinute)

        let block = try XCTUnwrap(lesson.blocks.first)
        _ = (block.text, block.keys, block.labels, block.scaleTonic, block.scaleType, block.hand, block.chords, block.chordLabels, block.exercise, block.generator, block.songId, block.items)
        _ = (lesson.title, lesson.summary, lesson.minutes, lesson.skillIds, lesson.sources, lesson.id)
        _ = block.generator.map { [.chordPlay, .intervalPlay, .romanPlay].contains($0.kind) }

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("api-\(UUID().uuidString)")
        let store = ImportedSongStore(folder: folder)
        _ = store.loadAll()
        store.delete(id: "none")
        try ProgressStore.save(progress, to: folder.appendingPathComponent("p.json"))
        _ = ProgressStore.load(from: folder.appendingPathComponent("p.json"))
        _ = ScoreImportError.tooLarge.description
    }

    /// Review T8 and T9 entry points the app calls.
    func testRoutingIntentPedalAndCalibrationAreUsable() throws {
        var choice = MIDIRouting.Choice(input: nil, output: nil, needsChoice: false, route: .midi)
        choice = MIDIRouting.choose(inputs: [MIDIEndpointInfo(id: 1, name: "FRP-1", driver: "com.apple.AppleMIDIBluetoothDriver")],
                                    outputs: [], savedInput: nil, savedOutput: nil)
        _ = (choice.input, choice.output, choice.needsChoice, choice.route, choice.isConnected)
        let pack = ContentPack.loadBundled()
        let song = try XCTUnwrap(pack.songs.first)
        let intent: MusicalIntent = song.intent
        _ = (intent.melody, intent.touch, intent.dynamics, song.pedalTasks, MusicalIntent(melody: MusicalIntent.Melody.none, touch: .legato, dynamics: .even))
        let timeline = song.score.timeline(passage: song.score.wholePassage)
        let report = RhythmEvaluator.evaluate(timeline: timeline, hand: .both, events: [])
        let technique = TechniqueMetrics.measure(timeline: timeline, report: report, events: [], intent: intent)
        _ = TechniqueMetrics.cue(for: technique, intent: intent, bothHands: true)
        let changes = TechniqueMetrics.pedalChanges(timeline: timeline, report: report, events: [], changes: song.chordChanges, tasks: song.pedalTasks)
        let pedal = TechniqueMetrics.pedal(changes: changes, events: [])
        _ = (pedal.lateRepress, pedal.noRepress, pedal.liftedInHold, TechniqueMetrics.pedalAdvice("blur"))
        let trial = TapCalibration.trial(clicks: [0, 600_000], taps: [20_000, 620_000])
        _ = (trial.count, trial.clicks, trial.medianMs, trial.spreadMs, trial.isStable)
        switch TapCalibration.suggestion(trials: [trial], currentMs: 0) {
        case .needMoreTrials, .change, .keep: break
        }
        let reasons: [TapCalibration.KeepReason] = [.unstable, .notRepeatable, .alreadyClose, .outOfRange]
        _ = reasons
        _ = TraceHeader(songId: song.id, passage: timeline.passage, hand: .both, mode: .rhythm, tempoPercent: 100, intent: intent)
    }

    /// Review T10 placement, as PlacementView and SongsView use it.
    func testPlacementIsUsable() {
        let pack = ContentPack.loadBundled()
        var p = PlacementProfile()
        p.canDo.insert(PlacementProfile.statements[0].id); p.canDo.remove("x"); p.adjustment = 1; p.savedAt = Date()
        for area in PlacementArea.allCases { _ = (area.title, p.score(area)) }
        let statement: PlacementStatement = PlacementProfile.statements[0]
        _ = (statement.id, statement.area, statement.text, p.baseLevel, p.startLevel, p.weakestArea)
        let r = p.recommendation(songs: pack.songs, started: { _ in false })
        switch r.action { case .lesson(let id): _ = id; case .song(let id): _ = id }
        _ = (r.reason, p.suggestedSong(songs: pack.songs, started: { _ in false }))
        var progress = AppProgress(); progress.placement = p
        _ = LearningStep(id: "x", kind: .phrase, title: "", detail: "", firstMeasure: 0, lastMeasure: 1, hand: .both, mode: .wait, tempoPercent: 100)
    }

    /// Review T11 bridges, as BridgeViews and the lesson views use them.
    func testBridgesAreUsable() throws {
        let pack = ContentPack.loadBundled()
        let lesson = try XCTUnwrap(pack.lesson("b1.3"))
        let block = try XCTUnwrap(lesson.blocks.first { $0.type == .phrase })
        _ = (block.songId, block.measures, block.phraseMode, block.hand, block.tempoPercent)
        let modes: [PhraseMode] = [.wait, .rhythm, .rhythmOnly]; _ = modes
        let song = try XCTUnwrap(pack.songs.first)
        let t = song.score.timeline(passage: song.score.passage(measures: 0, 1), tempoPercent: 80)
        let taps = RhythmOnly.timeline(t, hand: .right)
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: [], tolerances: Tolerances())
        for remark in RhythmOnly.remarks(report: r, timeline: taps, score: song.score) { _ = remark.text }
        _ = (r.assisted, TaskResult(score: 1, assisted: false))
        var excerpt = song.score
        excerpt.measures = excerpt.measures.map { var m = $0; m.index = 0; return m }
        excerpt.notes = excerpt.notes.map { var n = $0; n.measureIndex = 0; return n }
        _ = MusicXMLWriter.write(excerpt, singleStaff: true, showTempo: false)
        _ = TheoryScores.staffXML(notes: ["G4"], clef: "treble")
        let e = ExerciseGenerator.make(GeneratorSpec(kind: .staffNote, count: 1, notes: ["G4"], clef: "treble"), seed: 1)[0]
        _ = (e.staffNotes, e.clef, e.kind == .playNote, ExerciseChecker.note(held: [67], midi: 67))
        _ = LessonBlock.self
    }

    /// Review T12, as SessionPlanView, the summary and the Progress screen use it.
    func testSessionPlanIsUsable() throws {
        let pack = ContentPack.loadBundled()
        var progress = AppProgress()
        for length in SessionPlan.Length.allCases { _ = (length.id, length.rawValue) }
        let plan = SessionPlan.make(length: .ten, goal: pack.songs.first, songs: pack.songs, progress: progress)
        for item in plan.items {
            _ = (item.id, item.kind, item.songId, item.step?.title, item.minutes, item.title, item.detail, item.unassisted)
            switch item.kind { case .review, .warmUp, .focus, .check, .reflect: break }
        }
        for r in SessionReflection.allCases { _ = r.title }
        let record = SessionRecord(date: Date(), minutes: 10, goalSongId: nil, done: [.focus], reflection: .easy, checkPassed: nil)
        _ = record.nextAction
        progress.recordSession(record)
        progress.recordFeedback(GradeFeedback(date: Date(), songId: "x", traceFile: "x.jsonl", result: .fail, note: ""))
        _ = (progress.gradeFeedback.map { $0.traceFile }, progress.totalRetentionChecks, progress.totalRetentionPasses)
        let sp = SongProgress(songId: "x")
        _ = (sp.recentRuns.last?.passed, sp.recentRuns.last?.phase, sp.retentionChecks)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("api-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let header = TraceHeader(songId: "x", passage: Passage(firstOccurrence: 0, lastOccurrence: 0), hand: .both, mode: .rhythm, tempoPercent: 100)
        _ = try TraceStore(folder: folder).save(PerformanceTrace(header: header, events: []), songId: "x", at: Date(), protecting: [])
        _ = DiagnosticsBundle.collect(from: TraceStore(folder: folder), appVersion: "", device: "", system: "", midiInputs: [], midiOutputs: [],
                                      settings: progress.settings, feedback: progress.gradeFeedback)
        let level: HelpLevel = .little; _ = level.hintAfterWrongNotes
    }

    /// Review T13, as the song page and AppModel use it.
    func testProvenanceAndDemoScheduleAreUsable() throws {
        let pack = ContentPack.loadBundled()
        let song = try XCTUnwrap(pack.songs.first { $0.provenance != nil })
        let p = try XCTUnwrap(song.provenance)
        _ = (p.isChecked, p.signedOffBy, p.signedOffOn, p.referenceEdition, p.melodySource, p.arrangementChanges, p.pendingChecks, song.rights)
        var demos = DemoSchedule()
        let token = demos.token
        demos.cancel()
        _ = demos.isCurrent(token)
    }

    /// Correction brief R1–R6, as the app uses them.
    func testCorrectionsAreUsable() throws {
        let pack = ContentPack.loadBundled()
        let song = try XCTUnwrap(pack.songs.first)
        let step = try XCTUnwrap(song.steps.first { $0.kind == .wholeFull })
        let spec = AttemptSpec(songId: song.id, firstMeasure: 0, lastMeasure: 1, hand: .both, mode: .wait, tempoPercent: 100,
                               helpLevel: "some", noteNamesShown: false)
        _ = (spec.runContext, spec.hand, spec.mode, spec.tempoPercent, spec.helpLevel)
        let task = TaskAssignment(songId: song.id, step: step)
        _ = task.isSatisfied(by: spec)
        _ = TaskAssignment(songId: song.id, firstMeasure: 0, lastMeasure: 1, hand: .right, mode: .rhythm, minTempoPercent: 80)
        var life = AttemptLifecycle()
        let token = life.begin(spec)
        _ = (life.isCurrent(token), life.isObserving, life.spec, AttemptLifecycle.tailSeconds)
        let t = song.score.timeline(passage: song.score.passage(measures: 0, 1))
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: [])
        switch life.scoringFinished(token, report: report, stillSounding: true, now: 0) {
        case .complete(let c): _ = (c.spec, c.report, c.token)
        case .observe(let until): _ = until
        case .stale: break
        }
        _ = life.timerFired(token, now: 2)
        _ = life.tailEnded(token)
        life.cancel()
        var session = RhythmOnlySession(timeline: t, hand: .right, tolerances: Tolerances())
        session.keyDown(pitch: 60, velocity: 64, timeUs: 0)
        _ = (session.taps, session.wasInterrupted, session.disconnected(timeUs: 1), session.finish())
        _ = (report.onTimeCount, report.scoredCount, report.mistakeCount, report.allOnTime, report.isErrorFree)
        var tracker = MIDIRouting.Tracker()
        let update = tracker.update(inputs: [], outputs: [], savedInput: nil, savedOutput: nil)
        for change in update.changes { switch change { case .connected, .disconnected: break } }
        tracker.forgetAutomaticChoice()
        var progress = AppProgress()
        let lesson = try XCTUnwrap(pack.lesson("p3.2"))
        _ = progress.saveLesson(lesson, results: [:], checklistsDone: []).outcome
        _ = TaskResult(score: 1, assisted: false).answeredAt
        _ = progress.skills.values.first?.isDue()
        _ = ScoreImportError.invalidValue("x").description
    }

    /// Wishlist item 0, as the practice screen and Settings use it.
    func testHandGuideIsUsable() throws {
        let pack = ContentPack.loadBundled()
        let song = try XCTUnwrap(pack.songs.first { $0.origin == .bundled })
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks(for: .right)
        let shifts = HandGuide.shiftIds(attacks)
        _ = shifts.contains(attacks.first?.id ?? "")
        let level: HandGuideLevel = .full
        _ = (level.title, level.explanation, HandGuideLevel.allCases, AppSettings().handGuide)
        _ = HandGuide.spans(in: attacks, atUs: 0)
        _ = MusicXMLWriter.write(song.score, showFingering: false, harmonies: [:])
    }
}
