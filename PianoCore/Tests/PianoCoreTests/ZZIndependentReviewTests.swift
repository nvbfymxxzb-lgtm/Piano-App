import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

final class IndependentReviewTests: XCTestCase {
 func cleanReport() -> AttemptReport { AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 10, matchedCount: 10, missedCount: 0, extraCount: 0, wrongCount: 0, onTimeCount: 10, excludedCount: 0, assisted: false, result: .pass, troubleMeasures: [], meanOnsetErrorUs:nil) }
 func testTempoChangedStillCountsAsRetention() {
  let old = RunContext(firstMeasure: 0,lastMeasure: 3,hand: .both,mode: .rhythm,tempoPercent: 100,helpLevel: "little")
  let slow = RunContext(firstMeasure: 0,lastMeasure: 3,hand: .both,mode: .rhythm,tempoPercent: 40,helpLevel: "much")
  let start = Date(timeIntervalSince1970: 1_800_000_000)
  var p = SongProgress(songId: "x"); p.record(cleanReport(), context: old, now: start)
  p.record(cleanReport(), context: slow, now: start.addingTimeInterval(86400))
  XCTAssertEqual(p.recentRuns.last?.phase, .retention)
 }
 func testCoachStillCallsImperfectPassesClean() throws {
  var r = cleanReport(); r.extraCount = 1
  var c = Coach(); let s = try tiny("C4:q D4 E4 F4")
  _ = c.record(r, score:s,firstMeasure:0,lastMeasure:0,hand:.both,tempoPercent:80)
  let advice = c.record(r,score:s,firstMeasure:0,lastMeasure:0,hand:.both,tempoPercent:80)
  XCTAssertFalse(r.isErrorFree); XCTAssertTrue(advice.message.contains("Two clean runs")); XCTAssertEqual(advice.action,.speedUp)
 }
 func testTimingSlipsStillGetNoMistakesLabel() throws {
  let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5 | D5:h E5")
  let timeline = score.timeline(passage:score.wholePassage)
  var es = play(timeline,hand:.right)
  var shifted = 0
  for i in es.indices where es[i].type == .noteOn && shifted < 2 { es[i].timeUs += 150_000; shifted += 1 }
  let r = RhythmEvaluator.evaluate(timeline:timeline,hand:.right,events:renumber(es))
  XCTAssertEqual(r.result,.pass)
  XCTAssertFalse(r.allOnTime); XCTAssertTrue(r.isErrorFree); XCTAssertEqual(RunLabel(r).title,"No mistakes")
 }
 func testSavedLessonResultsEarnMasteryWithoutNewAnswers() {
  let lesson = ContentPack.loadBundled().lesson("p3.2")!
  let results = Dictionary(uniqueKeysWithValues: LessonScoring.requiredTasks(lesson).map { ($0, TaskResult(score:1,assisted:false)) })
  let saved = LessonScoring.evaluate(lesson,results:results,checklistsDone:Set(LessonScoring.selfChecks(lesson)))
  XCTAssertTrue(saved.earnsMastery)
  var skill = SkillProgress(skillId:"x"); let day = Date(timeIntervalSince1970: 1_800_000_000)
  skill.record(success:saved.earnsMastery,now:day)
  skill.record(success:saved.earnsMastery,now:day.addingTimeInterval(86400*2))
  XCTAssertEqual(skill.box,2)
 }
 func testResetEarlierThanKeyUpIsIgnoredInDuration() throws {
  let s = try tiny("C4:q D4 E4 F4")
  let t = s.timeline(passage:s.wholePassage)
  var es:[PerformanceEvent] = []
  for a in t.attacks(for:.right) {
   es.append(.noteOn(a.midi,at:a.timeUs,seq:0))
   es.append(PerformanceEvent(seq:0,type:.allNotesOff,timeUs:a.timeUs+50_000))
   es.append(PerformanceEvent(seq:0,type:.noteOff,pitch:a.midi,timeUs:a.timeUs+450_000))
  }
  es = renumber(es)
  let r = RhythmEvaluator.evaluate(timeline:t,hand:.right,events:es)
  let m = TechniqueMetrics.measure(timeline:t,report:r,events:es)
  XCTAssertEqual(m.heldFullShare,1)
 }
 func testAutomaticMidiChoiceCanSilentlySwitchPianos() {
  let piano = MIDIEndpointInfo(id:1,name:"Piano",driver:"usb")
  let other = MIDIEndpointInfo(id:2,name:"Other",driver:"usb")
  let first = MIDIRouting.choose(inputs:[piano],outputs:[],savedInput:nil,savedOutput:nil)
  let after = MIDIRouting.choose(inputs:[other],outputs:[],savedInput:nil,savedOutput:nil)
  XCTAssertTrue(first.isConnected); XCTAssertTrue(after.isConnected); XCTAssertNotEqual(first.input,after.input)
 }
 func testNewPlanSkipsToWholeFullSpeed() {
  let pack = ContentPack.loadBundled(); let song = pack.songs.first!
  let plan = SessionPlan.make(length:.five,goal:song,songs:pack.songs,progress:AppProgress())
  let focus = plan.items.first { $0.kind == .focus }!
  XCTAssertEqual(focus.step?.kind,.wholeFull); XCTAssertEqual(focus.step?.tempoPercent,100)
 }
 func testReleaseOnlyAcceptsImmediateRepedal() {
  let events = [PerformanceEvent(seq:1,type:.pedal,pedalValue:127,timeUs:0),PerformanceEvent(seq:2,type:.pedal,pedalValue:0,timeUs:1_000_000),PerformanceEvent(seq:3,type:.pedal,pedalValue:127,timeUs:1_010_000)]
  let p = TechniqueMetrics.pedal(changes:[PedalChange(timeUs:1_000_000,measureIndex:0,task:.releaseOnly)],events:events)
  XCTAssertEqual(p.cleanChanges,1)
 }
}
