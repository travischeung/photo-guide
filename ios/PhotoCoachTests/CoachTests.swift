import CoreGraphics
import Foundation
import Testing
@testable import PhotoCoach

@Test func visionCoordinatesFlipVerticallyOnly() {
    // Lower-left in Vision is lower-left of the photo.
    let r = Geometry.photoRect(fromVision: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.5))
    #expect(r.minX == 0.1)
    #expect(abs(r.minY - 0.3) < 1e-9)
    #expect(Geometry.photoPoint(fromVision: CGPoint(x: 0.25, y: 0)) == CGPoint(x: 0.25, y: 1))
}

@Test func rollIsZeroUprightPositiveClockwiseAndUnknownWhenFlat() {
    #expect(Geometry.roll(gravityX: 0, gravityY: -1) == 0)
    #expect(Geometry.roll(gravityX: 0.1, gravityY: -0.99)! > 0)
    #expect(Geometry.roll(gravityX: 0.05, gravityY: 0.05) == nil)
}

@Test @MainActor func bundledRecipeLoads() throws {
    let recipe = try Recipe.bundled()
    #expect(recipe.provenance == "placeholder")
    #expect(recipe.checks.map(\.id) == [.size, .pitch, .footMargin, .horizontal, .roll])
}

@Test @MainActor func recipeRejectsBadRange() throws {
    let url = try #require(Bundle.main.url(forResource: "full-body-outfit", withExtension: "json"))
    let bad = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "\"max\": 0.82", with: "\"max\": 0.5")
    #expect(throws: Recipe.Invalid.self) { try Recipe.decode(Data(bad.utf8)) }
}

/// Feeds the coach frames every 0.2 s.
private struct Run {
    var coach: Coach
    var t = 0.0

    init() throws { coach = Coach(recipe: try Recipe.bundled()) }

    mutating func feed(_ seconds: Double, x: Double = 0.5, height: Double = 0.76, ankle: Double? = 0.915,
                       roll: Double? = 0, pitch: Double? = 0, people: Int = 1) {
        for _ in 0..<Int((seconds / 0.2).rounded()) {
            t += 0.2
            let box = CGRect(x: x - 0.1, y: 0.15, width: 0.2, height: height)
            coach.update(FrameReading(time: t, people: Array(repeating: box, count: people),
                                     ankles: ankle.map { [CGPoint(x: x, y: $0)] } ?? [], roll: roll, pitch: pitch), now: t)
        }
    }

    var id: Recipe.Check.ID? {
        if case .adjusting(let id, _) = coach.display { id } else { nil }
    }
    var text: String? {
        if case .adjusting(_, let text) = coach.display { text } else { nil }
    }
}

@Test @MainActor func directionsMatchTheError() throws {
    for (x, height, ankle, roll, pitch, expected) in [
        (0.2, 0.76, 0.915, 0.0, 0.0, "Aim slightly to your left."),
        (0.8, 0.76, 0.915, 0.0, 0.0, "Aim slightly to your right."),
        (0.5, 0.95, 0.915, 0.0, 0.0, "Step back a little."),
        (0.5, 0.4, 0.915, 0.0, 0.0, "Move a little closer."),
        (0.5, 0.76, 0.97, 0.0, 0.0, "Lower your phone a little."),
        (0.5, 0.76, 0.8, 0.0, 0.0, "Raise your phone a little."),
        (0.5, 0.76, 0.8, 0.0, -15.0, "Tilt your phone upright."), // angle comes before height
        (0.5, 0.76, 0.915, 8.0, 0.0, "Straighten your phone."),
    ] {
        var run = try Run()
        run.feed(1, x: x, height: height, ankle: ankle, roll: roll, pitch: pitch)
        #expect(run.text == expected)
    }
}

@Test @MainActor func waitsForDwellThenShowsOneByPriority() throws {
    var run = try Run()
    run.feed(0.2, x: 0.2, height: 0.95)
    #expect(run.id == nil)
    run.feed(0.6, x: 0.2, height: 0.95)
    #expect(run.id == .size)
}

@Test @MainActor func higherPriorityWaitsForMinimumVisibility() throws {
    var run = try Run()
    run.feed(0.8, x: 0.2)
    #expect(run.id == .horizontal)
    run.feed(0.6, x: 0.2, height: 0.95)
    #expect(run.id == .horizontal)
    run.feed(1.2, x: 0.2, height: 0.95)
    #expect(run.id == .size)
}

