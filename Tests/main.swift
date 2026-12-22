// Checks for LidLogic, which needs no hardware. Run them with ./test.sh
var failures = 0

func expect(_ angles: [Int], _ wanted: [LidLogic.Event], _ what: String) {
    let got = angles.compactMap { lid.update($0) }
    print(got == wanted ? "ok  " : "FAIL", what, got == wanted ? "" : "- got \(got), wanted \(wanted)")
    if got != wanted { failures += 1 }
}

var lid = LidLogic(trigger: 75)
expect([60, 60, 60], [], "app opened with the lid already low: nothing fires")
expect([96, 96, 74, 96], [], "one stray low reading: ignored")
expect([74, 74], [.lowered], "tilting down fires once")
expect([70, 60, 50, 74, 76, 78], [], "wobbling near the trigger: no flicker")
expect([79], [.raised], "raising it undoes that")
expect([60, 60, 30, 10], [.lowered, .shut], "tilted, then shut: undone at shut")
expect([0, 0, 20, 40, 60, 74, 90, 96], [], "opening the laptop: nothing fires")
expect([5, 0], [], "slammed shut: nothing fires")
expect([96, 96], [], "open again")
lid.setTrigger(100)
expect([96, 96, 96], [], "trigger dragged past the lid's angle: does not fire")
expect([105, 99, 99], [.lowered], "fires normally at the new trigger")

print(failures == 0 ? "All passed" : "\(failures) failed")
if failures > 0 { fatalError("tests failed") }