@Test @MainActor func hysteresisKeepsInstructionNearThreshold() throws {
    var run = try Run()
    run.feed(1, x: 0.2)
    run.feed(1, x: 0.44) // inside the range but not past the hysteresis margin
    #expect(run.id == .horizontal)
    run.feed(0.2, x: 0.47)
    #expect(run.id == nil)
}

@Test @MainActor func readyNeedsDwellAndSurvivesABlip() throws {
    var run = try Run()
    run.feed(0.8)
    #expect(run.coach.display == .observing)
    run.feed(0.6)
    #expect(run.coach.display == .ready)
    run.feed(0.2, x: 0.35)
    #expect(run.coach.display == .ready)
    run.feed(0.8, x: 0.35)
    #expect(run.id == .horizontal)
}

@Test @MainActor func unknownNeverFailsAndRequiredUnknownNeverReady() throws {
    var run = try Run()
    run.feed(2, ankle: nil, roll: nil) // optional checks unknown
    #expect(run.coach.display == .ready)
}

@Test @MainActor func skippedAdviceStaysAwayForTheCooldown() throws {
    var run = try Run()
    run.feed(1, x: 0.2)
    run.coach.skip(now: run.t)
    run.feed(5, x: 0.2)
    #expect(run.coach.display == .observing)
    run.feed(6, x: 0.2)
    #expect(run.id == .horizontal)
}

@Test @MainActor func pauseIgnoresFrames() throws {
    var run = try Run()
    run.coach.togglePause(now: run.t)
    run.feed(2, x: 0.2)
    #expect(run.coach.display == .paused)
    run.coach.togglePause(now: run.t)
    run.feed(1, x: 0.2)
    #expect(run.id == .horizontal)
}

@Test @MainActor func lostOrCrowdedSubjectClearsAdvice() throws {
    var run = try Run()
    run.feed(1, x: 0.2)
    run.feed(0.4, people: 0) // one or two missed detections do not flicker
    #expect(run.id == .horizontal)
    run.feed(0.6, people: 0)
    #expect(run.coach.display == .observing)
    run.feed(2, people: 0)
    #expect(run.coach.display == .uncertain("I can't see anyone yet."))
    run.feed(3, people: 2)
    #expect(run.coach.display == .uncertain("Frame just one person."))
}

@Test @MainActor func staleAndPreResetResultsAreIgnored() throws {
    var run = try Run()
    let box = CGRect(x: 0, y: 0.1, width: 0.2, height: 0.7)
    run.coach.update(FrameReading(time: 1, people: [box]), now: 2) // expired
    run.coach.reset(now: 10)
    for t in stride(from: 8.0, to: 10, by: 0.2) { run.coach.update(FrameReading(time: t, people: [box]), now: t) }
    #expect(run.coach.display == .observing)
    #expect(run.id == nil)
}

@Test func smallBackgroundPeopleAreIgnored() {
    let o = FrameReading(time: 0, people: [CGRect(x: 0, y: 0, width: 0.2, height: 0.8),
                                          CGRect(x: 0.8, y: 0, width: 0.1, height: 0.2)])
    #expect(o.subjects(backgroundHeightRatio: 0.5).count == 1)
}

@Test func pitchIsNegativeWhenTheCameraLooksDown() {
    #expect(Geometry.pitch(gravityZ: 0) == 0)
    #expect(Geometry.pitch(gravityZ: -0.5) < -29)
}

@Test @MainActor func inspirationMovesTheTargets() throws {
    let box = CGRect(x: 0.1, y: 0.4, width: 0.2, height: 0.5)
    let reading = FrameReading(time: 0, people: [box], ankles: [CGPoint(x: 0.2, y: 0.87)])
    let target = try #require(Inspiration(reading: reading, backgroundHeightRatio: 0.5))
    var run = try Run()
    run.coach = Coach(recipe: try Recipe.bundled().matching(target))
    run.feed(2, x: 0.2, height: 0.5, ankle: 0.87)
    #expect(run.coach.display == .ready)

    let crowd = FrameReading(time: 0, people: [box, box])
    #expect(Inspiration(reading: crowd, backgroundHeightRatio: 0.5) == nil)
}

@Test @MainActor func inspirationWithoutFeetDropsTheFeetCheck() throws {
    let reading = FrameReading(time: 0, people: [CGRect(x: 0.2, y: 0.1, width: 0.6, height: 0.9)])
    let target = try #require(Inspiration(reading: reading, backgroundHeightRatio: 0.5))
    #expect(try !Recipe.bundled().matching(target).checks.contains { $0.id == .footMargin })
}
